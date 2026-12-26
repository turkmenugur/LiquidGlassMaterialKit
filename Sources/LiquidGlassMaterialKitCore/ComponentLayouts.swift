import Foundation

// Where each component's pieces are, as plain functions of its springs'
// values. The views only draw these.

/// The glass buttons' sizes, shared by the split button, button group and icon
/// button: Material 3 Expressive's, with softer inner corners.
public enum GlassButtonSize: CaseIterable, Hashable, Sendable {
    case extraSmall, small, medium, large, extraLarge

    public var height: Double { pick(32, 40, 56, 96, 136) }
    public var leadingPadding: Double { pick(12, 16, 24, 48, 64) }
    /// Between the leading side's label and the seam.
    public var seamPadding: Double { pick(10, 12, 24, 48, 64) }
    public var trailingPadding: Double { pick(13, 13, 15, 29, 43) }
    public var leadingIconSize: Double { pick(20, 20, 24, 32, 40) }
    public var trailingIconSize: Double { pick(22, 22, 26, 38, 50) }
    public var iconLabelSpacing: Double { pick(4, 8, 8, 12, 16) }
    public var innerCorner: Double { pick(6, 6, 8, 12, 16) }
    public var iconButtonIconSize: Double { pick(20, 24, 24, 32, 40) }

    public func iconButtonWidth(_ width: GlassIconButtonWidth) -> Double {
        switch width {
        case .narrow: pick(28, 32, 48, 64, 104)
        case .regular: height
        case .wide: pick(40, 52, 72, 128, 184)
        }
    }

    private func pick(_ xs: Double, _ s: Double, _ m: Double, _ l: Double, _ xl: Double) -> Double {
        switch self {
        case .extraSmall: xs
        case .small: s
        case .medium: m
        case .large: l
        case .extraLarge: xl
        }
    }
}

/// A circle at `regular`, a pill either side of it.
public enum GlassIconButtonWidth: CaseIterable, Hashable, Sendable {
    case narrow, regular, wide
}

/// A FAB's closed size.
public enum GlassFabSize: CaseIterable, Hashable, Sendable {
    case baseline, medium, large

    public var containerSize: Double {
        switch self { case .baseline: 56; case .medium: 80; case .large: 96 }
    }

    public var corner: Double {
        switch self { case .baseline: 16; case .medium: 20; case .large: 28 }
    }

    public var iconSize: Double {
        switch self { case .baseline: 24; case .medium: 28; case .large: 36 }
    }
}

/// Frames for a component's pieces. `size` is what it takes up in layout;
/// overshoot and presses may draw outside it.
public struct PieceFrames: Equatable, Sendable {
    public var frames: [CGRect]
    public var size: CGSize

    public init(frames: [CGRect], size: CGSize) {
        self.frames = frames
        self.size = size
    }
}

public enum SplitButtonLayout {
    /// - Parameters:
    ///   - natural: the two sides' resting widths.
    ///   - collapse: 0 is the split button, 1 only the trailing side, at
    ///     `collapsedWidth`.
    public static func frames(
        natural: (leading: Double, trailing: Double), height: Double, gap: Double,
        press: [Double], shove: [Double],
        collapse k: Double = 0, collapsedWidth: Double = 0
    ) -> PieceFrames {
        let trailingRest = lerp(natural.trailing, collapsedWidth, k)
        let trade = PressTrade(
            press: press, shove: shove,
            growth: [PressShape.growth(natural.leading), PressShape.growth(trailingRest)]
        )
        let widths = [max(natural.leading + trade.sizes[0], 0), max(trailingRest + trade.sizes[1], 0)]
        let slot = widths[0] * (1 - k)
        let gapSlot = gap * (1 - k)
        let xs = [slot - widths[0], slot + gapSlot + trade.gaps[0]]
        let frames = (0..<2).map { i -> CGRect in
            let h = height * PressShape.scale(at: press[i])
            return CGRect(x: xs[i], y: (height - h) / 2, width: widths[i], height: h)
        }
        return PieceFrames(
            frames: frames,
            size: CGSize(width: natural.leading * (1 - k) + gapSlot + trailingRest, height: height)
        )
    }
}

