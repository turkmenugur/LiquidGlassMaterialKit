import LiquidGlassMaterialKitCore
import SwiftUI

/// Container colors tint the glass; content colors go on top. A clear
/// container leaves the glass clear.
public struct GlassSplitButtonColors: Hashable, Sendable {
    public var leadingContainer: MaterialColor
    public var leadingContent: MaterialColor
    public var trailingContainer: MaterialColor
    public var trailingContent: MaterialColor
    public var checkedContainer: MaterialColor
    public var checkedContent: MaterialColor
    /// Drawn around both sides, if set.
    public var outline: MaterialColor?

    public init(
        leadingContainer: MaterialColor, leadingContent: MaterialColor,
        trailingContainer: MaterialColor, trailingContent: MaterialColor,
        checkedContainer: MaterialColor, checkedContent: MaterialColor, outline: MaterialColor? = nil
    ) {
        self.leadingContainer = leadingContainer
        self.leadingContent = leadingContent
        self.trailingContainer = trailingContainer
        self.trailingContent = trailingContent
        self.checkedContainer = checkedContainer
        self.checkedContent = checkedContent
        self.outline = outline
    }

    /// Both sides alike. Checked, the trailing one gets a state layer: a
    /// little of the content color over its container.
    private init(_ container: MaterialColor, _ content: MaterialColor, outline: MaterialColor? = nil) {
        self.init(
            leadingContainer: container, leadingContent: content,
            trailingContainer: container, trailingContent: content,
            checkedContainer: content.opacity(0.12).composited(over: container), checkedContent: content,
            outline: outline
        )
    }

    /// The default: primary container, with the checked side deepening to
    /// primary.
    public static func primary(_ s: MaterialColorScheme) -> Self {
        Self(
            leadingContainer: s.primaryContainer, leadingContent: s.onPrimaryContainer,
            trailingContainer: s.primaryContainer, trailingContent: s.onPrimaryContainer,
            checkedContainer: s.primary, checkedContent: s.onPrimary
        )
    }

    public static func elevated(_ s: MaterialColorScheme) -> Self { Self(s.surfaceContainerLow, s.primary) }
    public static func filled(_ s: MaterialColorScheme) -> Self { Self(s.primary, s.onPrimary) }
    public static func tonal(_ s: MaterialColorScheme) -> Self { Self(s.secondaryContainer, s.onSecondaryContainer) }
    /// Clear glass with an outline.
    public static func outlined(_ s: MaterialColorScheme) -> Self {
        Self(.clear, s.onSurfaceVariant, outline: s.outlineVariant)
    }
}

/// A glass split button: a leading action and a trailing toggle, two pieces of
/// glass a few points apart.
///
/// Pressing either side squishes and grows it into the seam, and the other
/// side gives way a moment later. Checked, the trailing side rounds off into a
/// circle and its chevron turns over. It's a permanent split, not a
/// transition, so it moves calmly.
public struct GlassSplitButton<Leading: View, Trailing: View>: View {
    @Binding private var isChecked: Bool
    private let size: GlassButtonSize
    private let colors: GlassSplitButtonColors?
    private let appearance: GlassAppearance?
    private let gap: Double
    private let collapse: Double
    private let trailingLabel: String
    private let action: () -> Void
    private let leading: Leading
    private let trailing: (Double) -> Trailing

    @State private var checked: SpringValue
    @State private var leadingMotion = PressMotion()
    @State private var trailingMotion = PressMotion()
    @State private var group = GlassGroup(mergeRadius: 0)
    @Environment(\.materialColors) private var scheme

    /// - Parameters:
    ///   - trailingLabel: what the toggle does, for VoiceOver.
    ///   - collapse: folds it into its trailing side alone: 0 is the split
    ///     button, 1 a wide icon button. Drive it with a `SpringValue`.
    ///   - leading: the action's label, and an icon if it has one.
    ///   - trailing: the toggle's content, given how checked it is, 0 to 1
    ///     (and a little past).
    public init(
        isChecked: Binding<Bool>,
        size: GlassButtonSize = .medium,
        colors: GlassSplitButtonColors? = nil,
        appearance: GlassAppearance? = nil,
        gap: Double = 4,
        collapse: Double = 0,
        trailingLabel: String = "More options",
        action: @escaping () -> Void,
        @ViewBuilder leading: () -> Leading,
        @ViewBuilder trailing: @escaping (Double) -> Trailing
    ) {
        _isChecked = isChecked
        self.size = size
        self.colors = colors
        self.appearance = appearance
        self.gap = gap
        self.collapse = clamp(collapse)
        self.trailingLabel = trailingLabel
        self.action = action
        self.leading = leading()
        self.trailing = trailing
        _checked = State(initialValue: SpringValue(isChecked.wrappedValue ? 1 : 0))
    }

