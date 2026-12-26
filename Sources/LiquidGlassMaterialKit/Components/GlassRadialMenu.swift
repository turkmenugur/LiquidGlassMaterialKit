import LiquidGlassMaterialKitCore
import SwiftUI

/// One of a radial menu's actions. It's given the key of the content the menu
/// was opened on.
public struct GlassRadialMenuItem {
    let label: String
    let icon: GlassIcon
    let action: @MainActor (AnyHashable) -> Void

    public init(_ label: String, icon: GlassIcon, action: @escaping @MainActor (AnyHashable) -> Void) {
        self.label = label
        self.icon = icon
        self.action = action
    }
}

public struct GlassRadialMenuColors: Hashable, Sendable {
    public var container: MaterialColor
    public var content: MaterialColor
    public var selectedContainer: MaterialColor
    public var selectedContent: MaterialColor
    /// The faint lens under the finger.
    public var anchor: MaterialColor

    public init(
        container: MaterialColor, content: MaterialColor,
        selectedContainer: MaterialColor, selectedContent: MaterialColor, anchor: MaterialColor
    ) {
        self.container = container
        self.content = content
        self.selectedContainer = selectedContainer
        self.selectedContent = selectedContent
        self.anchor = anchor
    }

    public static func primary(_ s: MaterialColorScheme) -> Self {
        Self(
            container: s.primaryContainer, content: s.onPrimaryContainer,
            selectedContainer: s.primary, selectedContent: s.onPrimary, anchor: s.primaryContainer
        )
    }
}

/// A radial menu's state, shared by the three parts of one:
///
/// - `glassRadialMenuSource` on each piece of content that opens it,
/// - `glassRadialMenuBackdrop` around the whole backdrop, which dims it and
///   lifts the pressed content out of it,
/// - `GlassRadialMenu` in the glass layer.
@MainActor
@Observable
public final class GlassRadialMenuState {
    /// Open from the long press until the finger lifts.
    public private(set) var isOpen = false
    /// What it was opened on, until it has finished closing.
    public private(set) var sourceKey: AnyHashable?
    /// The item under the finger.
    public private(set) var selected: Int?

    public let items: [GlassRadialMenuItem]

    private(set) var sourceFrame = CGRect.zero
    private(set) var fan = RadialMenuLayout.Fan(anchor: .zero, center: .zero, direction: 1, rests: [])
    @ObservationIgnored var width = 0.0

    /// The scrim and the lift. Overshoots a little opening.
    let progress = SpringValue()
    let anchorScale = SpringValue()
    /// 1 once every item has shrunk away in place.
    let dismissal = SpringValue()
    let expansions: [SpringValue]
    let selections: [SpringValue]
    let shoves: [SpringValue]

    /// - Parameter items: up to six.
    public init(items: [GlassRadialMenuItem]) {
        let items = Array(items.prefix(RadialMenuLayout.maxItems))
        self.items = items
        expansions = items.map { _ in SpringValue() }
        selections = items.map { _ in SpringValue() }
        shoves = items.map { _ in SpringValue() }
    }

    func open(_ key: AnyHashable, frame: CGRect, at point: CGPoint) {
        guard !isOpen, width > 0 else { return }
        sourceKey = key
        sourceFrame = frame
        selected = nil
        fan = RadialMenuLayout.fan(count: items.count, anchor: point, width: width)
        isOpen = true

        for value in expansions + selections + shoves + [anchorScale, dismissal] { value.snap(to: 0) }
        let rise = SpringSpec(dampingRatio: 0.65, stiffness: 400)
        progress.animate(to: 1, rise)
        anchorScale.animate(to: 1, rise)
        for (i, expansion) in expansions.enumerated() {
            expansion.animate(to: 1, expansionSpring(expanding: true, stiffness: SpringSpec.stiffnessLow), delay: Double(i) * 0.03)
        }
    }

    func move(to point: CGPoint) {
        guard isOpen else { return }
        select(RadialMenuLayout.selection(at: point, rests: fan.rests, current: selected))
    }

    private func select(_ item: Int?) {
        guard item != selected else { return }
        selected = item
        for i in items.indices {
            let target = i == item ? 1.0 : 0
            selections[i].animate(to: target, SpringSpec(dampingRatio: 0.55, stiffness: 500))
            shoves[i].animate(to: target, SpringSpec(dampingRatio: 0.45, stiffness: 180))
        }
    }

    /// The finger lifted: runs the selected item's action, if any, and closes.
    func release() {
        guard isOpen else { return }
        let picked = selected
        let key = sourceKey
        close()
        if let picked, let key { items[picked].action(key) }
    }

