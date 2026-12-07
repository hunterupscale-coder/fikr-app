import SwiftUI

/// Home card: during Ramadan shows the day, iftar/suhoor countdown and the juz-a-day khatm goal;
/// in the 60 days before Ramadan shows a countdown and invites the user to prepare.
struct RamadanCard: View {
    @EnvironmentObject private var model: AppModel

    @State private var isShowingPaywall = false

    var body: some View {
        Group {
            if model.isRamadanModeActive {
                during
            } else if model.shouldOfferRamadanPlus {
                plusInvitation
            } else if model.ramadanSetting != .off, let days = model.ramadanStatus.daysUntil, days <= 60 {
                before(days: days)
            }
        }
        .sheet(isPresented: $isShowingPaywall) {
            PaywallView(context: .settings) { isShowingPaywall = false }
        }
    }

    /// Ramadan mode is part of Plus.
    private var plusInvitation: some View {
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow(text: model.ramadanStatus.isRamadan
                    ? "Ramadan Mubarak · Day \(model.ramadanStatus.day ?? 1)"
                    : "Ramadan in \(model.ramadanStatus.daysUntil ?? 0) days", color: .gold)
            Text("Ramadan mode: a 30-day khatm with a juz a day, iftar and suhoor times on your Lock Screen, and the last ten nights.")
                .font(TFont.ui(15))
            Text("Part of Fikr Plus, which keeps the app free of ads. The Quran itself stays free.")
                .font(TFont.ui(13)).foregroundStyle(Color.creamSecondary)
            Button {
                Analytics.signal("Paywall.opened", ["from": "ramadan"])
                isShowingPaywall = true
            } label: {
                Text("Get ready with Plus")
                    .font(TFont.ui(15, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .foregroundStyle(Color.midnight)
                    .background(Color.gold, in: Capsule())
            }
        }
        .foregroundStyle(Color.cream)
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.midnight, in: RoundedRectangle(cornerRadius: 24))
    }

    // MARK: During Ramadan

    private var during: some View {
        VStack(alignment: .leading, spacing: 14) {
            Eyebrow(text: headline, color: .gold)
            if model.ramadanStatus.isLastTenNights {
                Text("The last ten nights — seek Laylat al-Qadr.")
                    .font(TFont.serif(20, relativeTo: .title3))
            }

            fastingTimes

            if model.isRamadanKhatmActive {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Ramadan khatm").font(TFont.ui(15, weight: .semibold))
                        Spacer()
                        Text("Juz \(model.currentJuz) of 30").font(TFont.ui(14)).monospacedDigit()
                    }
                    ProgressView(value: model.khatmProgress).tint(Color.gold)
                    Text(model.ramadanGoalSummary).font(TFont.ui(13)).foregroundStyle(Color.creamSecondary)
                    if model.khatmsCompleted > 0 {
                        Text("Khatm completed \(model.khatmsCompleted)× — MashaAllah.")
                            .font(TFont.ui(13, weight: .semibold)).foregroundStyle(Color.gold)
                    }
                }
            }
        }
        .foregroundStyle(Color.cream)
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.midnight, in: RoundedRectangle(cornerRadius: 24))
    }

    private var headline: String {
        if let day = model.ramadanStatus.day { return "Ramadan Mubarak · Day \(day) of 30" }
        return "Ramadan mode"
    }

    @ViewBuilder
    private var fastingTimes: some View {
        if model.prayerSettings.hasLocation {
            TimelineView(.periodic(from: .now, by: 60)) { context in
                if let line = fastingLine(now: context.date) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(line.label).font(TFont.ui(15))
                        Spacer()
                        Text(line.time, style: .time).font(TFont.ui(17, weight: .semibold)).monospacedDigit()
                    }
                    Text(line.countdown).font(TFont.ui(13)).foregroundStyle(Color.creamSecondary)
                }
            }
        } else {
            NavigationLink(value: HomeRoute.prayerSettings) {
                Text("Set your location to see iftar and suhoor times")
                    .font(TFont.ui(14, weight: .semibold)).foregroundStyle(Color.gold)
            }
        }
    }

    private struct FastingLine { let label: String; let time: Date; let countdown: String }

    /// Before Fajr: suhoor ends at Fajr. Fajr–Maghrib: iftar at Maghrib. After Maghrib: tomorrow's suhoor.
    private func fastingLine(now: Date) -> FastingLine? {
        let settings = model.prayerSettings
        let today = PrayerCalculator.times(on: now, settings: settings)
        guard let fajr = today.first(where: { $0.salah == .fajr })?.date,
              let maghrib = today.first(where: { $0.salah == .maghrib })?.date else { return nil }

        if now < fajr {
            return FastingLine(label: "Suhoor ends (Fajr)", time: fajr, countdown: "in " + Self.duration(from: now, to: fajr))
        }
        if now < maghrib {
            return FastingLine(label: "Iftar (Maghrib)", time: maghrib, countdown: "in " + Self.duration(from: now, to: maghrib))
        }
        guard let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now),
              let nextFajr = PrayerCalculator.times(on: tomorrow, settings: settings).first(where: { $0.salah == .fajr })?.date
        else { return nil }
        return FastingLine(label: "Suhoor ends tomorrow", time: nextFajr, countdown: "in " + Self.duration(from: now, to: nextFajr))
    }

    private static func duration(from start: Date, to end: Date) -> String {
        let minutes = max(0, Int(end.timeIntervalSince(start) / 60))
        let h = minutes / 60, m = minutes % 60
        return h > 0 ? "\(h)h \(m)m" : "\(m)m"
    }

    // MARK: Before Ramadan

    private func before(days: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow(text: days <= 1 ? "Ramadan begins tomorrow, in sha Allah" : "Ramadan in \(days) days")
            Text("Get ready for a Ramadan khatm: one juz a day, a few ayat at every pause.")
                .font(TFont.ui(15))
            if let start = model.ramadanStatus.startDate {
                Text("Expected to begin around \(start.formatted(date: .abbreviated, time: .omitted)) — depends on moon sighting.")
                    .font(TFont.ui(13)).foregroundStyle(Color.inkSecondary)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.line))
    }
}

