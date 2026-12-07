import Foundation

/// What the Home/Lock Screen widget shows: written by the app whenever "today's ayah" changes,
/// read by the widget. Kept tiny so the widget doesn't need the whole Quran.
struct WidgetSnapshot: Codable, Equatable {
    var reference: String
    var arabic: String
    var translation: String
    var takeaway: String?

    private static let key = "widgetSnapshot"
    private static let plusKey = "hasPlus"
    private static var defaults: UserDefaults { UserDefaults(suiteName: AppGroup.id) ?? .standard }

    static func load() -> WidgetSnapshot? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    /// Returns true when the stored snapshot changed.
    @discardableResult
    func save() -> Bool {
        guard Self.load() != self, let data = try? JSONEncoder().encode(self) else { return false }
        Self.defaults.set(data, forKey: Self.key)
        return true
    }

    /// Fikr Plus is active (mirrored by the app for the widget).
    static var hasPlus: Bool {
        get { defaults.bool(forKey: plusKey) }
        set { defaults.set(newValue, forKey: plusKey) }
    }

    static let placeholder = WidgetSnapshot(
        reference: "Ar-Ra'd 13:28",
        arabic: "أَلَا بِذِكْرِ ٱللَّهِ تَطْمَئِنُّ ٱلْقُلُوبُ",
        translation: "Verily in the remembrance of Allah do hearts find rest.",
        takeaway: nil)
}

/// What the streak widget shows. Written by the app after every reading and on launch.
/// The widget only links AppGroup and this file, so it carries its own small day-key helper.
struct StreakSnapshot: Codable, Equatable {
    var current: Int
    /// Day keys ("yyyy-MM-dd") read in roughly the last two weeks.
    var readDays: [String]
    var graceLeft: Int
    /// Today's Maghrib, when known: after it, an unread day turns the widget a quiet gold.
    var maghrib: Date?
    /// The day this was written.
    var writtenOn: String

    private static let key = "streakSnapshot"
    private static var defaults: UserDefaults { UserDefaults(suiteName: AppGroup.id) ?? .standard }

    static func load() -> StreakSnapshot? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(StreakSnapshot.self, from: data)
    }

    /// Returns true when the stored snapshot changed.
    @discardableResult
    func save() -> Bool {
        guard Self.load() != self, let data = try? JSONEncoder().encode(self) else { return false }
        Self.defaults.set(data, forKey: Self.key)
        return true
    }

    static func dayKey(_ date: Date) -> String {
        let c = Calendar(identifier: .gregorian).dateComponents(in: .current, from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 1970, c.month ?? 1, c.day ?? 1)
    }

    func isRead(on date: Date) -> Bool { readDays.contains(Self.dayKey(date)) }

    static let placeholder = StreakSnapshot(current: 12, readDays: [], graceLeft: 2, maghrib: nil, writtenOn: "")
}
