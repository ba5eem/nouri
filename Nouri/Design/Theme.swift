import SwiftUI
import UIKit

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }

    /// A color that changes with light and dark mode.
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
                           green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255,
                           alpha: 1)
        })
    }
}

/// Nouri's palette. Fills are soft; ink is the deep shade of the same hue, used for text on that fill.
enum Palette {
    static let canvas = Color(light: 0xF7F2E6, dark: 0x1C1A17)
    static let surface = Color(light: 0xFFFDF7, dark: 0x26231F)
    static let ink = Color(light: 0x202020, dark: 0xF4EFE4)
    static let ink2 = Color(light: 0x5E5A52, dark: 0xB8B1A3)
    static let rim = Color(light: 0xEFE7D6, dark: 0x3A352E)
    static let plate = Color(light: 0xFFFDF7, dark: 0x2E2A25)
    static let softBlack = Color(hex: 0x2A2723)
    static let slabBlack = Color(hex: 0x0E0D0C)
    static let accent = Color(hex: 0x267F53)
    static let butter = Color(hex: 0xF2D88F)
    static let blush = Color(hex: 0xF296BD)
}

struct Swatch {
    let fill: Color
    let ink: Color
    let slab: Color
    let light: Color
}

extension FoodGroup {
    var swatch: Swatch {
        switch self {
        case .fruit: return Swatch(fill: Color(hex: 0xE37083), ink: Color(hex: 0x561520), slab: Color(hex: 0xD93D57), light: Color(hex: 0xF296BD))
        case .vegetables: return Swatch(fill: Color(hex: 0xA8BF8A), ink: Color(hex: 0x3F4D2D), slab: Color(hex: 0x8BA962), light: Color(hex: 0xC9D8B5))
        case .grains: return Swatch(fill: Color(hex: 0xFFCB7C), ink: Color(hex: 0x825107), slab: Color(hex: 0xFFB33F), light: Color(hex: 0xF2D88F))
        case .protein: return Swatch(fill: Color(hex: 0x99B7F5), ink: Color(hex: 0x17429B), slab: Color(hex: 0x6190F0), light: Color(hex: 0xC6D6F8))
        case .dairy: return Swatch(fill: Color(hex: 0xD5C6E7), ink: Color(hex: 0x694594), slab: Color(hex: 0xB59BD5), light: Color(hex: 0xE9E1F3))
        case .other: return Swatch(fill: Color(hex: 0xFFB876), ink: Color(hex: 0x814207), slab: Color(hex: 0xFF9839), light: Color(hex: 0xFFD9B5))
        }
    }

    /// Each group has its own shape, so color is never the only cue.
    var shape: SoftShape.Kind {
        switch self {
        case .fruit: return .blossom
        case .vegetables: return .clover
        case .grains: return .sunny
        case .protein: return .pebble
        case .dairy: return .drop
        case .other: return .puff
        }
    }
}

extension Meal {
    var color: Color {
        switch self {
        case .breakfast: return Color(hex: 0xF2D88F)
        case .morningSnack: return Color(hex: 0xFFB876)
        case .lunch: return Color(hex: 0x89B7C2)
        case .afternoonSnack: return Color(hex: 0xF296BD)
        case .dinner: return Color(hex: 0x99B7F5)
        case .eveningSnack: return Color(hex: 0xD5C6E7)
        }
    }

    var ink: Color {
        switch self {
        case .breakfast: return Color(hex: 0x755C14)
        case .morningSnack: return Color(hex: 0x814207)
        case .lunch: return Color(hex: 0x2B464D)
        case .afternoonSnack: return Color(hex: 0x831745)
        case .dinner: return Color(hex: 0x17429B)
        case .eveningSnack: return Color(hex: 0x694594)
        }
    }

    var glyph: SoftShape.Kind {
        switch self {
        case .breakfast: return .sun
        case .morningSnack: return .sunSmall
        case .lunch: return .arch
        case .afternoonSnack: return .blossomSmall
        case .dinner: return .crescent
        case .eveningSnack: return .twinkle
        }
    }
}

/// Typography: Bricolage Grotesque for display moments, SF Pro Rounded for everything else.
/// All sizes scale with Dynamic Type.
enum Typo {
    static let displayName = "BricolageGrotesque-96ptExtraBold"

    static func display(_ size: CGFloat, relativeTo style: Font.TextStyle = .largeTitle) -> Font {
        if UIFont(name: displayName, size: size) != nil {
            return .custom(displayName, size: size, relativeTo: style)
        }
        return .system(style, design: .rounded).weight(.heavy)
    }

    static let largeTitle = display(34, relativeTo: .largeTitle)
    static let title = display(26, relativeTo: .title)
    static let title2 = Font.system(.title3, design: .rounded).weight(.bold)
    static let headline = Font.system(.headline, design: .rounded)
    static let body = Font.system(.body, design: .rounded)
    static let callout = Font.system(.callout, design: .rounded)
    static let caption = Font.system(.caption, design: .rounded).weight(.medium)
    static let number = Font.system(.title2, design: .rounded).weight(.bold).monospacedDigit()
}

enum Motion {
    static let snappy = Animation.spring(response: 0.28, dampingFraction: 0.72)
    static let bouncy = Animation.spring(response: 0.45, dampingFraction: 0.62)
    static let gentle = Animation.spring(response: 0.6, dampingFraction: 0.9)
    static let effect = Animation.easeOut(duration: 0.2)
    static let stagger = 0.05
}

enum Spacing {
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 16
    static let l: CGFloat = 24
    static let xl: CGFloat = 32
    static let screen: CGFloat = 20
    static let corner: CGFloat = 24
}

enum Fonts {
    /// Registers the bundled Bricolage Grotesque font (SIL Open Font License).
    static func register() {
        guard let url = Bundle.main.url(forResource: "BricolageGrotesque", withExtension: "ttf") else { return }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }
}
