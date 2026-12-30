import CoreText
import SwiftUI
import UIKit

/// Apple Music type scale on the system font (SF): large bold titles,
/// semibold section headers, tight tracking. Accent/branding stay FluxMusic's.
enum WaveTextStyle: CaseIterable {
    /// One huge number or word per screen.
    case hero
    /// The name of a screen, song, album or artist.
    case display
    case title, section, number, button, label

    private struct Spec {
        var size: CGFloat
        var weight: CGFloat
        var width: CGFloat
        var relativeTo: UIFont.TextStyle
        /// Largest size Dynamic Type may reach.
        var limit: CGFloat
    }

    private var spec: Spec {
        switch self {
        case .hero: Spec(size: 44, weight: 800, width: 100, relativeTo: .largeTitle, limit: 60)
        case .display: Spec(size: 34, weight: 700, width: 100, relativeTo: .largeTitle, limit: 44)
        case .title: Spec(size: 22, weight: 700, width: 100, relativeTo: .title2, limit: 32)
        case .section: Spec(size: 20, weight: 700, width: 100, relativeTo: .title3, limit: 30)
        case .number: Spec(size: 28, weight: 700, width: 100, relativeTo: .title2, limit: 38)
        case .button: Spec(size: 16, weight: 600, width: 100, relativeTo: .headline, limit: 24)
        case .label: Spec(size: 13, weight: 600, width: 100, relativeTo: .footnote, limit: 20)
        }
    }

    /// SF tracking: large text is set tight, as in Apple Music.
    var tracking: CGFloat {
        switch self {
        case .hero, .display: -0.8
        case .title, .section, .number: -0.4
        case .button, .label: -0.2
        }
    }

    func uiFont(for size: DynamicTypeSize, isBold: Bool = false, choice: WaveFontChoice = .rounded) -> UIFont {
        let spec = spec
        let weight: UIFont.Weight = switch spec.weight + (isBold ? 100 : 0) {
        case ..<550: .medium
        case ..<650: .semibold
        case ..<750: .bold
        default: .heavy
        }
        let base = choice.uiFont(size: spec.size, weight: weight)
        return UIFontMetrics(forTextStyle: spec.relativeTo).scaledFont(
            for: base, maximumPointSize: spec.limit,
            compatibleWith: UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(size))
        )
    }
}

extension View {
    func waveFont(_ style: WaveTextStyle) -> some View { modifier(WaveFontModifier(style: style)) }

    /// Semantic text in the font picked in Settings > Appearance > Font.
    /// Plain `.font(.headline)` etc. ignore that pick entirely (and the
    /// named families all collapsed to Rounded through `fontDesign`), so
    /// every text style in the app goes through here instead. SF Symbol
    /// images keep their system font: a custom family would not render
    /// the glyph.
    func appTextFont(_ style: Font.TextStyle, weight: Font.Weight? = nil) -> some View {
        modifier(AppTextFontModifier(style: style, size: nil, weight: weight))
    }

    /// Fixed-size text in the picked font, replacing `.font(.system(size:))`.
    func appTextFont(size: CGFloat, weight: Font.Weight = .regular) -> some View {
        modifier(AppTextFontModifier(style: nil, size: size, weight: weight))
    }
}

private struct AppTextFontModifier: ViewModifier {
    let style: Font.TextStyle?
    let size: CGFloat?
    let weight: Font.Weight?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @AppStorage("appFont") private var appFont = WaveFontChoice.rounded.rawValue

    func body(content: Content) -> some View {
        let choice = WaveFontChoice(rawValue: appFont) ?? .rounded
        return content.font(Font(choice.uiFont(
            size: pointSize, weight: uiWeight,
            trait: UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(dynamicTypeSize))
        )))
    }

    private var pointSize: CGFloat {
        if let size { return size }
        let trait = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(dynamicTypeSize))
        return UIFont.preferredFont(forTextStyle: uiTextStyle, compatibleWith: trait).pointSize
    }

    private var uiTextStyle: UIFont.TextStyle {
        switch style {
        case .largeTitle: .largeTitle
        case .title: .title1
        case .title2: .title2
        case .title3: .title3
        case .headline: .headline
        case .subheadline: .subheadline
        case .callout: .callout
        case .footnote: .footnote
        case .caption: .caption1
        case .caption2: .caption2
        default: .body
        }
    }

    private var uiWeight: UIFont.Weight {
        if let weight { return weight.uiWeight }
        // The weights the semantic styles carry on their own.
        return style == .headline ? .semibold : .regular
    }
}

extension Font.Weight {
    var uiWeight: UIFont.Weight {
        switch self {
        case .ultraLight: .ultraLight
        case .thin: .thin
        case .light: .light
        case .regular: .regular
        case .medium: .medium
        case .semibold: .semibold
        case .bold: .bold
        case .heavy: .heavy
        case .black: .black
        default: .regular
        }
    }
}

private struct WaveFontModifier: ViewModifier {
    let style: WaveTextStyle

    @Environment(\.dynamicTypeSize) private var size
    @Environment(\.legibilityWeight) private var weight
    @AppStorage("appFont") private var appFont = WaveFontChoice.rounded.rawValue

    func body(content: Content) -> some View {
        let choice = WaveFontChoice(rawValue: appFont) ?? .rounded
        return content.font(Font(style.uiFont(for: size, isBold: weight == .bold, choice: choice))).tracking(style.tracking)
    }
}

extension WaveFontChoice {
    var design: UIFontDescriptor.SystemDesign? {
        switch self {
        case .rounded: .rounded
        case .system: .default
        case .serif: .serif
        case .mono: .monospaced
        default: nil
        }
    }

    var fontDesign: Font.Design {
        switch self {
        case .serif: .serif
        case .mono: .monospaced
        case .system: .default
        default: .rounded
        }
    }

    /// The font picked in Settings > Appearance > Font, for the places
    /// outside SwiftUI's environment (navigation bar, Canvas labels).
    static var appChoice: WaveFontChoice {
        WaveFontChoice(rawValue: UserDefaults.standard.string(forKey: "appFont") ?? "") ?? .rounded
    }

    /// UIKit form of the picked family at a point size and weight.
    /// Named families ship one face each (mostly bold), so weight only
    /// moves the system designs; `trait` is accepted for callers that
    /// already resolved the size against Dynamic Type.
    func uiFont(size: CGFloat, weight: UIFont.Weight = .regular, trait: UITraitCollection? = nil) -> UIFont {
        if let fontName, let named = UIFont(name: fontName, size: size) {
            if weight.rawValue >= UIFont.Weight.semibold.rawValue,
               let bold = named.fontDescriptor.withSymbolicTraits(.traitBold) {
                return UIFont(descriptor: bold, size: size)
            }
            return named
        }
        if let design,
           let descriptor = UIFont.systemFont(ofSize: size, weight: weight).fontDescriptor.withDesign(design) {
            return UIFont(descriptor: descriptor, size: size)
        }
        return .systemFont(ofSize: size, weight: weight)
    }

    /// At a point size, bold where the family allows it.
    func font(size: CGFloat, weight: Font.Weight = .bold) -> Font {
        if let fontName { return .custom(fontName, size: size) }
        return .system(size: size, weight: weight, design: fontDesign)
    }
}
