import LiquidGlassMaterialKitCore
import SwiftUI

/// One of a toolbar's buttons.
public struct GlassToolbarItem<ID: Hashable>: Identifiable {
    public let id: ID
    let label: String
    let icon: GlassIcon

    /// - Parameter label: its name, for VoiceOver and the Mac's tooltip.
    public init(_ id: ID, label: String, icon: GlassIcon) {
        self.id = id
        self.label = label
        self.icon = icon
    }
}

public struct GlassToolbarColors: Hashable, Sendable {
    public var container: MaterialColor
    public var content: MaterialColor
    public var selectedContainer: MaterialColor
    public var selectedContent: MaterialColor
    public var fabContainer: MaterialColor
    public var fabContent: MaterialColor

    public init(
        container: MaterialColor, content: MaterialColor,
        selectedContainer: MaterialColor, selectedContent: MaterialColor,
        fabContainer: MaterialColor, fabContent: MaterialColor
    ) {
        self.container = container
        self.content = content
        self.selectedContainer = selectedContainer
        self.selectedContent = selectedContent
        self.fabContainer = fabContainer
        self.fabContent = fabContent
    }

    public static func primary(_ s: MaterialColorScheme) -> Self {
        Self(
            container: s.primaryContainer, content: s.onPrimaryContainer,
            selectedContainer: s.primary, selectedContent: s.onPrimary,
            fabContainer: s.primary, fabContent: s.onPrimary
        )
    }
}

/// A glass pill of tabs, with a FAB that shoots out of its trailing end and
/// tucks back in.
///
/// The selected item sits on a solid pill that slides to whichever is selected
/// next, stretching toward it. Touch down and drag across the items to sweep
/// the selection along; with a keyboard, focus the bar and use the arrow keys.
public struct GlassHorizontalFloatingToolbar<ID: Hashable>: View {
    private let items: [GlassToolbarItem<ID>]
    @Binding private var selection: ID
    private let showsFab: Bool
    private let fabLabel: String
    private let fabIcon: GlassIcon
    private let fabSize: GlassFabSize
    private let colors: GlassToolbarColors?
    private let appearance: GlassAppearance?
    private let travelMergeRadius: Double
    private let recenters: Bool
    private let onFab: () -> Void

    @State private var expansion: SpringValue
    @State private var fabMotion = PressMotion()
    @State private var widths: [SpringValue]
    @State private var pillLeft: SpringValue
    @State private var pillRight: SpringValue
    @State private var group = GlassGroup(mergeRadius: 0)
    /// The item a drag is on, and whether it has left the one it started on.
    @State private var sweep: (item: Int, moved: Bool)?
    @GestureState private var isTouching = false
    @Environment(\.materialColors) private var scheme
    @Environment(\.glassTintOpacity) private var tintOpacity
    @Environment(\.materialMotion) private var motionScheme
    @Environment(\.layoutDirection) private var layoutDirection

    /// - Parameter recenters: whether the toolbar's width follows the FAB, so
    ///   a centered parent keeps the two of them centered. Without it, the
    ///   pill never moves.
    public init(
        items: [GlassToolbarItem<ID>],
        selection: Binding<ID>,
        showsFab: Bool,
        fabLabel: String = "Add",
        fabIcon: GlassIcon = .symbol("plus"),
        fabSize: GlassFabSize = .baseline,
        colors: GlassToolbarColors? = nil,
        appearance: GlassAppearance? = nil,
        travelMergeRadius: Double = 60,
        recenters: Bool = true,
        onFab: @escaping () -> Void
    ) {
        self.items = items
        _selection = selection
        self.showsFab = showsFab
        self.fabLabel = fabLabel
        self.fabIcon = fabIcon
        self.fabSize = fabSize
        self.colors = colors
        self.appearance = appearance
        self.travelMergeRadius = travelMergeRadius
        self.recenters = recenters
        self.onFab = onFab
        let rest = Self.restingWidths(items, selection.wrappedValue)
        let pill = Self.pill(items, selection.wrappedValue)
        _expansion = State(initialValue: SpringValue(showsFab ? 1 : 0))
        _widths = State(initialValue: rest.map { SpringValue($0) })
        _pillLeft = State(initialValue: SpringValue(pill?.lowerBound ?? 0))
        _pillRight = State(initialValue: SpringValue(pill?.upperBound ?? 0))
    }

    private static func restingWidths(_ items: [GlassToolbarItem<ID>], _ selection: ID) -> [Double] {
        items.map { $0.id == selection ? ToolbarLayout.selectedItemWidth : ToolbarLayout.itemWidth }
    }

    /// Where the selection pill belongs once everything has settled.
    private static func pill(_ items: [GlassToolbarItem<ID>], _ selection: ID) -> ClosedRange<Double>? {
        guard let index = items.firstIndex(where: { $0.id == selection }) else { return nil }
        let frame = ToolbarLayout.itemFrames(widths: restingWidths(items, selection))[index]
        return frame.minX...frame.maxX
    }