/// Settings › Ramadan
struct RamadanSettingsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Form {
            Section {
                Picker("Ramadan mode", selection: $model.ramadanSetting) {
                    ForEach(RamadanModeSetting.allCases) { Text($0.title).tag($0) }
                }
                Stepper("Hijri date adjustment: \(model.hijriOffset > 0 ? "+" : "")\(model.hijriOffset)",
                        value: $model.hijriOffset, in: -2...2)
                Text(statusLine).font(.footnote).foregroundStyle(.secondary)
            } footer: {
                Text("Automatic follows the Umm al-Qura calendar. Adjust by a day or two to match moon sighting where you live.")
            }
            .listRowBackground(Color.card)

            Section {
                Toggle("Iftar countdown on the Lock Screen", isOn: $model.ramadanLiveActivity)
            } footer: {
                Text("A Live Activity with the time to iftar or suhoor and your juz for the day, while Ramadan mode is on.")
            }
            .listRowBackground(Color.card)

            Section {
                Toggle("Ramadan khatm (one juz a day)", isOn: $model.ramadanKhatm)
                if model.ramadanKhatm {
                    Stepper("\(model.ramadanAyatPerSession) ayat per pause", value: $model.ramadanAyatPerSession, in: 3...40)
                    Text("About 208 ayat a day completes the Quran in 30 days. Read more in the surah reader any time.")
                        .font(.footnote).foregroundStyle(.secondary)
                    Button("Start the khatm from Al-Fatiha") { model.startRamadanKhatm() }
                }
            } footer: {
                Text("During Ramadan, each pause continues your khatm. Outside Ramadan, your usual reading plan applies.")
            }
            .listRowBackground(Color.card)
        }
        .brandedForm()
        .navigationTitle("Ramadan")
    }

    private var statusLine: String {
        let status = model.ramadanStatus
        if let day = status.day { return "Today is \(day) Ramadan." }
        if let days = status.daysUntil, let start = status.startDate {
            return "Ramadan in \(days) days (around \(start.formatted(date: .abbreviated, time: .omitted)))."
        }
        return ""
    }
}