    public var body: some View {
        let colors = colors ?? .primary(scheme)
        let appearance = appearance ?? size.appearance
        let full = size.height / 2
        let c = checked.value
        let cc = clamp(c)
        let k = collapse
        let pressedCorner = PressShape.corner(height: size.height)
        // Unclamped: the bounce carries the corners a little past round and
        // back. The shader clamps them.
        let leadingCorners = GlassCorners(leading: full, trailing: size.innerCorner)
        let trailingCorners = GlassCorners(leading: lerp(lerp(size.innerCorner, full, c), full, k), trailing: full)
        let trailingContent = colors.trailingContent.interpolated(to: colors.checkedContent, cc)

        SplitLayout(
            height: size.height, gap: gap,
            press: [leadingMotion.press.value, trailingMotion.press.value],
            shove: [leadingMotion.shove.value, trailingMotion.shove.value],
            collapse: k, collapsedWidth: size.iconButtonWidth(.wide)
        ) {
            GlassPieceButton(
                motion: leadingMotion, scheme: .standard, shove: ShoveSpring.calm,
                corners: leadingCorners, pressedCorner: pressedCorner,
                tint: colors.leadingContainer, content: colors.leadingContent,
                group: group, scale: 1 - k, contentOpacity: clamp(1 - 2 * k), appearance: appearance,
                // Reaches for the trailing side as it shrinks away.
                mergeRadius: 12 * k,
                action: action
            ) {
                HStack(spacing: size.iconLabelSpacing) { leading }
                    .materialTextStyle(size.labelStyle)
                    .padding(.leading, size.leadingPadding)
                    .padding(.trailing, size.seamPadding)
                    .fixedSize()
                    .scaleEffect(1 - k)
            }
            .overlay { outline(colors.outline, leadingCorners, leadingMotion, pressedCorner).opacity(1 - k) }
            .disabled(k >= 0.5)
            .accessibilityHidden(k >= 0.5)

            GlassPieceButton(
                motion: trailingMotion, scheme: .standard, shove: ShoveSpring.calm,
                corners: trailingCorners, pressedCorner: pressedCorner,
                tint: colors.trailingContainer.interpolated(to: colors.checkedContainer, cc), content: trailingContent,
                group: group, appearance: appearance,
                action: { isChecked.toggle() }
            ) {
                HStack(spacing: size.iconLabelSpacing) { trailing(c) }
                    .materialTextStyle(size.labelStyle)
                    .padding(.horizontal, size.trailingPadding)
                    .fixedSize()
            }
            .overlay { outline(colors.outline, trailingCorners, trailingMotion, pressedCorner) }
            .accessibilityLabel(trailingLabel)
            .accessibilityValue(isChecked ? "Expanded" : "Collapsed")
        }
        .onChange(of: isChecked) { _, isChecked in
            checked.animate(to: isChecked ? 1 : 0, SpringSpec(dampingRatio: 0.9, stiffness: SpringSpec.stiffnessMediumLow))
        }
    }

    @ViewBuilder
    private func outline(
        _ color: MaterialColor?, _ corners: GlassCorners, _ motion: PressMotion, _ pressedCorner: Double
    ) -> some View {
        if let color {
            let c = corners.interpolated(to: GlassCorners(pressedCorner), motion.squish.value)
            UnevenRoundedRectangle(
                topLeadingRadius: max(c.topLeading, 0), bottomLeadingRadius: max(c.bottomLeading, 0),
                bottomTrailingRadius: max(c.bottomTrailing, 0), topTrailingRadius: max(c.topTrailing, 0)
            )
            .strokeBorder(color.color, lineWidth: 1)
            .allowsHitTesting(false)
        }
    }
}

extension GlassSplitButton where Trailing == GlassChevron {
    /// With Material's chevron on the trailing side: down, turning over to
    /// point up while checked.
    public init(
        isChecked: Binding<Bool>,
        size: GlassButtonSize = .medium,
        colors: GlassSplitButtonColors? = nil,
        appearance: GlassAppearance? = nil,
        gap: Double = 4,
        collapse: Double = 0,
        trailingLabel: String = "More options",
        action: @escaping () -> Void,
        @ViewBuilder leading: () -> Leading
    ) {
        self.init(
            isChecked: isChecked, size: size, colors: colors, appearance: appearance, gap: gap, collapse: collapse,
            trailingLabel: trailingLabel, action: action, leading: leading,
            trailing: { GlassChevron(progress: $0, size: size) }
        )
    }
}

public struct GlassChevron: View {
    let progress: Double
    let size: GlassButtonSize

    public var body: some View {
        GlassIconView(icon: .symbol("chevron.down"), size: size.trailingIconSize * 0.8)
            .frame(width: size.trailingIconSize, height: size.trailingIconSize)
            .rotationEffect(.degrees(180 * progress))
    }
}

private struct SplitLayout: Layout {
    let height: Double
    let gap: Double
    let press: [Double]
    let shove: [Double]
    let collapse: Double
    let collapsedWidth: Double

    private func pieces(_ subviews: Subviews) -> PieceFrames {
        let widths = subviews.map { Double($0.sizeThatFits(.unspecified).width) }
        guard widths.count == 2 else { return PieceFrames(frames: [], size: .zero) }
        return SplitButtonLayout.frames(
            natural: (widths[0], widths[1]), height: height, gap: gap, press: press, shove: shove,
            collapse: collapse, collapsedWidth: collapsedWidth
        )
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        pieces(subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        place(pieces(subviews), subviews, in: bounds)
    }
}
