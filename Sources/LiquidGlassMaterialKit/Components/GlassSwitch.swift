import LiquidGlassMaterialKitCore
import SwiftUI

/// A glass switch: its solid thumb slides across, growing as it turns on.
public struct GlassSwitch: View {
    private let label: String
    @Binding private var isOn: Bool
    private let appearance: GlassAppearance

    /// The thumb's place, and the track's color.
    @State private var slide: SpringValue
    @State private var tone: SpringValue
    @State private var motion = PressMotion()
    @Environment(\.materialColors) private var colors
    @Environment(\.materialMotion) private var motionScheme
    @Environment(\.layoutDirection) private var layoutDirection

    private static let size = CGSize(width: 52, height: 32)

    /// - Parameter label: what it turns on, for VoiceOver.
    public init(_ label: String, isOn: Binding<Bool>, appearance: GlassAppearance? = nil) {
        self.label = label
        _isOn = isOn
        self.appearance = appearance ?? GlassAppearance.calm.sized(for: Double(Self.size.height))
        let start = isOn.wrappedValue ? 1.0 : 0
        _slide = State(initialValue: SpringValue(start))
        _tone = State(initialValue: SpringValue(start))
    }

    public var body: some View {
        let corner = Double(Self.size.height) / 2
        let on = clamp(tone.value)
        let thumb = lerp(lerp(16, 24, clamp(slide.value)), 28, clamp(motion.squish.value))
        let travel = lerp(-10, 10, slide.value) * (layoutDirection == .rightToLeft ? -1 : 1)
        GlassPieceButton(
            motion: motion, scheme: motionScheme,
            corners: GlassCorners(corner), pressedCorner: corner,
            tint: colors.surfaceContainerHighest.interpolated(to: colors.primary, on),
            content: colors.onSurface, appearance: appearance,
            action: { isOn.toggle() }
        ) {
            Circle()
                .fill(colors.onSurfaceVariant.interpolated(to: colors.onPrimary, on).color)
                .frame(width: thumb, height: thumb)
                .overlay {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(colors.primary.color)
                        .opacity(on)
                }
                .offset(x: travel)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        // Room for a finger around it.
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .onChange(of: isOn) { _, on in
            slide.animate(to: on ? 1 : 0, motionScheme.fastSpatial)
            tone.animate(to: on ? 1 : 0, motionScheme.fastEffects)
        }
        .sensoryFeedback(.selection, trigger: isOn)
        .accessibilityRepresentation { Toggle(label, isOn: $isOn) }
    }
}
