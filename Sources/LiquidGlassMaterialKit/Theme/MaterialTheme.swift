import LiquidGlassMaterialKitCore
import SwiftUI

extension MaterialColor {
    public var color: Color { Color(.sRGB, red: red, green: green, blue: blue, opacity: alpha) }

    /// From any SwiftUI color, as it looks in `environment`.
    public init(_ color: Color, in environment: EnvironmentValues) {
        let c = color.resolve(in: environment)
        self.init(
            red: clamp(Double(c.red)), green: clamp(Double(c.green)),
            blue: clamp(Double(c.blue)), alpha: Double(c.opacity)
        )
    }
}

extension EnvironmentValues {
    private struct ColorsKey: EnvironmentKey {
        static let defaultValue = MaterialColorScheme(seed: MaterialColor(hex: 0x4CAF50), dark: false)
    }

    private struct TypographyKey: EnvironmentKey {
        static let defaultValue = MaterialTypography()
    }

    private struct MotionKey: EnvironmentKey {
        static let defaultValue = MotionScheme.expressive
    }

    /// The current color roles. While the theme changes, these are the colors
    /// on the way.
    public var materialColors: MaterialColorScheme {
        get { self[ColorsKey.self] }
        set { self[ColorsKey.self] = newValue }
    }

    public var materialTypography: MaterialTypography {
        get { self[TypographyKey.self] }
        set { self[TypographyKey.self] = newValue }
    }

    public var materialMotion: MotionScheme {
        get { self[MotionKey.self] }
        set { self[MotionKey.self] = newValue }
    }
}

extension View {
    /// Applies a Material 3 theme built from one seed color.
    ///
    /// Read it back with `@Environment(\.materialColors)`,
    /// `\.materialTypography` and `\.materialMotion`. Changing the seed, the
    /// style or `dark` springs every color role to its new value, so tints
    /// fade between palettes instead of snapping.
    public func materialTheme(
        seed: MaterialColor,
        style: PaletteStyle = .tonalSpot,
        dark: Bool,
        motion: MotionScheme = .expressive,
        typography: MaterialTypography = MaterialTypography()
    ) -> some View {
        modifier(MaterialThemeModifier(
            source: SchemeSource(seed: seed, style: style, dark: dark), motion: motion, typography: typography
        ))
    }
}

struct SchemeSource: Hashable {
    var seed: MaterialColor
    var style: PaletteStyle
    var dark: Bool

    @MainActor private static var cache: [SchemeSource: MaterialColorScheme] = [:]

    /// Solving a scheme takes a while; stepping back to one shouldn't.
    @MainActor var scheme: MaterialColorScheme {
        if let known = Self.cache[self] { return known }
        let scheme = MaterialColorScheme(seed: seed, style: style, dark: dark)
        if Self.cache.count > 32 { Self.cache.removeAll() }
        Self.cache[self] = scheme
        return scheme
    }
}

private struct MaterialThemeModifier: ViewModifier {
    let source: SchemeSource
    let motion: MotionScheme
    let typography: MaterialTypography
    @State private var animator: SchemeAnimator

    init(source: SchemeSource, motion: MotionScheme, typography: MaterialTypography) {
        self.source = source
        self.motion = motion
        self.typography = typography
        _animator = State(initialValue: SchemeAnimator(source.scheme))
    }

    func body(content: Content) -> some View {
        let colors = animator.current
        content
            .environment(\.materialColors, colors)
            .environment(\.materialTypography, typography)
            .environment(\.materialMotion, motion)
            .environment(\.colorScheme, source.dark ? .dark : .light)
            .foregroundStyle(colors.onSurface.color)
            .tint(colors.primary.color)
            .onChange(of: source) { _, source in animator.animate(to: source.scheme) }
    }
}

@MainActor
@Observable
private final class SchemeAnimator {
    private var from: MaterialColorScheme
    private var to: MaterialColorScheme
    @ObservationIgnored private let progress = SpringValue(1)

    init(_ scheme: MaterialColorScheme) {
        from = scheme
        to = scheme
    }

    var current: MaterialColorScheme { from.interpolated(to: to, progress.value) }

    func animate(to scheme: MaterialColorScheme) {
        guard scheme != to else { return }
        from = current
        to = scheme
        progress.snap(to: 0)
        // Material Kolor's: Compose's default spring.
        progress.animate(to: 1, SpringSpec(dampingRatio: 1, stiffness: SpringSpec.stiffnessMedium, threshold: 0.001))
    }
}