    /// Closes without running anything.
    public func dismiss() {
        if isOpen { close() }
    }

    private func close() {
        isOpen = false
        let away = SpringSpec(dampingRatio: 1, stiffness: 600)
        dismissal.animate(to: 1, away)
        anchorScale.animate(to: 0, away)
        // The slowest of the three, so it's done when this is.
        progress.animate(to: 0, SpringSpec(dampingRatio: 1, stiffness: SpringSpec.stiffnessMediumLow)) { [weak self] in
            self?.sourceKey = nil
            self?.selected = nil
        }
    }
}

/// The glass of a radial menu: a faint lens under the finger, and the items
/// that bead out of it and fan out around it. Slide onto an item to select it
/// and lift to run it; lift anywhere else to close.
public struct GlassRadialMenu: View {
    private let state: GlassRadialMenuState
    private let colors: GlassRadialMenuColors?
    private let appearance: GlassAppearance
    @State private var group = GlassGroup(mergeRadius: 0)
    @Environment(\.materialColors) private var scheme
    @Environment(\.glassTintOpacity) private var tintOpacity

    public init(
        state: GlassRadialMenuState,
        colors: GlassRadialMenuColors? = nil,
        appearance: GlassAppearance = GlassAppearance().sized(for: RadialMenuLayout.anchorSize)
    ) {
        self.state = state
        self.colors = colors
        self.appearance = appearance
    }

    public var body: some View {
        GeometryReader { proxy in
            let origin = proxy.frame(in: .named(GlassSpace.name)).origin
            ZStack(alignment: .topLeading) {
                Color.clear
                if state.sourceKey != nil { menu(colors ?? .primary(scheme)) }
            }
            // Everything's in the scope's coordinates, from its left.
            .offset(x: -origin.x, y: -origin.y)
            .onChange(of: proxy.size.width, initial: true) { _, width in state.width = width }
        }
        .environment(\.layoutDirection, .leftToRight)
        // The finger that opened it drives it, through the source.
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .sensoryFeedback(trigger: state.isOpen) { _, open in open ? .impact : nil }
        .sensoryFeedback(trigger: state.selected) { _, selected in selected == nil ? nil : .selection }
    }

    @ViewBuilder
    private func menu(_ colors: GlassRadialMenuColors) -> some View {
        let anchorSize = RadialMenuLayout.anchorSize
        Color.clear
            .frame(width: anchorSize, height: anchorSize)
            .glass(
                cornerRadius: anchorSize / 2, tint: colors.anchor.opacity(0.3), group: group,
                scale: max(state.anchorScale.value, 0), appearance: appearance
            )
            .offset(x: state.fan.anchor.x - anchorSize / 2, y: state.fan.anchor.y - anchorSize / 2)

        ForEach(state.fan.rests.indices, id: \.self) { index in
            let selection = state.selections[index].value
            let item = RadialMenuLayout.item(
                index, fan: state.fan, expansion: state.expansions[index].value, dismissal: state.dismissal.value,
                selection: selection, shoves: state.shoves.map(\.value)
            )
            let s = clamp(selection)
            GlassIconView(icon: state.items[index].icon, size: RadialMenuLayout.iconSize)
                .foregroundStyle(colors.content.interpolated(to: colors.selectedContent, s).color)
                .scaleEffect(item.scale)
                .opacity(item.contentOpacity)
                .frame(width: item.size, height: item.size)
                .glass(
                    cornerRadius: item.corner,
                    tint: colors.container.interpolated(to: colors.selectedContainer, s).opacity(tintOpacity),
                    group: group, scale: item.scale, appearance: appearance, mergeRadius: 60 * item.merge
                )
                .offset(x: item.center.x - item.size / 2, y: item.center.y - item.size / 2)
        }
    }
}

extension View {
    /// Opens `state`'s radial menu on a long press on this view. The same
    /// press then drives the menu.
    ///
    /// VoiceOver gets the items as actions, and on the Mac so does a
    /// right-click.
    ///
    /// - Parameter key: tells this content from the rest; the menu's actions
    ///   get it.
    public func glassRadialMenuSource<Key: Hashable>(_ state: GlassRadialMenuState, key: Key) -> some View {
        modifier(RadialMenuSource(state: state, key: AnyHashable(key)))
    }

