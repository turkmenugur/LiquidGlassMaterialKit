import LiquidGlassMaterialKitCore
import SwiftUI

/// One of a FAB menu's actions.
public struct GlassFabMenuItem {
    let title: String
    let icon: GlassIcon
    let action: () -> Void

    public init(_ title: String, icon: GlassIcon, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.action = action
    }
}

public struct GlassFabMenuColors: Hashable, Sendable {
    public var fabContainer: MaterialColor
    public var fabContent: MaterialColor
    public var closeContainer: MaterialColor
    public var closeContent: MaterialColor
    public var itemContainer: MaterialColor
    public var itemContent: MaterialColor

    public init(
        fabContainer: MaterialColor, fabContent: MaterialColor,
        closeContainer: MaterialColor, closeContent: MaterialColor,
        itemContainer: MaterialColor, itemContent: MaterialColor
    ) {
        self.fabContainer = fabContainer
        self.fabContent = fabContent
        self.closeContainer = closeContainer
        self.closeContent = closeContent
        self.itemContainer = itemContainer
        self.itemContent = itemContent
    }

    private init(_ container: MaterialColor, _ onContainer: MaterialColor, _ accent: MaterialColor, _ onAccent: MaterialColor) {
        self.init(
            fabContainer: container, fabContent: onContainer, closeContainer: accent, closeContent: onAccent,
            itemContainer: container, itemContent: onContainer
        )
    }

    public static func primary(_ s: MaterialColorScheme) -> Self {
        Self(s.primaryContainer, s.onPrimaryContainer, s.primary, s.onPrimary)
    }

    public static func secondary(_ s: MaterialColorScheme) -> Self {
        Self(s.secondaryContainer, s.onSecondaryContainer, s.secondary, s.onSecondary)
    }

    public static func tertiary(_ s: MaterialColorScheme) -> Self {
        Self(s.tertiaryContainer, s.onTertiaryContainer, s.tertiary, s.onTertiary)
    }
}

/// A glass FAB that turns into a close button while its menu goos out of its
/// top: each item grows out as a bead, still bridged to the one below it,
/// pinches off, and unrolls into a labeled pill.
///
/// Its size is the open menu's, so align it to the bottom trailing corner: the
/// FAB stays put. A press can sweep across the items; letting go picks the one
/// under the finger. Escape closes it.
///
/// Takes up to six items, bottom first.
public struct GlassFabMenu: View {
    @Binding private var isExpanded: Bool
    private let items: [GlassFabMenuItem]
    private let label: String
    private let size: GlassFabSize
    private let colors: GlassFabMenuColors?
    private let appearance: GlassAppearance
    private let travelMergeRadius: Double

    @State private var checked: SpringValue
    @State private var expansions: [SpringValue]
    /// Piece 0 is the FAB, piece `j` item `j - 1`.
    @State private var motions = (0...FabMenuLayout.maxItems).map { _ in PressMotion() }
    @State private var naturalWidths: [Int: Double] = [:]
    @State private var group = GlassGroup(mergeRadius: 0)
    @State private var pressedItem: Int?
    /// Counts the times a sweep has moved to another item, for the haptics.
    @State private var sweeps = 0
    @GestureState private var isTouching = false
    @Environment(\.materialColors) private var scheme
    @Environment(\.glassTintOpacity) private var tintOpacity
    @Environment(\.materialMotion) private var motionScheme
    @Environment(\.layoutDirection) private var layoutDirection

    private static let space = "LiquidGlassMaterialKit.fabMenu"

    /// - Parameter label: what the menu is for, for VoiceOver.
    public init(
        isExpanded: Binding<Bool>,
        items: [GlassFabMenuItem],
        label: String = "Toggle menu",
        size: GlassFabSize = .medium,
        colors: GlassFabMenuColors? = nil,
        appearance: GlassAppearance = GlassAppearance().sized(for: FabMenuLayout.itemHeight),
        travelMergeRadius: Double = 60
    ) {
        _isExpanded = isExpanded
        self.items = Array(items.prefix(FabMenuLayout.maxItems))
        self.label = label
        self.size = size
        self.colors = colors
        self.appearance = appearance
        self.travelMergeRadius = travelMergeRadius
        let start = isExpanded.wrappedValue ? 1.0 : 0
        _checked = State(initialValue: SpringValue(start))
        _expansions = State(initialValue: (0..<FabMenuLayout.maxItems).map { _ in SpringValue(start) })
    }

    private var frames: PieceFrames {
        FabMenuLayout.frames(.init(
            naturalWidths: items.indices.map { naturalWidths[$0] ?? FabMenuLayout.itemHeight },
            fab: size.containerSize,
            checked: checked.value,
            expansions: expansions.prefix(items.count).map(\.value),
            press: motions.prefix(items.count + 1).map(\.press.value),
            shove: motions.prefix(items.count + 1).map(\.shove.value),
            linked: isExpanded
        ))
    }

