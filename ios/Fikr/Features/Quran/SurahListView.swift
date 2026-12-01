import SwiftUI

/// The full Quran, always free. Browse and read any surah.
///
/// Navigation uses destination-style links only. (Mixing value-based links + navigationDestination
/// inside a screen that was itself pushed with a destination link made iOS bounce back on tap.)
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

    var body: some View {
        List(surahs) { surah in
            NavigationLink {
                SurahReaderView(surah: surah)
            } label: {
                SurahRow(surah: surah)
            }
            .listRowBackground(Color.card)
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

    @EnvironmentObject private var model: AppModel
    /// Loaded once per surah/translation, not on every redraw.
    @State private var ayat: [Ayah] = []

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 22) {
                VStack(spacing: 6) {
                    Text(surah.arabicName).font(TFont.quran(30))
                    Text("\(surah.englishName) · \(surah.ayahCount) ayat · \(surah.revelation)")
                        .font(TFont.ui(13)).foregroundStyle(Color.inkSecondary)
                }
                .frame(maxWidth: .infinity)

                if surah.opensWithBasmala { BasmalaHeading() }

                if ayat.isEmpty {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, 40)
                }

                ForEach(ayat) { ayah in
                    VStack(alignment: .leading, spacing: 22) {
                        AyahRow(ayah: ayah, arabicSize: 26)
                        Divider().overlay(Color.line)
                    }
                }

                Text("Arabic: Tanzil Quran Text (tanzil.net). Translation of meaning: \(QuranContent.shared.translation.translator).")
                    .font(TFont.ui(12)).foregroundStyle(Color.inkSecondary)
            }
            .padding(24)
        }
        .background(Color.parchment.ignoresSafeArea())
        .foregroundStyle(Color.ink)
        .navigationTitle(surah.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) { TranslationMenu() }
        }
        .task(id: "\(surah.number)-\(model.translationCode)") {
            ayat = QuranContent.shared.ayat(surah: surah.number, from: 1, to: surah.ayahCount)
        }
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
