import SwiftUI

/// The full Quran, always free. Browse and read any surah.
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
            NavigationLink(value: surah) {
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
            .listRowBackground(Color.card)
        }
        .scrollContentBackground(.hidden)
        .background(Color.parchment.ignoresSafeArea())
        .foregroundStyle(Color.ink)
        .searchable(text: $query, prompt: "Search surahs")
        .navigationTitle("The Quran")
        .navigationDestination(for: Surah.self) { SurahReaderView(surah: $0) }
    }
}

struct SurahReaderView: View {
    let surah: Surah

    private var ayat: [Ayah] { QuranContent.shared.ayat(surah: surah.number, from: 1, to: surah.ayahCount) }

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

                ForEach(ayat) { ayah in
                    AyahRow(ayah: ayah, arabicSize: 26)
                    Divider().overlay(Color.line)
                }

                Text("Arabic: Tanzil Quran Text (tanzil.net). Translation of meaning: \(QuranContent.translator).")
                    .font(TFont.ui(12)).foregroundStyle(Color.inkSecondary)
            }
            .padding(24)
        }
        .background(Color.parchment.ignoresSafeArea())
        .foregroundStyle(Color.ink)
        .navigationTitle(surah.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}
