import SwiftUI
import UniformTypeIdentifiers

struct DeadlineList: View {
    @Bindable var store: MobileDeadlineStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var calendarRequested = false
    @State private var showHistory = false
    @State private var pickFolder = false
    @State private var showImport = false
    @State private var editing: DeadlineEdit?
    @State private var deleting: Deadline?

    private var deadlines: [Deadline] {
        if showHistory { return store.data.deadlines.sorted { $0.date < $1.date } }
        return Deadline.upcoming(store.data.deadlines)
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                deadlineList
                    .onChange(of: store.ready) { _, ready in
                        if ready && calendarRequested {
                            proxy.scrollTo("deadline-calendar", anchor: .top)
                            calendarRequested = false
                        }
                    }
                    .onOpenURL { url in
                        guard url == CalendarActivity.calendarURL else { return }
                        if store.ready {
                            proxy.scrollTo("deadline-calendar", anchor: .top)
                        } else {
                            calendarRequested = true
                        }
                    }
            }
            .overlay {
                if !store.ready {
                    if store.busy {
                        ProgressView("Loading deadlines")
                    } else {
                        ContentUnavailableView {
                            Label("Deadlines unavailable", systemImage: "calendar.badge.exclamationmark")
                        } actions: {
                            Button("Try Again") { Task { await store.reload() } }
                            Button("Choose Folder") { pickFolder = true }
                        }
                    }
                }
            }
            .navigationTitle("Deadlines")
            .refreshable { await store.reload() }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Toggle("Include Past & Completed", isOn: $showHistory)
                        Button("Import Conference URL", systemImage: "link") { showImport = true }
                            .disabled(!store.ready)
                        Button(store.isLinked ? "Change Shared Folder" : "Link iCloud Drive Folder",
                               systemImage: "folder") { pickFolder = true }
                            .disabled(store.busy)
                        if store.isLinked {
                            Button("Switch to On This Device", systemImage: "iphone") {
                                Task { await store.useLocalFile() }
                            }
                            .disabled(store.busy)
                        }
                        Button(store.remindersEnabled ? "Turn Off Reminders" : "Turn On Reminders",
                               systemImage: "bell") {
                            Task { await store.setReminders(!store.remindersEnabled) }
                        }
                        .disabled(!store.ready || store.busy)
                    } label: {
                        Label("Options", systemImage: "ellipsis.circle")
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        editing = DeadlineEdit(draft: Deadline(date: Calendar.current.startOfDay(for: .now),
                                                              name: "", kind: store.data.kinds.first ?? "Paper", link: ""))
                    } label: {
                        Label("Add Deadline", systemImage: "plus")
                    }
                    .disabled(!store.ready || store.busy)
                }
            }
            .safeAreaInset(edge: .bottom) {
                Text(store.isLinked ? "Shared folder" : "On this device")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(8)
                    .frame(maxWidth: .infinity)
                    .background(.bar)
            }
        }
        .task(id: scenePhase) {
            if scenePhase == .active { await store.reload() }
        }
        .fileImporter(isPresented: $pickFolder, allowedContentTypes: [.folder]) { result in
            switch result {
            case .success(let folder): Task { await store.link(folder) }
            case .failure(let error): store.failure = error
            }
        }
        .sheet(item: $editing) { edit in
            DeadlineEditor(edit: edit, kinds: store.data.kinds) { draft in
                await save(draft, replacing: edit.original)
            }
        }
        .sheet(isPresented: $showImport) {
            ConferenceImportSheet(kinds: store.data.kinds, existing: { store.data.deadlines }, save: save)
        }
        .alert("Deadline Startup", isPresented: Binding(
            get: { store.failure != nil },
            set: { if !$0 { store.failure = nil } }
        )) {
            Button("OK") { store.failure = nil }
        } message: {
            Text(store.failure?.localizedDescription ?? "")
        }
        .confirmationDialog("Delete deadline?", isPresented: Binding(
            get: { deleting != nil },
            set: { if !$0 { deleting = nil } }
        ), presenting: deleting) { deadline in
            Button("Delete \(deadline.name)", role: .destructive) {
                Task {
                    _ = await store.update { data in
                        guard data.deadlines.contains(deadline) else { throw MobileDeadlineError.editedElsewhere }
                        var updated = data
                        updated.deadlines.removeAll { $0.id == deadline.id }
                        return updated
                    }
                }
            }
        }
    }

    private var deadlineList: some View {
        List {
            if store.ready {
                MobileDeadlineCalendar(data: store.data, showHistory: showHistory) { deadline in
                    editing = DeadlineEdit(draft: deadline, original: deadline)
                }
                .id("deadline-calendar")
            }
            if store.ready && deadlines.isEmpty {
                ContentUnavailableView("No deadlines", systemImage: "calendar",
                                       description: Text("Add a deadline or import a conference URL."))
            }
            ForEach(deadlines) { deadline in
                Button {
                    editing = DeadlineEdit(draft: deadline, original: deadline)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(deadline.name).font(.headline)
                        Text("\(deadline.kind) · \(deadline.deadlineDescription)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        if deadline.completed {
                            Label("Completed", systemImage: "checkmark.circle")
                                .font(.caption)
                        }
                    }
                    .foregroundStyle(.primary)
                }
                .swipeActions {
                    Button("Delete", role: .destructive) { deleting = deadline }
                    Button(deadline.completed ? "Reopen" : "Complete") {
                        var updated = deadline
                        updated.completed.toggle()
                        Task { _ = await save(updated, replacing: deadline) }
                    }
                    .tint(.green)
                }
            }
        }
    }

    private func save(_ draft: Deadline, replacing original: Deadline?) async -> Bool {
        await store.update { data in
            if let original, !data.deadlines.contains(original) {
                throw MobileDeadlineError.editedElsewhere
            }
            return data.upserting([draft])
        }
    }
}

struct DeadlineEdit: Identifiable {
    var draft: Deadline
    var original: Deadline?
    var id: UUID { draft.id }
}
