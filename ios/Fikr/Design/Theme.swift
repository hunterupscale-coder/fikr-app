import SwiftUI

extension Color {
    static let parchment = Color(Brand.parchment)
    static let card = Color(Brand.card)
    static let ink = Color(Brand.ink)
    static let inkSecondary = Color(Brand.inkSecondary)
    static let amber = Color(Brand.amber)
    static let amberText = Color(Brand.amberText)
    static let sage = Color(Brand.sage)
    static let line = Color(Brand.line)
    static let heroCard = Color(Brand.heroCard)
    static let heroText = Color(Brand.heroText)

    static let midnight = Color(Brand.midnight)
    static let indigo = Color(Brand.indigo)
    static let nightLine = Color(Brand.nightLine)
    static let cream = Color(Brand.cream)
    static let creamSecondary = Color(Brand.creamSecondary)
    static let gold = Color(Brand.gold)
}

/// Typography from the brand board. If a font file is missing, SwiftUI falls back to the system font.
/// Fonts: run ios/scripts/fetch_fonts.sh once (all are SIL Open Font Licence).
enum TFont {
    /// Quranic Arabic — Amiri Quran.
    static func quran(_ size: CGFloat) -> Font { .custom("Amiri Quran", size: size, relativeTo: .title) }
    /// Display + translations — Newsreader.
    static func serif(_ size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom("Newsreader", size: size, relativeTo: style)
    }
    /// Interface — Inter.
    static func ui(_ size: CGFloat, weight: Font.Weight = .regular, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom("Inter", size: size, relativeTo: style).weight(weight)
    }
}

/// Light (Fajr) or night (Layl) surface.
enum Surface {
    case day, night

    var background: Color { self == .day ? .parchment : .midnight }
    var text: Color { self == .day ? .ink : .cream }
    var secondary: Color { self == .day ? .inkSecondary : .creamSecondary }
    var card: Color { self == .day ? .card : .indigo }
    var line: Color { self == .day ? .line : .nightLine }
    var accent: Color { self == .day ? .amber : .gold }
    var buttonBackground: Color { self == .day ? .ink : .gold }
    var buttonText: Color { self == .day ? .parchment : .midnight }
}
