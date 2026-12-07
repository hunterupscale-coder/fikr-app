import SwiftUI

/// Every screen reachable from Home. All links use values and all destinations are registered
/// once, on the stack's root — Apple's recommended pattern, which keeps taps reliable.
enum HomeRoute: Hashable {
    case quran
    case surah(Int)
    /// A surah opened at a given ayah (continue reading, bookmarks).
    case surahAt(Int, ayah: Int)
    case journal
    case challenges
    case prayerSettings
}

struct HomeView: View {
    @EnvironmentObject private var model: AppModel
    @State private var isShowingSettings = false
    @State private var path: [HomeRoute] = []

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    if model.shouldWelcomeBack { WelcomeBackCard() }
                    RamadanCard()
                    todayCard
                    KahfCard()
                    StreakCard()
                    SupportCard()
                    ChallengeCard()
                    PrayerCard()
                    if model.readingPlan == .khatm && !model.isRamadanKhatmActive { khatmProgress }
                    continueReading
                    quranLink
                    challengesLink
                    journalLink
                    pausing
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
            }
            .background(Color.parchment.ignoresSafeArea())
            .foregroundStyle(Color.ink)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { isShowingSettings = true } label: {
                        Image(systemName: "gearshape").foregroundStyle(Color.ink)
                    }
                    .accessibilityLabel("Settings")
                }
            }
            .sheet(isPresented: $isShowingSettings) { SettingsView() }
            .fullScreenCover(item: celebration) { challenge in
                ChallengeCompleteView(challenge: challenge) { model.challengeToCelebrate = nil }
                    .environmentObject(model)
            }
            .onChange(of: model.requestedSurah) { surah in
                guard let surah else { return }
                model.requestedSurah = nil
                isShowingSettings = false
                path = [.surahAt(surah, ayah: 1)]
            }
            .navigationDestination(for: HomeRoute.self) { route in
                switch route {
                case .quran: SurahListView()
                case .surah(let number): SurahReaderView(surah: QuranContent.shared.surah(number))
                case .surahAt(let number, let ayah):
                    SurahReaderView(surah: QuranContent.shared.surah(number), startAyah: ayah)
                case .journal: JournalView()
                case .challenges: ChallengesView()
                case .prayerSettings: PrayerSettingsView()
                }
            }
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("As-salamu alaykum").font(TFont.ui(14)).foregroundStyle(Color.inkSecondary)
                Text(Date().formatted(.dateTime.weekday(.wide).day().month(.wide)))
                    .font(TFont.serif(28, relativeTo: .largeTitle))
                Text(hijriDate).font(TFont.ui(14)).foregroundStyle(Color.inkSecondary)
            }
            Spacer()
            DawnMark(size: 44, showReflections: false)
        }
    }

    /// Waits until the reader is closed, so the celebration doesn't stack on top of it.
    private var celebration: Binding<ChallengeEnrollment?> {
        Binding(get: { model.isShowingReader ? nil : model.challengeToCelebrate },
                set: { if $0 == nil { model.challengeToCelebrate = nil } })
    }

    private var hijriDate: String {
        let shifted = Calendar.current.date(byAdding: .day, value: model.hijriOffset, to: Date()) ?? Date()
        var style = Date.FormatStyle(date: .long, time: .omitted)
        style.calendar = Calendar(identifier: .islamicUmmAlQura)
        return shifted.formatted(style)
    }

    private var challengesLink: some View {
        NavigationLink(value: HomeRoute.challenges) {
            row(title: "Challenges", subtitle: challengesSubtitle, icon: "flag")
        }
        .buttonStyle(.plain)
    }

    private var challengesSubtitle: String {
        let done = model.finishedChallenges.filter(\.completed).count
        if !model.activeChallenges.isEmpty { return "\(model.activeChallenges.count) running · Kahf Fridays" }
        if done > 0 { return "\(done) completed · start another" }
        return "40 days, Kahf Fridays and seasonal ones"
    }

    private var todayCard: some View {
        let portion = model.todayPortion
        return VStack(alignment: .leading, spacing: 14) {
            Eyebrow(text: model.isReadingExtra ? "Today's ayah ✓ · another for you" : "Today's ayah · \(portion.reference)",
                    color: .gold)
            Text(portion.ayat.first?.arabic ?? "")
                .font(TFont.quran(24))
                .lineLimit(3)
                .lineSpacing(12)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: .infinity, alignment: .trailing)
            Text(cardSubtitle)
                .font(TFont.ui(15)).foregroundStyle(Color.creamSecondary)
            Button { model.isShowingReader = true } label: {
                Text(model.isReadingExtra ? "Read another" : model.isTodayCompleted ? "Read again" : "Read now")
                    .font(TFont.ui(16, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .foregroundStyle(Color(Brand.ink.resolvedColor(with: .init(userInterfaceStyle: .light))))
                    .background(Color.heroText, in: Capsule())
            }
        }
        .foregroundStyle(Color.heroText)
        .padding(24)
        .background(Color.heroCard, in: RoundedRectangle(cornerRadius: 24))
    }

    private var cardSubtitle: String {
        if model.isReadingExtra {
            return "\(model.todayPortion.reference) · whenever you like"
        }
        if model.isReadingThrough {
            return "Next in your read-through · \(model.todayPortion.ayat.count) ayat"
        }
        switch model.readingPlan {
        case .daily:
            return "About a minute · the ayah and what's in it for you"
        case .khatm:
            return "Next in your read-through · \(model.todayPortion.ayat.count) ayat"
        }
    }

    private var khatmProgress: some View {
        VStack(alignment: .leading, spacing: 8) {
            Eyebrow(text: "Your khatm")
            ProgressView(value: model.khatmProgress).tint(Color.amber)
            Text("\(Int((model.khatmProgress * 100).rounded(.down)))% of the Quran · continuing at \(model.todayPortion.reference)")
                .font(TFont.ui(13)).foregroundStyle(Color.inkSecondary)
        }
    }

    @ViewBuilder
    private var continueReading: some View {
        if let position = model.lastSurahPosition {
            let surah = QuranContent.shared.surah(position.surah)
            NavigationLink(value: HomeRoute.surahAt(position.surah, ayah: position.ayah)) {
                row(title: "Continue \(surah.name)", subtitle: "\(surah.number):\(position.ayah) · where you stopped",
                    icon: "book")
            }
            .buttonStyle(.plain)
        }
    }

    private var journalLink: some View {
        NavigationLink(value: HomeRoute.journal) {
            row(title: "Journal",
                subtitle: model.journal.isEmpty ? "Your reflections, kept on this phone"
                    : "\(model.journal.count) reflection\(model.journal.count == 1 ? "" : "s") · only on this phone",
                icon: "text.book.closed")
        }
        .buttonStyle(.plain)
    }

    private func row(title: String, subtitle: String, icon: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon).font(.system(size: 18)).foregroundStyle(Color.sage).frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(TFont.ui(16, weight: .semibold))
                Text(subtitle).font(TFont.ui(13)).foregroundStyle(Color.inkSecondary)
            }
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(Color.inkSecondary)
        }
        .padding(18)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.line))
    }

    private var quranLink: some View {
        NavigationLink(value: HomeRoute.quran) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Read the Quran").font(TFont.ui(16, weight: .semibold))
                    Text("All 114 surahs · always free").font(TFont.ui(13)).foregroundStyle(Color.inkSecondary)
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

    private var pausing: some View {
        VStack(alignment: .leading, spacing: 8) {
            Eyebrow(text: "Pausing · \(model.mode.title) mode")
            Text(model.pauseState.summary).font(TFont.ui(16, weight: .semibold))
            Text(model.mode.summary).font(TFont.ui(15)).foregroundStyle(Color.inkSecondary)
            if !model.isScreenTimeAuthorized {
                HStack(alignment: .center, spacing: 12) {
                    Text("Screen Time access is off, so apps aren't being paused.")
                        .font(TFont.ui(14)).foregroundStyle(Color.amberText)
                    Spacer(minLength: 0)
                    Button("Turn on") {
                        Task {
                            if await model.requestScreenTimeAuthorization() { model.activatePause() }
                        }
                    }
                    .font(TFont.ui(14, weight: .semibold))
                    .foregroundStyle(Color.parchment)
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(Color.amberText, in: Capsule())
                }
            }
        }
    }
}
