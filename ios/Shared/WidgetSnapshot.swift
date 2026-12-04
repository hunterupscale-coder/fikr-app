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
