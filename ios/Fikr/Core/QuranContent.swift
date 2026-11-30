import Foundation

struct Surah: Codable, Hashable, Identifiable {
    let number: Int
    let name: String
    let englishName: String
    let arabicName: String
    let ayahCount: Int
    let revelation: String
    var id: Int { number }

    /// Every surah except Al-Fatiha (where it is ayah 1) and At-Tawbah opens with the basmala.
    var opensWithBasmala: Bool { number != 1 && number != 9 }
}

struct Ayah: Hashable, Identifiable {
    let surah: Int
    let number: Int
    /// Arabic for display (the basmala prefix of ayah 1 is shown separately as a heading).
    let arabic: String
    let translation: String
    var id: String { "\(surah):\(number)" }
}

/// Why an ayah was revealed (or its context), what it means, and the lesson for us.
/// Curated content — see Resources/Quran/ayah_insights.json (needs scholar review before release).
struct AyahInsight: Codable, Hashable, Identifiable {
    let id: String
    let surah: Int
    let from: Int
    let to: Int
    /// Occasion of revelation (asbab al-nuzul), only where an authentic report exists.
    let reason: String?
    /// General context when no specific occasion is reported.
    let context: String?
    let meaning: String
    let takeaway: String
    let question: String
    let sources: [String]
}

/// A reading: a few consecutive ayat from one surah plus one reflection question.
struct Portion: Hashable, Identifiable {
    let surah: Surah
    let ayat: [Ayah]
    let reflection: String
    var insight: AyahInsight? = nil

    var id: String { reference }
    var showBasmala: Bool { surah.opensWithBasmala && ayat.first?.number == 1 }

    /// e.g. "Al-Asr 103:1–3" or "Ar-Ra'd 13:28"
    var reference: String {
        guard let first = ayat.first?.number, let last = ayat.last?.number else { return surah.name }
        let range = first == last ? "\(first)" : "\(first)–\(last)"
        return "\(surah.name) \(surah.number):\(range)"
    }

    /// Rough minimum reading time, counted only while the reader is on screen.
    var minimumReadSeconds: Int {
        var words = ayat.reduce(0) { $0 + $1.translation.split(separator: " ").count }
        if let insight {
            let extra = [insight.reason, insight.context, insight.meaning, insight.takeaway].compactMap { $0 }
            words += extra.reduce(0) { $0 + $1.split(separator: " ").count }
        }
        return min(75, max(12, words / 4))
    }
}

/// Position in a read-through of the whole Quran (khatm).
struct QuranPosition: Codable, Hashable {
    var surah: Int
    var ayah: Int
    static let start = QuranPosition(surah: 1, ayah: 1)
}

/// The full Quran, bundled and offline:
/// - Arabic: Tanzil Uthmani text (verbatim, CC BY 3.0)
/// - English: Pickthall (1930, public domain)
/// See Resources/Quran/SOURCES.md.
final class QuranContent {
    static let shared = QuranContent()

    static let basmala = "بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ"
    static let translator = "M. M. Pickthall (1930)"

    let surahs: [Surah]
    private let arabic: [Int: [String]]       // surah -> ayat (index 0 = ayah 1)
    private let english: [Int: [String]]
    private let reflections: Reflections
    /// Curated ayat with their reason for revelation / context, meaning and lesson.
    let insights: [AyahInsight]
    /// Start of each juz, in order (index 0 = juz 1).
    let juzStarts: [QuranPosition]

    private struct CuratedPortion: Codable { let surah: Int; let from: Int; let to: Int; let reflection: String }
    private struct Reflections: Codable {
        let welcome: CuratedPortion
        let daily: [CuratedPortion]
        let khatmPrompts: [String]
        let ramadan: [CuratedPortion]
    }
    private struct InsightFile: Codable { let insights: [AyahInsight] }
    private struct JuzStart: Codable { let juz: Int; let surah: Int; let ayah: Int }

    private init() {
        surahs = Self.decode([Surah].self, "surahs")
        reflections = Self.decode(Reflections.self, "daily_reflections")
        insights = Self.decode(InsightFile.self, "ayah_insights").insights
        juzStarts = Self.decode([JuzStart].self, "juz").map { QuranPosition(surah: $0.surah, ayah: $0.ayah) }
        arabic = Self.loadVerses("quran-uthmani")
        english = Self.loadVerses("en-pickthall")
        precondition(surahs.count == 114 && arabic.count == 114 && english.count == 114 && juzStarts.count == 30,
                     "Quran content incomplete")
    }

    // MARK: Lookup

    func surah(_ number: Int) -> Surah { surahs[max(1, min(114, number)) - 1] }

