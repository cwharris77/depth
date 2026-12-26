import SwiftUI

// Icon-only port of backend/components/Logo.tsx's first-down marker and staggered depth bars.
// Web pairs this with a "depth" wordmark; native uses the mark alone in the toolbar.
struct DepthBrandMark: View {
    var size: CGFloat = 20

    /// Set with the uniform look on: the mark sits on a textured header, so the backdrop is
    /// left transparent and the ring's cutout is punched out instead of painted.
    @Environment(\.teamLook) private var look

    private var scale: CGFloat { size / 1024 }

    var body: some View {
        let transparent = look != nil
        return Canvas { context, _ in
            context.scaleBy(x: scale, y: scale)
            // Canvas can't punch a real transparent hole for the ring's donut cutout, so
            // this fakes it by painting both the full-frame backdrop and the cutout the
            // same color as whatever the mark sits on — DesignTokens.Colors.bg, not a
            // second hardcoded hex, so the two can't drift out of sync with each other
            // again (they previously did: this was `#0A0E1A`, a stale value from before
            // the app's bg token moved to `#15161a`, leaving a visibly mismatched square
            // patch behind the mark in the nav bar).
            let frame = CGRect(x: 0, y: 0, width: 1024, height: 1024)
            if !transparent {
                context.fill(Path(frame), with: .color(DesignTokens.Colors.bg))
            }

            Self.drawMarker(in: context, hole: DesignTokens.Colors.bg, clearsHole: transparent)
            Self.drawBars(in: context)
        }
        .frame(width: size, height: size)
    }

    /// The first-down marker in the mark's 1024-unit coordinates. `hole` fills the ring's
    /// cutout, so pass the color of whatever the marker sits on.
    static func drawMarker(in context: GraphicsContext, hole: Color, clearsHole: Bool = false) {
        let orange = GraphicsContext.Shading.color(Color(hex: "#FF6500"))
        context.fill(circle(radius: 132), with: orange)
        if clearsHole {
            var punch = context
            punch.blendMode = .clear
            punch.fill(circle(radius: 82), with: .color(.black))
        } else {
            context.fill(circle(radius: 82), with: .color(hole))
        }
        context.fill(circle(radius: 50), with: orange)

        var pole = Path()
        pole.move(to: CGPoint(x: 190, y: 405))
        pole.addLine(to: CGPoint(x: 350, y: 405))
        pole.addLine(to: CGPoint(x: 322, y: 840))
        pole.addQuadCurve(to: CGPoint(x: 298, y: 862), control: CGPoint(x: 320, y: 862))
        pole.addLine(to: CGPoint(x: 242, y: 862))
        pole.addQuadCurve(to: CGPoint(x: 218, y: 840), control: CGPoint(x: 220, y: 862))
        pole.closeSubpath()
        context.drawLayer { layer in
            layer.clip(to: pole)
            layer.fill(Path(CGRect(x: 160, y: 405, width: 220, height: 470)), with: orange)
            layer.fill(Path(CGRect(x: 160, y: 490, width: 220, height: 52)), with: .color(.white))
            layer.fill(Path(CGRect(x: 160, y: 610, width: 220, height: 52)), with: .color(.white))
        }
    }

    /// The three staggered depth bars, in the same coordinates.
    static func drawBars(in context: GraphicsContext) {
        for (y, width) in [(415, 410), (565, 275), (715, 155)] {
            context.fill(
                Path(
                    roundedRect: CGRect(x: 420, y: y, width: width, height: 96), cornerRadius: 29),
                with: .color(.white))
        }
    }

    private static func circle(radius: CGFloat) -> Path {
        Path(
            ellipseIn: CGRect(
                x: 270 - radius, y: 270 - radius, width: radius * 2, height: radius * 2))
    }
}
