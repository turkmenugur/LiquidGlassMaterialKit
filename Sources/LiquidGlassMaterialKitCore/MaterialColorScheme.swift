import Foundation
import MaterialColorUtilities

/// A color as gamma-encoded sRGB components, 0 to 1: what the glass shader and
/// the color algorithms work in.
public struct MaterialColor: Hashable, Sendable {
    public var red: Double
    public var green: Double
    public var blue: Double
    public var alpha: Double

    public init(red: Double, green: Double, blue: Double, alpha: Double = 1) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }

    /// From `0xRRGGBB`.
    public init(hex: Int) {
        self.init(
            red: Double(hex >> 16 & 0xFF) / 255,
            green: Double(hex >> 8 & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }

    public static let clear = MaterialColor(red: 0, green: 0, blue: 0, alpha: 0)
    public static let black = MaterialColor(hex: 0)
    public static let white = MaterialColor(hex: 0xFFFFFF)

    /// Opaque `0xAARRGGBB`, as the color algorithms take it.
    public var argb: Int {
        func byte(_ x: Double) -> Int { Int((clamp(x) * 255).rounded()) }
        return 0xFF << 24 | byte(red) << 16 | byte(green) << 8 | byte(blue)
    }

    public func opacity(_ alpha: Double) -> MaterialColor {
        MaterialColor(red: red, green: green, blue: blue, alpha: self.alpha * alpha)
    }

    /// This color laid over `background`.
    public func composited(over background: MaterialColor) -> MaterialColor {
        let a = alpha + background.alpha * (1 - alpha)
        guard a > 0 else { return .clear }
        func mix(_ top: Double, _ bottom: Double) -> Double {
            (top * alpha + bottom * background.alpha * (1 - alpha)) / a
        }
        return MaterialColor(
            red: mix(red, background.red), green: mix(green, background.green),
            blue: mix(blue, background.blue), alpha: a
        )
    }

    /// Blends through Oklab, as Compose does, so halfway between two hues
    /// isn't gray mud.
    public func interpolated(to other: MaterialColor, _ t: Double) -> MaterialColor {
        if t <= 0 { return self }
        if t >= 1 { return other }
        // A clear end has no hue of its own to blend in.
        if alpha == 0 { return other.opacity(t) }
        if other.alpha == 0 { return opacity(1 - t) }
        let (a, b) = (oklab, other.oklab)
        return MaterialColor(
            oklab: (lerp(a.l, b.l, t), lerp(a.a, b.a, t), lerp(a.b, b.b, t)),
            alpha: lerp(alpha, other.alpha, t)
        )
    }

    private var oklab: (l: Double, a: Double, b: Double) {
        func linear(_ x: Double) -> Double { x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4) }
        let (r, g, b) = (linear(red), linear(green), linear(blue))
        let l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
        let m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
        let s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
        return (
            0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
            1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
            0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
        )
    }

    private init(oklab c: (l: Double, a: Double, b: Double), alpha: Double) {
        func cube(_ x: Double) -> Double { x * x * x }
        let l = cube(c.l + 0.3963377774 * c.a + 0.2158037573 * c.b)
        let m = cube(c.l - 0.1055613458 * c.a - 0.0638541728 * c.b)
        let s = cube(c.l - 0.0894841775 * c.a - 1.2914855480 * c.b)
        func gamma(_ x: Double) -> Double {
            clamp(x <= 0.0031308 ? x * 12.92 : 1.055 * pow(x, 1 / 2.4) - 0.055)
        }
        self.init(
            red: gamma(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s),
            green: gamma(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s),
            blue: gamma(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s),
            alpha: alpha
        )
    }
}

/// How a scheme is built from its seed.
public enum PaletteStyle: String, CaseIterable, Hashable, Sendable {
    /// Calm; what Android runs on the wallpaper.
    case tonalSpot
    case neutral
    case vibrant
    case expressive
    case rainbow
    case fruitSalad
    case monochrome
    case fidelity
    case content

    var variant: Variant {
        switch self {
        case .tonalSpot: .tonalSpot
        case .neutral: .neutral
        case .vibrant: .vibrant
        case .expressive: .expressive
        case .rainbow: .rainbow
        case .fruitSalad: .fruitSalad
        case .monochrome: .monochrome
        case .fidelity: .fidelity
        case .content: .content
        }
    }
}