    public var body: some View {
        let colors = colors ?? .primary(scheme)
        // The pill and the FAB merge, so they share the smaller one's glass.
        let appearance = appearance ?? GlassAppearance().sized(for: min(ToolbarLayout.pillHeight, fabSize.containerSize))
        let phases = TravelPhases(expansion: expansion.value)
        let itemFrames = ToolbarLayout.itemFrames(widths: widths.map(\.value))
        let pillWidth = (itemFrames.last?.maxX ?? 0) + 2 * ToolbarLayout.pillPadding

        FramesLayout(pieces: ToolbarLayout.frames(
            pillWidth: pillWidth, fab: fabSize.containerSize, expansion: expansion.value,
            press: fabMotion.press.value, shove: fabMotion.shove.value, recenter: recenters
        )) {
            GlassPieceButton(
                motion: fabMotion, scheme: motionScheme,
                corners: GlassCorners(fabSize.corner),
                pressedCorner: PressShape.corner(height: fabSize.containerSize),
                tint: colors.fabContainer, content: colors.fabContent,
                group: group, scale: phases.scale, contentOpacity: phases.contentOpacity,
                appearance: appearance, mergeRadius: travelMergeRadius * phases.merge,
                action: onFab
            ) {
                GlassIconView(icon: fabIcon, size: fabSize.iconSize)
            }
            .accessibilityLabel(fabLabel)
            .help(fabLabel)
            .disabled(!showsFab)
            .accessibilityHidden(!showsFab)

            row(itemFrames, colors)
                .padding(.horizontal, ToolbarLayout.pillPadding)
                .fixedSize()
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
                // Keeps the buttons inside the pill when a FAB press narrows it.
                .clipShape(Capsule())
                .contentShape(Capsule())
                .glass(cornerRadius: ToolbarLayout.pillHeight / 2, tint: colors.container.opacity(tintOpacity), group: group, appearance: appearance)
                .zIndex(1)
        }
        .onChange(of: showsFab) { _, shows in
            expansion.animate(to: shows ? 1 : 0, expansionSpring(expanding: shows))
        }
        .onChange(of: selection) { _, new in move(to: new) }
        .onChange(of: items.map(\.id)) { _, _ in
            widths = Self.restingWidths(items, selection).map { SpringValue($0) }
            if let pill = Self.pill(items, selection) {
                pillLeft.snap(to: pill.lowerBound)
                pillRight.snap(to: pill.upperBound)
            }
        }
    }

    private func row(_ frames: [CGRect], _ colors: GlassToolbarColors) -> some View {
        let left = pillLeft.value
        let right = max(pillRight.value, left)
        let selected = items.contains { $0.id == selection }
        return HStack(spacing: 0) {
            // `zip` guards the pass between the items changing and their
            // springs catching up.
            ForEach(Array(zip(items, frames)), id: \.0.id) { item, frame in
                // How much of the item the pill covers.
                let overlap = min(frame.maxX, right) - max(frame.minX, left)
                let coverage = selected && frame.width > 0 ? clamp(overlap / frame.width) : 0
                GlassIconView(icon: item.icon, size: 24)
                    .foregroundStyle(colors.content.interpolated(to: colors.selectedContent, coverage).color)
                    .frame(width: max(frame.width, 0), height: ToolbarLayout.itemHeight)
                    .contentShape(Rectangle())
                    .help(item.label)
                    .accessibilityElement()
                    .accessibilityLabel(item.label)
                    .accessibilityAddTraits(item.id == selection ? [.isButton, .isSelected] : .isButton)
                    .accessibilityAction { selection = item.id }
            }
        }
        // Solid, not glass, and behind the icons.
        .background(alignment: .leading) {
            if selected {
                Capsule()
                    .fill(colors.selectedContainer.color)
                    .frame(width: right - left)
                    .padding(.leading, max(left, 0))
            }
        }
        .contentShape(Rectangle())
        .gesture(sweepGesture(frames))
        .onChange(of: isTouching) { _, touching in
            // Cancelled by the system: no `onEnded`.
            if !touching { sweep = nil }
        }
        .focusable()
        .onKeyPress(.leftArrow) { step(layoutDirection == .rightToLeft ? 1 : -1) }
        .onKeyPress(.rightArrow) { step(layoutDirection == .rightToLeft ? -1 : 1) }
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func sweepGesture(_ frames: [CGRect]) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($isTouching) { _, touching, _ in touching = true }
            .onChanged { value in
                let hit = ToolbarLayout.item(at: along(value.location.x, frames), in: frames, current: sweep?.item)
                guard let hit else { return }
                if let sweep, sweep.item != hit {
                    self.sweep = (hit, true)
                    selection = items[hit].id
                } else if sweep == nil {
                    sweep = (hit, false)
                }
            }
            .onEnded { value in
                // A plain tap selects where it's let go, if it still is.
                let inside = (0...ToolbarLayout.itemHeight).contains(value.location.y)
                if let sweep, !sweep.moved, inside { selection = items[sweep.item].id }
                sweep = nil
            }
    }

    /// `x` counted from the leading edge.
    private func along(_ x: CGFloat, _ frames: [CGRect]) -> Double {
        layoutDirection == .rightToLeft ? Double((frames.last?.maxX ?? 0) - x) : Double(x)
    }

    private func step(_ by: Int) -> KeyPress.Result {
        guard let index = items.firstIndex(where: { $0.id == selection }), items.indices.contains(index + by) else {
            return .ignored
        }
        selection = items[index + by].id
        return .handled
    }

    private func move(to selection: ID) {
        for (width, target) in zip(widths, Self.restingWidths(items, selection)) {
            width.animate(to: target, SpringSpec(dampingRatio: 0.8, stiffness: 380))
        }
        guard let pill = Self.pill(items, selection) else { return }
        // The edge leading the way is on the stiffer spring, so the pill
        // stretches toward where it's going.
        let leading = SpringSpec(dampingRatio: 0.7, stiffness: 700)
        let trailing = SpringSpec(dampingRatio: 0.8, stiffness: 300)
        let forward = pill.lowerBound + pill.upperBound > pillLeft.value + pillRight.value
        pillLeft.animate(to: pill.lowerBound, forward ? trailing : leading)
        pillRight.animate(to: pill.upperBound, forward ? leading : trailing)
    }
}
