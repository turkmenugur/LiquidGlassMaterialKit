import LiquidGlassMaterialKit
import SwiftUI

/// A place to look at, with a satellite photo of it.
struct Place {
    let name: String
    let country: String
    let photo: String
    let coordinates: String
    let facts: [(value: String, label: String)]

    static let all = [
        Place(
            name: "Moraine Lake", country: "Canada", photo: "moraine", coordinates: "51.33° N  116.18° W",
            facts: [("1,884 m", "Elevation"), ("14 m", "Deepest"), ("Jun–Oct", "Season")]
        ),
        Place(
            name: "Lofoten", country: "Norway", photo: "lofoten", coordinates: "68.08° N  13.45° E",
            facts: [("1,161 m", "Highest"), ("24,500", "People"), ("May–Sep", "Season")]
        ),
        Place(
            name: "Lençóis", country: "Brazil", photo: "lencois", coordinates: "2.55° S  43.05° W",
            facts: [("1,550 km²", "Park"), ("40 m", "Dunes"), ("Jun–Sep", "Season")]
        ),
    ]
}

@MainActor
@Observable
final class Explorer {
    var index = 0 {
        didSet { if index != oldValue { pan = .zero; zoom = 1 } }
    }
    var pan = CGSize.zero
    var zoom = 1.0
    var saved: Set<String> = []

    var place: Place { Place.all[index] }
}

/// The photo behind the glass. Drag it to watch the glass bend it.
struct ExploreBackdrop: View {
    let explorer: Explorer
    @State private var start: CGSize?

    var body: some View {
        GeometryReader { proxy in
            let side = max(proxy.size.width, proxy.size.height) * 1.25 * explorer.zoom
            let reach = CGSize(width: (side - proxy.size.width) / 2, height: (side - proxy.size.height) / 2)
            ZStack {
                Color.black
                if let image = Art.image(explorer.place.photo) {
                    Image(decorative: image, scale: 1)
                        .resizable()
                        .frame(width: side, height: side)
                        .offset(clamped(explorer.pan, to: reach))
                        .id(explorer.index)
                        .transition(.opacity)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .overlay(alignment: .top) {
                // Shade for the status bar.
                LinearGradient(colors: [.black.opacity(0.55), .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: 110)
                    .allowsHitTesting(false)
            }
            .clipped()
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 2)
                    .onChanged { value in
                        let from = start ?? clamped(explorer.pan, to: reach)
                        start = from
                        explorer.pan = clamped(
                            CGSize(width: from.width + value.translation.width, height: from.height + value.translation.height),
                            to: reach
                        )
                    }
                    .onEnded { _ in start = nil }
            )
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 0.5), value: explorer.index)
        .accessibilityLabel("Satellite photo of \(explorer.place.name)")
    }

    private func clamped(_ size: CGSize, to reach: CGSize) -> CGSize {
        CGSize(width: min(max(size.width, -reach.width), reach.width), height: min(max(size.height, -reach.height), reach.height))
    }
}

/// The controls of a small travel app, all of them glass.
struct ExplorePage: View {
    @Bindable var explorer: Explorer
    @Bindable var settings: ThemeSettings
    @State private var isRouteOpen = false
    @State private var zoomGroup = GlassGroup(mergeRadius: 24)
    @Environment(\.materialColors) private var colors

    var body: some View {
        let place = explorer.place
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 0) {
                Text(place.name).materialTextStyle(\.titleLargeEmphasized)
                Text(place.coordinates).materialTextStyle(\.labelSmall)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
            .glass(cornerRadius: 28, tint: panel, appearance: GlassAppearance().sized(for: 56))
            .accessibilityElement(children: .combine)

            if #available(iOS 26, macOS 26, *) {
                GlassButtonGroup(selection: renderer, count: 2, size: .small) { index in
                    Text(["Ours", "Apple"][index])
                }
            }

            Spacer(minLength: 0)

            VStack(spacing: 12) {
                GlassIconButton("Zoom in", icon: .symbol("plus"), size: .small) { zoom(by: 1.4) }
                GlassIconButton("Zoom out", icon: .symbol("minus"), size: .small) { zoom(by: 1 / 1.4) }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)

            GlassButtonGroup(selection: $explorer.index, count: Place.all.count, size: .small, fillsWidth: true) { index in
                Text(["Moraine", "Lofoten", "Lençóis"][index])
            }

            HStack(spacing: 0) {
                ForEach(place.facts, id: \.label) { fact in
                    VStack(spacing: 2) {
                        Text(fact.value).materialTextStyle(\.titleMediumEmphasized)
                        Text(fact.label).materialTextStyle(\.bodySmall)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 16)
            .glass(cornerRadius: 28, tint: panel, appearance: GlassAppearance().sized(for: 72))

            HStack(spacing: 12) {
                GlassSplitButton(isChecked: $isRouteOpen, action: {}) {
                    Image(systemName: "arrow.triangle.turn.up.right.diamond.fill")
                    Text("Directions")
                }
                Spacer(minLength: 0)
                GlassIconButton(
                    "Save", icon: .symbol(isSaved ? "heart.fill" : "heart"),
                    container: isSaved ? colors.primary : nil, content: isSaved ? colors.onPrimary : nil
                ) {
                    explorer.saved.formSymmetricDifference([place.name])
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: 440)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .glassTintOpacity(0.7)
    }

    private var panel: MaterialColor { colors.surface.opacity(0.7) }
    private var isSaved: Bool { explorer.saved.contains(explorer.place.name) }

    private var renderer: Binding<Int> {
        Binding(get: { settings.usesSystemGlass ? 1 : 0 }, set: { settings.usesSystemGlass = $0 == 1 })
    }

    private func zoom(by factor: Double) {
        withAnimation(.spring(duration: 0.5)) { explorer.zoom = min(max(explorer.zoom * factor, 1), 3) }
    }
}