    func ayah(surah s: Int, number n: Int) -> Ayah {
        var text = arabic[s]?[n - 1] ?? ""
        if n == 1 && surah(s).opensWithBasmala {
            // Tanzil prefixes the basmala to ayah 1; show it as a heading instead (display only).
            let words = text.split(separator: " ", omittingEmptySubsequences: true)
            if words.count > 4 { text = words.dropFirst(4).joined(separator: " ") }
        }
        return Ayah(surah: s, number: n, arabic: text, translation: english[s]?[n - 1] ?? "")
    }

    func ayat(surah s: Int, from: Int, to: Int) -> [Ayah] {
        let count = surah(s).ayahCount
        let lower = max(1, min(from, count))
        let upper = max(lower, min(to, count))
        return (lower...upper).map { ayah(surah: s, number: $0) }
    }

    // MARK: Portions

    var welcome: Portion { portion(from: reflections.welcome) }

    /// Curated "ayah of the day": the same for everyone on a given day.
    func dailyPortion(for date: Date = Date()) -> Portion {
        let list = reflections.daily
        let index = Self.dayIndex(date) % list.count
        return portion(from: list[index])
    }

    /// A random ayah with its context, avoiding the ones shown recently.
    func randomInsightID(excluding recent: [String]) -> String? {
        let fresh = insights.filter { !recent.contains($0.id) }
        return (fresh.isEmpty ? insights : fresh).randomElement()?.id
    }

    func insightPortion(id: String) -> Portion? {
        guard let insight = insights.first(where: { $0.id == id }) else { return nil }
        return Portion(surah: surah(insight.surah),
                       ayat: ayat(surah: insight.surah, from: insight.from, to: insight.to),
                       reflection: insight.question,
                       insight: insight)
    }

    /// A Ramadan passage (fasting, the Quran's revelation, Laylat al-Qadr), rotating by day of Ramadan.
    func ramadanPortion(day: Int) -> Portion {
        let list = reflections.ramadan
        return portion(from: list[max(0, day - 1) % list.count])
    }

    /// Juz (1–30) that contains `position`.
    func juz(containing position: QuranPosition) -> Int {
        let index = juzStarts.lastIndex { ($0.surah, $0.ayah) <= (position.surah, position.ayah) } ?? 0
        return index + 1
    }

    /// Next portion of a read-through, never crossing into the next surah.
    func khatmPortion(at position: QuranPosition, size: Int) -> Portion {
        let s = surah(position.surah)
        let from = max(1, min(position.ayah, s.ayahCount))
        let to = min(s.ayahCount, from + max(1, size) - 1)
        let prompts = reflections.khatmPrompts
        let prompt = prompts[(position.surah * 31 + from) % prompts.count]
        return Portion(surah: s, ayat: ayat(surah: s.number, from: from, to: to), reflection: prompt)
    }

    /// Where a read-through continues after `portion`. Wraps to Al-Fatiha after An-Nas.
    func position(after portion: Portion) -> QuranPosition {
        guard let last = portion.ayat.last?.number else { return .start }
        if last < portion.surah.ayahCount { return QuranPosition(surah: portion.surah.number, ayah: last + 1) }
        return portion.surah.number >= 114 ? .start : QuranPosition(surah: portion.surah.number + 1, ayah: 1)
    }

    /// Share of the Quran's 6,236 ayat before `position`.
    func progress(of position: QuranPosition) -> Double {
        let before = surahs.prefix(position.surah - 1).reduce(0) { $0 + $1.ayahCount } + (position.ayah - 1)
        return Double(before) / 6236
    }

    private func portion(from curated: CuratedPortion) -> Portion {
        Portion(surah: surah(curated.surah),
                ayat: ayat(surah: curated.surah, from: curated.from, to: curated.to),
                reflection: curated.reflection,
                insight: insights.first { $0.surah == curated.surah && $0.from == curated.from && $0.to == curated.to })
    }

    // MARK: Loading

    private static func dayIndex(_ date: Date) -> Int {
        let calendar = Calendar(identifier: .gregorian)
        let reference = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1)) ?? Date(timeIntervalSince1970: 0)
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: reference),
                                           to: calendar.startOfDay(for: date)).day ?? 0
        return abs(days)
    }

    private static func decode<T: Decodable>(_ type: T.Type, _ name: String) -> T {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let value = try? JSONDecoder().decode(T.self, from: data)
        else { fatalError("\(name).json missing or invalid") }
        return value
    }

    /// Parses "sura|aya|text" lines, skipping blank lines and "#" comments (Tanzil's licence block).
    private static func loadVerses(_ name: String) -> [Int: [String]] {
        guard let url = Bundle.main.url(forResource: name, withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8)
        else { fatalError("\(name).txt missing") }

        var result: [Int: [String]] = [:]
        text.enumerateLines { line, _ in
            guard !line.isEmpty, !line.hasPrefix("#") else { return }
            let parts = line.split(separator: "|", maxSplits: 2, omittingEmptySubsequences: false)
            guard parts.count == 3, let s = Int(parts[0]) else { return }
            result[s, default: []].append(String(parts[2]))
        }
        return result
    }
}
