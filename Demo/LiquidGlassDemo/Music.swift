import LiquidGlassMaterialKit
import SwiftUI

struct Track {
    let title: String
    let artist: String
    let cover: String
    let duration: Double

    static let all = [
        Track(title: "Slow Ember", artist: "Night Kiln", cover: "cover1", duration: 214),
        Track(title: "Tidewater", artist: "Low Harbour", cover: "cover2", duration: 187),
        Track(title: "Red Sirocco", artist: "Dune Radio", cover: "cover3", duration: 243),
        Track(title: "Cobalt Hour", artist: "Glasshouse", cover: "cover4", duration: 201),
    ]
}

@MainActor
@Observable
final class Player {
    private(set) var index = 0
    var position = 72.0
    var isPlaying = true
    var volume = 0.6
    var liked: Set<String> = []

    var track: Track { Track.all[index] }
    var isLiked: Bool { liked.contains(track.title) }

    func skip(_ by: Int) {
        let count = Track.all.count
        index = (index + by + count) % count
        position = 0
    }

    func seek(by seconds: Double) {
        position = min(max(position + seconds, 0), track.duration)
    }

    func tick(_ seconds: Double) {
        position += seconds
        if position >= track.duration { skip(1) }
    }
}

/// The cover, edge to edge. Swipe it to change the track.
struct MusicBackdrop: View {
    let player: Player

    var body: some View {
        ZStack {
            Color.black
            if let cover = Art.image(player.track.cover) {
                Color.clear
                    .overlay { Image(decorative: cover, scale: 1).resizable().scaledToFill() }
                    .clipped()
                    .id(player.index)
                    .transition(.opacity)
            }
            // The title is drawn straight on the picture, so it needs some shade.
            LinearGradient(
                colors: [.black.opacity(0.25), .clear, .black.opacity(0.35), .black.opacity(0.7)],
                startPoint: .top, endPoint: .bottom
            )
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 0.6), value: player.index)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 30).onEnded { drag in
                guard abs(drag.translation.width) > abs(drag.translation.height) else { return }
                player.skip(drag.translation.width < 0 ? 1 : -1)
            }
        )
        .accessibilityHidden(true)
    }
}

struct MusicPage: View {
    @Bindable var player: Player
    @Environment(\.materialColors) private var colors

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Spacer(minLength: 0)
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(player.track.title).materialTextStyle(\.displaySmallEmphasized)
                    Text(player.track.artist).materialTextStyle(\.titleMedium).opacity(0.85)
                }
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityElement(children: .combine)
                Spacer(minLength: 0)
                GlassIconButton(
                    player.isLiked ? "Unlike" : "Like",
                    icon: .symbol(player.isLiked ? "heart.fill" : "heart"),
                    container: player.isLiked ? colors.primary : nil,
                    content: player.isLiked ? colors.onPrimary : nil
                ) {
                    player.liked.formSymmetricDifference([player.track.title])
                }
                GlassIconButton("Next track", icon: .symbol("forward.end.fill"), width: .narrow) { player.skip(1) }
            }
            GlassSeekBar(position: $player.position, duration: player.track.duration, isPlaying: player.isPlaying)
            GlassMediaControls(
                isPlaying: $player.isPlaying,
                onReplay: { player.seek(by: -10) },
                onForward: { player.seek(by: 10) }
            )
            .frame(maxWidth: .infinity)
            GlassSlider("Volume", value: $player.volume, icon: .symbol("speaker.wave.2.fill"))
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 24)
        .frame(maxWidth: 480)
        .task(id: player.isPlaying) {
            while player.isPlaying, (try? await Task.sleep(for: .milliseconds(250))) != nil { player.tick(0.25) }
        }
    }
}