public enum ButtonGroupLayout {
    /// - Parameter fill: a width to share equally, if wider than the content.
    public static func frames(
        natural: [Double], fill: Double?, height: Double, gap: Double, press: [Double]
    ) -> PieceFrames {
        let count = natural.count
        guard count > 0 else { return PieceFrames(frames: [], size: CGSize(width: 0, height: height)) }
        let spacing = gap * Double(count - 1)
        var base = natural
        if let fill, fill - spacing > natural.reduce(0, +) {
            base = natural.map { max((fill - spacing) / Double(count), $0) }
        }
        // The neighbors give way at once here, so the group's gaps never
        // change: the shove is the press itself.
        let clamped = press.map { max($0, 0) }
        let trade = PressTrade(press: clamped, shove: clamped, growth: base.map { count > 1 ? PressShape.growth($0) : 0 })
        var x = 0.0
        let frames = (0..<count).map { i -> CGRect in
            let width = max(base[i] + trade.sizes[i], 0)
            let h = height * PressShape.scale(at: press[i])
            defer { x += width + gap }
            return CGRect(x: x, y: (height - h) / 2, width: width, height: h)
        }
        return PieceFrames(frames: frames, size: CGSize(width: base.reduce(0, +) + spacing, height: height))
    }
}

public enum MediaControlsLayout {
    public static let height = 96.0
    public static let sideWidth = 64.0
    public static let playWidth = 128.0
    public static let spacing = 8.0

    /// Replay, play, forward. The width follows the side buttons as they
    /// travel, so a centered parent keeps the row centered.
    public static func frames(expansion: Double, press: [Double], shove: [Double]) -> PieceFrames {
        let trade = PressTrade(
            press: press, shove: shove,
            growth: [PressShape.growth(sideWidth), PressShape.growth(playWidth), PressShape.growth(sideWidth)]
        )
        let widths = zip([sideWidth, playWidth, sideWidth], trade.sizes).map { max($0 + $1, 0) }
        // Out (1): replay, gap, play, gap, forward. Tucked (0): each side just
        // inside play's edge. The bounce carries it past 1.
        let e = max(expansion, 0)
        let playX = e * (widths[0] + spacing + trade.gaps[0])
        let forwardX = playX + widths[1] - widths[2] + e * (widths[2] + spacing + trade.gaps[1])
        let xs = [0, playX, forwardX]
        let frames = (0..<3).map { i -> CGRect in
            let h = height * PressShape.scale(at: press[i])
            return CGRect(x: xs[i], y: (height - h) / 2, width: widths[i], height: h)
        }
        let width = max(playX + widths[1], forwardX + widths[2])
        return PieceFrames(frames: frames, size: CGSize(width: width, height: height))
    }
}

public enum ToolbarLayout {
    public static let minHeight = 80.0
    public static let pillHeight = 64.0
    public static let pillPadding = 4.0
    public static let itemHeight = 56.0
    public static let itemWidth = 48.0
    public static let selectedItemWidth = 72.0
    public static let fabGap = 8.0

    /// The FAB, then the pill.
    ///
    /// - Parameter recenter: whether the width follows the FAB's slide.
    public static func frames(
        pillWidth: Double, fab: Double, expansion e: Double, press: Double, shove: Double, recenter: Bool
    ) -> PieceFrames {
        let height = max(minHeight, fab)
        let halfGrowth = PressShape.growth(fab) / 2
        let p = max(press, 0)
        let pill = CGRect(
            x: 0, y: (height - pillHeight) / 2,
            width: max(pillWidth - shove * halfGrowth, 0), height: pillHeight
        )
        let restRight = pillWidth + e * (fabGap + fab)
        let side = fab + 2 * p * halfGrowth
        let fabFrame = CGRect(x: restRight - fab - p * halfGrowth, y: (height - side) / 2, width: side, height: side)
        let width = recenter ? max(restRight, pillWidth) : pillWidth + fabGap + fab
        return PieceFrames(frames: [fabFrame, pill], size: CGSize(width: width, height: height))
    }

