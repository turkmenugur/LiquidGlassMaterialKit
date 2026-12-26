import LiquidGlassMaterialKit
import SwiftUI

/// A small smart home. The picture behind it dims and warms with the lights.
@MainActor
@Observable
final class House {
    struct Scene {
        let name: String
        let brightness: Double
        let warmth: Double
    }

    static let scenes = [
        Scene(name: "Day", brightness: 1, warmth: 0.1),
        Scene(name: "Dinner", brightness: 0.7, warmth: 0.8),
        Scene(name: "Movie", brightness: 0.3, warmth: 0.45),
    ]

    var scene = 0 {
        didSet {
            brightness = Self.scenes[scene].brightness
            warmth = Self.scenes[scene].warmth
            hasLights = true
        }
    }
    var brightness = 1.0
    var warmth = 0.1
    var hasLights = true
    var hasMusic = false
    var hasHeating = true
    var isLocked = false
    var isAway = false
}

struct HomeBackdrop: View {
    let house: House

    var body: some View {
        let light = house.hasLights ? house.brightness : 0
        ZStack {
            Color.black
            if let image = Art.image("dusk") {
                Color.clear
                    .overlay { Image(decorative: image, scale: 1).resizable().scaledToFill() }
                    .clipped()
            }
            Color(red: 1, green: 0.5, blue: 0.1).opacity(0.3 * house.warmth * light)
            Color.black.opacity(0.65 * (1 - light))
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 0.35), value: house.scene)
        .animation(.easeInOut(duration: 0.35), value: house.hasLights)
        .accessibilityHidden(true)
    }
}

struct HomePage: View {
    @Bindable var house: House

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Living room").materialTextStyle(\.titleLarge)
                Text("21.5°").materialTextStyle(\.displayLarge)
                Text("Sunset in 12 minutes").materialTextStyle(\.bodyLarge).opacity(0.85)
            }
            .foregroundStyle(.white)
            .accessibilityElement(children: .combine)

            Spacer(minLength: 0)

            GlassButtonGroup(selection: $house.scene, count: House.scenes.count, size: .small, fillsWidth: true) { index in
                Text(House.scenes[index].name)
            }
            HStack(spacing: 12) {
                GlassToggleTile(
                    "Lights", subtitle: house.hasLights ? "\(Int((house.brightness * 100).rounded()))%" : "Off",
                    icon: .symbol("lightbulb.fill"), isOn: $house.hasLights
                )
                GlassToggleTile(
                    "Speaker", subtitle: house.hasMusic ? "Playing" : "Off",
                    icon: .symbol("hifispeaker.fill"), isOn: $house.hasMusic
                )
            }
            HStack(spacing: 12) {
                GlassToggleTile(
                    "Heating", subtitle: house.hasHeating ? "To 22°" : "Off",
                    icon: .symbol("thermometer.medium"), isOn: $house.hasHeating
                )
                GlassToggleTile(
                    "Front door", subtitle: house.isLocked ? "Locked" : "Unlocked",
                    icon: .symbol(house.isLocked ? "lock.fill" : "lock.open.fill"), isOn: $house.isLocked
                )
            }
            GlassSlider("Brightness", value: $house.brightness, icon: .symbol("sun.max.fill"), height: 48)
                .disabled(!house.hasLights)
            GlassSlider("Warmth", value: $house.warmth, icon: .symbol("flame.fill"), height: 48)
                .disabled(!house.hasLights)
            HStack {
                Text("Away mode").materialTextStyle(\.titleMedium).foregroundStyle(.white).accessibilityHidden(true)
                Spacer()
                GlassSwitch("Away mode", isOn: $house.isAway)
            }
            .padding(.horizontal, 4)
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 12)
        .frame(maxWidth: 480)
        .frame(maxHeight: .infinity)
    }
}
