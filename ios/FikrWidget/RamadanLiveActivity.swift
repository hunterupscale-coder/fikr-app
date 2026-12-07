import ActivityKit
import SwiftUI
import WidgetKit

private let midnight = Color(red: 0x0D / 255, green: 0x14 / 255, blue: 0x24 / 255)
private let cream = Color(red: 0xEE / 255, green: 0xE7 / 255, blue: 0xD9 / 255)
private let creamSecondary = Color(red: 0xC9 / 255, green: 0xC2 / 255, blue: 0xB3 / 255)
private let gold = Color(red: 0xC9 / 255, green: 0xA8 / 255, blue: 0x5C / 255)

@available(iOS 16.1, *)
struct RamadanLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RamadanActivityAttributes.self) { context in
            LockScreenView(state: context.state)
                .activityBackgroundTint(midnight)
                .activitySystemActionForegroundColor(cream)
                .widgetURL(URL(string: "fikr://reader"))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(context.state.label, systemImage: "moon.stars.fill")
                        .font(.caption.weight(.semibold)).foregroundStyle(gold)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    countdown(context.state.time).font(.title3.weight(.semibold)).foregroundStyle(cream)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if let juz = context.state.juz {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Ramadan khatm · Juz \(juz) of 30").font(.caption).foregroundStyle(creamSecondary)
                            ProgressView(value: context.state.juzProgress).tint(gold)
                        }
                    }
                }
            } compactLeading: {
                Image(systemName: "moon.stars.fill").foregroundStyle(gold)
            } compactTrailing: {
                countdown(context.state.time).frame(maxWidth: 56).foregroundStyle(cream)
            } minimal: {
                Image(systemName: "moon.stars.fill").foregroundStyle(gold)
            }
            .widgetURL(URL(string: "fikr://reader"))
        }
    }

    private func countdown(_ time: Date) -> some View {
        Text(timerInterval: Date()...max(time, Date()), countsDown: true)
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
    }
}

@available(iOS 16.1, *)
private struct LockScreenView: View {
    let state: RamadanActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(state.day.map { "RAMADAN · DAY \($0)" } ?? "RAMADAN")
                    .font(.caption2.weight(.semibold)).tracking(1.5).foregroundStyle(gold)
                Spacer()
                Text("Fikr").font(.caption2).foregroundStyle(creamSecondary)
            }
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(state.label).font(.headline).foregroundStyle(cream)
                    Text(state.time, style: .time).font(.subheadline).foregroundStyle(creamSecondary)
                }
                Spacer()
                Text(timerInterval: Date()...max(state.time, Date()), countsDown: true)
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                    .monospacedDigit().multilineTextAlignment(.trailing)
                    .foregroundStyle(cream)
            }
            if let juz = state.juz {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Khatm · Juz \(juz) of 30").font(.caption).foregroundStyle(creamSecondary)
                    ProgressView(value: state.juzProgress).tint(gold)
                }
            }
        }
        .padding(16)
    }
}