    /// Each item's frame in the pill's row, from its (animated) width.
    public static func itemFrames(widths: [Double]) -> [CGRect] {
        var x = 0.0
        return widths.map { width in
            defer { x += width }
            return CGRect(x: x, y: 0, width: width, height: itemHeight)
        }
    }

    /// The item under `x`. Off either end it keeps `current`.
    public static func item(at x: Double, in frames: [CGRect], current: Int?) -> Int? {
        frames.firstIndex { x >= $0.minX && x < $0.maxX } ?? current
    }
}

public enum FabMenuLayout {
    public static let closeSize = 56.0
    public static let closeIconSize = 20.0
    public static let itemHeight = 56.0
    public static let closeGap = 8.0
    public static let itemGap = 4.0
    public static let maxItems = 6

    public struct Input: Equatable, Sendable {
        /// Each item's resting width, bottom to top.
        public var naturalWidths: [Double]
        public var fab: Double
        /// 0 is the FAB, 1 the close button.
        public var checked: Double
        public var expansions: [Double]
        /// Piece 0 is the FAB, piece `j` item `j - 1`.
        public var press: [Double]
        public var shove: [Double]
        /// Whether the menu is open, so presses reach the pieces next door.
        public var linked: Bool

        public init(
            naturalWidths: [Double], fab: Double, checked: Double, expansions: [Double],
            press: [Double], shove: [Double], linked: Bool
        ) {
            self.naturalWidths = naturalWidths
            self.fab = fab
            self.checked = checked
            self.expansions = expansions
            self.press = press
            self.shove = shove
            self.linked = linked
        }
    }

    /// The items bottom to top, then the FAB. Everything lines up on the
    /// trailing edge, and the size is the fully expanded stack's, so nothing
    /// around the menu moves.
    public static func frames(_ input: Input) -> PieceFrames {
        let count = input.naturalWidths.count
        let restSide = lerp(input.fab, closeSize, clamp(input.checked))
        let trade: PressTrade
        if input.linked {
            trade = PressTrade(
                press: input.press, shove: input.shove,
                growth: [PressShape.growth(restSide)] + Array(repeating: PressShape.growth(itemHeight), count: count)
            )
        } else {
            // Closed, the FAB just grows; nothing touches the tucked items.
            trade = PressTrade(sizes: [max(input.press[0], 0) * PressShape.growth(restSide)] + Array(repeating: 0, count: count),
                               gaps: Array(repeating: 0, count: count))
        }

        let widths = input.naturalWidths.map { max($0, itemHeight) }
        let width = max(input.fab, widths.max() ?? 0)
        let stack = count == 0 ? 0 : closeGap + itemHeight + Double(count - 1) * (itemHeight + itemGap)

        // Bottom and trailing edges stay put; presses grow up and leading.
        let side = max(lerp(input.fab, closeSize, input.checked), 0)
        let fabWidth = side * PressShape.scale(at: input.press[0])
        let fabFrame = CGRect(
            x: width - fabWidth, y: stack - trade.sizes[0],
            width: fabWidth, height: max(side + trade.sizes[0], 0)
        )

        var floor = stack - trade.sizes[0] - closeGap - (trade.gaps.first ?? 0)
        var frames: [CGRect] = []
        for i in 0..<count {
            let height = max(itemHeight + trade.sizes[i + 1], 0)
            let restTop = floor - height
            floor = restTop - itemGap - (i + 1 < trade.gaps.count ? trade.gaps[i + 1] : 0)
            // From behind the close button (0) to its slot (1), and past it.
            let e = max(input.expansions[i], 0)
            let top = lerp(stack, restTop, e)
            // Travels as a circle, then unrolls. The bounce never makes it
            // wider than its content.
            let w = lerp(itemHeight, widths[i], TravelPhases(expansion: input.expansions[i]).widen)
                * PressShape.scale(at: input.press[i + 1])
            frames.append(CGRect(x: width - w, y: top, width: w, height: height))
        }
        return PieceFrames(frames: frames + [fabFrame], size: CGSize(width: width, height: stack + input.fab))
    }

