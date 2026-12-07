import WidgetKit
import SwiftUI

/// Home & Lock Screen widget: today's ayah. A Plus feature; without Plus it invites to unlock.
/// Content comes from WidgetSnapshot, which the app writes whenever today's ayah changes.
struct AyahEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
    let hasPlus: Bool
}

struct AyahProvider: TimelineProvider {
    func placeholder(in context: Context) -> AyahEntry {
        AyahEntry(date: Date(), snapshot: .placeholder, hasPlus: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (AyahEntry) -> Void) {
        completion(current(previewing: context.isPreview))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<AyahEntry>) -> Void) {
        // The app reloads the widget whenever the ayah changes; also refresh after midnight.
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: Date())) ?? Date().addingTimeInterval(86_400)
        completion(Timeline(entries: [current(previewing: false)], policy: .after(tomorrow.addingTimeInterval(60))))
    }

    private func current(previewing: Bool) -> AyahEntry {
        AyahEntry(date: Date(),
                  snapshot: WidgetSnapshot.load() ?? .placeholder,
                  hasPlus: previewing || WidgetSnapshot.hasPlus)
    }
}

struct AyahWidgetView: View {
    let entry: AyahEntry
    @Environment(\.widgetFamily) private var family

    private let midnight = Color(red: 13 / 255, green: 20 / 255, blue: 36 / 255)
    private let cream = Color(red: 238 / 255, green: 231 / 255, blue: 217 / 255)
    private let gold = Color(red: 201 / 255, green: 168 / 255, blue: 92 / 255)

    var body: some View {
        Group {
            if !entry.hasPlus {
                locked
            } else {
                switch family {
                case .accessoryRectangular: lockScreen
                case .systemSmall: small
                default: medium
                }
            }
        }
        .widgetURL(URL(string: "fikr://reader"))
        .modifier(WidgetBackground(color: family == .accessoryRectangular ? .clear : midnight))
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(entry.snapshot.reference).font(.caption2.weight(.semibold)).foregroundStyle(gold)
            Text(entry.snapshot.arabic)
                .font(.custom("Amiri Quran", size: 16))
                .lineLimit(3)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .foregroundStyle(cream)
            Spacer(minLength: 0)
            Text("Tap to reflect").font(.caption2).foregroundStyle(cream.opacity(0.7))
        }
    }

    private var medium: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Today's ayah").font(.caption2.weight(.semibold)).foregroundStyle(gold)
                Spacer()
                Text(entry.snapshot.reference).font(.caption2).foregroundStyle(cream.opacity(0.8))
            }
            Text(entry.snapshot.arabic)
                .font(.custom("Amiri Quran", size: 17))
                .lineLimit(2)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .foregroundStyle(cream)
            Text(entry.snapshot.translation)
                .font(.footnote)
                .lineLimit(3)
                .foregroundStyle(cream.opacity(0.9))
        }
    }

    private var lockScreen: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(entry.snapshot.reference).font(.caption2.weight(.semibold))
            Text(entry.snapshot.translation).font(.caption).lineLimit(2)
        }
    }

    private var locked: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Fikr").font(.caption.weight(.semibold)).foregroundStyle(gold)
            Text("Today's ayah on your Home Screen is part of Fikr Plus.")
                .font(.caption)
                .foregroundStyle(family == .accessoryRectangular ? Color.primary : cream)
        }
    }
}

/// iOS 17 needs containerBackground; iOS 16 uses a plain background.
private struct WidgetBackground: ViewModifier {
    let color: Color

    func body(content: Content) -> some View {
        if #available(iOSApplicationExtension 17.0, *) {
            content.containerBackground(for: .widget) { color }
        } else {
            content.padding().background(color)
        }
    }
}

@main
struct FikrWidgets: WidgetBundle {
    var body: some Widget {
        StreakWidget()
        FikrWidget()
        if #available(iOSApplicationExtension 16.1, *) {
            RamadanLiveActivity()
        }
    }
}

struct FikrWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FikrAyah", provider: AyahProvider()) { entry in
            AyahWidgetView(entry: entry)
        }
        .configurationDisplayName("Today's ayah · Plus")
        .description("Today's ayah from Fikr, with its meaning.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}
