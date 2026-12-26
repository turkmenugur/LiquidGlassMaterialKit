import LiquidGlassMaterialKitCore
import SwiftUI

/// How a `GlassScope` gets at the pixels behind its glass.
public enum GlassRenderer: Hashable, Sendable {
    /// the kit's own shader over the whole backdrop. The real thing, but
    /// the backdrop has to be drawn by SwiftUI itself: a `ScrollView`, `List`,
    /// video or any other UIKit or AppKit view in it shows up as a
    /// placeholder.
    case shader
    /// The same shader, run inside the backdrop on whatever is marked with
    /// `glassBackdrop()`. It's how glass floats over scrolling content: mark
    /// the scroll view's content, or use a `GlassScrollView`.
    case markedContent
    /// Apple's Liquid Glass. It sees through to anything, video and UIKit views
    /// included, and still merges, but its bevel, refraction and blur are
    /// Apple's: only the shapes, tints and motion are the kit's. Before
    /// iOS 26 and macOS 26 this is `shader`.
    ///
    /// It's also the only one that follows the Liquid Glass slider in the
    /// system's settings: apps have no way to read where that's set.
    case system

    /// Whether Apple's glass is really what gets drawn.
    var isSystem: Bool {
        guard self == .system else { return false }
        if #available(iOS 26, macOS 26, *) { return true }
        return false
    }
}

/// Glass over a backdrop.
///
///     GlassScope {
///         PhotoGrid()             // what the glass refracts
///     } glass: {
///         GlassMediaControls(…)   // the floating layer
///     }
///
/// The glass layer is drawn above the backdrop, and everything in it marked
/// with `glass(…)`, as every component is, bends what's below it.
///
/// Both layers fill the scope. The backdrop reaches under the safe area; the
/// glass layer stays inside it.
public struct GlassScope<Backdrop: View, Controls: View>: View {
    private let appearance: GlassAppearance
    private let renderer: GlassRenderer
    private let alignment: Alignment
    private let backdrop: Backdrop
    private let glass: Controls
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.materialColors) private var colors

    /// Apple's own glass already answers to these settings.
    private var legibility: GlassLegibility {
        let isOurs = !renderer.isSystem
        return GlassLegibility(
            reducesTransparency: isOurs && reduceTransparency,
            increasesContrast: isOurs && contrast == .increased,
            surface: colors.surfaceContainer
        )
    }

    /// - Parameters:
    ///   - appearance: for any glass that doesn't set its own.
    ///   - alignment: where the glass layer's content sits.
    public init(
        appearance: GlassAppearance = GlassAppearance(),
        renderer: GlassRenderer = .shader,
        alignment: Alignment = .bottom,
        @ViewBuilder backdrop: () -> Backdrop,
        @ViewBuilder glass: () -> Controls
    ) {
        self.appearance = appearance
        self.renderer = renderer
        self.alignment = alignment
        self.backdrop = backdrop()
        self.glass = glass()
    }

    public var body: some View {
        ZStack(alignment: alignment) { glass }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
            // The backdrop goes in here, not beside it, so that it's drawn from
            // this very frame's shapes. Copying them through state would leave
            // the glass a frame behind its content.
            .backgroundPreferenceValue(GlassPiecesKey.self) { pieces in
                GeometryReader { proxy in
                    GlassBackdropLayer(
                        batches: GlassBatch.batches(pieces, in: proxy, appearance: appearance).map(legibility.applied),
                        renderer: renderer,
                        size: proxy.size,
                        insets: proxy.safeAreaInsets,
                        backdrop: backdrop
                    )
                }
            }
            .coordinateSpace(.named(GlassSpace.name))
            // A scope inside another keeps its glass to itself.
            .transformPreference(GlassPiecesKey.self) { $0 = [] }
            .onAppear { MotionClock.shared.reduceMotion = reduceMotion }
            .onChange(of: reduceMotion) { _, reduce in MotionClock.shared.reduceMotion = reduce }
    }
}

