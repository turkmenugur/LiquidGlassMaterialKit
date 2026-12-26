import LiquidGlassMaterialKitCore
import SwiftUI

public struct GlassButtonGroupColors: Hashable, Sendable {
    public var container: MaterialColor
    public var content: MaterialColor
    public var checkedContainer: MaterialColor
    public var checkedContent: MaterialColor

    public init(container: MaterialColor, content: MaterialColor, checkedContainer: MaterialColor, checkedContent: MaterialColor) {
        self.container = container
        self.content = content
        self.checkedContainer = checkedContainer
        self.checkedContent = checkedContent
    }

    public static func primary(_ s: MaterialColorScheme) -> Self {
        Self(
            container: s.primaryContainer, content: s.onPrimaryContainer,
            checkedContainer: s.primary, checkedContent: s.onPrimary
        )
    }
}

/// Connected glass toggle buttons, for one choice or several.
///
/// Checked, a button's inner corners round off into a pill and its color
/// deepens. Pressed, it grows and takes the room from its neighbors, so the
/// group's width never changes.
///
/// Up to eight buttons share one surface.
public struct GlassButtonGroup<Item: View>: View {
    private let checked: [Bool]
    private let onChange: (Int, Bool) -> Void
    private let size: GlassButtonSize
    private let colors: GlassButtonGroupColors?
    private let appearance: GlassAppearance?
    private let gap: Double
    private let fillsWidth: Bool
    private let item: (Int) -> Item

    @State private var motions: [PressMotion]
    @State private var progress: [SpringValue]
    @State private var group = GlassGroup(mergeRadius: 0)
    @Environment(\.materialColors) private var scheme
    @Environment(\.materialMotion) private var motionScheme

    /// - Parameters:
    ///   - checked: one entry per button.
    ///   - onChange: a button's index, and what it should become.
    ///   - fillsWidth: share all the width there is equally, instead of
    ///     hugging the labels.
    public init(
        checked: [Bool],
        size: GlassButtonSize = .medium,
        colors: GlassButtonGroupColors? = nil,
        appearance: GlassAppearance? = nil,
        gap: Double = 4,
        fillsWidth: Bool = false,
        onChange: @escaping (Int, Bool) -> Void,
        @ViewBuilder item: @escaping (Int) -> Item
    ) {
        self.checked = checked
        self.onChange = onChange
        self.size = size
        self.colors = colors
        self.appearance = appearance
        self.gap = gap
        self.fillsWidth = fillsWidth
        self.item = item
        _motions = State(initialValue: checked.map { _ in PressMotion() })
        _progress = State(initialValue: checked.map { SpringValue($0 ? 1 : 0) })
    }

    /// One choice out of `count`.
    public init(
        selection: Binding<Int>,
        count: Int,
        size: GlassButtonSize = .medium,
        colors: GlassButtonGroupColors? = nil,
        appearance: GlassAppearance? = nil,
        gap: Double = 4,
        fillsWidth: Bool = false,
        @ViewBuilder item: @escaping (Int) -> Item
    ) {
        self.init(
            checked: (0..<count).map { $0 == selection.wrappedValue }, size: size, colors: colors,
            appearance: appearance, gap: gap, fillsWidth: fillsWidth,
            onChange: { index, _ in selection.wrappedValue = index }, item: item
        )
    }

    public var body: some View {
        // A change in the number of buttons starts over with new springs, one
        // pass after this one.
        let count = min(checked.count, motions.count)
        GroupLayout(
            height: size.height, gap: gap, fillsWidth: fillsWidth,
            press: motions.prefix(count).map(\.press.value)
        ) {
            ForEach(0..<count, id: \.self) { index in button(index, count: count) }
        }
        .onChange(of: checked) { old, new in
            if old.count != new.count {
                motions = new.map { _ in PressMotion() }
                progress = new.map { SpringValue($0 ? 1 : 0) }
                return
            }
            let spring = SpringSpec(dampingRatio: 0.9, stiffness: SpringSpec.stiffnessMediumLow)
            for (i, isOn) in new.enumerated() where old[i] != isOn {
                progress[i].animate(to: isOn ? 1 : 0, spring)
            }
        }
    }

    private func button(_ index: Int, count: Int) -> some View {
        let colors = colors ?? .primary(scheme)
        let c = progress[index].value
        let full = size.height / 2
        let inner = lerp(size.innerCorner, full, c)
        return GlassPieceButton(
            motion: motions[index], scheme: motionScheme,
            corners: GlassCorners(leading: index == 0 ? full : inner, trailing: index == count - 1 ? full : inner),
            pressedCorner: PressShape.corner(height: size.height),
            tint: colors.container.interpolated(to: colors.checkedContainer, clamp(c)),
            content: colors.content.interpolated(to: colors.checkedContent, clamp(c)),
            group: group,
            appearance: appearance ?? size.appearance,
            action: { onChange(index, !checked[index]) }
        ) {
            HStack(spacing: size.iconLabelSpacing) { item(index) }
                .materialTextStyle(size.labelStyle)
                .padding(.horizontal, size.leadingPadding)
                .fixedSize()
        }
        .accessibilityAddTraits(checked[index] ? .isSelected : [])
    }
}

private struct GroupLayout: Layout {
    let height: Double
    let gap: Double
    let fillsWidth: Bool
    let press: [Double]

    private func pieces(_ subviews: Subviews, width: CGFloat?) -> PieceFrames {
        ButtonGroupLayout.frames(
            natural: subviews.map { Double($0.sizeThatFits(.unspecified).width) },
            fill: fillsWidth ? width.flatMap { $0.isFinite ? Double($0) : nil } : nil,
            height: height, gap: gap, press: press
        )
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        pieces(subviews, width: proposal.width).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        place(pieces(subviews, width: proposal.width), subviews, in: bounds)
    }
}
