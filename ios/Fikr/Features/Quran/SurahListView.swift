import SwiftUI

/// The full Quran, always free. Browse and read any surah.
///
/// Rows link by value (HomeRoute.surah); the destination is registered on Home's NavigationStack.
struct SurahListView: View {
    @State private var query = ""

    private var surahs: [Surah] {
        let all = QuranContent.shared.surahs
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return all }
        return all.filter {
            "\($0.number)" == q
                || $0.name.lowercased().contains(q)
                || $0.englishName.lowercased().contains(q)
                || $0.arabicName.contains(q)
        }
    }

    @EnvironmentObject private var model: AppModel

    var body: some View {
        List {
            if query.isEmpty && !model.bookmarks.isEmpty {
                Section("Bookmarks") {
                    ForEach(model.bookmarks, id: \.self) { mark in
                        let surah = QuranContent.shared.surah(mark.surah)
                        NavigationLink(value: HomeRoute.surahAt(mark.surah, ayah: mark.ayah)) {
                            Label("\(surah.name) \(mark.surah):\(mark.ayah)", systemImage: "bookmark.fill")
                                .font(TFont.ui(16))
                        }
                        .listRowBackground(Color.card)
                    }
                    .onDelete { offsets in
                        for i in offsets { model.toggleBookmark(surah: model.bookmarks[i].surah, ayah: model.bookmarks[i].ayah) }
                    }
                }
            }
            Section {
                ForEach(surahs) { surah in
                    NavigationLink(value: HomeRoute.surah(surah.number)) {
                        SurahRow(surah: surah)
                    }
                    .listRowBackground(Color.card)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.parchment.ignoresSafeArea())
        .foregroundStyle(Color.ink)
        .searchable(text: $query, prompt: "Search surahs")
        .navigationTitle("The Quran")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) { TranslationMenu() }
        }
    }
}

private struct SurahRow: View {
    let surah: Surah

    var body: some View {
        HStack(spacing: 14) {
            Text("\(surah.number)")
                .font(TFont.ui(13, weight: .semibold))
                .foregroundStyle(Color.sage)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(surah.name).font(TFont.ui(16, weight: .medium))
                Text("\(surah.englishName) · \(surah.ayahCount) ayat · \(surah.revelation)")
                    .font(TFont.ui(13)).foregroundStyle(Color.inkSecondary)
            }
            Spacer()
            Text(surah.arabicName).font(TFont.quran(20))
        }
        .padding(.vertical, 4)
    }
}

struct SurahReaderView: View {
    let surah: Surah
    /// Opens scrolled to this ayah (continue reading, bookmarks).
    var startAyah: Int? = nil