/// The enclosing `GlassScope`'s coordinates.
enum GlassSpace {
    static let name = "LiquidGlassMaterialKit.scope"
}

private struct GlassBackdropLayer<Backdrop: View>: View {
    let batches: [GlassBatch]
    let renderer: GlassRenderer
    let size: CGSize
    let insets: EdgeInsets
    let backdrop: Backdrop
    @Environment(\.displayScale) private var displayScale
    @Environment(\.layoutDirection) private var layoutDirection

    var body: some View {
        let rightToLeft = layoutDirection == .rightToLeft
        let left = rightToLeft ? insets.trailing : insets.leading
        ZStack(alignment: .topLeading) {
            backdrop
                .environment(\.glassField, renderer == .markedContent ? GlassField(batches: batches, scale: displayScale) : nil)
                // The insets become padding the content can still ignore or
                // scroll under, and the shader's layer covers it all.
                .safeAreaPadding(insets)
                .frame(
                    width: size.width + insets.leading + insets.trailing,
                    height: size.height + insets.top + insets.bottom
                )
                .clipped()
                .environment(\.layoutDirection, layoutDirection)
                .glassShader(
                    usesShader ? GlassUniforms(batches, origin: .init(x: -left, y: -insets.top)) : nil,
                    scale: displayScale
                )
                .offset(x: -left, y: -insets.top)
            if renderer == .system, #available(iOS 26, macOS 26, *) {
                SystemGlass(batches: batches)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        // Shapes, insets and the shader all count from the physical left.
        .environment(\.layoutDirection, .leftToRight)
    }

    private var usesShader: Bool { renderer != .markedContent && !renderer.isSystem }
}

extension Shader {
    static func glass(_ uniforms: GlassUniforms, scale: CGFloat) -> Shader {
        // An empty buffer can't be bound, hence the zero.
        Shader(
            function: ShaderFunction(library: .bundle(.module), name: "materialGlass"),
            arguments: [
                .floatArray(uniforms.shapes.isEmpty ? [0] : uniforms.shapes),
                .floatArray(uniforms.batches.isEmpty ? [0] : uniforms.batches),
                .float(Float(scale)),
            ]
        )
    }
}

extension View {
    /// Without uniforms there's no effect at all: even a disabled one keeps a
    /// scroll view inside it from drawing.
    @ViewBuilder
    fileprivate func glassShader(_ uniforms: GlassUniforms?, scale: CGFloat) -> some View {
        if let uniforms {
            // Flattened first, or the shader reads some views as black.
            compositingGroup().layerEffect(
                .glass(uniforms, scale: scale),
                maxSampleOffset: CGSize(width: uniforms.maxSampleOffset, height: uniforms.maxSampleOffset),
                isEnabled: !uniforms.isEmpty
            )
        } else {
            self
        }
    }
}

// MARK: - Marked content

/// The scope's glass, handed down to the content it should appear on.
struct GlassField: Equatable, Sendable {
    let batches: [GlassBatch]
    let scale: CGFloat
}

extension EnvironmentValues {
    private struct FieldKey: EnvironmentKey {
        static let defaultValue: GlassField? = nil
    }

    var glassField: GlassField? {
        get { self[FieldKey.self] }
        set { self[FieldKey.self] = newValue }
    }
}

extension View {
    /// Draws the enclosing `GlassScope`'s glass on this view, when its renderer
    /// is `.markedContent`.
    ///
    /// Mark one opaque view that covers all the ground the glass can float
    /// over, such as a scroll view's content. Glass over two marked views
    /// draws in both, and beyond them not at all.
    ///
    /// The view is drawn into one texture, so keep it to a few screens tall:
    /// past the GPU's limit it comes out blank. `GlassScrollView` takes content
    /// of any height.
    public func glassBackdrop() -> some View {
        modifier(MarkedBackdrop())
    }
}

private struct MarkedBackdrop: ViewModifier {
    @Environment(\.glassField) private var field

