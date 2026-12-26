import LiquidGlassMaterialKit
import SwiftUI

/// Whatever the settings put behind the glass.
struct BackdropView: View {
    let settings: ThemeSettings
    @Environment(\.materialColors) private var colors

    var body: some View {
        switch settings.backdrop {
        case .dots: DotGrid().ignoresSafeArea()
        case .shapes: ShapeField().ignoresSafeArea()
        case .photo:
            if let photo = settings.photo {
                Color.black
                    .overlay { Image(decorative: photo, scale: 1).resizable().scaledToFill() }
                    .clipped()
                    .ignoresSafeArea()
            } else {
                ShapeField().ignoresSafeArea()
            }
        case .scroll:
            GlassScrollView(background: colors.surface.color) { Article() }
        }
    }
}

/// Dots make every bend of the glass easy to see.
struct DotGrid: View {
    @Environment(\.materialColors) private var colors

    var body: some View {
        let dot = colors.onSurfaceVariant.color
        Canvas(opaque: true) { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(colors.surface.color))
            var dots = Path()
            for x in stride(from: 12.0, to: size.width, by: 24) {
                for y in stride(from: 12.0, to: size.height, by: 24) {
                    dots.addEllipse(in: CGRect(x: x - 2.5, y: y - 2.5, width: 5, height: 5))
                }
            }
            context.fill(dots, with: .color(dot))
        }
    }
}

/// Big overlapping shapes in the theme's colors.
struct ShapeField: View {
    @Environment(\.materialColors) private var colors

    var body: some View {
        let fills = [
            colors.primary, colors.tertiaryContainer, colors.secondary, colors.primaryContainer,
            colors.tertiary, colors.secondaryContainer, colors.inversePrimary,
        ].map(\.color)
        Canvas(opaque: true) { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(colors.surfaceContainer.color))
            let cell = 120.0
            var index = 0
            for row in 0...Int(size.height / cell) {
                for column in 0...Int(size.width / cell) {
                    let box = CGRect(x: Double(column) * cell, y: Double(row) * cell, width: cell, height: cell)
                    let fill = GraphicsContext.Shading.color(fills[(index * 5 + row) % fills.count])
                    switch (column * 3 + row * 2) % 5 {
                    case 0: context.fill(Path(ellipseIn: box.insetBy(dx: 6, dy: 6)), with: fill)
                    case 1: context.fill(Path(roundedRect: box.insetBy(dx: 6, dy: 6), cornerRadius: 28), with: fill)
                    case 2: context.stroke(Path(ellipseIn: box.insetBy(dx: 22, dy: 22)), with: fill, lineWidth: 18)
                    case 3:
                        var stripes = Path()
                        for x in stride(from: 10.0, to: cell, by: 22) {
                            stripes.addRect(CGRect(x: box.minX + x, y: box.minY + 8, width: 9, height: cell - 16))
                        }
                        context.fill(stripes, with: fill)
                    default:
                        var leaf = Path()
                        leaf.move(to: CGPoint(x: box.minX + 8, y: box.minY + 8))
                        leaf.addQuadCurve(
                            to: CGPoint(x: box.maxX - 8, y: box.maxY - 8), control: CGPoint(x: box.maxX, y: box.minY)
                        )
                        leaf.addQuadCurve(
                            to: CGPoint(x: box.minX + 8, y: box.minY + 8), control: CGPoint(x: box.minX, y: box.maxY)
                        )
                        context.fill(leaf, with: fill)
                    }
                    index += 1
                }
            }
        }
    }
}

/// Something to scroll under the glass, and a look at the type scale.
struct Article: View {
    @Environment(\.materialColors) private var colors

    private let styles: [(String, KeyPath<MaterialTypography, MaterialTextStyle>)] = [
        ("Display large", \.displayLarge), ("Display small", \.displaySmall),
        ("Headline large", \.headlineLarge), ("Headline small", \.headlineSmall),
        ("Title large", \.titleLarge), ("Title medium", \.titleMedium),
        ("Title medium emphasized", \.titleMediumEmphasized),
        ("Body large", \.bodyLarge), ("Body medium", \.bodyMedium),
        ("Label large", \.labelLarge), ("Label small", \.labelSmall),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(0..<4, id: \.self) { round in
                ForEach(styles.indices, id: \.self) { index in
                    let fills = [
                        (colors.primaryContainer, colors.onPrimaryContainer),
                        (colors.tertiaryContainer, colors.onTertiaryContainer),
                        (colors.surfaceContainerHigh, colors.onSurface),
                        (colors.secondary, colors.onSecondary),
                    ]
                    let fill = fills[(index + round) % fills.count]
                    Text(styles[index].0)
                        .materialTextStyle(styles[index].1)
                        .foregroundStyle(fill.1.color)
                        .padding(20)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(fill.0.color, in: RoundedRectangle(cornerRadius: 24))
                }
            }
        }
        .padding(16)
        .padding(.bottom, 120)
    }
}
