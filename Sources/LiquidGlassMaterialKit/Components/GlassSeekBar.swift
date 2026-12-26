import LiquidGlassMaterialKitCore
import SwiftUI

/// Where a track is, on a glass pill. The part that has played is a wave that
/// travels while it plays, and flattens out when paused or scrubbed.
public struct GlassSeekBar: View {
    @Binding private var position: Double
    private let duration: Double
    private let isPlaying: Bool
    private let height: Double
    private let appearance: GlassAppearance?

    @State private var amplitude: SpringValue
    @GestureState private var isScrubbing = false
    @Environment(\.materialColors) private var colors
    @Environment(\.materialMotion) private var motionScheme
    @Environment(\.glassTintOpacity) private var tintOpacity
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// - Parameters:
    ///   - position: in seconds.
    ///   - duration: in seconds.
    public init(
        position: Binding<Double>,
        duration: Double,
        isPlaying: Bool,
        height: Double = 56,
        appearance: GlassAppearance? = nil
    ) {
        _position = position
        self.duration = duration
        self.isPlaying = isPlaying
        self.height = height
        self.appearance = appearance
        _amplitude = State(initialValue: SpringValue(isPlaying ? 1 : 0))
    }

    public var body: some View {
        let isWaving = isPlaying && !isScrubbing && !reduceMotion
        HStack(spacing: 14) {
            time(position)
            GeometryReader { proxy in
                TimelineView(.animation(paused: !isWaving && amplitude.value < 0.01)) { timeline in
                    line(seconds: timeline.date.timeIntervalSinceReferenceDate)
                }
                .contentShape(Rectangle())
                .gesture(scrub(width: Double(proxy.size.width)))
            }
            time(duration)
        }
        .padding(.horizontal, 20)
        .frame(height: height)
        .glass(
            cornerRadius: height / 2, tint: colors.primaryContainer.opacity(tintOpacity),
            appearance: appearance ?? GlassAppearance.calm.sized(for: height)
        )
        // Time runs left to right everywhere.
        .environment(\.layoutDirection, .leftToRight)
        .onChange(of: isWaving) { _, waves in
            amplitude.animate(to: waves ? 1 : 0, motionScheme.defaultSpatial)
        }
        .accessibilityRepresentation {
            Slider(value: $position, in: 0...max(duration, 1)) { Text("Position") }
                .accessibilityValue("\(Self.clock(position)) of \(Self.clock(duration))")
        }
    }

    private func time(_ seconds: Double) -> some View {
        Text(Self.clock(seconds))
            .materialTextStyle(\.labelLarge)
            .monospacedDigit()
            .foregroundStyle(colors.onPrimaryContainer.color)
            .fixedSize()
    }

    static func clock(_ seconds: Double) -> String {
        let whole = Int(max(seconds, 0))
        return String(format: "%d:%02d", whole / 60, whole % 60)
    }

    private func line(seconds: Double) -> some View {
        let played = colors.primary.color
        let rest = colors.onPrimaryContainer.opacity(0.3).color
        let fraction = duration > 0 ? clamp(position / duration) : 0
        let swing = 3.5 * max(amplitude.value, 0)
        return Canvas { context, size in
            let middle = Double(size.height) / 2
            let x = SliderLayout.position(of: fraction, width: Double(size.width))
            let wavelength = 26.0
            let phase = seconds.truncatingRemainder(dividingBy: 1) * 2 * Double.pi
            let round = StrokeStyle(lineWidth: 4, lineCap: .round)

            let end = x - 8
            if end > 2 {
                var wave = Path()
                for step in 0...Int(end - 2) {
                    let at = 2 + Double(step)
                    // Eases in from the leading end, so that stays put.
                    let ease = min(Double(step) / wavelength, 1)
                    let y = middle + swing * ease * sin(at / wavelength * 2 * Double.pi - phase)
                    let point = CGPoint(x: at, y: y)
                    if step == 0 { wave.move(to: point) } else { wave.addLine(to: point) }
                }
                context.stroke(wave, with: .color(played), style: round)
            }
            if x + 8 < Double(size.width) - 2 {
                var line = Path()
                line.move(to: CGPoint(x: x + 8, y: middle))
                line.addLine(to: CGPoint(x: Double(size.width) - 2, y: middle))
                context.stroke(line, with: .color(rest), style: round)
            }
            let handle = CGRect(x: x - 2, y: middle - 11, width: 4, height: 22)
            context.fill(Path(roundedRect: handle, cornerRadius: 2), with: .color(played))
        }
    }

    private func scrub(width: Double) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($isScrubbing) { _, scrubbing, _ in scrubbing = true }
            .onChanged { drag in
                position = SliderLayout.fraction(at: Double(drag.location.x), width: width) * duration
            }
    }
}
