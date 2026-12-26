import LiquidGlassMaterialKit
import SwiftUI

/// A square cut out of one of the pictures.
struct Photo: Identifiable {
    let id: Int
    let title: String
    let cut: Art.Cut

    @MainActor var image: CGImage? { Art.image(cut) }
    /// The picture it's from.
    var source: String { cut.name }

    init(_ id: Int, _ title: String, _ name: String, x: Double = 0, y: Double = 0, side: Double = 1) {
        self.id = id
        self.title = title
        cut = Art.Cut(name: name, x: x, y: y, side: side)
    }
}

/// Photos to long-press, the radial menu's stage, and to shuffle.
@MainActor
@Observable
final class Gallery {
    private(set) var photos = [
        Photo(0, "Sunset", "dusk", x: 0.3, y: 0.2, side: 0.6),
        Photo(1, "Moraine Lake", "moraine", x: 0.25, y: 0.25, side: 0.5),
        Photo(2, "Blossom", "cover5", x: 0, y: 0, side: 0.7),
        Photo(3, "Fjord", "lofoten", x: 0.3, y: 0.2, side: 0.45),
        Photo(4, "Ember", "cover1", x: 0, y: 0, side: 0.7),
        Photo(5, "Tidewater", "cover2", x: 0.3, y: 0.1, side: 0.7),
        Photo(6, "First light", "dawn", x: 0.3, y: 0.2, side: 0.6),
        Photo(7, "Cobalt", "cover4", x: 0.2, y: 0.3, side: 0.7),
        Photo(8, "Lagoon", "cover6", x: 0.1, y: 0.1, side: 0.7),
        Photo(9, "Sirocco", "cover3", x: 0.1, y: 0.2, side: 0.75),
        Photo(10, "Islands", "lofoten", x: 0.05, y: 0.55, side: 0.4),
        Photo(11, "Snowfield", "moraine", x: 0.6, y: 0, side: 0.4),
        Photo(12, "Mountains at dusk", "dusk", x: 0, y: 0.4, side: 0.5),
        Photo(13, "Moraine valley", "moraine", x: 0, y: 0, side: 1),
        Photo(14, "Blossom, detail", "cover5", x: 0.5, y: 0.5, side: 0.5),
        Photo(15, "Coastline", "lofoten", x: 0.55, y: 0.5, side: 0.4),
        Photo(16, "Lagoon, detail", "cover6", x: 0.5, y: 0.4, side: 0.5),
        Photo(17, "Morning hills", "dawn", x: 0, y: 0.4, side: 0.5),
        Photo(18, "Ember, detail", "cover1", x: 0.5, y: 0.5, side: 0.5),
        Photo(19, "Ridges", "moraine", x: 0, y: 0.6, side: 0.4),
        Photo(20, "Cobalt, detail", "cover4", x: 0, y: 0, side: 0.5),
        Photo(21, "Tidewater, detail", "cover2", x: 0, y: 0.5, side: 0.5),
        Photo(22, "Lofoten", "lofoten", x: 0, y: 0, side: 1),
        Photo(23, "Sirocco, detail", "cover3", x: 0.5, y: 0, side: 0.5),
    ]
    private(set) var favorites: Set<Int> = []
    @ObservationIgnored private(set) lazy var menu = GlassRadialMenuState(items: [
        .init("Favorite", icon: .symbol("heart.fill")) { [weak self] key in
            guard let self, let id = key.base as? Int else { return }
            favorites.formSymmetricDifference([id])
        },
        .init("Move to top", icon: .symbol("arrow.up.to.line")) { [weak self] key in
            guard let self, let id = key.base as? Int, let index = photos.firstIndex(where: { $0.id == id }) else { return }
            withAnimation(Self.move) { self.photos.insert(self.photos.remove(at: index), at: 0) }
        },
        .init("Remove", icon: .symbol("trash.fill")) { [weak self] key in
            guard let self, let id = key.base as? Int else { return }
            withAnimation(Self.move) { self.photos.removeAll { $0.id == id } }
        },
    ])

    private static let move = Animation.spring(duration: 0.6, bounce: 0.25)

    func shuffle() {
        withAnimation(Self.move) { photos.shuffle() }
    }
}

