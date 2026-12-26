import CoreText
import LiquidGlassMaterialKitCore
import SwiftUI

extension View {
    /// Sets text in one of the theme's type styles: font, weight, optical
    /// size, tracking and line height. It scales with Dynamic Type.
    ///
    ///     Text("Forward").materialTextStyle(\.titleMediumEmphasized)
    public func materialTextStyle(_ style: KeyPath<MaterialTypography, MaterialTextStyle>) -> some View {
        modifier(ThemeTextStyle(style: style))
    }

    /// Sets text in a style of your own.
    public func materialTextStyle(_ style: MaterialTextStyle) -> some View {
        modifier(TextStyleModifier(style: style))
    }
}

private struct ThemeTextStyle: ViewModifier {
    let style: KeyPath<MaterialTypography, MaterialTextStyle>
    @Environment(\.materialTypography) private var typography

    func body(content: Content) -> some View {
        content.modifier(TextStyleModifier(style: typography[keyPath: style]))
    }
}

private struct TextStyleModifier: ViewModifier {
    let style: MaterialTextStyle
    @ScaledMetric(relativeTo: .body) private var textScale = 1.0
    @Environment(\.legibilityWeight) private var legibilityWeight

    func body(content: Content) -> some View {
        var scaled = style
        scaled.size *= textScale
        if legibilityWeight == .bold { scaled.weight = min(scaled.weight + 200, 1000) }
        let font = MaterialFonts.font(for: scaled)
        let natural = CTFontGetAscent(font) + CTFontGetDescent(font) + CTFontGetLeading(font)
        // SwiftUI only adds space between lines; Material's line height also
        // counts above the first and below the last.
        let extra = max(style.lineHeight * textScale - natural, 0)
        return content
            .font(Font(font))
            .tracking(style.tracking * textScale)
            .lineSpacing(extra)
            .padding(.vertical, extra / 2)
    }
}

/// The bundled fonts, both under the SIL Open Font License.
@MainActor
enum MaterialFonts {
    private static var cache: [MaterialTextStyle: CTFont] = [:]

    private static let registered: Void = {
        let files = ["GoogleSansFlex", "IBMPlexMono-Regular", "IBMPlexMono-Light", "IBMPlexMono-ExtraLight"]
        for file in files {
            // `process` flattens resource folders, so there's no subdirectory.
            guard let url = Bundle.module.url(forResource: file, withExtension: "ttf") else {
                assertionFailure("Missing font \(file)")
                continue
            }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }()

    static func font(for style: MaterialTextStyle) -> CTFont {
        if let known = cache[style] { return known }
        _ = registered
        let font: CTFont
        switch style.family {
        case .googleSansFlex:
            let weight = 0x7767_6874 // 'wght'
            let opticalSize = 0x6F70_737A // 'opsz'
            let attributes: [CFString: Any] = [
                kCTFontNameAttribute: "GoogleSansFlex-Regular",
                kCTFontVariationAttribute: [
                    NSNumber(value: weight): NSNumber(value: style.weight),
                    NSNumber(value: opticalSize): NSNumber(value: style.opticalSize),
                ],
            ]
            let descriptor = CTFontDescriptorCreateWithAttributes(attributes as CFDictionary)
            font = CTFontCreateWithFontDescriptor(descriptor, CGFloat(style.size), nil)
        case .plexMono:
            let name = style.weight < 250 ? "IBMPlexMono-ExtraLight" : style.weight < 350 ? "IBMPlexMono-Light" : "IBMPlexMono-Regular"
            font = CTFontCreateWithName(name as CFString, CGFloat(style.size), nil)
        }
        if cache.count > 200 { cache.removeAll() }
        cache[style] = font
        return font
    }
}
