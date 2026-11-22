import SwiftUI
import UIKit

/// Design tokens. Marigold is reserved for the user's own voice (what is being spoken).
/// New York (serif) = words the user says; SF Pro = the other person and the interface.
enum Theme {
    static let ink = dynamic(light: 0x1B2340, dark: 0xE8ECF5)
    static let inkSoft = dynamic(light: 0x5A6380, dark: 0xA3ACC4)
    static let mist = dynamic(light: 0xEEF1F6, dark: 0x0E1424)
    static let card = dynamic(light: 0xFFFFFF, dark: 0x1A2238)
    static let line = dynamic(light: 0xD9DEE8, dark: 0x2A3450)
    static let marigold = Color(hex: 0xF5A524)
    static let marigoldWash = dynamic(light: 0xFFF3DC, dark: 0x3A2E14)
    static let sage = dynamic(light: 0x2E8B6E, dark: 0x5CC4A1)
    static let sky = dynamic(light: 0x3B7DD8, dark: 0x7FB0F0)
    static let rust = dynamic(light: 0xC2410C, dark: 0xF08A5D)

    /// The user's words.
    static func voice(_ style: Font.TextStyle, weight: Font.Weight = .regular) -> Font {
        .system(style, design: .serif, weight: weight)
    }

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

extension Color {
    init(hex: UInt32) { self.init(UIColor(hex: hex)) }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}