    public var body: some View {
        let colors = colors ?? .primary(scheme)
        FramesLayout(pieces: frames) {
            ForEach(items.indices, id: \.self) { index in item(index, colors) }
            // Last, so it's above the items tucked behind it.
            fab(colors)
        }
        .coordinateSpace(.named(Self.space))
        .background { if isExpanded { EscapeKey { isExpanded = false } } }
        .accessibilityElement(children: .contain)
        .onChange(of: isExpanded) { _, expanded in animate(expanded) }
        .onChange(of: isTouching) { _, touching in
            // Cancelled by the system: no `onEnded`, so nothing's clicked.
            if !touching { press(nil) }
        }
        .sensoryFeedback(.selection, trigger: sweeps)
    }

    private func animate(_ expanded: Bool) {
        let target = expanded ? 1.0 : 0
        let spring = expansionSpring(expanding: expanded)
        checked.animate(to: target, spring)
        for (i, expansion) in expansions.prefix(items.count).enumerated() {
            // Bottom first out, top first in. Only items still at their start
            // wait their turn; one caught mid-flight turns around at once.
            let order = expanded ? i : items.count - 1 - i
            let waiting = abs(expansion.value - (1 - target)) < 0.05
            expansion.animate(to: target, spring, delay: waiting ? Double(order) * 0.04 : 0)
        }
    }

    private func item(_ index: Int, _ colors: GlassFabMenuColors) -> some View {
        let entry = items[index]
        let motion = motions[index + 1]
        let phases = TravelPhases(expansion: expansions[index].value)
        let isOut = isExpanded && phases.contentOpacity > 0
        return HStack(spacing: 8) {
            GlassIconView(icon: entry.icon, size: 24)
            Text(entry.title).lineLimit(1)
        }
        .materialTextStyle(\.titleMedium)
        .padding(.horizontal, 24)
        .fixedSize()
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { naturalWidths[index] = $0 }
        .foregroundStyle(colors.itemContent.color)
        .opacity(phases.contentOpacity)
        // Pinned trailing: while the glass is still a bead, the content (faded
        // out) spills past its leading edge instead of getting squashed.
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .trailing)
        .contentShape(Capsule())
        .gesture(sweepGesture)
        .onHover { motion.setHovered($0, scheme: motionScheme) }
        .glass(
            cornerRadius: lerp(FabMenuLayout.itemHeight / 2, PressShape.corner(height: FabMenuLayout.itemHeight), motion.squish.value),
            tint: glassTint(colors.itemContainer, content: colors.itemContent, alpha: tintOpacity, motion: motion),
            group: group,
            scale: phases.scale,
            appearance: appearance,
            mergeRadius: travelMergeRadius * phases.merge
        )
        .allowsHitTesting(isOut)
        .focusable(isOut)
        .onKeyPress(keys: [.return, .space]) { _ in
            entry.action()
            return .handled
        }
        // Touches go through the sweep, so VoiceOver gets its action directly.
        .accessibilityElement()
        .accessibilityLabel(entry.title)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { entry.action() }
        .accessibilityAction(.escape) { isExpanded = false }
        .accessibilityHidden(!isOut)
    }

    private func fab(_ colors: GlassFabMenuColors) -> some View {
        let p = checked.value
        let pc = clamp(p)
        let side = lerp(size.containerSize, FabMenuLayout.closeSize, pc)
        return GlassPieceButton(
            motion: motions[0], scheme: motionScheme,
            // Unclamped: the bounce carries it a little past the circle.
            corners: GlassCorners(lerp(size.corner, FabMenuLayout.closeSize / 2, p)),
            pressedCorner: PressShape.corner(height: side),
            tint: colors.fabContainer.interpolated(to: colors.closeContainer, pc),
            content: colors.fabContent.interpolated(to: colors.closeContent, pc),
            group: group,
            appearance: appearance,
            action: { isExpanded.toggle() }
        ) {
            GlassIconView(icon: .symbol("plus"), size: lerp(size.iconSize, FabMenuLayout.closeIconSize, pc))
                .rotationEffect(.degrees(45 * p))
        }
        .accessibilityLabel(label)
        .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
    }

    private var sweepGesture: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.space))
            .updating($isTouching) { _, touching, _ in touching = true }
            .onChanged { value in
                guard isExpanded else { return press(nil) }
                let frames = frames
                var point = value.location
                if layoutDirection == .rightToLeft { point.x = frames.size.width - point.x }
                let hit = FabMenuLayout.item(at: point, in: Array(frames.frames.dropLast()), current: pressedItem)
                if hit != pressedItem, hit != nil, value.translation != .zero { sweeps += 1 }
                press(hit)
            }
            .onEnded { _ in
                let picked = pressedItem
                press(nil)
                if let picked, isExpanded { items[picked].action() }
            }
    }

    private func press(_ item: Int?) {
        guard item != pressedItem else { return }
        if let old = pressedItem { motions[old + 1].setPressed(false, scheme: motionScheme, shove: ShoveSpring.playful) }
        if let item { motions[item + 1].setPressed(true, scheme: motionScheme, shove: ShoveSpring.playful) }
        pressedItem = item
    }
}
