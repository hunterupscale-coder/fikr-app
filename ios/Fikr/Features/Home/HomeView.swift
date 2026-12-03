import SwiftUI

/// Every screen reachable from Home. All links use values and all destinations are registered
/// once, on the stack's root — Apple's recommended pattern, which keeps taps reliable.
enum HomeRoute: Hashable {
    case quran
    case surah(Int)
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
                    RamadanCard()
                    todayCard
                    PrayerCard()
                    stats
                    if model.readingPlan == .khatm && !model.isRamadanKhatmActive { khatmProgress }
                    quranLink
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
            .navigationDestination(for: HomeRoute.self) { route in
                switch route {
                case .quran: SurahListView()
                case .surah(let number): SurahReaderView(surah: QuranContent.shared.surah(number))
                case .prayerSettings: PrayerSettingsView()
                }
            }
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("As-salamu alaykum").font(TFont.ui(14)).foregroundStyle(Color.inkSecondary)
                Text("Today").font(TFont.serif(28, relativeTo: .largeTitle))
            }
            Spacer()
            DawnMark(size: 44, showReflections: false)
        }
    }

    private var todayCard: some View {
        let portion = model.todayPortion
        return VStack(alignment: .leading, spacing: 14) {
            Eyebrow(text: "Today's ayah · \(portion.reference)", color: .gold)
            Text(portion.ayat.first?.arabic ?? "")
                .font(TFont.quran(24))
                .lineLimit(3)
                .lineSpacing(12)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: .infinity, alignment: .trailing)
            Text(cardSubtitle)
                .font(TFont.ui(15)).foregroundStyle(Color.creamSecondary)
            Button { model.isShowingReader = true } label: {
                Text(model.isTodayCompleted ? "Read again" : "Read now")
                    .font(TFont.ui(16, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .foregroundStyle(Color.ink)
                    .background(Color.parchment, in: Capsule())
            }
        }
        .foregroundStyle(Color.parchment)
        .padding(24)
        .background(Color.ink, in: RoundedRectangle(cornerRadius: 24))
    }

    private var cardSubtitle: String {
        if model.isReadingThrough {
            return "Next in your read-through · \(model.todayPortion.ayat.count) ayat"
        }
        switch model.readingPlan {
        case .daily:
            return "About 2 minutes · why it was revealed, its meaning, the lesson for us"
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

    private var stats: some View {
        HStack(spacing: 10) {
            stat("\(model.currentStreak)", model.currentStreak == 1 ? "day with the Quran" : "days with the Quran")
            stat("\(model.completedDays.count)", "reflections")
            stat("\(model.pausedItemCount)", "apps paused")
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).font(TFont.serif(28, relativeTo: .title)).monospacedDigit()
            Text(label).font(TFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.inkSecondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.line))
    }

    private var pausing: some View {
        VStack(alignment: .leading, spacing: 8) {
            Eyebrow(text: "Pausing · \(model.mode.title) mode")
            Text(model.pauseState.summary).font(TFont.ui(16, weight: .semibold))
            Text(model.mode.summary).font(TFont.ui(15)).foregroundStyle(Color.inkSecondary)
            if !model.isScreenTimeAuthorized {
                Text("Screen Time access is off, so apps aren't being paused. Turn it on in Settings.")
                    .font(TFont.ui(14)).foregroundStyle(Color.amberText)
            }
        }
    }
}
