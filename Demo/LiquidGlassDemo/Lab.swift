import LiquidGlassMaterialKit
import SwiftUI

/// The glass lab, over the backdrop picked in the settings.
struct LabView: View {
    let settings: ThemeSettings
    @Environment(\.colorScheme) private var systemScheme

    var body: some View {
        GlassScope(renderer: settings.labRenderer) {
            BackdropView(settings: settings)
        } glass: {
            GlassLab()
        }
        .materialTheme(seed: settings.seed, style: settings.style, dark: settings.isDark(systemScheme))
        .navigationTitle("Glass lab")
    }
}

/// Two loose drops: drag one near the other to see them merge. The sliders
/// reshape the glass.
struct GlassLab: View {
    @State private var offset = CGSize(width: 0, height: -90)
    @State private var start = CGSize(width: 0, height: -90)
    @State private var group = GlassGroup(mergeRadius: 60)
    @State private var appearance = GlassAppearance()
    @Environment(\.materialColors) private var colors

    var body: some View {
        VStack {
            ZStack {
                Text("Stay")
                    .materialTextStyle(\.titleLarge)
                    .frame(width: 160, height: 110)
                    .glass(cornerRadius: 36, tint: colors.primaryContainer.opacity(0.4), group: group, appearance: appearance)
                    .offset(y: 70)
                Text("Drag")
                    .materialTextStyle(\.titleMedium)
                    .frame(width: 100, height: 100)
                    .contentShape(Circle())
                    .glass(cornerRadius: 50, tint: colors.tertiaryContainer.opacity(0.4), group: group, appearance: appearance)
                    .offset(offset)
                    .gesture(
                        DragGesture()
                            .onChanged {
                                offset = CGSize(
                                    width: start.width + $0.translation.width, height: start.height + $0.translation.height
                                )
                            }
                            .onEnded { _ in start = offset }
                    )
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            VStack(spacing: 4) {
                slider("Merge", $group.mergeRadius, 0...120)
                slider("Bevel", $appearance.bevelWidth, 2...60)
                slider("Extrusion", $appearance.extrusion, 0...60)
                slider("Refraction", $appearance.strength, 0...240)
                slider("Aberration", $appearance.aberration, 0...80)
                slider("Blur", $appearance.blurRadius, 0...20)
            }
            .padding(16)
            .frame(maxWidth: 420)
            .background(colors.surfaceContainer.color, in: RoundedRectangle(cornerRadius: 24))
            .padding(.horizontal, 16)
        }
    }

    private func slider(_ title: String, _ value: Binding<Double>, _ range: ClosedRange<Double>) -> some View {
        HStack {
            Text(title).materialTextStyle(\.labelLarge).frame(width: 90, alignment: .leading)
            Slider(value: value, in: range) { Text(title) }.labelsHidden()
            Text("\(Int(value.wrappedValue))").materialTextStyle(\.labelSmall).frame(width: 36, alignment: .trailing)
        }
    }
}
