import Foundation

struct Ayah: Codable, Hashable, Identifiable {
    let number: Int
    let arabic: String
    let translation: String
    var id: Int { number }
}

/// One daily reading: a few consecutive ayat plus one reflection question.
struct Portion: Codable, Hashable, Identifiable {
    let id: String
    let surahNumber: Int
    let surahName: String
    let showBismillah: Bool
    let ayat: [Ayah]
    let translator: String
    let reflection: String

    /// e.g. "Al-'Asr 103:1–3" or "Ar-Ra'd 13:28"
    var reference: String {
        guard let first = ayat.first?.number, let last = ayat.last?.number else { return surahName }
        let range = first == last ? "\(first)" : "\(first)–\(last)"
        return "\(surahName) \(surahNumber):\(range)"
    }

    /// Rough minimum reading time, counted only while the reader is on screen.
    var minimumReadSeconds: Int {
        let words = ayat.reduce(0) { $0 + $1.translation.split(separator: " ").count }
        return min(60, max(12, words / 4))
    }
}

struct ContentBundle: Codable {
    let welcome: Portion
    let daily: [Portion]
}

/// Loads bundled Quran content. Everything works offline.
///
/// IMPORTANT before release: `daily_portions.json` is SAMPLE content. Replace it with text
/// generated from Tanzil (verbatim, CC BY 3.0) and properly licensed translations
/// (see docs/02-RESEARCH-MUSLIM-MARKET.md §4), and have it checked by a qualified reviewer.
final class QuranContent {
    static let shared = QuranContent()

    let bundle: ContentBundle

    private init() {
        guard let url = Bundle.main.url(forResource: "daily_portions", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(ContentBundle.self, from: data)
        else {
            fatalError("daily_portions.json missing or invalid")
        }
        bundle = decoded
    }

    var welcome: Portion { bundle.welcome }

    /// The same portion for everyone on a given day; rotates through the list.
    func portion(for date: Date = Date()) -> Portion {
        let calendar = Calendar(identifier: .gregorian)
        let reference = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1)) ?? Date(timeIntervalSince1970: 0)
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: reference), to: calendar.startOfDay(for: date)).day ?? 0
        let count = bundle.daily.count
        let index = ((days % count) + count) % count
        return bundle.daily[index]
    }
}
