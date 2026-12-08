import SwiftUI
import WidgetKit

@main
struct DeadlineCalendarWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: CalendarActivity.widgetKind, provider: CalendarProvider()) { entry in
            LockScreenCalendar(entry: entry)
                .containerBackground(.clear, for: .widget)
                .widgetURL(CalendarActivity.calendarURL)
        }
        .configurationDisplayName("Deadline Calendar")
        .description("See upcoming deadlines and recent paper-writing days in a weekly grid.")
        .supportedFamilies([.accessoryRectangular])
        .contentMarginsDisabled()
    }
}

private struct CalendarEntry: TimelineEntry {
    let date: Date
    let activity: CalendarActivity?
}

private struct CalendarProvider: TimelineProvider {
    func placeholder(in context: Context) -> CalendarEntry {
        let now = Date()
        let calendar = Calendar.current
        return CalendarEntry(date: now, activity: CalendarActivity(
            dueDates: [now.addingTimeInterval(4 * 86400), now.addingTimeInterval(9 * 86400)],
            writingDays: Set([1, 2, 5, 7].compactMap {
                calendar.date(byAdding: .day, value: -$0, to: now).map {
                    WritingSession.dayKey($0, calendar: calendar)
                }
            })
        ))
    }

    func getSnapshot(in context: Context, completion: @escaping (CalendarEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : CalendarEntry(date: .now, activity: CalendarActivity.read()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CalendarEntry>) -> Void) {
        let now = Date()
        let calendar = Calendar.current
        let midnight = calendar.startOfDay(for: now)
        let activity = CalendarActivity.read()
        let entries = [CalendarEntry(date: now, activity: activity)] + (1...6).compactMap {
            calendar.date(byAdding: .day, value: $0, to: midnight).map { CalendarEntry(date: $0, activity: activity) }
        }
        let next = calendar.date(byAdding: .day, value: 7, to: midnight) ?? now.addingTimeInterval(7 * 86400)
        completion(Timeline(entries: entries, policy: .after(next)))
    }
}

private struct LockScreenCalendar: View {
    let entry: CalendarEntry

    var body: some View {
        if let activity = entry.activity {
            let model = DeadlineCalendar(now: entry.date)
            let calendar = model.calendar
            let today = calendar.startOfDay(for: entry.date)
            let due = activity.dueDays(in: calendar)
            let next = due.filter { $0 >= today }.min()
            let currentWeek = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? today

            VStack(alignment: .leading, spacing: 4) {
                GeometryReader { geometry in
                    let gap: CGFloat = 1
                    let weekCount = max(1, Int(ceil(geometry.size.width / 5)))
                    let cell = max(0, (geometry.size.width - CGFloat(weekCount - 1) * gap) / CGFloat(weekCount))
                    let start = calendar.date(byAdding: .day, value: -(weekCount / 3) * 7, to: currentWeek) ?? currentWeek

                    HStack(spacing: gap) {
                        ForEach(0..<weekCount, id: \.self) { week in
                            VStack(spacing: gap) {
                                ForEach(0..<7, id: \.self) { weekday in
                                    let day = calendar.date(byAdding: .day, value: week * 7 + weekday, to: start) ?? today
                                    CalendarDayMark(
                                        due: due.contains(day),
                                        worked: activity.writingDays.contains(WritingSession.dayKey(day, calendar: calendar)),
                                        today: day == today,
                                        monochrome: true
                                    )
                                    .frame(width: cell, height: cell)
                                }
                            }
                        }
                    }
                }
                .frame(height: 35)
                .accessibilityHidden(true)

                Group {
                    if let next {
                        Text("Next deadline: \(next, format: .dateTime.month(.abbreviated).day())")
                    } else {
                        Text("No upcoming deadlines")
                    }
                }
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            }
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .accessibilityElement(children: .combine)
        } else {
            VStack(alignment: .leading) {
                Label("Deadline Calendar", systemImage: "calendar")
                    .font(.caption.weight(.semibold))
                Text("Open Deadline Startup to load your calendar.").font(.caption2)
            }
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
