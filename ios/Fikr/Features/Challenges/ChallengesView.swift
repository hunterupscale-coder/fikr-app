import SwiftUI
import UIKit

/// One dot per day of a challenge.
struct ChallengeDots: View {
    let progress: ChallengeEngine.Progress
    var onNight = false

    private var size: CGFloat { progress.days.count > 12 ? 14 : 22 }

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(size), spacing: 8),
                                 count: min(progress.days.count, 10)),
                  alignment: onNight ? .center : .leading, spacing: 8) {
            ForEach(Array(progress.days.enumerated()), id: \.offset) { _, state in
                dot(state).frame(width: size, height: size)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("\(progress.counted) of \(progress.days.count) days")
    }

    @ViewBuilder
    private func dot(_ state: ChallengeEngine.DayState) -> some View {
        let empty = onNight ? Color.cream.opacity(0.25) : Color.line
        switch state {
        case .read: Circle().fill(onNight ? Color.gold : Color.sage)
        case .kept: Circle().fill((onNight ? Color.gold : Color.sage).opacity(0.4))
        case .today: Circle().stroke(Color.amber, lineWidth: 2.5)
        case .missed: Circle().fill(empty).overlay(Image(systemName: "xmark").font(.system(size: size * 0.4, weight: .bold)).foregroundStyle(onNight ? Color.creamSecondary : Color.inkSecondary))
        case .upcoming: Circle().stroke(empty, lineWidth: 1.5)
        }
    }
}

/// Home: the running challenge, or this season's invitation.
struct ChallengeCard: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        if let challenge = model.activeChallenges.first {
            running(challenge)
        } else if let offer = model.seasonalOffer {
            invitation(offer.kind)
        }
    }

    private func running(_ challenge: ChallengeEnrollment) -> some View {
        let p = model.progress(of: challenge)
        return NavigationLink(value: HomeRoute.challenges) {
            VStack(alignment: .leading, spacing: 12) {
                Eyebrow(text: p.dayNumber.map { "Day \($0) of \(challenge.kind.length)" } ?? "Starts soon", color: .gold)
                Text(challenge.kind.title).font(TFont.serif(22, relativeTo: .title2))
                ChallengeDots(progress: p)
                Text(line(p, challenge)).font(TFont.ui(14)).foregroundStyle(Color.inkSecondary)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 24))
            .overlay(RoundedRectangle(cornerRadius: 24).stroke(Color.line))
        }
        .buttonStyle(.plain)
    }

    private func line(_ p: ChallengeEngine.Progress, _ c: ChallengeEnrollment) -> String {
        let left = c.kind.length - p.counted
        if p.days.contains(.today) { return "\(p.counted) done · read today to keep going · \(left) to go" }
        return "\(p.counted) done · \(left) to go"
    }

    private func invitation(_ kind: ChallengeKind) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow(text: "A challenge for this season", color: .gold)
            Text(kind.title).font(TFont.serif(22, relativeTo: .title2))
            Text(kind.summary).font(TFont.ui(15)).foregroundStyle(Color.creamSecondary)
            Button { model.join(kind) } label: {
                Text("Join · \(kind.length) days")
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
}

/// Home on Fridays: Surah Al-Kahf.
struct KahfCard: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        if model.isFriday {
            NavigationLink(value: HomeRoute.surahAt(18, ayah: resumeAyah)) {
                HStack(spacing: 14) {
                    Image(systemName: model.isKahfDoneToday ? "checkmark.circle.fill" : "sun.max")
                        .font(.system(size: 22)).foregroundStyle(model.isKahfDoneToday ? Color.sage : Color.amber)
                        .frame(width: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.isKahfDoneToday ? "Al-Kahf read this Friday" : "It's Friday: Surah Al-Kahf")
                            .font(TFont.ui(16, weight: .semibold))
                        Text(subtitle).font(TFont.ui(13)).foregroundStyle(Color.inkSecondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(Color.inkSecondary)
                }
                .padding(18)
                .background(Color.card, in: RoundedRectangle(cornerRadius: 18))
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.line))
            }
            .buttonStyle(.plain)
        }
    }

    private var resumeAyah: Int {
        guard !model.isKahfDoneToday, let last = model.kahfAyat[DayKey.today()]?.max() else { return 1 }
        return last
    }

    private var subtitle: String {
        let run = model.kahfRun
        let runText = run > 1 ? " · \(run) Fridays in a row" : ""
        if model.isKahfDoneToday { return "Light until next Friday, in sha Allah" + runText }
        let seen = model.kahfAyatToday
        if seen > 0 { return "\(seen) of 110 ayat · continue" + runText }
        return "110 ayat · about 20 minutes" + runText
    }
}

