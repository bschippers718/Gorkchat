import SwiftUI
import AppKit

/// Renders the active skin's background (image / gradient / color / none)
/// plus an optional frosted-glass overlay controlled by blurIntensity.
@MainActor
struct AppBackground: View {
    @ObservedObject private var skinStore = SkinStore.shared

    var body: some View {
        let skin = skinStore.activeSkin

        ZStack {
            switch skin.background {
            case .none:
                Color.clear

            case .color(let hex):
                Color(hex: hex)
                    .ignoresSafeArea()
                    .transition(.opacity)

            case .gradient(let s, let e, let angle):
                LinearGradient(
                    colors: [Color(hex: s), Color(hex: e)],
                    startPoint: gradientStart(angle),
                    endPoint: gradientEnd(angle)
                )
                .ignoresSafeArea()
                .transition(.opacity)

            case .image(_, let scale):
                GeometryReader { geo in
                    if let img = skinStore.resolvedImage() {
                        imageView(img, scale: scale, size: geo.size)
                    }
                }
                .ignoresSafeArea()
                .transition(.opacity)
            }

            // Frosted glass overlay — pure SwiftUI material, no NSViewRepresentable
            if skin.background != .none && skin.blurIntensity > 0 {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .opacity(min(skin.blurIntensity * 1.5, 1.0))
                    .ignoresSafeArea()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.4), value: skin.background)
        .animation(.easeInOut(duration: 0.3), value: skin.blurIntensity)
    }

    @ViewBuilder
    private func imageView(_ image: NSImage, scale: ScaleMode, size: CGSize) -> some View {
        let nsImg = Image(nsImage: image)
        switch scale {
        case .fill:
            nsImg.resizable().scaledToFill()
                .frame(width: size.width, height: size.height)
                .clipped()
        case .fit:
            nsImg.resizable().scaledToFit()
                .frame(width: size.width, height: size.height)
        case .center:
            nsImg.frame(width: size.width, height: size.height)
        case .tile:
            Canvas { ctx, canvasSize in
                if let resolved = ctx.resolveSymbol(id: 0) {
                    let imgSize = image.size
                    var x: CGFloat = 0
                    while x < canvasSize.width {
                        var y: CGFloat = 0
                        while y < canvasSize.height {
                            ctx.draw(resolved, at: CGPoint(x: x + imgSize.width / 2,
                                                           y: y + imgSize.height / 2))
                            y += imgSize.height
                        }
                        x += imgSize.width
                    }
                }
            } symbols: {
                nsImg.tag(0)
            }
        }
    }

    private func gradientStart(_ angle: Double) -> UnitPoint {
        let rad = angle * .pi / 180
        return UnitPoint(x: 0.5 - sin(rad) * 0.5, y: 0.5 + cos(rad) * 0.5)
    }

    private func gradientEnd(_ angle: Double) -> UnitPoint {
        let rad = angle * .pi / 180
        return UnitPoint(x: 0.5 + sin(rad) * 0.5, y: 0.5 - cos(rad) * 0.5)
    }
}