/// Material 3's color roles.
public struct MaterialColorScheme: Hashable, Sendable {
    public var primary: MaterialColor
    public var onPrimary: MaterialColor
    public var primaryContainer: MaterialColor
    public var onPrimaryContainer: MaterialColor
    public var inversePrimary: MaterialColor
    public var secondary: MaterialColor
    public var onSecondary: MaterialColor
    public var secondaryContainer: MaterialColor
    public var onSecondaryContainer: MaterialColor
    public var tertiary: MaterialColor
    public var onTertiary: MaterialColor
    public var tertiaryContainer: MaterialColor
    public var onTertiaryContainer: MaterialColor
    public var error: MaterialColor
    public var onError: MaterialColor
    public var errorContainer: MaterialColor
    public var onErrorContainer: MaterialColor
    public var surface: MaterialColor
    public var surfaceDim: MaterialColor
    public var surfaceBright: MaterialColor
    public var surfaceContainerLowest: MaterialColor
    public var surfaceContainerLow: MaterialColor
    public var surfaceContainer: MaterialColor
    public var surfaceContainerHigh: MaterialColor
    public var surfaceContainerHighest: MaterialColor
    public var onSurface: MaterialColor
    public var onSurfaceVariant: MaterialColor
    public var outline: MaterialColor
    public var outlineVariant: MaterialColor
    public var inverseSurface: MaterialColor
    public var inverseOnSurface: MaterialColor

    // The 2025 spec's aliases.
    public var background: MaterialColor { surface }
    public var onBackground: MaterialColor { onSurface }
    public var surfaceVariant: MaterialColor { surfaceContainerHighest }
    public var surfaceTint: MaterialColor { primary }
    public var scrim: MaterialColor { .black }

    /// Every role blended toward `other`'s.
    public func interpolated(to other: MaterialColorScheme, _ t: Double) -> MaterialColorScheme {
        if t <= 0 { return self }
        if t >= 1 { return other }
        var mixed = self
        for role in Self.roles {
            mixed[keyPath: role] = self[keyPath: role].interpolated(to: other[keyPath: role], t)
        }
        return mixed
    }

    nonisolated(unsafe) static let roles: [WritableKeyPath<MaterialColorScheme, MaterialColor>] = [
        \.primary,
        \.onPrimary,
        \.primaryContainer,
        \.onPrimaryContainer,
        \.inversePrimary,
        \.secondary,
        \.onSecondary,
        \.secondaryContainer,
        \.onSecondaryContainer,
        \.tertiary,
        \.onTertiary,
        \.tertiaryContainer,
        \.onTertiaryContainer,
        \.error,
        \.onError,
        \.errorContainer,
        \.onErrorContainer,
        \.surface,
        \.surfaceDim,
        \.surfaceBright,
        \.surfaceContainerLowest,
        \.surfaceContainerLow,
        \.surfaceContainer,
        \.surfaceContainerHigh,
        \.surfaceContainerHighest,
        \.onSurface,
        \.onSurfaceVariant,
        \.outline,
        \.outlineVariant,
        \.inverseSurface,
        \.inverseOnSurface,
    ]
}

