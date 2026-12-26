import XCTest
@testable import LiquidGlassMaterialKitCore

final class GeometryTests: XCTestCase {
    func testPressedCorners() {
        XCTAssertEqual(PressShape.corner(height: 20), 8)
        XCTAssertEqual(PressShape.corner(height: 56), 16)
        XCTAssertEqual(PressShape.corner(height: 60), 16)
        XCTAssertEqual(PressShape.corner(height: 80), 18)
        XCTAssertEqual(PressShape.corner(height: 500), 24)
    }

    func testPressesKeepTheTotal() {
        let trade = PressTrade(press: [0.9, 0.2, 1.05], shove: [0.4, -0.1, 0.7], growth: [10, 20, 14])
        XCTAssertEqual(trade.sizes.reduce(0, +) + trade.gaps.reduce(0, +), 0, accuracy: 1e-9)
    }

    func testTravelPhases() {
        let tucked = TravelPhases(expansion: 0)
        XCTAssertEqual(tucked.scale, 0, accuracy: 1e-9)
        XCTAssertEqual(tucked.merge, 0)
        let out = TravelPhases(expansion: 1)
        XCTAssertEqual([out.scale, out.widen, out.contentOpacity, out.merge], [1, 1, 1, 0])
        XCTAssertEqual(TravelPhases(expansion: 0.5).merge, 1)
        XCTAssertEqual(TravelPhases(expansion: 0.7).contentOpacity, 0)
    }

    func testAppearanceSizing() {
        let look = GlassAppearance()
        XCTAssertEqual(look.sized(for: 96), look)
        XCTAssertEqual(look.sized(for: 56).bevelWidth, 12)
        XCTAssertEqual(look.sized(for: 48).bevelWidth, 10)
        XCTAssertEqual(look.sized(for: 10).extrusion, 2.5)
        XCTAssertEqual(look.sized(for: 136).bevelWidth, 28)
    }

    func testUniformLayout() {
        let shape = GlassShape(
            center: .init(x: 50, y: 60), halfSize: .init(width: 20, height: 10),
            radii: [1, 2, 3, 4], tint: .white, mergeRadius: 5
        )
        let uniforms = GlassUniforms(
            [GlassBatch(shapes: Array(repeating: shape, count: 10), appearance: GlassAppearance())],
            origin: .init(x: 10, y: 0)
        )
        XCTAssertEqual(uniforms.shapes.count, GlassBatch.maxShapes * GlassUniforms.shapeStride)
        XCTAssertEqual(uniforms.batches.count, GlassUniforms.batchStride)
        XCTAssertEqual(Array(uniforms.shapes[0..<8]), [40, 60, 20, 10, 1, 2, 3, 4])
        XCTAssertEqual(Array(uniforms.batches[0..<6]), [0, 8, 13, 43, 67, 77])
        XCTAssertTrue(GlassUniforms([]).isEmpty)
    }
}

final class LegibilityTests: XCTestCase {
    private let batch = GlassBatch(
        shapes: [GlassShape(
            center: .init(x: 0, y: 0), halfSize: .init(width: 50, height: 28), radii: [8, 8, 8, 8],
            tint: MaterialColor(hex: 0x336699).opacity(0.3), mergeRadius: 0
        )],
        appearance: GlassAppearance()
    )

    func testOrdinarySettingsChangeNothing() {
        let settings = GlassLegibility(reducesTransparency: false, increasesContrast: false, surface: .white)
        XCTAssertEqual(settings.applied(to: batch), batch)
    }

    func testReduceTransparencyFrostsTheGlass() {
        let settings = GlassLegibility(reducesTransparency: true, increasesContrast: false, surface: .white)
        let result = settings.applied(to: batch)
        XCTAssertGreaterThan(result.shapes[0].tint.alpha, 0.9)
        XCTAssertEqual(result.appearance.strength, 0)
        XCTAssertGreaterThan(result.appearance.blurRadius, batch.appearance.blurRadius)
        XCTAssertEqual(result.outline, 0)
    }

    func testIncreaseContrastDrawsALineThatStandsOut() {
        let light = GlassLegibility(reducesTransparency: false, increasesContrast: true, surface: .white)
        let dark = GlassLegibility(reducesTransparency: false, increasesContrast: true, surface: .black)
        XCTAssertEqual(light.applied(to: batch).outline, 1)
        XCTAssertEqual(dark.applied(to: batch).outline, -1)
        XCTAssertEqual(GlassUniforms([light.applied(to: batch)]).batches.last, 1)
    }

    func testAStrongTintKeepsItsColor() {
        var strong = batch
        strong.shapes[0].tint = MaterialColor(hex: 0x336699).opacity(0.7)
        let settings = GlassLegibility(reducesTransparency: false, increasesContrast: true, surface: .white)
        XCTAssertEqual(settings.applied(to: strong).shapes[0].tint, MaterialColor(hex: 0x336699).opacity(0.85))
    }
}
