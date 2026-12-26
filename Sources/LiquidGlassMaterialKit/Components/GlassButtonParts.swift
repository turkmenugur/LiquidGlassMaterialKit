import LiquidGlassMaterialKitCore
import SwiftUI

/// Springs shared by the components' neighbors giving way to a press.
enum ShoveSpring {
    /// Softer and bouncier than the press, so neighbors lag it, overshoot,
    /// and bounce back.
    static let playful = SpringSpec(dampingRatio: 0.45, stiffness: 60)
    /// For the split button: still lags, but doesn't wobble.
    static let calm = SpringSpec(dampingRatio: 0.9, stiffness: 150)
}

/// Bouncy out, calm in.
func expansionSpring(expanding: Bool, stiffness: Double = SpringSpec.stiffnessVeryLow) -> SpringSpec {
    SpringSpec(
        dampingRatio: expanding ? SpringSpec.dampingLowBouncy : SpringSpec.dampingNoBouncy,
        stiffness: stiffness
    )
}

/// The glass tint for a container color, with Material's hover state layer: a
/// little of the content color laid over it.
@MainActor
func glassTint(_ container: MaterialColor, content: MaterialColor, alpha: Double, motion: PressMotion) -> MaterialColor {
    let hover = motion.hover.value
    let base = hover > 0 && container.alpha > 0 ? content.opacity(0.08 * hover).composited(over: container) : container
    return base.opacity(alpha)
}

/// Drives a piece's springs from its button. There's no ripple: the glass's own
/// squish and growth show the press.
struct GlassPressStyle: ButtonStyle {
    let motion: PressMotion
    let scheme: MotionScheme
    let shove: SpringSpec
    /// The part of the frame that takes clicks, as corner radius.
    let hitCorner: Double

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            // Fills whatever the layout proposes, and reports the content's
            // own size when asked for an ideal one. Content too wide for a
            // squeezed piece spills evenly past both edges.
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
            .contentShape(RoundedRectangle(cornerRadius: hitCorner))
            .onChange(of: configuration.isPressed) { _, pressed in
                motion.setPressed(pressed, scheme: scheme, shove: shove)
            }
            .onHover { motion.setHovered($0, scheme: scheme) }
            .onDisappear { motion.setPressed(false, scheme: scheme, shove: shove) }
    }
}

/// One pressable piece of glass: a button that fills the frame it's given.
struct GlassPieceButton<Label: View>: View {
    let motion: PressMotion
    let scheme: MotionScheme
    var shove = ShoveSpring.playful
    let corners: GlassCorners
    /// What every corner goes to while pressed.
    let pressedCorner: Double
    let tint: MaterialColor
    let content: MaterialColor
    var group: GlassGroup?
    var scale = 1.0
    var contentOpacity = 1.0
    let appearance: GlassAppearance
    var mergeRadius = 0.0
    let action: () -> Void
    @ViewBuilder let label: () -> Label
    @Environment(\.glassTintOpacity) private var tintOpacity

    var body: some View {
        Button(action: action) {
            label()
                .foregroundStyle(content.color)
                .opacity(contentOpacity)
        }
        .buttonStyle(GlassPressStyle(
            motion: motion, scheme: scheme, shove: shove,
            hitCorner: max(pressedCorner, corners.topLeading, corners.topTrailing)
        ))
        .glass(
            corners: corners.interpolated(to: GlassCorners(pressedCorner), motion.squish.value),
            tint: glassTint(tint, content: content, alpha: tintOpacity, motion: motion),
            group: group,
            scale: scale,
            appearance: appearance,
            mergeRadius: mergeRadius
        )
    }
}

/// Puts each child in the frame worked out for it.
struct FramesLayout: Layout {
    let pieces: PieceFrames

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        pieces.size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        place(pieces, subviews, in: bounds)
    }
}

func place(_ pieces: PieceFrames, _ subviews: LayoutSubviews, in bounds: CGRect) {
    for (subview, frame) in zip(subviews, pieces.frames) {
        subview.place(
            at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
            anchor: .topLeading,
            proposal: ProposedViewSize(width: frame.width, height: frame.height)
        )
    }
}

/// An icon for a component: an SF Symbol, or an image of your own (say, a
/// Material Symbol from your asset catalog).
public enum GlassIcon: Hashable, Sendable {
    case symbol(String)
    /// A template image in the asset catalog of the main bundle.
    case asset(String)
}

struct GlassIconView: View {
    let icon: GlassIcon
    let size: Double

    var body: some View {
        Group {
            switch icon {
            case .symbol(let name):
                // A symbol fills less of its box than a Material icon does.
                Image(systemName: name).font(.system(size: size * 0.8, weight: .medium))
            case .asset(let name):
                Image(name).renderingMode(.template).resizable().scaledToFit()
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

extension GlassAppearance {
    /// The smaller components' glass: lower and softer, with less fringing.
    static let calm = GlassAppearance(bevelWidth: 12, extrusion: 4, strength: 80, aberration: 16, blurRadius: 2)
}

extension GlassButtonSize {
    var appearance: GlassAppearance { GlassAppearance.calm.sized(for: height) }

    var labelStyle: KeyPath<MaterialTypography, MaterialTextStyle> {
        switch self {
        case .extraSmall, .small: \.labelLarge
        case .medium: \.titleMedium
        case .large: \.headlineSmall
        case .extraLarge: \.headlineLarge
        }
    }
}

/// Closes a menu with Escape while it's open.
struct EscapeKey: View {
    let action: () -> Void

    var body: some View {
        Button("Close", action: action)
            .keyboardShortcut(.cancelAction)
            .buttonStyle(.plain)
            .opacity(0)
            .frame(width: 0, height: 0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
