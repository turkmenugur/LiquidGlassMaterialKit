# LiquidGlassMaterialKit

**Material 3 Expressive components in liquid glass, for SwiftUI** on iOS, iPadOS and macOS.

Buttons bend and blur what's behind them, squish when you press them, and pour into one another when they get close. Every color comes from one seed, which can be your user's own wallpaper.

<p align="center">
  <img src="Docs/music.jpg" width="30%" alt="A music player: glass seek bar, media controls and volume slider over an album cover">
  <img src="Docs/home.jpg" width="30%" alt="A smart home: glass tiles, sliders and a switch over a sunset">
  <img src="Docs/explore.jpg" width="30%" alt="A travel app: glass controls over a satellite photo of a lake">
</p>
<p align="center">
  <img src="Docs/shuffle.gif" width="60%" alt="The floating toolbar's shuffle button shooting out of its end, and the photos trading places">
</p>

## What you get

- **Glass** that refracts, blurs, fringes and merges, drawn by one Metal shader.
- **Eleven components**: split button, button group, icon button, FAB menu, floating toolbar, media controls, seek bar, slider, switch, toggle tile and radial menu.
- **A Material 3 theme**: color schemes from a seed, the type scale in Google Sans Flex, and spring motion.
- **Wallpaper color**: seeds from the Mac's desktop picture, or from any photo.
- **Accessibility**: Reduce Transparency, Increase Contrast, Reduce Motion, Dynamic Type, VoiceOver and the keyboard.

## Status

This is version 0.1. The goal is every Material 3 Expressive component: glass for the controls that float, and solid, themed surfaces for content.

| Group | Components | State |
|---|---|---|
| Floating controls | Split button, button group, icon button, FAB menu, floating toolbar, slider, switch | Ready |
| Extras | Media controls, seek bar, toggle tile, radial menu | Ready |
| Actions and progress | Button, FAB, toggle button, loading and wavy progress indicators | Next |
| Navigation | Navigation bar and rail, app bars, search, tabs | Planned |
| Overlays | Menus, sheets, dialogs, snackbars, tooltips | Planned |
| Content | Cards, lists, chips, text fields, checkboxes, date and time pickers, carousel | Planned |

## Requirements

- iOS 17, iPadOS 17 or macOS 14
- Xcode 26 or later

## Installation

In Xcode, choose **File ▸ Add Package Dependencies…** and enter this repository's URL. To use a local copy, choose **Add Local…** and pick this folder.

Build with Xcode or `xcodebuild`. Plain `swift build` doesn't compile the shader.

## Quick start

Put what's behind the glass in `backdrop`, and your controls in `glass`:

```swift
import LiquidGlassMaterialKit
import SwiftUI

struct PlayerView: View {
    @State private var isPlaying = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GlassScope {
            Image("cover").resizable().scaledToFill().ignoresSafeArea()
        } glass: {
            GlassMediaControls(
                isPlaying: $isPlaying,
                onReplay: { /* back 10 seconds */ },
                onForward: { /* forward 10 seconds */ }
            )
            .padding(.bottom, 24)
        }
        .materialTheme(seed: MaterialColor(hex: 0x4CAF50), dark: colorScheme == .dark)
    }
}
```

## Components

All of these go in a `GlassScope`'s `glass` layer.

### Buttons

```swift
GlassSplitButton(isChecked: $isOpen, action: compose) {
    Image(systemName: "square.and.pencil")
    Text("Compose")
}

GlassButtonGroup(selection: $range, count: 3) { index in
    Text(["Day", "Week", "Month"][index])
}

GlassIconButton("Share", icon: .symbol("square.and.arrow.up")) { share() }
```

`GlassButtonGroup(checked:onChange:)` allows several choices at once. Sizes run from `.extraSmall` to `.extraLarge`.

### FAB menu

<img src="Docs/fab-menu.gif" width="45%" alt="A plus button opening into a glass menu over a list of mail, and closing again">

```swift
GlassFabMenu(isExpanded: $isMenuOpen, items: [
    .init("Reply", icon: .symbol("arrowshape.turn.up.left.fill")) { reply() },
    .init("Archive", icon: .symbol("archivebox.fill")) { archive() },
])
```

Align it to the bottom trailing corner. It takes up to six items, and a press can sweep across them.

### Floating toolbar

```swift
GlassHorizontalFloatingToolbar(
    items: [
        .init(Tab.home, label: "Home", icon: .symbol("house.fill")),
        .init(Tab.search, label: "Search", icon: .symbol("magnifyingglass")),
    ],
    selection: $tab,
    showsFab: tab == .home
) {
    addItem()
}
```

When `showsFab` turns on, the button shoots out of the pill's end and the glass between them stretches until it lets go. Turn it off and it pours back in.

### Media controls

<img src="Docs/media.gif" width="45%" alt="Replay and forward shooting out of the play button as it plays, and sliding back in as it pauses">

```swift
GlassMediaControls(isPlaying: $isPlaying, onReplay: { seek(-10) }, onForward: { seek(10) })

GlassSeekBar(position: $position, duration: track.duration, isPlaying: isPlaying)
```

