import XCTest
@testable import LiquidGlassMaterialKitCore

final class LayoutTests: XCTestCase {
    private func assertEqual(_ a: CGRect, _ b: CGRect, file: StaticString = #filePath, line: UInt = #line) {
        for (x, y) in [(a.minX, b.minX), (a.minY, b.minY), (a.width, b.width), (a.height, b.height)] {
            XCTAssertEqual(x, y, accuracy: 1e-9, "\(a) vs \(b)", file: file, line: line)
        }
    }

    func testMediaControlsAtRest() {
        let zero = [0.0, 0, 0]
        let out = MediaControlsLayout.frames(expansion: 1, press: zero, shove: zero)
        XCTAssertEqual(out.size, CGSize(width: 272, height: 96))
        assertEqual(out.frames[1], CGRect(x: 72, y: 0, width: 128, height: 96))
        assertEqual(out.frames[2], CGRect(x: 208, y: 0, width: 64, height: 96))

        let tucked = MediaControlsLayout.frames(expansion: 0, press: zero, shove: zero)
        XCTAssertEqual(tucked.size.width, 128)
        XCTAssertTrue(tucked.frames[1].contains(tucked.frames[0]))
        XCTAssertTrue(tucked.frames[1].contains(tucked.frames[2]))
    }

    func testPressesKeepWidthsAndReopenGaps() {
        for (press, shove) in [([1.0, 0, 0], [0.0, 0, 0]), ([1, 0, 0], [1, 0, 0]), ([0, 1, 0], [0, 0.5, 0])] {
            let media = MediaControlsLayout.frames(expansion: 1, press: press, shove: shove)
            XCTAssertEqual(media.size.width, 272, accuracy: 1e-9)
        }
        // Held: the neighbor has given way, so the gap is back.
        let held = MediaControlsLayout.frames(expansion: 1, press: [1, 0, 0], shove: [1, 0, 0])
        XCTAssertEqual(held.frames[1].minX - held.frames[0].maxX, 8, accuracy: 1e-9)

        let split = SplitButtonLayout.frames(natural: (120, 56), height: 56, gap: 4, press: [1, 0], shove: [0.3, 0])
        XCTAssertEqual(split.frames[1].maxX, 180, accuracy: 1e-9)
        XCTAssertEqual(split.size.width, 180, accuracy: 1e-9)

        let group = ButtonGroupLayout.frames(natural: [80, 90, 70], fill: nil, height: 56, gap: 4, press: [0, 1, 0])
        XCTAssertEqual(group.frames[2].maxX, 248, accuracy: 1e-9)
        XCTAssertEqual(group.frames[1].width, 90 * 1.12, accuracy: 1e-9)
    }

    func testSplitButtonCollapse() {
        let folded = SplitButtonLayout.frames(
            natural: (120, 56), height: 56, gap: 4, press: [0, 0], shove: [0, 0], collapse: 1, collapsedWidth: 72
        )
        XCTAssertEqual(folded.size.width, 72)
        assertEqual(folded.frames[1], CGRect(x: 0, y: 0, width: 72, height: 56))
    }

    func testButtonGroupFills() {
        let group = ButtonGroupLayout.frames(natural: [80, 90], fill: 304, height: 56, gap: 4, press: [0, 0])
        XCTAssertEqual(group.frames.map(\.width), [150, 150])
    }

    func testFabMenu() {
        func menu(_ expansion: Double, press: [Double] = [0, 0, 0], shove: [Double] = [0, 0, 0]) -> PieceFrames {
            FabMenuLayout.frames(.init(
                naturalWidths: [120, 140], fab: 80, checked: expansion, expansions: [expansion, expansion],
                press: press, shove: shove, linked: expansion > 0
            ))
        }
        let closed = menu(0)
        assertEqual(closed.frames[2], CGRect(x: 60, y: 124, width: 80, height: 80))
        XCTAssertTrue(closed.frames[2].contains(closed.frames[0]))
        let open = menu(1)
        assertEqual(open.frames[0], CGRect(x: 20, y: 60, width: 120, height: 56))
        assertEqual(open.frames[1], CGRect(x: 0, y: 0, width: 140, height: 56))
        assertEqual(open.frames[2], CGRect(x: 84, y: 124, width: 56, height: 56))
        XCTAssertEqual(open.size, closed.size)
        // A held press leaves both ends of the stack where they were.
        let held = menu(1, press: [0, 1, 0], shove: [0, 1, 0])
        XCTAssertEqual(held.frames[1].minY, 0, accuracy: 1e-9)
        XCTAssertEqual(held.frames[2].maxY, 180, accuracy: 1e-9)
    }

