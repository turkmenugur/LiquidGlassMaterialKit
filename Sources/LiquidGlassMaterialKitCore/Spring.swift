import Foundation

/// A spring in the terms Jetpack Compose and Material 3 use: a damping ratio
/// and a stiffness, on a mass of 1.
public struct SpringSpec: Hashable, Sendable {
    public var dampingRatio: Double
    public var stiffness: Double
    /// Position and velocity below this count as settled.
    public var threshold: Double

    public init(dampingRatio: Double, stiffness: Double, threshold: Double = 0.0001) {
        self.dampingRatio = dampingRatio
        self.stiffness = stiffness
        self.threshold = threshold
    }

    // Compose's named values.
    public static let stiffnessVeryLow = 50.0
    public static let stiffnessLow = 200.0
    public static let stiffnessMediumLow = 400.0
    public static let stiffnessMedium = 1500.0
    public static let dampingLowBouncy = 0.75
    public static let dampingMediumBouncy = 0.5
    public static let dampingNoBouncy = 1.0

    /// The same spring without overshoot, for Reduce Motion.
    public var withoutBounce: SpringSpec {
        SpringSpec(dampingRatio: max(1, dampingRatio), stiffness: stiffness, threshold: threshold)
    }

    /// Exact solution of the damped spring, `time` seconds on.
    public func advance(value: Double, velocity: Double, target: Double, time: Double) -> (value: Double, velocity: Double) {
        let x0 = value - target
        let omega = stiffness.squareRoot()
        let zeta = dampingRatio
        if zeta < 1 {
            let decay = zeta * omega
            let omegaD = omega * (1 - zeta * zeta).squareRoot()
            let b = (velocity + decay * x0) / omegaD
            let envelope = exp(-decay * time)
            let c = cos(omegaD * time)
            let s = sin(omegaD * time)
            let x = envelope * (x0 * c + b * s)
            let v = envelope * ((b * omegaD - decay * x0) * c - (x0 * omegaD + decay * b) * s)
            return (target + x, v)
        } else if zeta == 1 {
            let b = velocity + omega * x0
            let envelope = exp(-omega * time)
            return (target + (x0 + b * time) * envelope, (b - omega * (x0 + b * time)) * envelope)
        } else {
            let root = omega * (zeta * zeta - 1).squareRoot()
            let r1 = -zeta * omega + root
            let r2 = -zeta * omega - root
            let c2 = (velocity - r1 * x0) / (r2 - r1)
            let c1 = x0 - c2
            let e1 = exp(r1 * time)
            let e2 = exp(r2 * time)
            return (target + c1 * e1 + c2 * e2, c1 * r1 * e1 + c2 * r2 * e2)
        }
    }

    func isSettled(value: Double, velocity: Double, target: Double) -> Bool {
        abs(value - target) < threshold && abs(velocity) < threshold * max(1, stiffness.squareRoot())
    }
}

/// Material 3's six motion springs.
///
/// *Spatial* springs move, resize and reshape things and may overshoot;
/// *effects* springs drive color and opacity and never do.
public struct MotionScheme: Hashable, Sendable {
    public var fastSpatial: SpringSpec
    public var defaultSpatial: SpringSpec
    public var slowSpatial: SpringSpec
    public var fastEffects: SpringSpec
    public var defaultEffects: SpringSpec
    public var slowEffects: SpringSpec

    public init(
        fastSpatial: SpringSpec, defaultSpatial: SpringSpec, slowSpatial: SpringSpec,
        fastEffects: SpringSpec, defaultEffects: SpringSpec, slowEffects: SpringSpec
    ) {
        self.fastSpatial = fastSpatial
        self.defaultSpatial = defaultSpatial
        self.slowSpatial = slowSpatial
        self.fastEffects = fastEffects
        self.defaultEffects = defaultEffects
        self.slowEffects = slowEffects
    }

    /// Tokens from androidx `ExpressiveMotionTokens` 41.1.19.
    public static let expressive = MotionScheme(
        fastSpatial: SpringSpec(dampingRatio: 0.6, stiffness: 800),
        defaultSpatial: SpringSpec(dampingRatio: 0.8, stiffness: 380),
        slowSpatial: SpringSpec(dampingRatio: 0.8, stiffness: 200),
        fastEffects: SpringSpec(dampingRatio: 1, stiffness: 3800),
        defaultEffects: SpringSpec(dampingRatio: 1, stiffness: 1600),
        slowEffects: SpringSpec(dampingRatio: 1, stiffness: 800)
    )

    /// Tokens from androidx `StandardMotionTokens` 41.1.19.
    public static let standard = MotionScheme(
        fastSpatial: SpringSpec(dampingRatio: 0.9, stiffness: 1400),
        defaultSpatial: SpringSpec(dampingRatio: 0.9, stiffness: 700),
        slowSpatial: SpringSpec(dampingRatio: 0.9, stiffness: 300),
        fastEffects: SpringSpec(dampingRatio: 1, stiffness: 3800),
        defaultEffects: SpringSpec(dampingRatio: 1, stiffness: 1600),
        slowEffects: SpringSpec(dampingRatio: 1, stiffness: 800)
    )
}
