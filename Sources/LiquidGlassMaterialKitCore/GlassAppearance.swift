import Foundation

/// The look of the glass itself. Lengths are in points.
public struct GlassAppearance: Hashable, Sendable {
    /// How far in from the edge the surface curves.
    public var bevelWidth: Double
    /// How tall the surface is; more bends the backdrop further.
    public var extrusion: Double
    /// How strongly the bevel bends what's behind.
    public var strength: Double
    /// Color fringing at the bevel.
    public var aberration: Double
    /// Softens the backdrop; 0 is sharp.
    public var blurRadius: Double

    public init(
        bevelWidth: Double = 20, extrusion: Double = 6, strength: Double = 100,
        aberration: Double = 32, blurRadius: Double = 2
    ) {
        self.bevelWidth = bevelWidth
        self.extrusion = extrusion
        self.strength = strength
        self.aberration = aberration
        self.blurRadius = blurRadius
    }

    /// The original gives `strength` and `aberration` in physical pixels, so
    /// they mean something different on every screen density. Dividing by this
    /// turns them into points, keeping the look of a 420 dpi Android phone at
    /// any scale factor.
    static let referenceDensity = 2.625

    var strengthInPoints: Double { strength / Self.referenceDensity }
    var aberrationInPoints: Double { aberration / Self.referenceDensity }

    /// Android's radius-to-sigma conversion.
    var blurSigma: Double {
        blurRadius <= 0 ? 0 : 0.57735 * blurRadius + 0.5 / Self.referenceDensity
    }

    /// Glass heights, with the bevel and extrusion tuned by eye for each.
    private static let anchors: [(height: Double, bevel: Double, extrusion: Double)] = [
        (32, 6, 2.5), (40, 8, 3), (56, 12, 4), (96, 20, 6),
    ]

    /// This appearance with its bevel and extrusion sized for glass `height`
    /// tall, so every component's edge takes the same share of it. Pieces that
    /// merge share one appearance: pass the smallest one's height.
    public func sized(for height: Double) -> GlassAppearance {
        let anchors = Self.anchors
        var copy = self
        if height <= anchors[0].height {
            copy.bevelWidth = anchors[0].bevel
            copy.extrusion = anchors[0].extrusion
            return copy
        }
        // Past the last anchor, its slope carries on.
        let upper = anchors.dropFirst().firstIndex { height <= $0.height } ?? anchors.count - 1
        let (a, b) = (anchors[upper - 1], anchors[upper])
        let t = (height - a.height) / (b.height - a.height)
        copy.bevelWidth = lerp(a.bevel, b.bevel, t)
        copy.extrusion = lerp(a.extrusion, b.extrusion, t)
        return copy
    }
}

/// Per-corner radii of a glass rounded rect. Leading and trailing flip in
/// right-to-left layouts. A radius past half the shortest side clamps, so a
/// large value gives a capsule.
public struct GlassCorners: Hashable, Sendable {
    public var topLeading: Double
    public var topTrailing: Double
    public var bottomTrailing: Double
    public var bottomLeading: Double

    public init(topLeading: Double, topTrailing: Double, bottomTrailing: Double, bottomLeading: Double) {
        self.topLeading = topLeading
        self.topTrailing = topTrailing
        self.bottomTrailing = bottomTrailing
        self.bottomLeading = bottomLeading
    }

    public init(_ all: Double) {
        self.init(topLeading: all, topTrailing: all, bottomTrailing: all, bottomLeading: all)
    }

    public init(leading: Double, trailing: Double) {
        self.init(topLeading: leading, topTrailing: trailing, bottomTrailing: trailing, bottomLeading: leading)
    }

    public func interpolated(to other: GlassCorners, _ t: Double) -> GlassCorners {
        GlassCorners(
            topLeading: lerp(topLeading, other.topLeading, t),
            topTrailing: lerp(topTrailing, other.topTrailing, t),
            bottomTrailing: lerp(bottomTrailing, other.bottomTrailing, t),
            bottomLeading: lerp(bottomLeading, other.bottomLeading, t)
        )
    }
}

/// One glass shape as the shader sees it, in the glass scope's coordinates.
public struct GlassShape: Equatable, Sendable {
    public var center: Point
    public var halfSize: Size
    /// Top-left, top-right, bottom-right, bottom-left.
    public var radii: [Double]
    /// Its alpha is the tint's strength; 0 is clear glass.
    public var tint: MaterialColor
    public var mergeRadius: Double

    public struct Point: Hashable, Sendable {
        public var x, y: Double
        public init(x: Double, y: Double) { self.x = x; self.y = y }
    }

    public struct Size: Hashable, Sendable {
        public var width, height: Double
        public init(width: Double, height: Double) { self.width = width; self.height = height }
    }