/// Every challenge: running, on offer, Kahf Fridays and finished ones.
struct ChallengesView: View {
    @EnvironmentObject private var model: AppModel
    @State private var leaving: ChallengeEnrollment?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Challenges").font(TFont.serif(30, relativeTo: .largeTitle))
                    Text("A set number of days, read together with your streak. Grace days and excused days count here too.")
                        .font(TFont.ui(15)).foregroundStyle(Color.inkSecondary)
                }

                if !model.activeChallenges.isEmpty {
                    section("Running") {
                        ForEach(model.activeChallenges) { running($0) }
                    }
                }

                if !model.offeredChallenges.isEmpty {
                    section("Join") {
                        ForEach(model.offeredChallenges, id: \.kind) { offer in offerRow(offer.kind) }
                    }
                }

                section("Every week") { kahf }

                if !model.finishedChallenges.isEmpty {
                    section("Finished") {
                        ForEach(model.finishedChallenges) { finished($0) }
                    }
                }

                Text("Your challenges stay on this phone. There are no leaderboards.")
                    .font(TFont.ui(13)).foregroundStyle(Color.inkSecondary)
            }
            .padding(24)
        }
        .background(Color.parchment.ignoresSafeArea())
        .foregroundStyle(Color.ink)
        .navigationTitle("Challenges")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Leave this challenge?", isPresented: Binding(get: { leaving != nil }, set: { if !$0 { leaving = nil } }),
                            titleVisibility: .visible, presenting: leaving) { challenge in
            Button("Leave", role: .destructive) { model.leave(challenge) }
        } message: { _ in
            Text("Your reading and your streak stay as they are.")
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow(text: title)
            content()
        }
    }

    private func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10, content: content)
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.line))
    }

    private func running(_ challenge: ChallengeEnrollment) -> some View {
        let p = model.progress(of: challenge)
        return card {
            HStack(alignment: .firstTextBaseline) {
                Text(challenge.kind.title).font(TFont.ui(16, weight: .semibold))
                Spacer()
                Text("\(p.counted)/\(challenge.kind.length)").font(TFont.ui(14)).monospacedDigit()
                    .foregroundStyle(Color.inkSecondary)
            }
            ChallengeDots(progress: p)
            Text(dateRange(challenge)).font(TFont.ui(13)).foregroundStyle(Color.inkSecondary)
            Button("Leave challenge") { leaving = challenge }
                .font(TFont.ui(13, weight: .semibold)).foregroundStyle(Color.inkSecondary)
        }
    }

    private func offerRow(_ kind: ChallengeKind) -> some View {
        card {
            Text(kind.title).font(TFont.ui(16, weight: .semibold))
            Text(kind.summary).font(TFont.ui(14)).foregroundStyle(Color.inkSecondary)
            Button { model.join(kind) } label: {
                Text("Join · \(kind.length) days")
                    .font(TFont.ui(15, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .foregroundStyle(Color.parchment)
                    .background(Color.sage, in: Capsule())
            }
        }
    }

    private var kahf: some View {
        card {
            Text("Kahf Fridays").font(TFont.ui(16, weight: .semibold))
            Text("Read Surah Al-Kahf each Friday. It counts once you've read 100 of its 110 ayat, in one sitting or several.")
                .font(TFont.ui(14)).foregroundStyle(Color.inkSecondary)
            Text(kahfLine).font(TFont.ui(14, weight: .semibold)).foregroundStyle(Color.sage)
            NavigationLink(value: HomeRoute.surahAt(18, ayah: 1)) {
                Text("Open Al-Kahf").font(TFont.ui(14, weight: .semibold)).foregroundStyle(Color.sage)
            }
        }
    }

    private var kahfLine: String {
        let run = model.kahfRun
        if model.isFriday && model.isKahfDoneToday { return "Done this Friday · \(run) in a row" }
        if run == 0 { return model.isFriday ? "Today is Friday" : "Next Friday is your first" }
        return "\(run) Friday\(run == 1 ? "" : "s") in a row"
    }

    private func finished(_ challenge: ChallengeEnrollment) -> some View {
        card {
            HStack {
                Image(systemName: challenge.completed ? "checkmark.seal.fill" : "circle.dashed")
                    .foregroundStyle(challenge.completed ? Color.gold : Color.inkSecondary)
                Text(challenge.kind.title).font(TFont.ui(15, weight: .semibold))
                Spacer()
            }
            let p = model.progress(of: challenge)
            Text(challenge.completed ? "Completed · \(dateRange(challenge))"
                 : "Read \(p.read) of \(challenge.kind.length) days · \(dateRange(challenge))")
                .font(TFont.ui(13)).foregroundStyle(Color.inkSecondary)
        }
    }

    private func dateRange(_ c: ChallengeEnrollment) -> String {
        let style = Date.FormatStyle.dateTime.day().month(.abbreviated)
        guard let start = DayMath.startOfDay(c.start), let end = DayMath.startOfDay(c.end) else { return "" }
        return "\(start.formatted(style)) – \(end.formatted(style))"
    }
}

/// The moment a challenge is completed.
struct ChallengeCompleteView: View {
    let challenge: ChallengeEnrollment
    let onDone: () -> Void

    @EnvironmentObject private var model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 64)).foregroundStyle(Color.gold)
                .scaleEffect(shown || reduceMotion ? 1 : 0.6)
            Eyebrow(text: "Challenge complete", color: .gold)
            Text(challenge.kind.title)
                .font(TFont.serif(34, relativeTo: .largeTitle)).multilineTextAlignment(.center)
            Text("\(challenge.kind.length) of \(challenge.kind.length) days. MashaAllah.")
                .font(TFont.ui(16)).foregroundStyle(Color.creamSecondary)
            ChallengeDots(progress: model.progress(of: challenge), onNight: true)
                .padding(.top, 8)
            Spacer()
            VStack(spacing: 4) {
                Text(challenge.kind.reminder.text).font(TFont.ui(15)).multilineTextAlignment(.center)
                Text(challenge.kind.reminder.source).font(TFont.ui(13)).foregroundStyle(Color.creamSecondary)
            }
            Text("Saved in your Journal.").font(TFont.ui(13)).foregroundStyle(Color.creamSecondary)
            PrimaryButton(title: "Alhamdulillah", surface: .night, action: onDone)
        }
        .padding(24)
        .opacity(shown ? 1 : 0)
        .foregroundStyle(Color.cream)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.midnight.ignoresSafeArea())
        .onAppear {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            withAnimation(reduceMotion ? .easeInOut(duration: 0.3) : .spring(response: 0.7, dampingFraction: 0.7)) { shown = true }
        }
    }
}
