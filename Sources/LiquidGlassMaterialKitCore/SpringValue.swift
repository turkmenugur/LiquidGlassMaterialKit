import Foundation
import Observation
#if canImport(QuartzCore)
import QuartzCore
#endif
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// A number on a spring: the counterpart of Compose's `Animatable`.
///
/// SwiftUI's own animations interpolate behind the view's back, so a shader
/// can't read where a shape really is mid-flight. Here every frame's value is
/// ordinary state: reading `value` in a `body` re-evaluates it as it moves,
/// and the glass and the content drawn on it always agree.
///
/// Retargeting mid-flight keeps the velocity.
@MainActor
@Observable
public final class SpringValue {
    public private(set) var value: Double
    @ObservationIgnored public private(set) var velocity = 0.0
    @ObservationIgnored public private(set) var target: Double
    @ObservationIgnored private var spec = SpringSpec(dampingRatio: 1, stiffness: 1500)
    @ObservationIgnored private var delay = 0.0
    @ObservationIgnored private var watcher: (threshold: Double, action: @MainActor () -> Void)?
    @ObservationIgnored private var completion: (@MainActor () -> Void)?
    @ObservationIgnored private let clock: MotionClock

    public init(_ value: Double = 0, clock: MotionClock? = nil) {
        self.value = value
        self.target = value
        self.clock = clock ?? .shared
    }

    /// Springs to `target`, keeping the current velocity.
    ///
    /// - Parameters:
    ///   - delay: seconds to hold still first.
    ///   - completion: called once settled; dropped if retargeted before that.
    public func animate(
        to target: Double,
        _ spec: SpringSpec,
        delay: Double = 0,
        completion: (@MainActor () -> Void)? = nil
    ) {
        self.target = target
        self.spec = spec
        self.delay = delay
        self.completion = completion
        clock.add(self)
    }

    /// Jumps to `value` and stops.
    public func snap(to value: Double) {
        self.value = value
        target = value
        velocity = 0
        delay = 0
        completion = nil
        watcher = nil
    }

    /// Runs `action` once `value` is above `threshold`: now, if it already is.
    /// Replaces any earlier one.
    func whenAbove(_ threshold: Double, _ action: @escaping @MainActor () -> Void) {
        watcher = nil
        if value > threshold { action() } else { watcher = (threshold, action) }
    }

    func cancelWatcher() { watcher = nil }

    /// Advances by `time` seconds. Returns whether it's still moving.
    func step(_ time: Double, reduceMotion: Bool) -> Bool {
        var time = time
        if delay > 0 {
            delay -= time
            if delay > 0 { return true }
            time = -delay
            delay = 0
        }
        let spring = reduceMotion ? spec.withoutBounce : spec
        let next = spring.advance(value: value, velocity: velocity, target: target, time: time)
        if spring.isSettled(value: next.value, velocity: next.velocity, target: target) {
            velocity = 0
            if value != target { value = target }
        } else {
            velocity = next.velocity
            value = next.value
        }
        if let watcher, value > watcher.threshold {
            self.watcher = nil
            watcher.action()
            return true
        }
        guard value == target, velocity == 0 else { return true }
        let done = completion
        completion = nil
        done?()
        // The completion may have sent it off again.
        return value != target || delay > 0
    }
}

/// Steps every moving `SpringValue` once per display frame, and sleeps when
/// none is.
@MainActor
public final class MotionClock {
    public static let shared = MotionClock(driven: true)

    /// Drops the bounce from every spring. `GlassScope` keeps it in step with
    /// the system's Reduce Motion setting.
    public var reduceMotion = false

    private var active: [ObjectIdentifier: SpringValue] = [:]
    private let driven: Bool
    #if canImport(QuartzCore)
    private var link: CADisplayLink?
    private var lastTimestamp: CFTimeInterval?
    #endif

    /// - Parameter driven: whether the display drives it. Tests pass `false`
    ///   and call `tick(_:)` themselves.
    public init(driven: Bool = false) {
        self.driven = driven
    }

    public var isIdle: Bool { active.isEmpty }

    func add(_ value: SpringValue) {
        active[ObjectIdentifier(value)] = value
        start()
    }

    /// Advances everything by `time` seconds.
    public func tick(_ time: Double) {
        for (id, value) in active where !value.step(time, reduceMotion: reduceMotion) {
            active[id] = nil
        }
        if active.isEmpty { stop() }
    }

    private func start() {
        #if canImport(QuartzCore)
        guard driven, link == nil else { return }
        lastTimestamp = nil
        let target = LinkTarget { [weak self] link in self?.frame(link) }
        #if canImport(UIKit)
        let link = CADisplayLink(target: target, selector: #selector(LinkTarget.fire(_:)))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        #else
        // No screen attached: finish at once instead of never.
        guard let screen = NSScreen.main ?? NSScreen.screens.first else {
            while !active.isEmpty { tick(1) }
            return
        }
        let link = screen.displayLink(target: target, selector: #selector(LinkTarget.fire(_:)))
        #endif
        link.add(to: .main, forMode: .common)
        self.link = link
        #endif
    }

    private func stop() {
        #if canImport(QuartzCore)
        link?.invalidate()
        link = nil
        #endif
    }

    #if canImport(QuartzCore)
    private func frame(_ link: CADisplayLink) {
        // A long hitch slows the motion down rather than skipping over it.
        let elapsed = lastTimestamp.map { link.targetTimestamp - $0 } ?? link.duration
        lastTimestamp = link.targetTimestamp
        tick(min(max(elapsed, 0), 1.0 / 20))
    }
    #endif
}

#if canImport(QuartzCore)
@MainActor
private final class LinkTarget: NSObject {
    let action: (CADisplayLink) -> Void
    init(_ action: @escaping (CADisplayLink) -> Void) { self.action = action }
    @objc func fire(_ link: CADisplayLink) { action(link) }
}
#endif

/// The springs behind one pressable piece of glass.
///
/// - `press` is the piece itself growing.
/// - `shove` is its neighbors giving way: the same press on a softer spring,
///   so the gap squeezes before it opens.
/// - `squish` is the corners morphing, on the fastest spring of the three.
/// - `hover` is a pointer resting on the piece.
///
/// A quick tap still plays almost the whole press: a release waits until
/// `press` is past `releaseThreshold`.
@MainActor
public final class PressMotion {
    public static let releaseThreshold = 0.75

    public let press: SpringValue
    public let shove: SpringValue
    public let squish: SpringValue
    public let hover: SpringValue
    public private(set) var isPressed = false

    public init(clock: MotionClock? = nil) {
        press = SpringValue(clock: clock)
        shove = SpringValue(clock: clock)
        squish = SpringValue(clock: clock)
        hover = SpringValue(clock: clock)
    }

    public func setHovered(_ hovered: Bool, scheme: MotionScheme) {
        hover.animate(to: hovered ? 1 : 0, scheme.fastEffects)
    }

    public func setPressed(_ pressed: Bool, scheme: MotionScheme, shove shoveSpec: SpringSpec) {
        guard pressed != isPressed else { return }
        isPressed = pressed
        squish.animate(to: pressed ? 1 : 0, scheme.fastSpatial)
        if pressed {
            press.cancelWatcher()
            press.animate(to: 1, scheme.slowSpatial)
            shove.animate(to: 1, shoveSpec)
        } else {
            press.whenAbove(Self.releaseThreshold) { [press, shove] in
                press.animate(to: 0, scheme.slowSpatial)
                shove.animate(to: 0, shoveSpec)
            }
        }
    }
}
