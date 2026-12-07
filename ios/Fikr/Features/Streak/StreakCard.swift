import SwiftUI

/// Home's streak: today's count, the last seven days, and totals that never reset.
struct StreakCard: View {
    @EnvironmentObject private var model: AppModel

    private var streak: StreakEngine.State { model.streak }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("\(streak.current)")
                    .font(TFont.serif(48, relativeTo: .largeTitle))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                VStack(alignment: .leading, spacing: 2) {
                    Text(streak.current == 1 ? "day with the Quran" : "days with the Quran")
                        .font(TFont.ui(16, weight: .semibold))
                    Text(graceLine).font(TFont.ui(13)).foregroundStyle(Color.inkSecondary)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)

            WeekStrip(streak: streak, days: model.readingDays,
                      excused: ReadingLog.shared.excusedDays(today: DayKey.today()))

            Text(statusLine)
                .font(TFont.ui(14))
                .foregroundStyle(model.streak.needsMakeUp ? Color.amberText : Color.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Divider().overlay(Color.line)

            HStack(spacing: 0) {
                total("\(streak.lifetime)", "days read")
                total("\(streak.best)", "best streak")
                total("\(streak.thisMonth)", "this month")
                total("\(model.journal.count)", model.journal.count == 1 ? "reflection" : "reflections")
            }
        }
        .padding(20)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(Color.line))
        .animation(.easeOut(duration: 0.3), value: streak)
    }

    private var graceLine: String {
        switch streak.graceLeft {
        case 0: return "No grace days left · one returns every 7 days read"
        case 1: return "1 grace day ready"
        default: return "\(streak.graceLeft) grace days ready"
        }
    }

    private var statusLine: String {
        if let pause = model.excusedPause, let last = model.excusedPauseLastDay {
            return "Paused for \(pause.reason.title.lowercased()) until \(last.formatted(.dateTime.weekday(.wide).day().month())). Your streak is kept."
        }
        if streak.needsMakeUp {
            let left = streak.makeUpPortionsLeft
            return "Yesterday slipped by. Read \(left == 1 ? "once more" : "twice") today and your streak stays."
        }
        if streak.isTodayRead { return "Today is done. Alhamdulillah." }
        if streak.current == 0 { return "One portion today starts a new streak." }
        return "One portion today makes it \(streak.current + 1)."
    }

    private func total(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(TFont.serif(22, relativeTo: .title2)).monospacedDigit()
            Text(label).font(TFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.inkSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// The last seven days, ending today.
struct WeekStrip: View {
    let streak: StreakEngine.State
    let days: [String: ReadingDay]
    let excused: Set<String>
    /// Colours for the night (reader) palette.
    var onNight = false

    private var filled: Color { onNight ? .gold : .sage }
    private var empty: Color { onNight ? .nightLine : .line }
    private var labelColor: Color { onNight ? .creamSecondary : .inkSecondary }
    private var strong: Color { onNight ? .cream : .ink }

    enum Mark { case read, grace, madeUp, excused, missed, today }

    private var keys: [String] {
        let today = DayKey.today()
        return (0..<7).reversed().map { DayMath.adding(-$0, to: today) }
    }

    private func mark(_ key: String) -> Mark {
        if (days[key]?.portions ?? 0) > 0 { return .read }
        if streak.graceDays.contains(key) { return .grace }
        if streak.madeUpDays.contains(key) { return .madeUp }
        if excused.contains(key) { return .excused }
        return key == DayKey.today() ? .today : .missed
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(keys, id: \.self) { key in
                let m = mark(key)
                VStack(spacing: 6) {
                    dot(m)
                    Text(weekday(key))
                        .font(TFont.ui(11, weight: key == DayKey.today() ? .semibold : .regular))
                        .foregroundStyle(key == DayKey.today() ? strong : labelColor)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(weekday(key, long: true)): \(label(m))")
            }
        }
    }

    @ViewBuilder
    private func dot(_ m: Mark) -> some View {
        let size: CGFloat = 28
        switch m {
        case .read, .madeUp:
            Circle().fill(filled).frame(width: size, height: size)
                .overlay(Image(systemName: "checkmark").font(.system(size: 12, weight: .bold))
                    .foregroundStyle(onNight ? Color.midnight : Color.parchment))
                .transition(.scale.combined(with: .opacity))
        case .grace:
            Circle().stroke(filled, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3])).frame(width: size, height: size)
                .overlay(Image(systemName: "leaf").font(.system(size: 11)).foregroundStyle(filled))
        case .excused:
            Circle().fill(empty).frame(width: size, height: size)
        case .missed:
            Circle().stroke(empty, lineWidth: 1.5).frame(width: size, height: size)
        case .today:
            Circle().stroke(Color.amber, lineWidth: 2).frame(width: size, height: size)
        }
    }

    private func label(_ m: Mark) -> String {
        switch m {
        case .read: return "read"
        case .madeUp: return "made up"
        case .grace: return "grace day"
        case .excused: return "paused"
        case .missed: return "not read"
        case .today: return "not read yet"
        }
    }

    private func weekday(_ key: String, long: Bool = false) -> String {
        guard let date = DayMath.startOfDay(key) else { return "" }
        return long ? date.formatted(.dateTime.weekday(.wide)) : date.formatted(.dateTime.weekday(.narrow))
    }
}

/// Shown once after a streak of 3+ days ends: no shame, just the way back.
struct WelcomeBackCard: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                Eyebrow(text: "Welcome back", color: .sage)
                Spacer()
                Button { model.dismissWelcomeBack() } label: {
                    Image(systemName: "xmark").font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.inkSecondary)
                        .frame(width: 32, height: 32)
                }
                .accessibilityLabel("Dismiss")
            }
            Text("Your \(model.streak.lifetime) days with the Quran are still yours.")
                .font(TFont.serif(22, relativeTo: .title2))
                .fixedSize(horizontal: false, vertical: true)
            Text("Begin again today. One portion is enough.")
                .font(TFont.ui(15)).foregroundStyle(Color.inkSecondary)
            if !model.streak.isTodayRead {
                Button {
                    model.dismissWelcomeBack()
                    model.isShowingReader = true
                } label: {
                    Text("Read today's portion")
                        .font(TFont.ui(15, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(Color.parchment)
                        .background(Color.sage, in: Capsule())
                }
            }
        }
        .padding(20)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(Color.sage.opacity(0.5)))
    }
}
