import LiquidGlassMaterialKitCore
import SwiftUI

public struct GlassSliderColors: Hashable, Sendable {
    public var filled: MaterialColor
    public var filledContent: MaterialColor
    public var track: MaterialColor
    public var trackContent: MaterialColor
    public var handle: MaterialColor

    public init(
        filled: MaterialColor, filledContent: MaterialColor,
        track: MaterialColor, trackContent: MaterialColor, handle: MaterialColor
    ) {
        self.filled = filled
        self.filledContent = filledContent
        self.track = track
        self.trackContent = trackContent
        self.handle = handle
    }

    public static func primary(_ s: MaterialColorScheme) -> Self {
        Self(
            filled: s.primary, filledContent: s.onPrimary,
            track: s.primaryContainer, trackContent: s.onPrimaryContainer, handle: s.primary
        )
    }
}

/// A slider of two pieces of glass, parted by a solid handle.
///
/// It's as wide as it's allowed to be. Touch it anywhere to send the handle
/// there, or drag. With a keyboard, focus it and use the arrow keys.
public struct GlassSlider: View {
    private let label: String
    @Binding private var value: Double
    private let range: ClosedRange<Double>
    private let icon: GlassIcon?
    private let height: Double
    private let colors: GlassSliderColors?
    private let appearance: GlassAppearance?

    @State private var position: SpringValue
    @State private var press = SpringValue()
    @GestureState private var isTouching = false
    @Environment(\.materialColors) private var scheme
    @Environment(\.materialMotion) private var motionScheme
    @Environment(\.glassTintOpacity) private var tintOpacity
    @Environment(\.layoutDirection) private var layoutDirection

    /// - Parameters:
    ///   - label: what it sets, for VoiceOver.
    ///   - icon: sits at the leading end, inside the track.
    ///   - height: the tracks' height. The handle stands a little taller.
    public init(
        _ label: String,
        value: Binding<Double>,
        in range: ClosedRange<Double> = 0...1,
        icon: GlassIcon? = nil,
        height: Double = 40,
        colors: GlassSliderColors? = nil,
        appearance: GlassAppearance? = nil
    ) {
        self.label = label
        _value = value
        self.range = range
        self.icon = icon
        self.height = height
        self.colors = colors
        self.appearance = appearance
        _position = State(initialValue: SpringValue(Self.fraction(value.wrappedValue, in: range)))
    }

    private static func fraction(_ value: Double, in range: ClosedRange<Double>) -> Double {
        let length = range.upperBound - range.lowerBound
        return length > 0 ? clamp((value - range.lowerBound) / length) : 0
    }

    public var body: some View {
        let colors = colors ?? .primary(scheme)
        let glass = appearance ?? GlassAppearance.calm.sized(for: height)
        let outer = height / 2
        let inner = SliderLayout.innerCorner
        GeometryReader { proxy in
            let width = Double(proxy.size.width)
            let pieces = SliderLayout.frames(
                width: width, height: height, fraction: position.value, press: press.value
            )
            FramesLayout(pieces: pieces) {
                Color.clear.glass(
                    corners: GlassCorners(leading: outer, trailing: inner),
                    tint: colors.filled.opacity(tintOpacity),
                    scale: pieces.frames[0].width > 1 ? 1 : 0, appearance: glass
                )
                Capsule()
                    .fill(colors.handle.color)
                    // A thin rim, so it shows on a backdrop of its own shade.
                    .background { Capsule().fill(colors.filledContent.opacity(0.6).color).padding(-1) }
                Color.clear.glass(
                    corners: GlassCorners(leading: inner, trailing: outer),
                    tint: colors.track.opacity(tintOpacity),
                    scale: pieces.frames[2].width > 1 ? 1 : 0, appearance: glass
                )
            }
            .overlay(alignment: .leading) { iconView(colors, filled: pieces.frames[0].width, rest: pieces.frames[2].minX) }
            .contentShape(Rectangle())
            .gesture(drag(width: width))
        }
        .frame(height: height + 2 * SliderLayout.overhang)
        .onChange(of: value) { _, new in
            // Close behind a finger, springy when set from elsewhere.
            let spring = isTouching ? SpringSpec(dampingRatio: 1, stiffness: 2500) : motionScheme.defaultSpatial
            position.animate(to: Self.fraction(new, in: range), spring)
        }
        .onChange(of: isTouching) { _, touching in
            press.animate(to: touching ? 1 : 0, motionScheme.fastSpatial)
        }
        .focusable()
        .onKeyPress(.leftArrow) { step(layoutDirection == .rightToLeft ? 1 : -1) }
        .onKeyPress(.rightArrow) { step(layoutDirection == .rightToLeft ? -1 : 1) }
        .sensoryFeedback(.selection, trigger: value <= range.lowerBound || value >= range.upperBound)
        .accessibilityRepresentation {
            Slider(value: $value, in: range) { Text(label) }
        }
    }

    @ViewBuilder
    private func iconView(_ colors: GlassSliderColors, filled: Double, rest: Double) -> some View {
        if let icon {
            let size = min(height * 0.6, 24)
            let inset = (height - size) / 2
            // Once the filled track is too short for it, it hops over the
            // handle onto the rest.
            let isOnRest = filled < inset + size
            GlassIconView(icon: icon, size: size)
                .foregroundStyle(colors.trackContent.interpolated(to: colors.filledContent, isOnRest ? 0 : 1).color)
                .padding(.leading, isOnRest ? rest + inset * 0.75 : inset)
                .animation(.spring(duration: 0.3), value: isOnRest)
                .allowsHitTesting(false)
        }
    }

    private func drag(width: Double) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($isTouching) { _, touching, _ in touching = true }
            .onChanged { drag in
                let x = layoutDirection == .rightToLeft ? width - Double(drag.location.x) : Double(drag.location.x)
                let fraction = SliderLayout.fraction(at: x, width: width)
                value = lerp(range.lowerBound, range.upperBound, fraction)
            }
    }

    private func step(_ by: Double) -> KeyPress.Result {
        let length = range.upperBound - range.lowerBound
        value = min(max(value + by * length / 20, range.lowerBound), range.upperBound)
        return .handled
    }
}