    @EnvironmentObject private var model: AppModel
    @ObservedObject private var player = AudioPlayer.shared
    /// Loaded once per surah/translation, not on every redraw.
    @State private var ayat: [Ayah] = []
    @State private var isShowingPaywall = false
    @Environment(\.scenePhase) private var scenePhase
    /// Ayat that came on screen and time spent here: a few ayat count toward the streak.
    @State private var seenAyat: Set<Int> = []
    @State private var secondsHere = 0
    @State private var hasCounted = false
    /// Ayat already logged when the reading counted; the rest are logged on leaving.
    @State private var countedAyat = 0
    @State private var countedToast: String?
    /// Ayat currently laid out on screen; the first one is where the reader is.
    @State private var visibleAyat: Set<Int> = []
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    private static let minimumSeconds = 30

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 22) {
                    VStack(spacing: 6) {
                        Text(surah.arabicName).font(TFont.quran(30))
                        Text("\(surah.englishName) · \(surah.ayahCount) ayat · \(surah.revelation)")
                            .font(TFont.ui(13)).foregroundStyle(Color.inkSecondary)
                    }
                    .frame(maxWidth: .infinity)

                    if let message = player.errorMessage {
                        Text(message).font(TFont.ui(14)).foregroundStyle(Color.amberText)
                    }

                    if surah.opensWithBasmala { BasmalaHeading() }

                    if ayat.isEmpty {
                        ProgressView().frame(maxWidth: .infinity).padding(.top, 40)
                    }

                    ForEach(ayat) { ayah in
                        VStack(alignment: .leading, spacing: 22) {
                            AyahRow(ayah: ayah, arabicSize: 26,
                                    isCurrent: player.isCurrent(surah: surah.number, ayah: ayah.number),
                                    onPlay: model.isAudioAvailable ? { play(from: ayah.number) } : nil)
                                .overlay(alignment: .topLeading) {
                                    if model.isBookmarked(surah: surah.number, ayah: ayah.number) {
                                        Image(systemName: "bookmark.fill")
                                            .font(.system(size: 14)).foregroundStyle(Color.amber)
                                            .offset(x: model.isAudioAvailable ? 44 : 0, y: 4)
                                            .accessibilityLabel("Bookmarked")
                                    }
                                }
                                .contextMenu {
                                    let marked = model.isBookmarked(surah: surah.number, ayah: ayah.number)
                                    Button {
                                        model.toggleBookmark(surah: surah.number, ayah: ayah.number)
                                    } label: {
                                        Label(marked ? "Remove bookmark" : "Bookmark this ayah",
                                              systemImage: marked ? "bookmark.slash" : "bookmark")
                                    }
                                }
                                .accessibilityAction(named: model.isBookmarked(surah: surah.number, ayah: ayah.number)
                                                     ? "Remove bookmark" : "Bookmark") {
                                    model.toggleBookmark(surah: surah.number, ayah: ayah.number)
                                }
                            Divider().overlay(Color.line)
                        }
                        .id(ayah.number)
                        .onAppear {
                            seenAyat.insert(ayah.number); visibleAyat.insert(ayah.number); countIfRead()
                            if surah.number == 18 { model.noteKahf(ayat: [ayah.number]) }
                        }
                        .onDisappear { visibleAyat.remove(ayah.number) }
                    }

                    Text("Arabic: Tanzil Quran Text (tanzil.net). Translation of meaning: \(QuranContent.shared.translation.translator)." + (model.isAudioAvailable ? " Recitation: Quran Foundation." : ""))
                        .font(TFont.ui(12)).foregroundStyle(Color.inkSecondary)
                }
                .padding(24)
            }
            .onChange(of: ayat.isEmpty) { isEmpty in
                guard !isEmpty, let start = startAyah, start > 1 else { return }
                DispatchQueue.main.async { proxy.scrollTo(start, anchor: .top) }
            }
            // Keep the ayah being recited on screen.
            .onChange(of: player.currentKey) { key in
                guard let key, key.hasPrefix("\(surah.number):"),
                      let ayah = Int(key.split(separator: ":").last ?? "") else { return }
                withAnimation { proxy.scrollTo(ayah, anchor: .center) }
            }
        }
        .background(Color.parchment.ignoresSafeArea())
        .foregroundStyle(Color.ink)
        .navigationTitle(surah.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                if model.isAudioAvailable { playButton }
                TranslationMenu()
            }
        }
        .sheet(isPresented: $isShowingPaywall) {
            PaywallView(context: .settings) { isShowingPaywall = false }
        }
        .task(id: "\(surah.number)-\(model.translationCode)") {
            ayat = QuranContent.shared.ayat(surah: surah.number, from: 1, to: surah.ayahCount)
        }
        .onDisappear {
            player.stop()
            savePosition()
            if hasCounted, seenAyat.count > countedAyat {
                model.recordSurahExtra(ayat: seenAyat.count - countedAyat, seconds: 0)
                countedAyat = seenAyat.count
            }
        }
        .onReceive(timer) { _ in
            guard scenePhase == .active, !hasCounted else { return }
            secondsHere += 1
            countIfRead()
        }
        .overlay(alignment: .bottom) {
            if let toast = countedToast {
                Label(toast, systemImage: "checkmark.circle.fill")
                    .font(TFont.ui(15, weight: .semibold))
                    .foregroundStyle(Color.parchment)
                    .padding(.horizontal, 18).padding(.vertical, 12)
                    .background(Color.ink, in: Capsule())
                    .padding(.bottom, 24)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .accessibilityAddTraits(.updatesFrequently)
            }
        }
    }

    /// Remembers where the reader stopped, once they've actually read a little.
    private func savePosition() {
        guard let top = visibleAyat.min(), seenAyat.count >= 3 || top > 1 else { return }
        model.saveSurahPosition(surah: surah.number, ayah: top)
    }

    /// Counts this reading toward the streak once, after enough ayat and time.
    private func countIfRead() {
        let needed = min(AppModel.minimumSurahAyat, surah.ayahCount)
        guard !hasCounted, seenAyat.count >= needed, secondsHere >= Self.minimumSeconds else { return }
        hasCounted = true
        countedAyat = seenAyat.count
        let wasRead = model.streak.isTodayRead
        model.recordSurahReading(ayat: seenAyat.count, seconds: secondsHere)
        guard !wasRead else { return }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            countedToast = model.streak.current > 1 ? "Today counts · \(model.streak.current) days" : "Today counts"
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            withAnimation { countedToast = nil }
        }
    }

    @ViewBuilder
    private var playButton: some View {
        if player.isLoading {
            ProgressView()
        } else {
            Button {
                if player.isPlaying {
                    player.pause()
                } else if player.hasSession, player.currentKey?.hasPrefix("\(surah.number):") == true {
                    player.resume()
                } else {
                    play(from: 1)
                }
            } label: {
                Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
            }
            .accessibilityLabel(player.isPlaying ? "Pause recitation" : "Play recitation")
        }
    }

    private func play(from ayah: Int) {
        guard model.isPlus else { isShowingPaywall = true; return }
        Task { await player.play(surah: surah.number, from: ayah, recitation: model.reciterID) }
    }
}

/// Menu to switch the translation language.
struct TranslationMenu: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Menu {
            Picker("Translation", selection: $model.translationCode) {
                ForEach(QuranContent.shared.translations) { t in
                    Text("\(t.nativeName) · \(t.translator)").tag(t.code)
                }
            }
        } label: {
            Image(systemName: "character.book.closed")
        }
        .accessibilityLabel("Translation language")
    }
}
