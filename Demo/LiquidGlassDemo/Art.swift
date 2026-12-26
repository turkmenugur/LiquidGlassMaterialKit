import Foundation
import ImageIO
import LiquidGlassMaterialKit

/// The bundled pictures, each decoded once.
@MainActor
enum Art {
    private static var images: [String: CGImage] = [:]
    private static var cuts: [Cut: CGImage] = [:]
    private static var seeds: [String: MaterialColor] = [:]

    static func image(_ name: String) -> CGImage? {
        if let image = images[name] { return image }
        guard let url = Bundle.main.url(forResource: name, withExtension: "jpg"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(
                  source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary
              ) else { return nil }
        images[name] = image
        return image
    }

    /// A square of a picture, in fractions of it, at the size it's shown.
    struct Cut: Hashable {
        let name: String
        var x = 0.0
        var y = 0.0
        var side = 1.0
        var pixels = 800
    }

    /// A small copy of part of a picture. Drawing the whole picture into a
    /// small view on every frame is what makes an animation over it stutter.
    static func image(_ cut: Cut) -> CGImage? {
        if let image = cuts[cut] { return image }
        guard let picture = image(cut.name) else { return nil }
        let width = Double(picture.width)
        let square = CGRect(x: cut.x * width, y: cut.y * width, width: cut.side * width, height: cut.side * width)
        guard let part = picture.cropping(to: square),
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                  data: nil, width: cut.pixels, height: cut.pixels, bitsPerComponent: 8, bytesPerRow: 0,
                  space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
              ) else { return nil }
        context.interpolationQuality = .high
        context.draw(part, in: CGRect(x: 0, y: 0, width: cut.pixels, height: cut.pixels))
        let image = context.makeImage()
        cuts[cut] = image
        return image
    }

    /// Makes the small copies ahead of time, a few milliseconds at a time.
    static func warmUp(_ cuts: [Cut]) async {
        for cut in cuts {
            _ = image(cut)
            await Task.yield()
        }
    }

    /// Finds every picture's seed ahead of time, so that the first change of
    /// theme doesn't have to wait for it.
    static func warmUp(_ names: [String]) async {
        for name in names where seeds[name] == nil {
            guard let picture = image(name).map(Picture.init) else { continue }
            let found = await Task.detached(priority: .utility) { SeedColors.extract(from: picture.image).first }.value
            seeds[name] = found ?? SeedColors.fallback
        }
    }

    /// `CGImage` never changes, so it can cross to another thread.
    private struct Picture: @unchecked Sendable { let image: CGImage }

    /// The theme seed found in a picture.
    static func seed(_ name: String) -> MaterialColor {
        if let seed = seeds[name] { return seed }
        let seed = image(name).flatMap { SeedColors.extract(from: $0).first } ?? SeedColors.fallback
        seeds[name] = seed
        return seed
    }
}
