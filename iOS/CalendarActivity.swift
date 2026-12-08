import SwiftUI

struct CalendarActivity: Codable, Equatable {
    static let widgetKind = "DeadlineCalendar"
    static let calendarURL = URL(string: "deadlinestartup://calendar")!

    let dueDates: [Date]
    let writingDays: Set<String>

    static var file: URL? {
        guard let group = Bundle.main.object(forInfoDictionaryKey: "DeadlineAppGroup") as? String,
              !group.isEmpty else { return nil }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?
            .appending(path: "calendar-activity.json")
    }

    static func read() -> Self? {
        guard let file, let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(Self.self, from: data)
    }

    func write() throws -> Bool {
        guard let file = Self.file, Self.read() != self else { return false }
        let data = try JSONEncoder().encode(self)
        try data.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        return true
    }

    func dueDays(in calendar: Calendar) -> Set<Date> {
        Set(dueDates.map { calendar.startOfDay(for: $0) })
    }
}

struct CalendarDayMark: View {
    let due: Bool
    let worked: Bool
    var today = false
    var monochrome = false

    var body: some View {
        ZStack {
            if worked {
                RoundedRectangle(cornerRadius: monochrome ? 0.5 : 2)
                    .fill(monochrome ? Color.primary : Color.green)
            } else if due {
                Canvas { context, size in
                    let tileWidth = size.width / 4
                    let tileHeight = size.height / 4
                    context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white))
                    for row in 0..<4 {
                        for column in 0..<4 where (row + column).isMultiple(of: 2) {
                            let tile = CGRect(x: CGFloat(column) * tileWidth, y: CGFloat(row) * tileHeight,
                                              width: tileWidth, height: tileHeight)
                            context.fill(Path(tile), with: .color(.black))
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: monochrome ? 0.5 : 2))
            } else {
                RoundedRectangle(cornerRadius: 2).fill(Color.primary.opacity(today ? 0.2 : 0.09))
            }

        }
    }
}
