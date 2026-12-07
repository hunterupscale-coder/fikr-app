import UIKit

/// Brand colours from the approved brand board ("Fajr" day palette, "Layl" night palette).
enum Brand {
    // Fajr — day (in dark mode these turn into the Layl palette, so the app stays on-brand)
    static let parchment = UIColor(light: 0xF5EFE3, dark: 0x0D1424)
    static let card = UIColor(light: 0xFBF8F1, dark: 0x18223A)
    static let ink = UIColor(light: 0x1F2A2E, dark: 0xEEE7D9)
    static let inkSecondary = UIColor(light: 0x4A5459, dark: 0xC9C2B3)
    static let amber = UIColor(hex: 0xC8874A)
    static let amberText = UIColor(light: 0x8A5420, dark: 0xE2A56B)
    static let sage = UIColor(light: 0x56705F, dark: 0x8DB39A)
    static let line = UIColor(light: 0xE3D9C6, dark: 0x2A3550)
    /// The dark "Today" card: ink by day, a lifted indigo at night.
    static let heroCard = UIColor(light: 0x1F2A2E, dark: 0x22305A)
    static let heroText = UIColor(hex: 0xF5EFE3)

    // Layl — night
    static let midnight = UIColor(hex: 0x0D1424)
    static let indigo = UIColor(hex: 0x18223A)
    static let nightLine = UIColor(hex: 0x2A3550)
    static let cream = UIColor(hex: 0xEEE7D9)
    static let creamSecondary = UIColor(hex: 0xC9C2B3)
    static let gold = UIColor(hex: 0xC9A85C)
}

extension UIColor {
    /// A colour that follows light and dark mode.
    convenience init(light: UInt32, dark: UInt32) {
        self.init { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) }
    }

    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }
}
