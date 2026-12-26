import LiquidGlassMaterialKitCore
import SwiftUI

/// A wide glass tile that turns something on: a pill while off, squared off
/// and deepened while on.
///
/// It fills the width it's given, so two of them share a row evenly.
public struct GlassToggleTile: View {
    private let title: String
    private let subtitle: String?
    private let icon: GlassIcon
    @Binding private var isOn: Bool
    private let height: Double
    private let appearance: GlassAppearance?

    @State private var motion = PressMotion()
    @State private var shape: SpringValue
    @State private var tone: SpringValue
    @Environment(\.materialColors) private var colors
    @Environment(\.materialMotion) private var motionScheme

    /// - Parameter subtitle: its state in words, such as "On" or "21°".
    public init(
        _ title: String,
        subtitle: String? = nil,
        icon: GlassIcon,
        isOn: Binding<Bool>,
        height: Double = 72,
        appearance: GlassAppearance? = nil
    ) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        _isOn = isOn
        self.height = height
        self.appearance = appearance
        let start = isOn.wrappedValue ? 1.0 : 0
        _shape = State(initialValue: SpringValue(start))
        _tone = State(initialValue: SpringValue(start))
    }

    public var body: some View {
        let on = clamp(tone.value)
        let scale = 1 + 0.04 * motion.press.value
        GlassPieceButton(
            motion: motion, scheme: motionScheme,
            corners: GlassCorners(max(lerp(height / 2, 22, shape.value), 0)),
            pressedCorner: PressShape.corner(height: height),
            tint: colors.primaryContainer.interpolated(to: colors.primary, on),
            content: colors.onPrimaryContainer.interpolated(to: colors.onPrimary, on),
            scale: scale,
            appearance: appearance ?? GlassAppearance.calm.sized(for: height),
            action: { isOn.toggle() }
        ) {
            HStack(spacing: 12) {
                GlassIconView(icon: icon, size: 28)
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).materialTextStyle(\.titleSmallEmphasized)
                    if let subtitle { Text(subtitle).materialTextStyle(\.bodySmall) }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
            .scaleEffect(scale)
        }
        .frame(height: height)
        .onChange(of: isOn) { _, on in
            shape.animate(to: on ? 1 : 0, motionScheme.fastSpatial)
            tone.animate(to: on ? 1 : 0, motionScheme.defaultEffects)
        }
        .sensoryFeedback(.selection, trigger: isOn)
        .accessibilityRepresentation {
            Toggle(title, isOn: $isOn).accessibilityHint(subtitle ?? "")
        }
    }
}
