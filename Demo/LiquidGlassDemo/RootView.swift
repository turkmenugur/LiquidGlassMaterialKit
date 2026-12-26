import LiquidGlassMaterialKit
import SwiftUI

enum Page: String, CaseIterable {
    case explore = "Explore"
    case music = "Music"
    case inbox = "Inbox"
    case home = "Home"
    case photos = "Photos"

    var icon: String {
        switch self {
        case .explore: "map.fill"
        case .music: "music.note"
        case .inbox: "envelope.fill"
        case .home: "house.fill"
        case .photos: "photo.on.rectangle.angled"
        }
    }

    /// The one to open on: Explore, or what the `-page` launch argument names.
    static var initial: Page {
        UserDefaults.standard.string(forKey: "page").flatMap(Page.init(rawValue:)) ?? .explore
    }
}

/// Five small apps, sharing one sheet of glass.
struct RootView: View {
    @State private var settings = ThemeSettings()
    @State private var page = Page.initial
    @State private var showsSettings = false
    @State private var explorer = Explorer()
    @State private var player = Player()
    @State private var inbox = Inbox()
    @State private var house = House()
    @State private var gallery = Gallery()
    /// Each page's glass swells into place as it comes in.
    @State private var entrance = SpringValue(1)
    @Environment(\.colorScheme) private var systemScheme

    var body: some View {
        let motion: MotionScheme = settings.isExpressive ? .expressive : .standard
        GlassScope(renderer: renderer) {
            switch page {
            case .explore: ExploreBackdrop(explorer: explorer)
            case .music: MusicBackdrop(player: player)
            case .inbox: InboxBackdrop(inbox: inbox)
            case .home: HomeBackdrop(house: house)
            case .photos: GalleryGrid(gallery: gallery)
            }
        } glass: {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.bottom, 88)
                .glassShrink(entrance.value)

            GlassIconButton("Settings", icon: .symbol("paintpalette.fill"), size: .small) { showsSettings = true }
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)

            GlassHorizontalFloatingToolbar(
                items: Page.allCases.map { .init($0, label: $0.rawValue, icon: .symbol($0.icon)) },
                selection: $page,
                showsFab: page == .photos,
                fabLabel: "Shuffle",
                fabIcon: .symbol("shuffle")
            ) {
                gallery.shuffle()
            }
            .padding(.bottom, 8)

            if page == .photos { GlassRadialMenu(state: gallery.menu) }
        }
        .materialTheme(seed: seed, style: settings.style, dark: isDark, motion: motion)
        .onChange(of: page) { _, _ in
            entrance.snap(to: 0.7)
            entrance.animate(to: 1, motion.defaultSpatial)
        }
        .task(id: 0) {
            await Art.warmUp(
                Mail.samples.flatMap(\.pictures).map { Art.Cut(name: $0, pixels: 480) } + gallery.photos.map(\.cut)
            )
            await Art.warmUp(Track.all.map(\.cover) + gallery.photos.map(\.source) + Place.all.map(\.photo))
        }
        .sheet(isPresented: $showsSettings) { SettingsView(settings: settings) }
    }

    /// The pages with a picture take their theme from it.
    private var seed: MaterialColor {
        switch page {
        case .explore: Art.seed(explorer.place.photo)
        case .music: Art.seed(player.track.cover)
        case .home: Art.seed("dusk")
        case .photos: gallery.photos.first.map { Art.seed($0.source) } ?? settings.seed
        case .inbox: settings.seed
        }
    }

    /// The music and home pages sit on dark pictures, so they're dark too
    /// unless the settings say light.
    private var isDark: Bool {
        if settings.appearance == .system, page == .music || page == .home { return true }
        return settings.isDark(systemScheme)
    }

    private var renderer: GlassRenderer {
        if settings.usesSystemGlass { return .system }
        return page == .inbox ? .markedContent : .shader
    }

    @ViewBuilder
    private var content: some View {
        switch page {
        case .explore: ExplorePage(explorer: explorer, settings: settings)
        case .music: MusicPage(player: player)
        case .inbox: InboxPage(inbox: inbox)
        case .home: HomePage(house: house)
        case .photos: EmptyView()
        }
    }
}
