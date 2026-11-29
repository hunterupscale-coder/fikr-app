import UIKit

/// Brand colours from the approved brand board ("Fajr" day palette, "Layl" night palette).
enum Brand {
    // Fajr — day
    static let parchment = UIColor(hex: 0xF5EFE3)
    static let card = UIColor(hex: 0xFBF8F1)
    static let ink = UIColor(hex: 0x1F2A2E)
    static let inkSecondary = UIColor(hex: 0x4A5459)
    static let amber = UIColor(hex: 0xC8874A)
    static let amberText = UIColor(hex: 0x8A5420)
    static let sage = UIColor(hex: 0x56705F)
    static let line = UIColor(hex: 0xE3D9C6)

    // Layl — night
    static let midnight = UIColor(hex: 0x0D1424)
    static let indigo = UIColor(hex: 0x18223A)
    static let nightLine = UIColor(hex: 0x2A3550)
    static let cream = UIColor(hex: 0xEEE7D9)
    static let creamSecondary = UIColor(hex: 0xC9C2B3)
    static let gold = UIColor(hex: 0xC9A85C)
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }
}