extension MaterialColorScheme {
    /// Builds a scheme from one seed color.
    ///
    /// Tonal spot, neutral, vibrant and expressive follow Material's 2025
    /// color spec, as the Android original does; the 2025 spec leaves the
    /// other styles on the 2021 one.
    public init(seed: MaterialColor, style: PaletteStyle = .tonalSpot, dark: Bool) {
        let source = Hct.fromInt(seed.argb)
        func color(_ argb: Int) -> MaterialColor { MaterialColor(hex: argb & 0xFFFFFF) }
        if let s = PhoneScheme2025(sourceColorHct: source, variant: style.variant, isDark: dark) {
            self.init(
                primary: color(s.primary),
                onPrimary: color(s.onPrimary),
                primaryContainer: color(s.primaryContainer),
                onPrimaryContainer: color(s.onPrimaryContainer),
                inversePrimary: color(s.inversePrimary),
                secondary: color(s.secondary),
                onSecondary: color(s.onSecondary),
                secondaryContainer: color(s.secondaryContainer),
                onSecondaryContainer: color(s.onSecondaryContainer),
                tertiary: color(s.tertiary),
                onTertiary: color(s.onTertiary),
                tertiaryContainer: color(s.tertiaryContainer),
                onTertiaryContainer: color(s.onTertiaryContainer),
                error: color(s.error),
                onError: color(s.onError),
                errorContainer: color(s.errorContainer),
                onErrorContainer: color(s.onErrorContainer),
                surface: color(s.surface),
                surfaceDim: color(s.surfaceDim),
                surfaceBright: color(s.surfaceBright),
                surfaceContainerLowest: color(s.surfaceContainerLowest),
                surfaceContainerLow: color(s.surfaceContainerLow),
                surfaceContainer: color(s.surfaceContainer),
                surfaceContainerHigh: color(s.surfaceContainerHigh),
                surfaceContainerHighest: color(s.surfaceContainerHighest),
                onSurface: color(s.onSurface),
                onSurfaceVariant: color(s.onSurfaceVariant),
                outline: color(s.outline),
                outlineVariant: color(s.outlineVariant),
                inverseSurface: color(s.inverseSurface),
                inverseOnSurface: color(s.inverseOnSurface)
            )
            return
        }
        let s: DynamicScheme = switch style {
        case .rainbow: SchemeRainbow(sourceColorHct: source, isDark: dark, contrastLevel: 0)
        case .fruitSalad: SchemeFruitSalad(sourceColorHct: source, isDark: dark, contrastLevel: 0)
        case .monochrome: SchemeMonochrome(sourceColorHct: source, isDark: dark, contrastLevel: 0)
        case .fidelity: SchemeFidelity(sourceColorHct: source, isDark: dark, contrastLevel: 0)
        case .content: SchemeContent(sourceColorHct: source, isDark: dark, contrastLevel: 0)
        case .tonalSpot, .neutral, .vibrant, .expressive:
            SchemeTonalSpot(sourceColorHct: source, isDark: dark, contrastLevel: 0)
        }
        self.init(
            primary: color(s.primary),
            onPrimary: color(s.onPrimary),
            primaryContainer: color(s.primaryContainer),
            onPrimaryContainer: color(s.onPrimaryContainer),
            inversePrimary: color(s.inversePrimary),
            secondary: color(s.secondary),
            onSecondary: color(s.onSecondary),
            secondaryContainer: color(s.secondaryContainer),
            onSecondaryContainer: color(s.onSecondaryContainer),
            tertiary: color(s.tertiary),
            onTertiary: color(s.onTertiary),
            tertiaryContainer: color(s.tertiaryContainer),
            onTertiaryContainer: color(s.onTertiaryContainer),
            error: color(s.error),
            onError: color(s.onError),
            errorContainer: color(s.errorContainer),
            onErrorContainer: color(s.onErrorContainer),
            surface: color(s.surface),
            surfaceDim: color(s.surfaceDim),
            surfaceBright: color(s.surfaceBright),
            surfaceContainerLowest: color(s.surfaceContainerLowest),
            surfaceContainerLow: color(s.surfaceContainerLow),
            surfaceContainer: color(s.surfaceContainer),
            surfaceContainerHigh: color(s.surfaceContainerHigh),
            surfaceContainerHighest: color(s.surfaceContainerHighest),
            onSurface: color(s.onSurface),
            onSurfaceVariant: color(s.onSurfaceVariant),
            outline: color(s.outline),
            outlineVariant: color(s.outlineVariant),
            inverseSurface: color(s.inverseSurface),
            inverseOnSurface: color(s.inverseOnSurface)
        )
    }
}

/// Finds seed colors in an image the way Android does for a wallpaper.
public enum SeedColors {
    /// Used when an image has no color fit for a theme (a gray one, say).
    public static let fallback = MaterialColor(hex: 0x4285F4)

    /// The image's best seeds, best first. Never empty.
    ///
    /// - Parameter pixels: opaque `0xAARRGGBB` values. Pass a thumbnail, about
    ///   128 pixels a side: more only makes it slower.
    public static func extract(from pixels: [Int], count: Int = 4) -> [MaterialColor] {
        guard !pixels.isEmpty else { return [fallback] }
        let quantized = QuantizerCelebi().quantize(pixels, 128)
        return Score.score(quantized.colorToCount, desired: count, fallbackColorARGB: fallback.argb)
            .map { MaterialColor(hex: $0 & 0xFFFFFF) }
    }
}