    func testFabMenuSweepIsSticky() {
        let items = [CGRect(x: 0, y: 60, width: 100, height: 56), CGRect(x: 0, y: 0, width: 100, height: 56)]
        let gap = CGPoint(x: 50, y: 58)
        XCTAssertEqual(FabMenuLayout.item(at: gap, in: items, current: 0), 0)
        XCTAssertEqual(FabMenuLayout.item(at: gap, in: items, current: 1), 1)
        XCTAssertNil(FabMenuLayout.item(at: gap, in: items, current: nil))
    }

    func testToolbar() {
        let out = ToolbarLayout.frames(pillWidth: 224, fab: 56, expansion: 1, press: 0, shove: 0, recenter: true)
        XCTAssertEqual(out.size, CGSize(width: 288, height: 80))
        assertEqual(out.frames[0], CGRect(x: 232, y: 12, width: 56, height: 56))
        let tucked = ToolbarLayout.frames(pillWidth: 224, fab: 56, expansion: 0, press: 0, shove: 0, recenter: true)
        XCTAssertEqual(tucked.size.width, 224)
        XCTAssertTrue(tucked.frames[1].contains(tucked.frames[0]))
        let items = ToolbarLayout.itemFrames(widths: [72, 48, 48])
        XCTAssertEqual(ToolbarLayout.item(at: 100, in: items, current: 0), 1)
        XCTAssertEqual(ToolbarLayout.item(at: -20, in: items, current: 2), 2)
    }

    func testRadialFanStaysOnScreen() {
        for x in stride(from: 0.0, through: 390, by: 13) {
            for y in [40.0, 400] {
                let fan = RadialMenuLayout.fan(count: 4, anchor: CGPoint(x: x, y: y), width: 390)
                for rest in fan.rests {
                    XCTAssertGreaterThanOrEqual(rest.x - 28, 12 - 1e-9)
                    XCTAssertLessThanOrEqual(rest.x + 28, 390 - 12 + 1e-9)
                }
                let middle = fan.rests.map(\.y).reduce(0, +) / 4
                XCTAssertEqual(middle < y, y == 400, "opens up unless there's no room: \(x), \(y)")
            }
        }
    }

    func testRadialSelectionIsSticky() {
        let rests = [CGPoint(x: 0, y: 0), CGPoint(x: 63, y: 0)]
        XCTAssertNil(RadialMenuLayout.selection(at: CGPoint(x: -50, y: 0), rests: rests, current: nil))
        XCTAssertEqual(RadialMenuLayout.selection(at: CGPoint(x: -50, y: 0), rests: rests, current: 0), 0)
        XCTAssertNil(RadialMenuLayout.selection(at: CGPoint(x: -59, y: 0), rests: rests, current: 0))
        XCTAssertEqual(RadialMenuLayout.selection(at: CGPoint(x: 40, y: 0), rests: rests, current: 0), 1)
    }

    func testRadialItemEnds() {
        let fan = RadialMenuLayout.fan(count: 3, anchor: CGPoint(x: 195, y: 400), width: 390)
        let still = [0.0, 0, 0]
        let start = RadialMenuLayout.item(1, fan: fan, expansion: 0, dismissal: 0, selection: 0, shoves: still)
        XCTAssertEqual(start.center, fan.anchor)
        XCTAssertEqual(start.scale, 0, accuracy: 1e-9)
        let rest = RadialMenuLayout.item(1, fan: fan, expansion: 1, dismissal: 0, selection: 0, shoves: still)
        XCTAssertEqual(rest.center.y, 312, accuracy: 1e-9)
        XCTAssertEqual(rest.corner, 28)
        XCTAssertEqual(rest.merge, 0)
    }

    func testSliderTracksMeetTheHandle() {
        let f = SliderLayout.frames(width: 300, height: 40, fraction: 0.5, press: 0).frames
        assertEqual(f[0], CGRect(x: 0, y: 6, width: 142, height: 40))
        assertEqual(f[1], CGRect(x: 148, y: 0, width: 4, height: 52))
        assertEqual(f[2], CGRect(x: 158, y: 6, width: 142, height: 40))
    }

    func testSliderLosesATrackAtEitherEnd() {
        XCTAssertEqual(SliderLayout.frames(width: 300, height: 40, fraction: 0, press: 0).frames[0].width, 0)
        XCTAssertEqual(SliderLayout.frames(width: 300, height: 40, fraction: 1, press: 0).frames[2].width, 0)
    }

    func testSliderPositionRoundTrips() {
        for fraction in [0, 0.25, 0.8, 1] {
            let x = SliderLayout.position(of: fraction, width: 300)
            XCTAssertEqual(SliderLayout.fraction(at: x, width: 300), fraction, accuracy: 1e-9)
        }
        XCTAssertEqual(SliderLayout.fraction(at: -40, width: 300), 0)
        XCTAssertEqual(SliderLayout.fraction(at: 900, width: 300), 1)
    }
}
