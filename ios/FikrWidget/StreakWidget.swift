import WidgetKit
import SwiftUI

/// Free streak widget: the count, today's state and the last seven days.
/// Small (Home Screen), circular and inline (Lock Screen). Tapping opens today's reading.
struct StreakEntry: TimelineEntry {
    let date: Date
    let snapshot: StreakSnapshot

    var isTodayRead: Bool { snapshot.isRead(on: date) }
    /// After Maghrib with today still unread: a quiet gold nudge (never red, never a warning).
    var isEvening: Bool {
        guard !isTodayRead else { return false }
        if let maghrib = snapshot.maghrib, StreakSnapshot.dayKey(maghrib) == StreakSnapshot.dayKey(date) {
            return date >= maghrib
        }
        return Calendar.current.component(.hour, from: date) >= 18
    }
}

struct StreakProvider: TimelineProvider {
    func placeholder(in context: Context) -> StreakEntry {
        StreakEntry(date: Date(), snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (StreakEntry) -> Void) {
        completion(StreakEntry(date: Date(), snapshot: context.isPreview ? .placeholder : (StreakSnapshot.load() ?? .placeholder)))
    }

    /// Entries now, at Maghrib (or 6 pm) and just after midnight; the app reloads it after each reading.
    func getTimeline(in context: Context, completion: @escaping (Timeline<StreakEntry>) -> Void) {
        let now = Date()
        let snapshot = StreakSnapshot.load() ?? StreakSnapshot(current: 0, readDays: [], graceLeft: 2, maghrib: nil, writtenOn: "")
        let calendar = Calendar.current
        let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now.addingTimeInterval(86_400)
        var dates = [now]
        let evening = snapshot.maghrib ?? calendar.date(bySettingHour: 18, minute: 0, second: 0, of: now)
        if let evening, evening > now, evening < midnight { dates.append(evening) }
        dates.append(midnight.addingTimeInterval(60))
        completion(Timeline(entries: dates.map { StreakEntry(date: $0, snapshot: snapshot) }, policy: .atEnd))
    }
}

struct StreakWidgetView: View {
    let entry: StreakEntry
    @Environment(\.widgetFamily) private var family

    private let parchment = Color(red: 245 / 255, green: 239 / 255, blue: 227 / 255)
    private let ink = Color(red: 31 / 255, green: 42 / 255, blue: 46 / 255)
    private let inkSecondary = Color(red: 74 / 255, green: 84 / 255, blue: 89 / 255)
    private let sage = Color(red: 86 / 255, green: 112 / 255, blue: 95 / 255)
    private let line = Color(red: 227 / 255, green: 217 / 255, blue: 198 / 255)
    private let amber = Color(red: 200 / 255, green: 135 / 255, blue: 74 / 255)
    private let eveningGold = Color(red: 246 / 255, green: 232 / 255, blue: 200 / 255)

    var body: some View {
        content
            .widgetURL(URL(string: "fikr://reader"))
            .modifier(StreakBackground(color: family == .systemSmall ? (entry.isEvening ? eveningGold : parchment) : .clear))
    }

    @ViewBuilder
    private var content: some View {
        switch family {
        case .accessoryCircular: circular
        case .accessoryInline: inline
        default: small
        }
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("\(entry.snapshot.current)")
                    .font(.system(size: 40, weight: .regular, design: .serif))
                    .foregroundStyle(ink)
                    .minimumScaleFactor(0.6)
                Text(entry.snapshot.current == 1 ? "day" : "days")
                    .font(.caption.weight(.semibold)).foregroundStyle(inkSecondary)
            }
            Text(statusLine)
                .font(.caption2.weight(.medium))
                .foregroundStyle(entry.isTodayRead ? sage : (entry.isEvening ? amber : inkSecondary))
                .lineLimit(2)
            Spacer(minLength: 0)
            HStack(spacing: 4) {
                ForEach(weekDates, id: \.self) { date in
                    let read = entry.snapshot.isRead(on: date)
                    let isToday = Calendar.current.isDate(date, inSameDayAs: entry.date)
                    Circle()
                        .fill(read ? sage : Color.clear)
                        .overlay(Circle().stroke(read ? sage : (isToday ? amber : line), lineWidth: 1.5))
                        .frame(width: 13, height: 13)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(entry.snapshot.current) days with the Quran. \(statusLine)")
    }

    private var circular: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 0) {
                Image(systemName: entry.isTodayRead ? "checkmark" : "book")
                    .font(.system(size: 10, weight: .semibold))
                Text("\(entry.snapshot.current)")
                    .font(.system(size: 20, weight: .semibold, design: .serif))
                    .minimumScaleFactor(0.6)
            }
        }
        .accessibilityLabel("\(entry.snapshot.current) days. \(entry.isTodayRead ? "Today read" : "Not read today")")
    }

    private var inline: some View {
        Text(entry.isTodayRead ? "✓ Day \(entry.snapshot.current) with the Quran"
                               : "Day \(entry.snapshot.current) · today's ayah is waiting")
    }

    private var statusLine: String {
        if entry.isTodayRead { return "Today is done ✓" }
        if entry.isEvening { return "A minute before the day ends" }
        return entry.snapshot.current == 0 ? "One ayah starts it" : "Today's ayah is waiting"
    }

    private var weekDates: [Date] {
        let calendar = Calendar.current
        return (0..<7).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: entry.date) }
    }
}

private struct StreakBackground: ViewModifier {
    let color: Color

    func body(content: Content) -> some View {
        if #available(iOSApplicationExtension 17.0, *) {
            content.containerBackground(for: .widget) { color }
        } else {
            content.padding().background(color)
        }
    }
}

struct StreakWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FikrStreak", provider: StreakProvider()) { entry in
            StreakWidgetView(entry: entry)
        }
        .configurationDisplayName("Your streak")
        .description("Days with the Quran and this week at a glance. Tap to read today's ayah.")
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryInline])
    }
}