    /// The item under `point`, or nil. The current one is checked first, gaps
    /// included: a pressed item grows into its gaps, and plain hit-testing
    /// would hand the press back and forth.
    public static func item(at point: CGPoint, in items: [CGRect], current: Int?) -> Int? {
        if let current, items.indices.contains(current),
           items[current].insetBy(dx: 0, dy: -itemGap).contains(point) {
            return current
        }
        return items.firstIndex { $0.contains(point) }
    }
}

public enum RadialMenuLayout {
    public static let itemSize = 56.0
    public static let iconSize = 24.0
    public static let anchorSize = 44.0
    public static let radius = 88.0
    public static let angleStep = 42.0
    /// How far the fan turns toward the middle at either side edge.
    public static let edgeTilt = 55.0
    public static let edgeMargin = 12.0
    public static let selectRadius = 40.0
    public static let releaseRadius = 58.0
    public static let selectedScale = 1.2
    public static let shoveAngle = 6.0
    public static let shoveSquish = 0.1
    public static let maxItems = 6

    /// Where the items come to rest around a press.
    public struct Fan: Equatable, Sendable {
        public var anchor: CGPoint
        /// What the arc turns around: the anchor, shifted off the side edges.
        public var center: CGPoint
        /// Which way the items' order runs around it.
        public var direction: Double
        public var rests: [CGPoint]

        public init(anchor: CGPoint, center: CGPoint, direction: Double, rests: [CGPoint]) {
            self.anchor = anchor
            self.center = center
            self.direction = direction
            self.rests = rests
        }
    }

    /// Fans `count` items above `anchor`, turned inward near the sides, or
    /// below it where there's no room above. Left to right either way.
    public static func fan(count: Int, anchor: CGPoint, width: Double, topLimit: Double = 0) -> Fan {
        guard count > 0, width > 0 else { return Fan(anchor: anchor, center: anchor, direction: 1, rests: []) }
        let tilt = (0.5 - clamp(anchor.x / width)) * 2 * edgeTilt
        let up = anchor.y - (radius + itemSize / 2 + edgeMargin) >= topLimit
        let middle = up ? -90 + tilt : 90 - tilt
        let direction: Double = up ? 1 : -1
        let centers = (0..<count).map { i -> CGPoint in
            let degrees = middle + direction * (Double(i) - Double(count - 1) / 2) * angleStep
            let radians = degrees * .pi / 180
            return CGPoint(x: anchor.x + cos(radians) * radius, y: anchor.y + sin(radians) * radius)
        }
        let minX = edgeMargin + itemSize / 2
        let left = centers.map(\.x).min() ?? 0
        let right = centers.map(\.x).max() ?? 0
        let shift = left < minX ? minX - left : right > width - minX ? width - minX - right : 0
        return Fan(
            anchor: anchor, center: CGPoint(x: anchor.x + shift, y: anchor.y), direction: direction,
            rests: centers.map { CGPoint(x: $0.x + shift, y: $0.y) }
        )
    }

    /// The item a finger at `point` selects. The selected one holds on until
    /// the finger is well clear or closer to another.
    public static func selection(at point: CGPoint, rests: [CGPoint], current: Int?) -> Int? {
        func distance(_ i: Int) -> Double { hypot(point.x - rests[i].x, point.y - rests[i].y) }
        var selected = current
        if let held = selected, !rests.indices.contains(held) || distance(held) > releaseRadius { selected = nil }
        guard let nearest = rests.indices.min(by: { distance($0) < distance($1) }),
              distance(nearest) < selectRadius else { return selected }
        if let held = selected, distance(nearest) >= distance(held) { return held }
        return nearest
    }

