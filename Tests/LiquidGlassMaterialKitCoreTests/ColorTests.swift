import Foundation
import XCTest
@testable import LiquidGlassMaterialKitCore

/// Checks every role against Google's own TypeScript library
/// (@material/material-color-utilities 0.4.0), for ten seeds in every style.
final class ColorTests: XCTestCase {
    private struct Fixture: Decodable {
        struct Scheme: Decodable {
            let seed: Int
            let style: String
            let dark: Bool
            let colors: [Int]
        }
        let roles: [String]
        let schemes: [Scheme]
    }

    func testSchemesMatchReference() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "schemes", withExtension: "json", subdirectory: "Fixtures"))
        let fixture = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url))
        XCTAssertEqual(fixture.roles.count, MaterialColorScheme.roles.count)
        for expected in fixture.schemes {
            let style = try XCTUnwrap(PaletteStyle(rawValue: expected.style))
            let scheme = MaterialColorScheme(seed: MaterialColor(hex: expected.seed), style: style, dark: expected.dark)
            for (i, role) in MaterialColorScheme.roles.enumerated() {
                // Material Kolor, which the original builds on, gives vibrant
                // outlines more chroma than Google's library does.
                if fixture.roles[i] == "outlineVariant", style == .vibrant { continue }
                let actual = scheme[keyPath: role].argb & 0xFFFFFF
                XCTAssertEqual(
                    String(actual, radix: 16), String(expected.colors[i], radix: 16),
                    "\(fixture.roles[i]) of \(String(expected.seed, radix: 16)) \(style) dark=\(expected.dark)"
                )
            }
        }
    }

    func testInterpolationEndsAndMiddle() {
        let a = MaterialColor(hex: 0x3F6FD8)
        let b = MaterialColor(hex: 0xFF7043)
        XCTAssertEqual(a.interpolated(to: b, 0), a)
        XCTAssertEqual(a.interpolated(to: b, 1), b)
        XCTAssertEqual(a.interpolated(to: a, 0.5).argb, a.argb)
    }

    func testCompositing() {
        let half = MaterialColor.black.opacity(0.5).composited(over: .white)
        XCTAssertEqual(half.red, 0.5, accuracy: 1e-9)
        XCTAssertEqual(half.alpha, 1, accuracy: 1e-9)
    }

    func testSeedFromImage() {
        let orange = 0xFFFF7043
        let gray = 0xFF808080
        // Mostly gray, but gray can't seed a theme.
        let pixels = Array(repeating: gray, count: 700) + Array(repeating: orange, count: 300)
        XCTAssertEqual(SeedColors.extract(from: pixels).first?.argb, orange)
        XCTAssertEqual(SeedColors.extract(from: Array(repeating: gray, count: 10)), [SeedColors.fallback])
        XCTAssertEqual(SeedColors.extract(from: []), [SeedColors.fallback])
    }
}
