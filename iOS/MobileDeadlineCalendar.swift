import SwiftUI

struct MobileDeadlineCalendar: View {
    let data: SavedData
    var showHistory: Bool
    var select: (Deadline) -> Void
    @State private var monthOffset = 0
    @State private var selectedDate: Date?
    @ScaledMetric(relativeTo: .caption) private var cellSize: CGFloat = 17
    private let gap: CGFloat = 3

    var body: some View {
        TimelineView(.periodic(from: .now, by: 3600)) { timeline in
            let now = timeline.date
            let anchor = Calendar.current.date(byAdding: .month, value: monthOffset, to: now) ?? now
            let model = DeadlineCalendar(now: anchor)
            let deadlines = showHistory ? data.deadlines : data.deadlines.filter { !$0.completed }
            let byDay = Dictionary(grouping: deadlines) { model.calendar.startOfDay(for: $0.date) }
            let worked = data.calendarActivity.writingDays
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Deadline year").font(.headline)
                    Spacer()
                    Button {
                        monthOffset -= 6
                        selectedDate = nil
                    } label: {
                        Label("Earlier months", systemImage: "chevron.left").labelStyle(.iconOnly)
                    }
                    Button {
                        monthOffset += 6
                        selectedDate = nil
                    } label: {
                        Label("Later months", systemImage: "chevron.right").labelStyle(.iconOnly)
                    }
                }
                .buttonStyle(.borderless)

                let lastDay = model.date(week: model.weekCount - 1, weekday: 6)
                let end = model.contains(lastDay) ? lastDay : model.end.addingTimeInterval(-1)
                Text("\(model.start.formatted(.dateTime.month(.abbreviated).year())) – \(end.formatted(.dateTime.month(.abbreviated).year()))")
                    .font(.caption).foregroundStyle(.secondary)

                HStack(alignment: .bottom, spacing: 5) {
                    VStack(alignment: .trailing, spacing: gap) {
                        ForEach(0..<7, id: \.self) { weekday in
                            Text(weekday.isMultiple(of: 2) ? "" : model.calendar.shortWeekdaySymbols[weekday])
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .frame(height: cellSize)
                        }
                    }
                    .padding(.bottom, 5)
                    .accessibilityHidden(true)

                    ScrollView(.horizontal) {
                        VStack(alignment: .leading, spacing: gap) {
                            ZStack(alignment: .leading) {
                                ForEach(model.months, id: \.self) { month in
                                    Text(month.formatted(.dateTime.month(.abbreviated)))
                                        .font(.caption)
                                        .offset(x: CGFloat(model.column(for: month)) * (cellSize + gap))
                                }
                            }
                            HStack(spacing: gap) {
                                ForEach(0..<model.weekCount, id: \.self) { week in
                                    VStack(spacing: gap) {
                                        ForEach(0..<7, id: \.self) { weekday in
                                            let day = model.date(week: week, weekday: weekday)
                                            let due = byDay[day] ?? []
                                            let writing = worked.contains(WritingSession.dayKey(day, calendar: model.calendar))
                                            dayCell(day, due: due, worked: writing,
                                                    today: model.calendar.isDate(day, inSameDayAs: now))
                                                .opacity(model.contains(day) ? 1 : 0)
                                                .disabled(!model.contains(day))
                                                .accessibilityHidden(!model.contains(day))
                                        }
                                    }
                                }
                            }
                        }
                        .padding(.bottom, 5)
                    }
                }

                if let selectedDate {
                    let items = byDay[selectedDate, default: []].sorted { $0.date < $1.date }
                    let wrote = worked.contains(WritingSession.dayKey(selectedDate, calendar: model.calendar))
                    Divider()
                    Text(selectedDate.formatted(date: .complete, time: .omitted))
                        .font(.subheadline.weight(.semibold))
                    if wrote { Text("Paper writing recorded").font(.caption) }
                    if items.isEmpty { Text("No deadlines").font(.caption).foregroundStyle(.secondary) }
                    ForEach(items) { deadline in
                        Button(deadline.name + " · " + deadline.kind) { select(deadline) }
                            .buttonStyle(.borderless)
                    }
                }
            }
        }
    }

    private func dayCell(_ day: Date, due: [Deadline], worked: Bool, today: Bool) -> some View {
        Button {
            selectedDate = day
        } label: {
            CalendarDayMark(due: !due.isEmpty, worked: worked, today: today)
                .overlay {
                    if today || selectedDate == day {
                        RoundedRectangle(cornerRadius: 2).strokeBorder(Color.accentColor, lineWidth: 1)
                    }
                }
                .frame(width: cellSize, height: cellSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(day.formatted(date: .complete, time: .omitted))
        .accessibilityValue((due.map { $0.name + " " + $0.kind } + (worked ? ["Paper writing recorded"] : [])).joined(separator: ", "))
    }

}

extension SavedData {
    var calendarActivity: CalendarActivity {
        CalendarActivity(
            dueDates: Array(Set(deadlines.filter { !$0.completed }.map(\.date))).sorted(),
            writingDays: Set((writingSessions ?? []).filter { $0.seconds > 60 }.map(\.openedDay))
        )
    }
}