    public struct Item: Equatable, Sendable {
        public var center: CGPoint
        public var size: Double
        public var scale: Double
        public var corner: Double
        public var contentOpacity: Double
        /// Times the travel merge radius.
        public var merge: Double
    }

    /// One item, from its springs and its neighbors' shoves.
    public static func item(
        _ index: Int, fan: Fan, expansion: Double, dismissal: Double, selection: Double, shoves: [Double]
    ) -> Item {
        // Turned away from the selected neighbors along the arc, and squished:
        // the next one over fully, the one after by half. Shoves aren't
        // clamped: their dip below 0 is the bounce back.
        var turn = 0.0
        var squish = 0.0
        for (k, value) in shoves.enumerated() {
            let apart = index - k
            let falloff: Double = abs(apart) == 1 ? 1 : abs(apart) == 2 ? 0.5 : 0
            guard falloff > 0 else { continue }
            turn += (apart > 0 ? 1 : -1) * value * falloff
            squish += value * falloff
        }
        let angle = fan.direction * turn * shoveAngle * .pi / 180
        let rest = fan.rests[index]
        let (dx, dy) = (rest.x - fan.center.x, rest.y - fan.center.y)
        let turned = CGPoint(
            x: fan.center.x + dx * cos(angle) - dy * sin(angle),
            y: fan.center.y + dx * sin(angle) + dy * cos(angle)
        )

        let phases = TravelPhases(expansion: expansion)
        let dismiss = clamp(dismissal)
        // The bounce may overshoot the growth a little; never below rest size.
        let size = itemSize * lerp(1, selectedScale, max(selection, 0)) * clamp(1 - shoveSquish * squish, 0.5, 1.2)
        return Item(
            center: CGPoint(x: lerp(fan.anchor.x, turned.x, expansion), y: lerp(fan.anchor.y, turned.y, expansion)),
            size: size,
            scale: phases.scale * (1 - dismiss),
            corner: lerp(size / 2, PressShape.corner(height: size), clamp(selection)),
            contentOpacity: phases.contentOpacity * clamp(1 - dismiss / 0.6),
            // The reach goes with the size: a shape shrunk to nothing would
            // still bulk up the blob by it.
            merge: phases.merge * (1 - dismiss)
        )
    }
}

public enum SliderLayout {
    public static let handleWidth = 4.0
    public static let gap = 6.0
    /// The tracks' corners on either side of the handle.
    public static let innerCorner = 6.0
    /// How far the handle stands out past the tracks, above and below.
    public static let overhang = 6.0

    /// The filled track, the handle, and the rest of the track. The handle
    /// stays inside the ends, so a track is gone at its own end of the range.
    public static func frames(width: Double, height: Double, fraction: Double, press: Double) -> PieceFrames {
        let x = position(of: fraction, width: width)
        let total = height + 2 * overhang
        let handle = handleWidth * (1 - 0.5 * clamp(press))
        let reach = handleWidth / 2 + gap
        let filled = max(x - reach, 0)
        let rest = min(x + reach, width)
        return PieceFrames(
            frames: [
                CGRect(x: 0, y: overhang, width: filled, height: height),
                CGRect(x: x - handle / 2, y: 0, width: handle, height: total),
                CGRect(x: rest, y: overhang, width: max(width - rest, 0), height: height),
            ],
            size: CGSize(width: width, height: total)
        )
    }

    /// The handle's center.
    public static func position(of fraction: Double, width: Double) -> Double {
        lerp(handleWidth / 2, max(width - handleWidth / 2, handleWidth / 2), clamp(fraction))
    }

    /// The fraction that puts the handle's center at `x`.
    public static func fraction(at x: Double, width: Double) -> Double {
        width > handleWidth ? clamp((x - handleWidth / 2) / (width - handleWidth)) : 0
    }
}
