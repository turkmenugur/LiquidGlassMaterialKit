import XCTest
@testable import LiquidGlassMaterialKitCore

@MainActor
final class MotionTests: XCTestCase {
    /// Checks the exact solution against brute-force integration.
    func testSpringMatchesIntegration() async {
        for damping in [0.45, 0.75, 1, 1.4] {
            let spec = SpringSpec(dampingRatio: damping, stiffness: 200)
            var (x, v) = (0.0, 3.0)
            let dt = 1e-6
            for _ in 0..<200_000 {
                v += (-spec.stiffness * (x - 1) - 2 * damping * spec.stiffness.squareRoot() * v) * dt
                x += v * dt
            }
            let exact = spec.advance(value: 0, velocity: 3, target: 1, time: 0.2)
            XCTAssertEqual(exact.value, x, accuracy: 1e-4)
            XCTAssertEqual(exact.velocity, v, accuracy: 1e-3)
        }
    }

    func testRetargetKeepsVelocityAndSettles() async {
        let clock = MotionClock()
        let value = SpringValue(clock: clock)
        value.animate(to: 1, MotionScheme.expressive.slowSpatial)
        for _ in 0..<6 { clock.tick(1.0 / 60) }
        let velocity = value.velocity
        XCTAssertGreaterThan(velocity, 0)
        value.animate(to: 0, MotionScheme.expressive.slowSpatial)
        XCTAssertEqual(value.velocity, velocity)
        for _ in 0..<600 { clock.tick(1.0 / 60) }
        XCTAssertEqual(value.value, 0)
        XCTAssertTrue(clock.isIdle)
    }

    func testBouncyOvershootsAndReduceMotionDoesNot() async {
        for reduce in [false, true] {
            let clock = MotionClock()
            clock.reduceMotion = reduce
            let value = SpringValue(clock: clock)
            value.animate(to: 1, SpringSpec(dampingRatio: 0.45, stiffness: 60))
            var peak = 0.0
            for _ in 0..<600 { clock.tick(1.0 / 60); peak = max(peak, value.value) }
            XCTAssertEqual(peak > 1.01, !reduce)
        }
    }

    func testDelayHoldsStill() async {
        let clock = MotionClock()
        let value = SpringValue(clock: clock)
        value.animate(to: 1, MotionScheme.standard.fastSpatial, delay: 0.08)
        clock.tick(0.04)
        XCTAssertEqual(value.value, 0)
        clock.tick(0.06)
        XCTAssertGreaterThan(value.value, 0)
    }

    func testQuickTapPlaysMostOfThePress() async {
        let clock = MotionClock()
        let motion = PressMotion(clock: clock)
        let shove = SpringSpec(dampingRatio: 0.45, stiffness: 60)
        motion.setPressed(true, scheme: .expressive, shove: shove)
        clock.tick(1.0 / 60)
        motion.setPressed(false, scheme: .expressive, shove: shove)
        var peak = 0.0
        for _ in 0..<900 { clock.tick(1.0 / 60); peak = max(peak, motion.press.value) }
        XCTAssertGreaterThan(peak, PressMotion.releaseThreshold)
        XCTAssertEqual(motion.press.value, 0)
        XCTAssertTrue(clock.isIdle)
    }

    func testCompletionIsDroppedWhenRetargeted() async {
        let clock = MotionClock()
        let value = SpringValue(clock: clock)
        var calls: [String] = []
        value.animate(to: 1, MotionScheme.standard.fastSpatial) { calls.append("first") }
        clock.tick(0.01)
        value.animate(to: 0, MotionScheme.standard.fastSpatial) { calls.append("second") }
        for _ in 0..<600 { clock.tick(1.0 / 60) }
        XCTAssertEqual(calls, ["second"])
    }
}