    /// Dims this backdrop while a radial menu is open on it, with the pressed
    /// content lifted out above the dimming. Put it around everything in a
    /// `GlassScope`'s backdrop.
    ///
    /// - Parameter lifted: draws the content with the given key again. Hide the
    ///   original while `state.sourceKey` is its key.
    public func glassRadialMenuBackdrop<Lifted: View>(
        _ state: GlassRadialMenuState,
        scrim: MaterialColor = .black.opacity(0.85),
        @ViewBuilder lifted: @escaping (AnyHashable) -> Lifted
    ) -> some View {
        overlay {
            GeometryReader { proxy in
                if let key = state.sourceKey {
                    let origin = proxy.frame(in: .named(GlassSpace.name)).origin
                    let frame = state.sourceFrame
                    ZStack(alignment: .topLeading) {
                        scrim.color.opacity(clamp(state.progress.value))
                        lifted(key)
                            .frame(width: frame.width, height: frame.height)
                            .scaleEffect(lerp(1, 1.18, state.progress.value))
                            .offset(x: frame.minX - origin.x, y: frame.minY - origin.y)
                    }
                    .environment(\.layoutDirection, .leftToRight)
                }
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

private struct RadialMenuSource: ViewModifier {
    let state: GlassRadialMenuState
    let key: AnyHashable
    @State private var frame = CGRect.zero

    func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(GlassSpace.name)) } action: { frame = $0 }
            .modifier(PressAndSlide(
                began: { state.open(key, frame: frame, at: $0) },
                moved: { state.move(to: $0) },
                ended: { state.release() },
                cancelled: { state.dismiss() }
            ))
            .accessibilityActions {
                ForEach(state.items.indices, id: \.self) { i in
                    Button(state.items[i].label) { state.items[i].action(key) }
                }
            }
            #if os(macOS)
            .contextMenu {
                ForEach(state.items.indices, id: \.self) { i in
                    Button(state.items[i].label) { state.items[i].action(key) }
                }
            }
            #endif
    }
}

/// A long press that keeps reporting where the finger goes, in the enclosing
/// scope's coordinates. Until it begins, touches pass through, so a scrolling
/// parent still scrolls.
private struct PressAndSlide: ViewModifier {
    let began: (CGPoint) -> Void
    let moved: (CGPoint) -> Void
    let ended: () -> Void
    let cancelled: () -> Void

    func body(content: Content) -> some View {
        #if os(iOS)
        if #available(iOS 18, *) {
            content.gesture(LongPressRecognizer(began: began, moved: moved, ended: ended, cancelled: cancelled))
        } else {
            content.modifier(PressAndSlideFallback(began: began, moved: moved, ended: ended, cancelled: cancelled))
        }
        #else
        content.modifier(PressAndSlideFallback(began: began, moved: moved, ended: ended, cancelled: cancelled))
        #endif
    }
}

/// For the Mac and iOS 17: SwiftUI's long press doesn't say where it is, so a
/// drag alongside it keeps track.
private struct PressAndSlideFallback: ViewModifier {
    let began: (CGPoint) -> Void
    let moved: (CGPoint) -> Void
    let ended: () -> Void
    let cancelled: () -> Void
    @State private var location: CGPoint?
    @State private var isOpen = false
    @GestureState private var isTouching = false

    func body(content: Content) -> some View {
        content
            .simultaneousGesture(
                LongPressGesture(minimumDuration: 0.4).onEnded { _ in
                    guard let location else { return }
                    isOpen = true
                    began(location)
                }
            )
            .simultaneousGesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .named(GlassSpace.name))
                    .updating($isTouching) { _, touching, _ in touching = true }
                    .onChanged { value in
                        location = value.location
                        if isOpen { moved(value.location) }
                    }
                    .onEnded { _ in
                        if isOpen { ended() }
                        isOpen = false
                        location = nil
                    }
            )
            .onChange(of: isTouching) { _, touching in
                guard !touching else { return }
                if isOpen { cancelled() }
                isOpen = false
                location = nil
            }
    }
}

#if os(iOS)
@available(iOS 18, *)
private struct LongPressRecognizer: UIGestureRecognizerRepresentable {
    let began: (CGPoint) -> Void
    let moved: (CGPoint) -> Void
    let ended: () -> Void
    let cancelled: () -> Void

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let recognizer = UILongPressGestureRecognizer()
        recognizer.minimumPressDuration = 0.4
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        let point = context.converter.location(in: .named(GlassSpace.name))
        switch recognizer.state {
        case .began: began(point)
        case .changed: moved(point)
        case .ended: ended()
        case .cancelled, .failed: cancelled()
        default: break
        }
    }
}
#endif
