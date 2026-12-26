import Foundation

/// One style of the type scale. Sizes are in points at the default text size.
public struct MaterialTextStyle: Hashable, Sendable {
    public enum Family: Hashable, Sendable {
        /// Google Sans Flex, a variable font.
        case googleSansFlex
        /// IBM Plex Mono, in regular (400), light (300) and extra light (200).
        case plexMono
    }

    public var family: Family
    public var size: Double
    public var lineHeight: Double
    public var tracking: Double
    /// 100 to 900 (the variable family takes anything from 1 to 1000).
    public var weight: Double

    public init(family: Family = .googleSansFlex, size: Double, lineHeight: Double, tracking: Double = 0, weight: Double) {
        self.family = family
        self.size = size
        self.lineHeight = lineHeight
        self.tracking = tracking
        self.weight = weight
    }

    /// Display text gets the tighter large-size cuts, small labels the open ones.
    public var opticalSize: Double { clamp(size, 6, 144) }

    public func weight(_ weight: Double) -> MaterialTextStyle {
        var copy = self
        copy.weight = weight
        return copy
    }
}

/// Material 3's type scale, baseline and emphasized, set in Google Sans Flex.
/// Tokens from androidx `TypeScaleTokens` 41.1.19.
public struct MaterialTypography: Hashable, Sendable {
    public var displayLarge = MaterialTextStyle(size: 57, lineHeight: 64, tracking: -0.25, weight: 400)
    public var displayMedium = MaterialTextStyle(size: 45, lineHeight: 52, tracking: 0, weight: 400)
    public var displaySmall = MaterialTextStyle(size: 36, lineHeight: 44, tracking: 0, weight: 400)
    public var headlineLarge = MaterialTextStyle(size: 32, lineHeight: 40, tracking: 0, weight: 400)
    public var headlineMedium = MaterialTextStyle(size: 28, lineHeight: 36, tracking: 0, weight: 400)
    public var headlineSmall = MaterialTextStyle(size: 24, lineHeight: 32, tracking: 0, weight: 400)
    public var titleLarge = MaterialTextStyle(size: 22, lineHeight: 28, tracking: 0, weight: 400)
    public var titleMedium = MaterialTextStyle(size: 16, lineHeight: 24, tracking: 0.15, weight: 500)
    public var titleSmall = MaterialTextStyle(size: 14, lineHeight: 20, tracking: 0.1, weight: 500)
    public var bodyLarge = MaterialTextStyle(size: 16, lineHeight: 24, tracking: 0.5, weight: 400)
    public var bodyMedium = MaterialTextStyle(size: 14, lineHeight: 20, tracking: 0.25, weight: 400)
    public var bodySmall = MaterialTextStyle(size: 12, lineHeight: 16, tracking: 0.4, weight: 400)
    public var labelLarge = MaterialTextStyle(size: 14, lineHeight: 20, tracking: 0.1, weight: 500)
    public var labelMedium = MaterialTextStyle(size: 12, lineHeight: 16, tracking: 0.5, weight: 500)
    /// The original's one change to the scale: monospace captions.
    public var labelSmall = MaterialTextStyle(family: .plexMono, size: 12, lineHeight: 20, weight: 400)

    public var displayLargeEmphasized = MaterialTextStyle(size: 57, lineHeight: 64, tracking: -0.25, weight: 500)
    public var displayMediumEmphasized = MaterialTextStyle(size: 45, lineHeight: 52, tracking: 0, weight: 500)
    public var displaySmallEmphasized = MaterialTextStyle(size: 36, lineHeight: 44, tracking: 0, weight: 500)
    public var headlineLargeEmphasized = MaterialTextStyle(size: 32, lineHeight: 40, tracking: 0, weight: 500)
    public var headlineMediumEmphasized = MaterialTextStyle(size: 28, lineHeight: 36, tracking: 0, weight: 500)
    public var headlineSmallEmphasized = MaterialTextStyle(size: 24, lineHeight: 32, tracking: 0, weight: 500)
    public var titleLargeEmphasized = MaterialTextStyle(size: 22, lineHeight: 28, tracking: 0, weight: 500)
    public var titleMediumEmphasized = MaterialTextStyle(size: 16, lineHeight: 24, tracking: 0.15, weight: 700)
    public var titleSmallEmphasized = MaterialTextStyle(size: 14, lineHeight: 20, tracking: 0.1, weight: 700)
    public var bodyLargeEmphasized = MaterialTextStyle(size: 16, lineHeight: 24, tracking: 0.5, weight: 500)
    public var bodyMediumEmphasized = MaterialTextStyle(size: 14, lineHeight: 20, tracking: 0.25, weight: 500)
    public var bodySmallEmphasized = MaterialTextStyle(size: 12, lineHeight: 16, tracking: 0.4, weight: 500)
    public var labelLargeEmphasized = MaterialTextStyle(size: 14, lineHeight: 20, tracking: 0.1, weight: 700)
    public var labelMediumEmphasized = MaterialTextStyle(size: 12, lineHeight: 16, tracking: 0.5, weight: 700)
    public var labelSmallEmphasized = MaterialTextStyle(size: 11, lineHeight: 16, tracking: 0.5, weight: 700)

    public init() {}
}

/// Material 3's corner radius scale.
public enum MaterialShapes {
    public static let extraSmall = 4.0
    public static let small = 8.0
    public static let medium = 12.0
    public static let large = 16.0
    public static let largeIncreased = 20.0
    public static let extraLarge = 28.0
    public static let extraLargeIncreased = 32.0
    public static let extraExtraLarge = 48.0
}