`GlassMediaControls` is a play pill until it plays. Then replay and forward pour out of its sides. The played part of a `GlassSeekBar` is a wave that travels while it plays and flattens when it's paused or scrubbed.

### Sliders, switches and tiles

```swift
GlassSlider("Brightness", value: $brightness, icon: .symbol("sun.max.fill"))

GlassSwitch("Away mode", isOn: $isAway)

GlassToggleTile("Lights", subtitle: "70%", icon: .symbol("lightbulb.fill"), isOn: $hasLights)
```

A slider is two pieces of glass parted by its handle. Pass `in:` for a range other than 0 to 1. A tile is a pill while off, and squares off as it turns on.

### Radial menu

<img src="Docs/photos-menu.jpg" width="30%" alt="A radial glass menu open around a photo">

A long press opens it, sliding picks an item, and lifting runs it. It has three parts:

```swift
@State private var menu = GlassRadialMenuState(items: [
    .init("Favorite", icon: .symbol("heart.fill")) { key in favorite(key) },
    .init("Remove", icon: .symbol("trash.fill")) { key in remove(key) },
])

GlassScope {
    PhotoGrid(menu: menu)      // each photo has .glassRadialMenuSource(menu, key: photo.id)
        .glassRadialMenuBackdrop(menu) { key in PhotoView(id: key) }
} glass: {
    GlassRadialMenu(state: menu)
}
```

On the Mac its items are in the right-click menu too, and VoiceOver offers them as actions.

### Your own glass

```swift
@State private var group = GlassGroup(mergeRadius: 40)

Text("Hello")
    .materialTextStyle(\.titleMediumEmphasized)
    .padding(24)
    .glass(cornerRadius: 28, tint: colors.primaryContainer.opacity(0.4), group: group)
```

Pieces that share a `GlassGroup`, up to eight, merge as they near each other. `GlassAppearance` sets the bevel, refraction, color fringing and blur. `.glassTintOpacity(0.5)` makes the components inside a view clearer.

## Theme

`.materialTheme(seed:style:dark:)` builds every color role from one seed. Change the seed and the whole interface fades to the new palette. Read the theme anywhere below it:

```swift
@Environment(\.materialColors) private var colors

Text("Now playing")
    .materialTextStyle(\.headlineSmall)
    .foregroundStyle(colors.onSurface.color)
```

### Color from a wallpaper

```swift
// Any platform: from a photo the user picks
let seeds = SeedColors.extract(from: imageData) ?? []

// macOS: from the desktop picture
switch DesktopWallpaper.seeds() {
case .seeds(let seeds): use(seeds)
case .needsPermission(let url): _ = DesktopWallpaper.requestAccess(to: url)
case .unavailable: break
}
```

A sandboxed Mac app has to ask before it can read the user's own picture. Add the `com.apple.security.files.user-selected.read-only` and `com.apple.security.files.bookmarks.app-scope` entitlements. iOS gives apps no access to the wallpaper, so let the user pick it from Photos.

## Choosing a renderer

A SwiftUI shader can't see views drawn by UIKit or AppKit, such as scroll views, lists and video. `GlassScope(renderer:)` has a way around that:

| Renderer | Use it when the backdrop is | Looks like |
|---|---|---|
| `.shader` (default) | drawn by SwiftUI: images, shapes, text, `Canvas` | This package's glass |
| `.markedContent` | a scroll view; put a `GlassScrollView` there | This package's glass |
| `.system` | anything, video and lists included | Apple's Liquid Glass (OS 26 and later) |

With `.system`, the shapes, tints and motion are still the kit's, and only the optics are Apple's.

## System settings

| Setting | `.shader`, `.markedContent` | `.system` |
|---|---|---|
| Reduce Transparency | Frosted, nearly opaque, no refraction | Handled by the system |
| Increase Contrast | Stronger tint, outlined | Handled by the system |
| Reduce Motion | Springs settle without a bounce | Same |
| Liquid Glass slider (OS 27) | Not followed | Followed |

There's no public API that tells an app where the Liquid Glass slider is, so only Apple's own material can follow it.

## Demo app

Open `Demo/LiquidGlassDemo.xcodeproj` and run it on a Mac, an iPhone or an iPad. It's five small apps in one:

| Page | Shows |
|---|---|
| Explore | Split button, button group and icon buttons over a photo you can drag and zoom, with a switch to Apple's glass |
| Music | Media controls, seek bar and slider, themed from the album cover |
| Inbox | FAB menu, filters and a glass search field over a scrolling list |
| Home | Toggle tiles, sliders and a switch that change the light behind them |
| Photos | The toolbar's shuffle button and the radial menu |

The palette button opens the settings: colors, motion, and a lab where you drag drops of glass together.

## License

MIT. See [LICENSE](LICENSE) and [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

## Acknowledgements

The glass shader, the motion values and the first component designs are ported from [MaterialGlass](https://github.com/Rahkeen/MaterialGlass) by Rikin Marfatia.

This project is not affiliated with or endorsed by Google or Apple. Material Design is Google's design system, and Liquid Glass is Apple's.