    public init(center: Point, halfSize: Size, radii: [Double], tint: MaterialColor, mergeRadius: Double) {
        self.center = center
        self.halfSize = halfSize
        self.radii = radii
        self.tint = tint
        self.mergeRadius = mergeRadius
    }
}

/// Shapes that render as one merged surface, with one appearance.
public struct GlassBatch: Equatable, Sendable {
    /// The shader slows down with every shape, so a batch is capped here.
    public static let maxShapes = 8

    public var shapes: [GlassShape]
    public var appearance: GlassAppearance
    /// A solid line around the merged surface: 1 is black, -1 white, 0 none.
    var outline = 0.0

    public init(shapes: [GlassShape], appearance: GlassAppearance) {
        self.shapes = shapes
        self.appearance = appearance
    }
}

/// The system's display settings that glass has to answer to.
public struct GlassLegibility: Equatable, Sendable {
    /// Reduce Transparency: the glass frosts over until hardly anything shows
    /// through, and stops bending what does.
    public var reducesTransparency: Bool
    /// Increase Contrast: stronger tints, and a line around every piece.
    public var increasesContrast: Bool
    /// The theme's surface, for backing glass that has little tint of its own.
    public var surface: MaterialColor

    public init(reducesTransparency: Bool, increasesContrast: Bool, surface: MaterialColor) {
        self.reducesTransparency = reducesTransparency
        self.increasesContrast = increasesContrast
        self.surface = surface
    }

    public func applied(to batch: GlassBatch) -> GlassBatch {
        guard reducesTransparency || increasesContrast else { return batch }
        var batch = batch
        let opacity = reducesTransparency ? 0.94 : 0.85
        for i in batch.shapes.indices where batch.shapes[i].tint.alpha < opacity {
            // Only a faint tint needs the surface behind it. A strong one keeps
            // its own color, which its text was picked to stand out from.
            if batch.shapes[i].tint.alpha < 0.5 {
                batch.shapes[i].tint = batch.shapes[i].tint.composited(over: surface)
            }
            batch.shapes[i].tint.alpha = opacity
        }
        if reducesTransparency {
            batch.appearance.strength = 0
            batch.appearance.aberration = 0
            batch.appearance.blurRadius = max(batch.appearance.blurRadius, 12)
        }
        if increasesContrast {
            let luminance = 0.2126 * surface.red + 0.7152 * surface.green + 0.0722 * surface.blue
            batch.outline = luminance > 0.5 ? 1 : -1
        }
        return batch
    }
}

/// Everything the shader needs for one frame, flattened the way
/// `GlassShader.metal` reads it. Keep the strides in step with it.
public struct GlassUniforms: Equatable, Sendable {
    static let shapeStride = 16
    static let batchStride = 12

    public let shapes: [Float]
    public let batches: [Float]
    /// The furthest the shader samples from any pixel.
    public let maxSampleOffset: Double

    /// - Parameter origin: where the filtered layer's top-left is in the
    ///   scope's coordinates.
    public init(_ batches: [GlassBatch], origin: GlassShape.Point = .init(x: 0, y: 0)) {
        var shapeData: [Float] = []
        var batchData: [Float] = []
        var reach = 0.0
        for batch in batches where !batch.shapes.isEmpty {
            let look = batch.appearance
            var bounds = (minX: Double.infinity, minY: Double.infinity, maxX: -Double.infinity, maxY: -Double.infinity)
            let start = shapeData.count / Self.shapeStride
            let shapes = batch.shapes.prefix(GlassBatch.maxShapes)
            // The merge fillet can bulge past the shapes by up to this much.
            let margin = (shapes.map(\.mergeRadius).max() ?? 0) + 2
            for shape in shapes {
                let x = shape.center.x - origin.x
                let y = shape.center.y - origin.y
                let (w, h) = (max(shape.halfSize.width, 0), max(shape.halfSize.height, 0))
                bounds.minX = min(bounds.minX, x - w - margin)
                bounds.minY = min(bounds.minY, y - h - margin)
                bounds.maxX = max(bounds.maxX, x + w + margin)
                bounds.maxY = max(bounds.maxY, y + h + margin)
                let t = shape.tint
                shapeData += ([x, y, w, h] + shape.radii + [t.red, t.green, t.blue, t.alpha, shape.mergeRadius, 0, 0, 0]).map(Float.init)
            }
            batchData += [
                Double(start), Double(shapes.count),
                bounds.minX, bounds.minY, bounds.maxX, bounds.maxY,
                max(look.bevelWidth, 0.01), look.extrusion,
                look.strengthInPoints, look.aberrationInPoints, look.blurSigma, batch.outline,
            ].map(Float.init)
            reach = max(reach, abs(look.strengthInPoints) + abs(look.aberrationInPoints) + 2 * look.blurSigma)
        }
        self.shapes = shapeData
        self.batches = batchData
        maxSampleOffset = reach.rounded(.up)
    }

    public var isEmpty: Bool { batches.isEmpty }
}
