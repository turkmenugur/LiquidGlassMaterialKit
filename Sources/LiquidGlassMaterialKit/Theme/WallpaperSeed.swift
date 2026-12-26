import CoreGraphics
import Foundation
import ImageIO
import LiquidGlassMaterialKitCore
#if os(macOS)
import AppKit
import UniformTypeIdentifiers
#endif

extension SeedColors {
    /// The best theme seeds in an image, best first.
    public static func extract(from image: CGImage, count: Int = 4) -> [MaterialColor] {
        extract(from: pixels(of: image), count: count)
    }

    /// The best theme seeds in an image file's data, best first. Nil if it
    /// isn't an image. Decodes only a thumbnail, so big photos are fine; do it
    /// off the main thread all the same.
    public static func extract(from data: Data, count: Int = 4) -> [MaterialColor]? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil), let image = thumbnail(source) else { return nil }
        return extract(from: image, count: count)
    }

    static func thumbnail(_ source: CGImageSource) -> CGImage? {
        CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 128,
        ] as CFDictionary)
    }

    /// The image in sRGB, at most 128 pixels a side, transparent pixels left out.
    private static func pixels(of image: CGImage) -> [Int] {
        let shrink = min(1, 128 / Double(max(image.width, image.height, 1)))
        let width = max(Int(Double(image.width) * shrink), 1)
        let height = max(Int(Double(image.height) * shrink), 1)
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(
                      data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                      bytesPerRow: width * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                  ) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return [] }
        return stride(from: 0, to: bytes.count, by: 4).compactMap { i in
            guard bytes[i + 3] == 255 else { return nil }
            return 0xFF << 24 | Int(bytes[i]) << 16 | Int(bytes[i + 1]) << 8 | Int(bytes[i + 2])
        }
    }
}

#if os(macOS)
/// Seeds the theme from the Mac's desktop picture.
///
/// macOS says where the picture is, but the App Sandbox only lets an app read
/// files the user has pointed at (Apple's own ship in a readable place). So a
/// sandboxed app gets `.needsPermission` for a picture of the user's own, and
/// `requestAccess` asks for it once.
///
/// Needs the `com.apple.security.files.user-selected.read-only` and
/// `com.apple.security.files.bookmarks.app-scope` entitlements to ask and to
/// remember the answer.
@MainActor
public enum DesktopWallpaper {
    public enum Result: Equatable {
        case seeds([MaterialColor])
        /// It's there, but the sandbox won't let the app read it yet.
        case needsPermission(URL)
        /// A moving or generated wallpaper with no image file, or no screen.
        case unavailable
    }

    private static let bookmarksKey = "LiquidGlassMaterialKit.wallpaperBookmarks"

    /// The seeds of the picture on `screen`'s current space; without one,
    /// the screen with the keyboard focus.
    public static func seeds(for screen: NSScreen? = nil) -> Result {
        guard let screen = screen ?? .main, let url = NSWorkspace.shared.desktopImageURL(for: screen) else { return .unavailable }
        if let seeds = read(url) { return .seeds(seeds) }
        if let granted = bookmarkedURL(covering: url) {
            let scoped = granted.startAccessingSecurityScopedResource()
            defer { if scoped { granted.stopAccessingSecurityScopedResource() } }
            if let seeds = read(url) { return .seeds(seeds) }
        }
        var isDirectory: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory)
        if exists, isDirectory.boolValue || FileManager.default.isReadableFile(atPath: url.path) {
            // Readable, but not a picture.
            return .unavailable
        }
        return .needsPermission(url)
    }

    /// Asks for the picture, with it (or its folder) already selected, and
    /// remembers the answer. Picking the folder covers every picture in it.
    public static func requestAccess(to url: URL) -> Result {
        let panel = NSOpenPanel()
        panel.directoryURL = url
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.image, .folder]
        guard panel.runModal() == .OK, let picked = panel.url else { return .needsPermission(url) }
        if let bookmark = try? picked.bookmarkData(options: [.withSecurityScope, .securityScopeAllowOnlyReadAccess]) {
            var all = UserDefaults.standard.dictionary(forKey: bookmarksKey) as? [String: Data] ?? [:]
            all[picked.path] = bookmark
            UserDefaults.standard.set(all, forKey: bookmarksKey)
        }
        // They may have picked some other image: take it, it's what they want.
        if let seeds = read(picked) ?? read(url) { return .seeds(seeds) }
        return .unavailable
    }

    private static func read(_ url: URL) -> [MaterialColor]? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = SeedColors.thumbnail(source) else { return nil }
        return SeedColors.extract(from: image)
    }

    private static func bookmarkedURL(covering url: URL) -> URL? {
        let all = UserDefaults.standard.dictionary(forKey: bookmarksKey) as? [String: Data] ?? [:]
        for (path, data) in all where url.path == path || url.path.hasPrefix(path + "/") {
            var stale = false
            if let granted = try? URL(resolvingBookmarkData: data, options: .withSecurityScope, bookmarkDataIsStale: &stale) {
                return granted
            }
        }
        return nil
    }
}
#endif
