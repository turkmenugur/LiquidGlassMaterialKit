import LiquidGlassMaterialKitCore
import SwiftUI

public struct GlassMediaControlsColors: Hashable, Sendable {
    public var sideContainer: MaterialColor
    public var sideContent: MaterialColor
    public var pausedContainer: MaterialColor
    public var pausedContent: MaterialColor
    public var playingContainer: MaterialColor
    public var playingContent: MaterialColor

    public init(
        sideContainer: MaterialColor, sideContent: MaterialColor,
        pausedContainer: MaterialColor, pausedContent: MaterialColor,
        playingContainer: MaterialColor, playingContent: MaterialColor
    ) {
        self.sideContainer = sideContainer
        self.sideContent = sideContent
        self.pausedContainer = pausedContainer
        self.pausedContent = pausedContent
        self.playingContainer = playingContainer
        self.playingContent = playingContent
    }

    public static func primary(_ s: MaterialColorScheme) -> Self {
        Self(
            sideContainer: s.primaryContainer, sideContent: s.onPrimaryContainer,
            pausedContainer: s.primaryContainer, pausedContent: s.onPrimaryContainer,
            playingContainer: s.primary, playingContent: s.onPrimary
        )
    }
}

/// Glass media controls. Paused, there's only a play pill. Playing squares it
/// off, deepens it, and shoots replay and forward out of its sides; pausing
/// slides them back in, where they blob into it and shrink away.
///
/// The width follows the side buttons as they travel, so a centered parent
/// keeps it centered.
public struct GlassMediaControls: View {
    @Binding private var isPlaying: Bool
    private let colors: GlassMediaControlsColors?
    private let appearance: GlassAppearance
    private let travelMergeRadius: Double
    private let onReplay: () -> Void
    private let onForward: () -> Void

    @State private var expansion: SpringValue
    /// The play button's corners, and its color and icon.
    @State private var shape: SpringValue
    @State private var tone: SpringValue
    @State private var swap: SpringValue
    @State private var motions = [PressMotion(), PressMotion(), PressMotion()]
    @State private var group = GlassGroup(mergeRadius: 0)
    @Environment(\.materialColors) private var scheme
    @Environment(\.materialMotion) private var motionScheme

    public init(
        isPlaying: Binding<Bool>,
        colors: GlassMediaControlsColors? = nil,
        appearance: GlassAppearance = GlassAppearance().sized(for: MediaControlsLayout.height),
        travelMergeRadius: Double = 60,
        onReplay: @escaping () -> Void,
        onForward: @escaping () -> Void
    ) {
        _isPlaying = isPlaying
        self.colors = colors
        self.appearance = appearance
        self.travelMergeRadius = travelMergeRadius
        self.onReplay = onReplay
        self.onForward = onForward
        let start = isPlaying.wrappedValue ? 1.0 : 0
        _expansion = State(initialValue: SpringValue(start))
        _shape = State(initialValue: SpringValue(start))
        _tone = State(initialValue: SpringValue(start))
        _swap = State(initialValue: SpringValue(start))
    }

    public var body: some View {
        let colors = colors ?? .primary(scheme)
        let phases = TravelPhases(expansion: expansion.value)
        let merge = travelMergeRadius * phases.merge
        let pill = MediaControlsLayout.height / 2
        let playCorner = lerp(pill, 24, shape.value)
        let playContent = colors.pausedContent.interpolated(to: colors.playingContent, tone.value)

        FramesLayout(pieces: MediaControlsLayout.frames(
            expansion: expansion.value, press: motions.map(\.press.value), shove: motions.map(\.shove.value)
        )) {
            side(0, "Replay 10 seconds", "gobackward.10", colors, phases, merge, onReplay)
            button(
                1, corner: playCorner, tint: colors.pausedContainer.interpolated(to: colors.playingContainer, tone.value),
                content: playContent, merge: merge, action: { isPlaying.toggle() }
            ) {
                ZStack {
                    GlassIconView(icon: .symbol("play.fill"), size: 40).opacity(1 - swap.value)
                    GlassIconView(icon: .symbol("pause.fill"), size: 40).opacity(swap.value)
                }
            }
            .accessibilityLabel(isPlaying ? "Pause" : "Play")
            // Above the others, which are tucked behind it while paused.
            .zIndex(1)
            side(2, "Forward 10 seconds", "goforward.10", colors, phases, merge, onForward)
        }
        .onChange(of: isPlaying) { _, playing in
            let target = playing ? 1.0 : 0
            expansion.animate(to: target, expansionSpring(expanding: playing))
            shape.animate(to: target, motionScheme.fastSpatial)
            tone.animate(to: target, motionScheme.defaultEffects)
            swap.animate(to: target, motionScheme.fastEffects)
        }
    }

    private func side(
        _ index: Int, _ label: String, _ symbol: String, _ colors: GlassMediaControlsColors,
        _ phases: TravelPhases, _ merge: Double, _ action: @escaping () -> Void
    ) -> some View {
        button(
            index, corner: MediaControlsLayout.height / 2, tint: colors.sideContainer, content: colors.sideContent,
            merge: merge, scale: phases.scale, opacity: phases.contentOpacity, action: action
        ) {
            GlassIconView(icon: .symbol(symbol), size: 32)
        }
        .accessibilityLabel(label)
        .disabled(!isPlaying)
        .accessibilityHidden(!isPlaying)
    }

    private func button<Label: View>(
        _ index: Int, corner: Double, tint: MaterialColor, content: MaterialColor, merge: Double,
        scale: Double = 1, opacity: Double = 1, action: @escaping () -> Void, @ViewBuilder label: @escaping () -> Label
    ) -> some View {
        GlassPieceButton(
            motion: motions[index], scheme: motionScheme,
            corners: GlassCorners(corner), pressedCorner: PressShape.corner(height: MediaControlsLayout.height),
            tint: tint, content: content, group: group, scale: scale, contentOpacity: opacity,
            appearance: appearance, mergeRadius: merge, action: action, label: label
        )
    }
}
