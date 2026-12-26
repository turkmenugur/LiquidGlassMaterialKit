import LiquidGlassMaterialKitCore
import SwiftUI

/// Glass that renders as one merged surface: give the same group to each piece.
///
/// At most `GlassBatch.maxShapes` (8) pieces merge; any more draw on their own.
public struct GlassGroup: Hashable, Sendable {
    let id = UUID()
    /// How far apart pieces can be and still blob together. Two pieces a gap
    /// apart bridge once this passes about twice the gap.
    public var mergeRadius: Double

    public init(mergeRadius: Double = 24) {
        self.mergeRadius = mergeRadius
    }
}

extension View {
    /// Puts glass behind this view, in the enclosing `GlassScope`'s glass
    /// layer. It refracts the scope's backdrop.
    ///
    /// - Parameters:
    ///   - tint: mixed into the refracted backdrop; its alpha is the strength.
    ///   - group: glass sharing a group blobs together within its merge radius.
    ///   - scale: scales the shape about its center, whatever the layout says.
    ///     At 0 it's gone.
    ///   - appearance: overrides the scope's. A group renders with its first
    ///     piece's, so give every piece the same one.
    ///   - mergeRadius: how far this piece reaches for the rest of its group,
    ///     on top of the group's own radius: the larger one counts.
    public func glass(
        corners: GlassCorners,
        tint: MaterialColor = .clear,
        group: GlassGroup? = nil,
        scale: Double = 1,
        appearance: GlassAppearance? = nil,
        mergeRadius: Double = 0
    ) -> some View {
        modifier(GlassModifier(
            corners: corners, tint: tint, group: group, scale: scale, appearance: appearance, mergeRadius: mergeRadius
        ))
    }

    /// `glass` with the same radius on every corner.
    public func glass(
        cornerRadius: Double,
        tint: MaterialColor = .clear,
        group: GlassGroup? = nil,
        scale: Double = 1,
        appearance: GlassAppearance? = nil,
        mergeRadius: Double = 0
    ) -> some View {
        glass(
            corners: GlassCorners(cornerRadius), tint: tint, group: group, scale: scale,
            appearance: appearance, mergeRadius: mergeRadius
        )
    }

    /// Shrinks every piece of glass in this view about its own center, its
    /// content fading with it: 1 is as laid out, 0 is gone. For bringing whole
    /// components in and out. Nested shrinks multiply.
    public func glassShrink(_ scale: Double) -> some View {
        transformEnvironment(\.glassShrink) { $0 *= max(scale, 0) }
    }
}

extension View {
    /// How strongly the components in this view tint their glass: 1 is solid,
    /// 0 clear. 0.75 by default. Lower lets more of the backdrop through, at
    /// the cost of legibility.
    public func glassTintOpacity(_ opacity: Double) -> some View {
        environment(\.glassTintOpacity, clamp(opacity))
    }
}

extension EnvironmentValues {
    private struct TintOpacityKey: EnvironmentKey {
        static let defaultValue = 0.75
    }

    var glassTintOpacity: Double {
        get { self[TintOpacityKey.self] }
        set { self[TintOpacityKey.self] = newValue }
    }

    private struct ShrinkKey: EnvironmentKey {
        static let defaultValue = 1.0
    }

    var glassShrink: Double {
        get { self[ShrinkKey.self] }
        set { self[ShrinkKey.self] = newValue }
    }
}

private struct GlassModifier: ViewModifier {
    let corners: GlassCorners
    let tint: MaterialColor
    let group: GlassGroup?
    let scale: Double
    let appearance: GlassAppearance?
    let mergeRadius: Double
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.glassShrink) private var shrink

    func body(content: Content) -> some View {
        let c = corners
        let radii = layoutDirection == .rightToLeft
            ? [c.topTrailing, c.topLeading, c.bottomLeading, c.bottomTrailing]
            : [c.topLeading, c.topTrailing, c.bottomTrailing, c.bottomLeading]
        content
            .scaleEffect(shrink)
            .opacity(min(shrink, 1))
            .transformAnchorPreference(key: GlassPiecesKey.self, value: .bounds) { pieces, anchor in
                pieces.append(GlassPiece(
                    bounds: anchor, radii: radii, tint: tint, group: group, scale: scale * shrink,
                    appearance: appearance, mergeRadius: mergeRadius
                ))
            }
    }
}

/// One piece of glass on its way up to its scope.
struct GlassPiece {
    let bounds: Anchor<CGRect>
    let radii: [Double]
    let tint: MaterialColor
    let group: GlassGroup?
    let scale: Double
    let appearance: GlassAppearance?
    let mergeRadius: Double
}

struct GlassPiecesKey: PreferenceKey {
    static var defaultValue: [GlassPiece] { [] }

    static func reduce(value: inout [GlassPiece], nextValue: () -> [GlassPiece]) {
        value += nextValue()
    }
}

extension GlassBatch {
    /// Resolves pieces into batches, in the order they were declared: each
    /// group is one batch, and each lone piece a batch of its own.
    @MainActor
    static func batches(_ pieces: [GlassPiece], in proxy: GeometryProxy, appearance: GlassAppearance) -> [GlassBatch] {
        var batches: [GlassBatch] = []
        var indices: [UUID: Int] = [:]
        for piece in pieces where piece.scale > 0 {
            let bounds = proxy[piece.bounds]
            let shape = GlassShape(
                center: .init(x: bounds.midX, y: bounds.midY),
                halfSize: .init(width: bounds.width / 2 * piece.scale, height: bounds.height / 2 * piece.scale),
                radii: piece.radii.map { $0 * piece.scale },
                tint: piece.tint,
                mergeRadius: max(piece.mergeRadius, piece.group?.mergeRadius ?? 0)
            )
            if let group = piece.group, let i = indices[group.id], batches[i].shapes.count < maxShapes {
                batches[i].shapes.append(shape)
            } else {
                if let group = piece.group, indices[group.id] == nil { indices[group.id] = batches.count }
                batches.append(GlassBatch(shapes: [shape], appearance: piece.appearance ?? appearance))
            }
        }
        return batches
    }
}
