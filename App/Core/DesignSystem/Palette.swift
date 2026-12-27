import SwiftUI

/// One colour as sRGB values, so contrast can be calculated in tests.
nonisolated struct Swatch: Hashable, Sendable {
    let hex: UInt32

    var components: (red: Double, green: Double, blue: Double) {
        (Double((hex >> 16) & 0xFF) / 255, Double((hex >> 8) & 0xFF) / 255, Double(hex & 0xFF) / 255)
    }

    /// Relative luminance as defined by WCAG 2.
    var luminance: Double {
        func linear(_ value: Double) -> Double { value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4) }
        let (red, green, blue) = components
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }

    func contrast(to other: Swatch) -> Double {
        let (light, dark) = (max(luminance, other.luminance), min(luminance, other.luminance))
        return (light + 0.05) / (dark + 0.05)
    }

    var uiColor: UIColor { UIColor(red: components.red, green: components.green, blue: components.blue, alpha: 1) }
    var color: Color { Color(uiColor: uiColor) }
}

/// The brand palette, exactly as specified.
nonisolated enum Brand {
    static let forest = Swatch(hex: 0x192923)
    static let sage = Swatch(hex: 0xB6D7BC)
    static let lime = Swatch(hex: 0xDCEBCE)
    static let ivory = Swatch(hex: 0xF5F4EE)
    static let slate = Swatch(hex: 0x738681)
    static let sand = Swatch(hex: 0xE2C7AA)
    static let softWhite = Swatch(hex: 0xFAFAF7)
}

/// What a colour is for. Views use these, never the brand palette directly.
///
/// Slate and sage are too light for text on ivory, so the light mode has darker relatives of both.
nonisolated enum Token: CaseIterable {
    case background, surface, stage, text, textSecondary, accent, action, onAction, onStage, onStageSecondary, border, caution

    var light: Swatch {
        switch self {
        case .background: Brand.ivory
        case .surface: Brand.softWhite
        case .stage: Brand.forest
        case .text: Brand.forest
        case .textSecondary: Swatch(hex: 0x51635D)
        case .accent: Swatch(hex: 0x4A7558)
        case .action: Brand.forest
        case .onAction: Brand.softWhite
        case .onStage: Brand.softWhite
        case .onStageSecondary: Brand.sage
        case .border: Swatch(hex: 0xD9DCD3)
        case .caution: Swatch(hex: 0x7A4E23)
        }
    }

    var dark: Swatch {
        switch self {
        case .background: Brand.forest
        case .surface: Swatch(hex: 0x23372F)
        case .stage: Swatch(hex: 0x20332B)
        case .text: Brand.softWhite
        case .textSecondary: Swatch(hex: 0xA9BBB3)
        case .accent: Brand.sage
        case .action: Brand.lime
        case .onAction: Brand.forest
        case .onStage: Brand.softWhite
        case .onStageSecondary: Brand.sage
        case .border: Swatch(hex: 0x384C44)
        case .caution: Brand.sand
        }
    }
}

nonisolated extension Color {
    /// SwiftUI may resolve colours on its rendering thread, so nothing here can belong to the main actor.
    static func token(_ token: Token) -> Color {
        Color(uiColor: UIColor { @Sendable traits in (traits.userInterfaceStyle == .dark ? token.dark : token.light).uiColor })
    }
}

extension ShapeStyle where Self == Color {
    static var lentoBackground: Color { .token(.background) }
    static var lentoSurface: Color { .token(.surface) }
    static var lentoStage: Color { .token(.stage) }
    static var lentoText: Color { .token(.text) }
    static var lentoSecondary: Color { .token(.textSecondary) }
    static var lentoAccent: Color { .token(.accent) }
    static var lentoAction: Color { .token(.action) }
    static var lentoOnAction: Color { .token(.onAction) }
    static var lentoOnStage: Color { .token(.onStage) }
    static var lentoOnStageSecondary: Color { .token(.onStageSecondary) }
    static var lentoBorder: Color { .token(.border) }
    static var lentoCaution: Color { .token(.caution) }
}

extension Font {
    /// SF Pro Rounded, for the few lines that speak to the person directly.
    static let lentoVoice = Font.system(.title, design: .rounded, weight: .regular)
    static let lentoVoiceSmall = Font.system(.title2, design: .rounded, weight: .regular)
    static let lentoTitle = Font.system(.title3, weight: .semibold)
    /// The phase during a session.
    static let lentoPhase = Font.system(.largeTitle, design: .rounded, weight: .light)
}

enum Spacing {
    static let gutter: CGFloat = 24
    static let section: CGFloat = 40
    static let row: CGFloat = 16
}