struct GalleryGrid: View {
    let gallery: Gallery
    @Environment(\.materialColors) private var colors

    var body: some View {
        // Not a scroll view: the shader can't see into one. Only the photos
        // that fit are shown, and a shuffle brings in the others.
        GeometryReader { proxy in
            let room = CGSize(width: proxy.size.width - 16, height: proxy.size.height - 76)
            let bento = BentoLayout(filling: room, with: gallery.photos.count)
            let fitting = bento.capacity(in: room)
            VStack(alignment: .leading, spacing: 0) {
                Text("Photos")
                    .materialTextStyle(\.headlineLargeEmphasized)
                    .foregroundStyle(colors.onSurface.color)
                    .padding(.horizontal, 8)
                    .frame(height: 60)
                bento {
                    ForEach(gallery.photos.prefix(fitting)) { photo in
                        PhotoView(photo: photo, isFavorite: gallery.favorites.contains(photo.id))
                            // The lifted copy stands in for it.
                            .opacity(gallery.menu.sourceKey == AnyHashable(photo.id) ? 0 : 1)
                            .glassRadialMenuSource(gallery.menu, key: photo.id)
                            .transition(.scale(scale: 0.6).combined(with: .opacity))
                    }
                }
            }
            .padding(.horizontal, 8)
        }
        .background { colors.surface.color.ignoresSafeArea() }
        .glassRadialMenuBackdrop(gallery.menu) { key in
            if let photo = gallery.photos.first(where: { AnyHashable($0.id) == key }) {
                PhotoView(photo: photo, isFavorite: gallery.favorites.contains(photo.id))
            }
        }
    }
}

/// Squares in blocks of six: a large one with two beside it, then a row of
/// three. Every other block is mirrored.
struct BentoLayout: Layout {
    let blocks: Int
    private let spacing = 8.0

    /// Column, row and side of each place in a block, in cells.
    private static let places = [(0, 0, 2), (2, 0, 1), (2, 1, 1), (0, 2, 1), (1, 2, 1), (2, 2, 1)]

    /// As many blocks across as suit the width, as long as there are enough
    /// photos to reach the bottom.
    init(filling size: CGSize, with count: Int) {
        let most = max(Int((Double(size.width) / 390).rounded()), 1)
        blocks = (1...most).last { BentoLayout(blocks: $0).capacity(in: size) <= count } ?? 1
    }

    init(blocks: Int) { self.blocks = blocks }

    private func cell(_ width: Double) -> Double {
        max((width - spacing * Double(blocks * 3 - 1)) / Double(blocks * 3), 1)
    }

    /// How many photos cover `size`, the last row running off its end.
    func capacity(in size: CGSize) -> Int {
        let block = 3 * (cell(Double(size.width)) + spacing)
        return max(Int((Double(size.height) / block).rounded(.up)), 1) * blocks * 6
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = Double(proposal.width ?? 390)
        let rows = (subviews.count + blocks * 6 - 1) / (blocks * 6)
        return CGSize(width: width, height: Double(rows) * 3 * (cell(width) + spacing))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let step = cell(Double(bounds.width)) + spacing
        for (index, subview) in subviews.enumerated() {
            let block = index / 6
            let (column, row, side) = Self.places[index % 6]
            let place = (block / blocks + block % blocks) % 2 == 0 ? column : 3 - column - side
            let length = Double(side) * step - spacing
            subview.place(
                at: CGPoint(
                    x: Double(bounds.minX) + Double(block % blocks * 3 + place) * step,
                    y: Double(bounds.minY) + Double(block / blocks * 3 + row) * step
                ),
                anchor: .topLeading,
                proposal: ProposedViewSize(width: length, height: length)
            )
        }
    }
}

struct PhotoView: View {
    let photo: Photo
    let isFavorite: Bool

    var body: some View {
        Color.clear
            .overlay {
                if let image = photo.image { Image(decorative: image, scale: 1).resizable().scaledToFill() }
            }
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .contentShape(RoundedRectangle(cornerRadius: 20))
            .overlay(alignment: .topTrailing) {
                if isFavorite { Image(systemName: "heart.fill").foregroundStyle(.white).padding(10) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(photo.title)\(isFavorite ? ", favorite" : "")")
    }
}
