import Foundation

@inlinable public func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }

@inlinable public func clamp(_ x: Double, _ lo: Double = 0, _ hi: Double = 1) -> Double { min(max(x, lo), hi) }

/// The press geometry every glass piece shares: it squishes into one even,
/// small-cornered rect and scales up a little, uniformly.
public enum PressShape {
    /// How much a fully pressed piece scales up.
    public static let scale = 1.12

    /// How far a side `length` long grows when fully pressed.
    public static func growth(_ length: Double) -> Double { length * (scale - 1) }

    /// How much bigger a piece is at `press` (0 at rest, 1 pressed).
    public static func scale(at press: Double) -> Double { 1 + max(press, 0) * (scale - 1) }

    private static let steps: [(height: Double, corner: Double)] = [
        (32, 8), (40, 12), (56, 16), (64, 16), (96, 20), (136, 24),
    ]

    /// The corner a piece `height` tall presses into.
    public static func corner(height: Double) -> Double {
        interpolate(steps.map { ($0.height, $0.corner) }, at: height)
    }

    static func interpolate(_ points: [(x: Double, y: Double)], at x: Double) -> Double {
        guard let first = points.first, let last = points.last else { return 0 }
        if x <= first.x { return first.y }
        for (a, b) in zip(points, points.dropFirst()) where x <= b.x {
            return lerp(a.y, b.y, (x - a.x) / (b.x - a.x))
        }
        return last.y
    }
}

/// How presses trade space between pieces lined up along one axis.
///
/// A pressed piece grows by its press; each neighbor gives up its share of
/// that with the press's lagging shove, and until the shove catches up the
/// growth eats into the gap between them. The total never changes.
public struct PressTrade: Equatable, Sendable {
    /// Each piece's change in length.
    public let sizes: [Double]
    /// Each gap's change; gap `k` is between pieces `k` and `k + 1`.
    public let gaps: [Double]

    init(sizes: [Double], gaps: [Double]) {
        self.sizes = sizes
        self.gaps = gaps
    }

    public init(press: [Double], shove: [Double], growth: [Double]) {
        let n = press.count
        // Clamped: only presses take space. Shoves aren't: their dip below 0
        // on release is the neighbors bouncing back past their size.
        let p = press.map { max($0, 0) }
        let share = (0..<n).map { i -> Double in
            let neighbors = (i > 0 ? 1 : 0) + (i < n - 1 ? 1 : 0)
            return neighbors == 0 ? 0 : growth[i] / Double(neighbors)
        }
        sizes = (0..<n).map { i in
            var size = p[i] * growth[i]
            if i > 0 { size -= shove[i - 1] * share[i - 1] }
            if i < n - 1 { size -= shove[i + 1] * share[i + 1] }
            return size
        }
        // How far each piece's growth is ahead of its neighbors giving way.
        let lead = (0..<n).map { i -> Double in (p[i] - shove[i]) * share[i] }
        gaps = zip(lead, lead.dropFirst()).map { a, b -> Double in -(a + b) }
    }
}

/// The sub-phases of one piece's trip out of (and back into) the glass, all
/// read off a single spring, `expansion`, from 0 (tucked) to 1 (out).
public struct TravelPhases: Equatable, Sendable {
    public static let shrinkDelay = 0.35
    public static let widenDelay = 0.6
    public static let contentFadeEnd = 0.2

    /// The shape's scale: full size for the first 35% of the way in.
    public let scale: Double
    /// From a circle (0) to its full width (1), over the last 40% out.
    public let widen: Double
    /// The content's opacity: gone in the first 20% of the way in.
    public let contentOpacity: Double
    /// The merge bell, `4t(1 - t)`: 0 at both ends.
    public let merge: Double

    public init(expansion: Double) {
        let collapse = 1 - expansion
        scale = 1 - clamp((collapse - Self.shrinkDelay) / (1 - Self.shrinkDelay))
        widen = clamp((expansion - Self.widenDelay) / (1 - Self.widenDelay))
        contentOpacity = clamp(1 - collapse / Self.contentFadeEnd)
        merge = clamp(4 * expansion * collapse)
    }
}
