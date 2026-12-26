import LiquidGlassMaterialKit
import PhotosUI
import SwiftUI

struct SettingsView: View {
    @Bindable var settings: ThemeSettings
    @State private var pickedPhoto: PhotosPickerItem?
    @State private var photoFailed = false
    #if os(macOS)
    @State private var wallpaperNote: String?
    #endif
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Seed color") {
                    swatches(ThemeSettings.presets)
                    if !settings.wallpaperSeeds.isEmpty { swatches(settings.wallpaperSeeds) }
                    #if os(macOS)
                    Button("Use desktop wallpaper", action: useWallpaper)
                    if let wallpaperNote { Text(wallpaperNote).foregroundStyle(.secondary) }
                    #endif
                    PhotosPicker("Take colors from a photo…", selection: $pickedPhoto, matching: .images)
                    if photoFailed { Text("That photo couldn't be read.").foregroundStyle(.secondary) }
                }
                Section("Theme") {
                    Picker("Palette style", selection: $settings.style) {
                        ForEach(PaletteStyle.allCases, id: \.self) { Text(String(describing: $0)).tag($0) }
                    }
                    Picker("Appearance", selection: $settings.appearance) {
                        ForEach(ThemeSettings.Appearance.allCases) { Text($0.rawValue).tag($0) }
                    }
                    Toggle("Expressive motion", isOn: $settings.isExpressive)
                }
                Section("Glass") {
                    NavigationLink("Glass lab") { LabView(settings: settings) }
                    Picker("Lab backdrop", selection: $settings.backdrop) {
                        ForEach(ThemeSettings.Backdrop.allCases) { Text($0.rawValue).tag($0) }
                    }
                    if #available(iOS 26, macOS 26, *) {
                        Toggle("Apple Liquid Glass renderer", isOn: $settings.usesSystemGlass)
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        #if os(macOS)
        .frame(width: 460, height: 560)
        #endif
        .onChange(of: pickedPhoto) { _, item in
            guard let item else { return }
            Task {
                guard let data = try? await item.loadTransferable(type: Data.self) else {
                    photoFailed = true
                    return
                }
                photoFailed = false
                await settings.use(photo: data)
            }
        }
    }

    private func swatches(_ seeds: [MaterialColor]) -> some View {
        HStack(spacing: 10) {
            ForEach(seeds, id: \.self) { seed in
                Button { settings.seed = seed } label: {
                    Circle()
                        .fill(seed.color)
                        .frame(width: 32, height: 32)
                        .overlay { if settings.seed == seed { Circle().strokeBorder(.primary, lineWidth: 3) } }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(String(format: "Seed #%06X", seed.argb & 0xFFFFFF))
                .accessibilityAddTraits(settings.seed == seed ? .isSelected : [])
            }
        }
    }

    #if os(macOS)
    private func useWallpaper() {
        wallpaperNote = nil
        var result = DesktopWallpaper.seeds()
        if case .needsPermission(let url) = result { result = DesktopWallpaper.requestAccess(to: url) }
        switch result {
        case .seeds(let seeds): settings.use(seeds: seeds)
        case .needsPermission: wallpaperNote = "Without access to the picture, there are no colors to take."
        case .unavailable: wallpaperNote = "This wallpaper has no image file. Take the colors from a photo instead."
        }
    }
    #endif
}