    func body(content: Content) -> some View {
        let field = field
        // `visualEffect` reads where the content is as it scrolls, without
        // laying it out again.
        // Flattened first, or the shader reads some views as black.
        content.compositingGroup().visualEffect { effect, proxy in
            let frame = proxy.frame(in: .named(GlassSpace.name))
            let uniforms = GlassUniforms(field?.batches ?? [], origin: .init(x: frame.minX, y: frame.minY))
            return effect.layerEffect(
                .glass(uniforms, scale: field?.scale ?? 1),
                maxSampleOffset: CGSize(width: uniforms.maxSampleOffset, height: uniforms.maxSampleOffset),
                isEnabled: !uniforms.isEmpty
            )
        }
    }
}

/// A vertical scroll view whose content the glass floating over it refracts.
/// Use it as the backdrop of a `GlassScope` with the `.markedContent` renderer.
///
/// `background` should be opaque: it's what shows behind the content, and the
/// glass needs something to be drawn on.
public struct GlassScrollView<Content: View>: View {
    private let background: Color
    private let content: Content
    @State private var contentHeight = 0.0
    /// How far it has scrolled, in half screens.
    @State private var step = 0

    public init(background: Color, @ViewBuilder content: () -> Content) {
        self.background = background
        self.content = content()
    }

    public var body: some View {
        GeometryReader { proxy in
            let screen = Double(proxy.size.height)
            // All of a long page wouldn't fit in the shader's texture, so only
            // a window of it is drawn. It moves in half screens, reaching at
            // least that far past the top and the bottom of the screen.
            let window = contentHeight > 0 ? min(contentHeight, screen * 2.5) : screen * 2.5
            let top = clamp(Double(step - 1) * screen / 2, 0, max(contentHeight - window, 0))
            ScrollView {
                content
                    .frame(maxWidth: .infinity, minHeight: screen, alignment: .top)
                    .background(background)
                    .fixedSize(horizontal: false, vertical: true)
                    .onGeometryChange(for: Double.self) { $0.size.height } action: { contentHeight = $0 }
                    .offset(y: -top)
                    .frame(height: window, alignment: .top)
                    .clipped()
                    .glassBackdrop()
                    .offset(y: top)
                    .frame(height: max(contentHeight, screen), alignment: .top)
                    .onGeometryChange(for: Int.self) { page in
                        guard screen > 0 else { return 0 }
                        let scrolled = Double(-page.frame(in: .named(GlassSpace.name)).minY)
                        return Int((2 * scrolled / screen).rounded(.down))
                    } action: { step = $0 }
            }
            .background(background)
        }
    }
}

// MARK: - Liquid Glass

@available(iOS 26, macOS 26, *)
private struct SystemGlass: View {
    let batches: [GlassBatch]

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(batches.indices, id: \.self) { i in
                let batch = batches[i]
                GlassEffectContainer(spacing: batch.shapes.map(\.mergeRadius).max() ?? 0) {
                    ZStack(alignment: .topLeading) {
                        ForEach(batch.shapes.indices, id: \.self) { j in
                            let shape = batch.shapes[j]
                            let width = max(shape.halfSize.width * 2, 0)
                            let height = max(shape.halfSize.height * 2, 0)
                            Color.clear
                                .frame(width: width, height: height)
                                // Regular, not clear: the clear variant over-saturates
                                // the tints and leaves text hard to read.
                                .glassEffect(
                                    shape.tint.alpha > 0 ? .regular.tint(shape.tint.color) : .regular,
                                    in: outline(shape.radii, limit: min(width, height) / 2)
                                )
                                .offset(x: shape.center.x - width / 2, y: shape.center.y - height / 2)
                        }
                    }
                }
            }
        }
        .allowsHitTesting(false)
    }

    private func outline(_ radii: [Double], limit: Double) -> UnevenRoundedRectangle {
        let r = radii.map { CGFloat(clamp($0, 0, limit)) }
        return UnevenRoundedRectangle(
            topLeadingRadius: r[0], bottomLeadingRadius: r[3], bottomTrailingRadius: r[2], topTrailingRadius: r[1]
        )
    }
}
