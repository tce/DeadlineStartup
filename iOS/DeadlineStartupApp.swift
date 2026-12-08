import SwiftUI
import UserNotifications
import WidgetKit
import OSLog

@main
struct DeadlineStartupApp: App {
    @State private var store = MobileDeadlineStore()

    var body: some Scene {
        WindowGroup {
            DeadlineList(store: store)
        }
    }
}

@MainActor
@Observable
final class MobileDeadlineStore {
    private let defaults = UserDefaults.standard
    private let folderKey = "deadlineFolderBookmark"
    private static let remindersKey = "deadlineReminders"
    private var snapshot: Data?
    var data = SavedData()
    var failure: Error?
    var busy = false
    var ready = false
    var isLinked = false
    private(set) var remindersEnabled = UserDefaults.standard.bool(forKey: MobileDeadlineStore.remindersKey)

    private var localFile: URL {
        URL.applicationSupportDirectory.appending(path: "deadlines.json")
    }

    private func withFile<T>(_ operation: (DeadlineFile) async throws -> T) async throws -> T {
        guard let bookmark = defaults.data(forKey: folderKey) else {
            return try await operation(DeadlineFile(url: localFile, isCloud: false))
        }
        var stale = false
        // On iOS, bookmarks made from document-picker URLs use the default options.
        let folder = try URL(resolvingBookmarkData: bookmark, bookmarkDataIsStale: &stale)
        guard folder.startAccessingSecurityScopedResource() else { throw MobileDeadlineError.folderAccess }
        defer { folder.stopAccessingSecurityScopedResource() }
        if stale {
            defaults.set(try folder.bookmarkData(), forKey: folderKey)
        }
        return try await operation(DeadlineFile(url: folder.appending(path: "deadlines.json"), isCloud: true))
    }

    func reload() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        isLinked = defaults.data(forKey: folderKey) != nil
        do {
            let loaded = try await withFile { try await $0.load(createIfMissing: !isLinked) }
            data = loaded.data
            snapshot = loaded.bytes
            ready = true
            publishCalendar()
            await scheduleReminders()
        } catch {
            ready = false
            failure = error
        }
    }

    func link(_ folder: URL) async {
        guard !busy else { return }
        busy = true
        do {
            guard folder.startAccessingSecurityScopedResource() else { throw MobileDeadlineError.folderAccess }
            defer { folder.stopAccessingSecurityScopedResource() }
            let file = DeadlineFile(url: folder.appending(path: "deadlines.json"), isCloud: true)
            _ = try await file.load(createIfMissing: false)
            defaults.set(try folder.bookmarkData(), forKey: folderKey)
        } catch {
            failure = error
            busy = false
            return
        }
        busy = false
        await reload()
    }

    func useLocalFile() async {
        guard !busy else { return }
        defaults.removeObject(forKey: folderKey)
        await reload()
    }

    func update(_ transform: (SavedData) throws -> SavedData) async -> Bool {
        guard ready, !busy else { return false }
        busy = true
        defer { busy = false }
        do {
            let updated = try transform(data)
            snapshot = try await withFile { try await $0.save(updated, expected: snapshot) }
            data = updated
            publishCalendar()
            await scheduleReminders()
            return true
        } catch {
            failure = error
            return false
        }
    }

    func setReminders(_ enabled: Bool) async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        do {
            let center = UNUserNotificationCenter.current()
            if enabled {
                guard try await center.requestAuthorization(options: [.alert, .sound]) else {
                    throw MobileDeadlineError.notificationsDenied
                }
            }
            remindersEnabled = enabled
            defaults.set(enabled, forKey: Self.remindersKey)
            await scheduleReminders()
        } catch {
            failure = error
        }
    }

    private func publishCalendar() {
        do {
            if try data.calendarActivity.write() {
                WidgetCenter.shared.reloadTimelines(ofKind: CalendarActivity.widgetKind)
            }
        } catch {
            Logger(subsystem: "com.deadlinestartup.ios", category: "Widget")
                .error("Could not update calendar snapshot: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func scheduleReminders() async {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        guard remindersEnabled else { return }
        let calendar = Calendar.current
        let now = Date()
        let upcoming = data.deadlines.compactMap { deadline -> (Deadline, Date)? in
            guard !deadline.completed else { return nil }
            let reminder = deadline.hasTime == true
                ? deadline.date.addingTimeInterval(-3600)
                : calendar.date(bySettingHour: 9, minute: 0, second: 0, of: deadline.date)
            guard let reminder, reminder > now else { return nil }
            return (deadline, reminder)
        }.sorted { $0.1 < $1.1 }
        for (deadline, date) in upcoming.prefix(64) {
            let content = UNMutableNotificationContent()
            content.title = deadline.name
            content.body = "\(deadline.kind) due \(deadline.deadlineDescription)"
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, date.timeIntervalSinceNow), repeats: false)
            do {
                try await center.add(UNNotificationRequest(identifier: deadline.id.uuidString, content: content, trigger: trigger))
            } catch {
                if failure == nil { failure = error }
            }
        }
    }
}

enum MobileDeadlineError: LocalizedError {
    case folderAccess, notificationsDenied, editedElsewhere

    var errorDescription: String? {
        switch self {
        case .folderAccess: "Choose the DeadlineStartup folder again in Files to restore access."
        case .notificationsDenied: "Allow notifications for Deadline Startup in Settings to receive reminders."
        case .editedElsewhere: "This deadline changed since you opened it. Reopen it to review the latest version."
        }
    }
}
