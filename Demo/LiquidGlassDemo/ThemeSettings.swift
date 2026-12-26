import ImageIO
import LiquidGlassMaterialKit
import SwiftUI

/// Everything the settings sheet can change.
@MainActor
@Observable
final class ThemeSettings {
    enum Backdrop: String, CaseIterable, Identifiable {
        case dots = "Dot grid"
        case shapes = "Shapes"
        case photo = "Your photo"
        case scroll = "Scrolling text"
        var id: Self { self }
    }

    enum Appearance: String, CaseIterable, Identifiable {
        case system = "System"
        case light = "Light"
        case dark = "Dark"
        var id: Self { self }
    }

    static let presets: [MaterialColor] = [
        0x3F6FD8, 0x009688, 0x4CAF50, 0xFFC107, 0xFF7043, 0xE91E63, 0x7E57C2,
    ].map { MaterialColor(hex: $0) }

    var seed = presets[2]
    /// From the desktop picture or a photo.
    var wallpaperSeeds: [MaterialColor] = []
    var photo: CGImage?
    var style = PaletteStyle.tonalSpot
    var appearance = Appearance.system
    var isExpressive = true
    var backdrop = Backdrop.shapes
    var usesSystemGlass = false

    /// Glass over a scroll view has to be drawn inside its content.
    var labRenderer: GlassRenderer {
        if usesSystemGlass { return .system }
        return backdrop == .scroll ? .markedContent : .shader
    }

    func isDark(_ system: ColorScheme) -> Bool {
        switch appearance {
        case .system: system == .dark
        case .light: false
        case .dark: true
        }
    }

    func use(seeds: [MaterialColor]) {
        guard let best = seeds.first else { return }
        wallpaperSeeds = seeds
        seed = best
    }

    /// Takes the theme, and the backdrop, from a photo the user picked.
    func use(photo data: Data) async {
        let decoded = await Task.detached(priority: .userInitiated) { PickedPhoto(data) }.value
        guard let decoded else { return }
        photo = decoded.image
        backdrop = .photo
        use(seeds: decoded.seeds)
    }
}

private struct PickedPhoto: @unchecked Sendable {
    let image: CGImage
    let seeds: [MaterialColor]

    init?(_ data: Data) {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: 2400,
              ] as CFDictionary)
        else { return nil }
        self.image = image
        seeds = SeedColors.extract(from: image)
    }
}
