import LiquidGlassMaterialKitCore
import SwiftUI

/// A single glass icon button: a circle, or a pill when narrow or wide.
///
/// It has no neighbors to take room from, so a press draws outside its frame
/// and never moves anything around it.
public struct GlassIconButton: View {
    private let icon: GlassIcon
    private let label: String
    private let size: GlassButtonSize
    private let width: GlassIconButtonWidth
    private let container: MaterialColor?
    private let content: MaterialColor?
    private let appearance: GlassAppearance?
    private let action: () -> Void
    @State private var motion = PressMotion()
    @Environment(\.materialColors) private var colors

    /// - Parameters:
    ///   - label: what it does, for VoiceOver and the Mac's tooltip.
    ///   - container: tints the glass. Primary container by default.
    public init(
        _ label: String,
        icon: GlassIcon,
        size: GlassButtonSize = .medium,
        width: GlassIconButtonWidth = .regular,
        container: MaterialColor? = nil,
        content: MaterialColor? = nil,
        appearance: GlassAppearance? = nil,
        action: @escaping () -> Void
    ) {
        self.icon = icon
        self.label = label
        self.size = size
        self.width = width
        self.container = container
        self.content = content
        self.appearance = appearance
        self.action = action
    }

    public var body: some View {
        let scale = PressShape.scale(at: motion.press.value)
        let restWidth = size.iconButtonWidth(width)
        let grownWidth = restWidth * scale
        let grownHeight = size.height * scale
        let frame = CGRect(
            x: (restWidth - grownWidth) / 2, y: (size.height - grownHeight) / 2, width: grownWidth, height: grownHeight
        )
        FramesLayout(pieces: PieceFrames(frames: [frame], size: CGSize(width: restWidth, height: size.height))) {
            GlassPieceButton(
                motion: motion,
                scheme: .standard,
                corners: GlassCorners(size.height / 2),
                pressedCorner: PressShape.corner(height: size.height),
                tint: container ?? colors.primaryContainer,
                content: content ?? colors.onPrimaryContainer,
                appearance: appearance ?? size.appearance,
                action: action
            ) {
                GlassIconView(icon: icon, size: size.iconButtonIconSize).scaleEffect(scale)
            }
            .accessibilityLabel(label)
            .help(label)
        }
    }
}
