import CoreText
import UIKit

/// Paints a team's art over its ground and keeps the result.
///
/// Everything is drawn into one opaque image so that no pixel ends up too light for the white
/// text over it: `luminanceMax` is applied after the layers are blended, which no opacity
/// chosen per layer could promise across every kit's ground.
@MainActor
enum TeamArtRenderer {
    /// White text reads at 5:1 on the lightest pixel.
    nonisolated static let luminanceMax: Double = 0.16

    enum Ground: Hashable {
        case flat(String)
        /// The header's gradient, lit from the leading corner.
        case lit(highlight: String, surface: String, page: String)
    }

    struct Request: Hashable {
        let teamId: String
        let surface: ArtSurface
        let ground: Ground
        /// Fills `{"f":"surface"}` shapes, which stand for the team's own ground.
        let surfaceHex: String
        let size: CGSize
        /// The part of `size`, from the top, that the art covers.
        let artHeight: CGFloat
        let scale: CGFloat
    }

    private final class Key: NSObject {
        let request: Request
        init(_ request: Request) { self.request = request }
        override var hash: Int { request.hashValue }
        override func isEqual(_ object: Any?) -> Bool { (object as? Key)?.request == request }
    }

    private static let cache: NSCache<Key, UIImage> = {
        let cache = NSCache<Key, UIImage>()
        cache.totalCostLimit = 48 * 1024 * 1024
        return cache
    }()

    /// Nil for a team without art or an empty size, which leaves the plain ground.
    static func image(_ request: Request) -> UIImage? {
        let key = Key(request)
        if let cached = cache.object(forKey: key) { return cached }
        guard let image = draw(request) else { return nil }
        let result = UIImage(cgImage: image, scale: request.scale, orientation: .up)
        cache.setObject(result, forKey: key, cost: image.bytesPerRow * image.height)
        return result
    }

    // MARK: - Drawing

    static func draw(_ request: Request) -> CGImage? {
        guard let layers = TeamArt.byTeam[request.teamId]?.layers(for: request.surface) else {
            return nil
        }
        let width = Int((request.size.width * request.scale).rounded(.up))
        let height = Int((request.size.height * request.scale).rounded(.up))
        guard width > 0, height > 0, request.artHeight > 0,
            let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        else { return nil }
        // Top-left origin, in points.
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: request.scale, y: -request.scale)
        fillGround(request, in: context)

        let canvas = request.surface.canvas
        let fit = max(
            request.size.width / canvas.width, request.artHeight / canvas.height)
        context.saveGState()
        context.clip(to: CGRect(x: 0, y: 0, width: request.size.width, height: request.artHeight))
        context.translateBy(
            x: (request.size.width - canvas.width * fit) / 2,
            y: (request.artHeight - canvas.height * fit) / 2)
        context.scaleBy(x: fit, y: fit)
        context.setAlpha(request.surface.strength)
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        for layer in layers {
            switch layer {
            case .image(let image, let placement):
                draw(image, placement, surfaceHex: request.surfaceHex, in: context)
            case .words(let text, let placement):
                draw(text, placement, in: context)
            }
        }
        if request.surface == .header || request.surface == .unitStats {
            fadeFoot(of: canvas, in: context)
        }
        context.endTransparencyLayer()
        context.restoreGState()
        limitLuminance(of: context)
        return context.makeImage()
    }

    /// Fades the last sixth of the art, so it never ends in a hard line on a page that carries
    /// on below it.
    private static func fadeFoot(
        of canvas: (width: Double, height: Double), in context: CGContext
    ) {
        guard
            let fade = CGGradient(
                colorsSpace: nil,
                colors: [color("#000000", opacity: 0), color("#000000")] as CFArray,
                locations: nil)
        else { return }
        context.setBlendMode(.destinationOut)
        context.drawLinearGradient(
            fade, start: CGPoint(x: 0, y: canvas.height * 5 / 6),
            end: CGPoint(x: 0, y: canvas.height), options: .drawsAfterEndLocation)
        context.setBlendMode(.normal)
    }

    private static func fillGround(_ request: Request, in context: CGContext) {
        let size = request.size
        switch request.ground {
        case .flat(let hex):
            context.setFillColor(color(hex))
            context.fill(CGRect(origin: .zero, size: size))
        case .lit(let highlight, let surface, let page):
            guard
                let gradient = CGGradient(
                    colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                    colors: [color(highlight), color(surface), color(page)] as CFArray,
                    locations: [0, 0.46, 1])
            else { return }
            context.drawLinearGradient(
                gradient,
                start: CGPoint(x: -0.1 * size.width, y: 0.18 * size.height),
                end: CGPoint(x: 1.1 * size.width, y: 0.82 * size.height),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        }
    }

    private static func draw(
        _ image: TeamImage, _ placement: ArtPlacement, surfaceHex: String, in context: CGContext
    ) {
        let canvas = ArtSurface.header.canvas
        let center = CGPoint(x: canvas.width / 2, y: canvas.height / 2)
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(
            x: placement.x + center.x * placement.scale,
            y: placement.y + center.y * placement.scale)
        context.rotate(by: placement.rotation * .pi / 180)
        context.scaleBy(x: placement.scale, y: placement.scale)
        context.translateBy(x: -center.x, y: -center.y)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        for group in TeamArtFile.groups(image) {
            context.saveGState()
            context.setAlpha((group.o ?? 1) * placement.opacity)
            context.beginTransparencyLayer(auxiliaryInfo: nil)
            for shape in group.s { draw(shape, surfaceHex: surfaceHex, in: context) }
            context.endTransparencyLayer()
            context.restoreGState()
        }
    }

    private static func draw(_ shape: TeamArtFile.Shape, surfaceHex: String, in context: CGContext)
    {
        guard let path = TeamArtFile.path(from: shape.d) else { return }
        let fill = color(shape.f == "surface" ? surfaceHex : shape.f, opacity: shape.o ?? 1)
        context.addPath(path)
        if let width = shape.w {
            context.setStrokeColor(fill)
            context.setLineWidth(width)
            context.strokePath()
        } else if let line = shape.g, line.count == 4, let end = shape.f2,
            let gradient = CGGradient(
                colorsSpace: nil,
                colors: [
                    fill, color(end, opacity: (shape.a2 ?? 1) * (shape.o ?? 1)),
                ] as CFArray, locations: nil)
        {
            context.saveGState()
            context.clip()
            context.drawLinearGradient(
                gradient, start: CGPoint(x: line[0], y: line[1]),
                end: CGPoint(x: line[2], y: line[3]),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            context.restoreGState()
        } else {
            context.setFillColor(fill)
            context.fillPath(using: shape.e == nil ? .winding : .evenOdd)
        }
    }

    private static let wordFont = UIFont.systemFont(ofSize: 100, weight: .black, width: .compressed)

    /// The phrase's letters as one path, standing on y = 0 with their tops above it.
    private static func outline(of text: String) -> CGPath {
        let line = CTLineCreateWithAttributedString(
            NSAttributedString(string: text, attributes: [.font: wordFont]))
        let letters = CGMutablePath()
        for run in CTLineGetGlyphRuns(line) as? [CTRun] ?? [] {
            let count = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(), &glyphs)
            CTRunGetPositions(run, CFRange(), &positions)
            for (glyph, position) in zip(glyphs, positions) {
                guard let path = CTFontCreatePathForGlyph(wordFont as CTFont, glyph, nil) else {
                    continue
                }
                letters.addPath(
                    path,
                    transform: CGAffineTransform(scaleX: 1, y: -1)
                        .translatedBy(x: position.x, y: position.y))
            }
        }
        return letters
    }

    private static func draw(_ text: String, _ placement: WordPlacement, in context: CGContext) {
        let letters = outline(of: text)
        let bounds = letters.boundingBoxOfPath
        guard bounds.width > 0 else { return }
        var fit = CGAffineTransform(
            translationX: placement.x + placement.width / 2, y: placement.baseline
        )
        .rotated(by: placement.rotation * .pi / 180)
        .translatedBy(x: -placement.width / 2, y: 0)
        .scaledBy(
            x: placement.width / bounds.width, y: placement.height / wordFont.capHeight
        )
        .translatedBy(x: -bounds.minX, y: 0)
        guard let path = letters.copy(using: &fit) else { return }
        context.addPath(path)
        let paint = color(placement.hex, opacity: placement.opacity)
        if let width = placement.outline {
            context.setStrokeColor(paint)
            context.setLineWidth(width)
            context.strokePath()
        } else {
            context.setFillColor(paint)
            context.fillPath()
        }
    }

    // MARK: - Color

    private static func color(_ hex: String, opacity: Double = 1) -> CGColor {
        let value = Int(hex.dropFirst(), radix: 16) ?? 0
        return CGColor(
            srgbRed: CGFloat(value >> 16 & 0xFF) / 255, green: CGFloat(value >> 8 & 0xFF) / 255,
            blue: CGFloat(value & 0xFF) / 255, alpha: opacity)
    }

    private static let linear: [Float] = (0...255).map { byte in
        let value = Float(byte) / 255
        return value <= 0.04045 ? value / 12.92 : powf((value + 0.055) / 1.055, 2.4)
    }

    /// Darkens every pixel over the limit to it, keeping its hue.
    private static func limitLuminance(of context: CGContext) {
        guard let data = context.data else { return }
        let count = context.bytesPerRow * context.height
        let pixels = data.bindMemory(to: UInt8.self, capacity: count)
        let limit = Float(luminanceMax)
        linear.withUnsafeBufferPointer { linear in
            for i in stride(from: 0, to: count, by: 4) {
                let r = linear[Int(pixels[i])]
                let g = linear[Int(pixels[i + 1])]
                let b = linear[Int(pixels[i + 2])]
                let luminance = 0.2126 * r + 0.7152 * g + 0.0722 * b
                guard luminance > limit else { continue }
                let factor = limit / luminance
                pixels[i] = encoded(r * factor)
                pixels[i + 1] = encoded(g * factor)
                pixels[i + 2] = encoded(b * factor)
            }
        }
    }

    /// Rounds down, so a limited pixel never lands back over the limit.
    private static func encoded(_ value: Float) -> UInt8 {
        let encoded = value <= 0.0031308 ? value * 12.92 : 1.055 * powf(value, 1 / 2.4) - 0.055
        return UInt8(max(0, min(255, encoded * 255)))
    }
}

/// The drawings in `TeamArt.json`, by `TeamImage` key. Each is a list of groups painted back to
/// front on a 402 by 236 canvas; a group's opacity applies to its shapes as one.
@MainActor
enum TeamArtFile {
    struct Group: Decodable {
        let o: Double?
        let s: [Shape]
    }

    /// `f` is the color, or `surface` for the team's own ground. `w` strokes the path at that
    /// width instead of filling it, `e` fills it even-odd, and `g` runs a gradient from `f` to
    /// `f2` (at opacity `a2`) along the line x1, y1, x2, y2.
    struct Shape: Decodable {
        let d: String
        let f: String
        let o: Double?
        let w: Double?
        let e: Int?
        let g: [Double]?
        let f2: String?
        let a2: Double?
    }

    /// Empty when the file is missing or unreadable, which leaves the words alone.
    private static let all: [String: [Group]] = {
        guard let url = Bundle.main.url(forResource: "TeamArt", withExtension: "json"),
            let data = try? Data(contentsOf: url)
        else { return [:] }
        return (try? JSONDecoder().decode([String: [Group]].self, from: data)) ?? [:]
    }()

    static func groups(_ image: TeamImage) -> [Group] { all[image.rawValue] ?? [] }

    static var names: Set<String> { Set(all.keys) }

    /// Reads absolute `M`, `L`, `C` and `Z` commands, one letter per command. Nil for anything
    /// else.
    nonisolated static func path(from source: String) -> CGPath? {
        let path = CGMutablePath()
        let isValid = source.withCString { start -> Bool in
            var cursor = start
            func point() -> CGPoint? {
                var end: UnsafeMutablePointer<CChar>?
                let x = strtod(cursor, &end)
                guard let afterX = end, afterX != cursor else { return nil }
                cursor = UnsafePointer(afterX)
                let y = strtod(cursor, &end)
                guard let afterY = end, afterY != cursor else { return nil }
                cursor = UnsafePointer(afterY)
                return CGPoint(x: x, y: y)
            }
            while cursor.pointee != 0 {
                let command = UInt8(bitPattern: cursor.pointee)
                cursor += 1
                switch command {
                case UInt8(ascii: "M"):
                    guard let p = point() else { return false }
                    path.move(to: p)
                case UInt8(ascii: "L"):
                    guard let p = point(), !path.isEmpty else { return false }
                    path.addLine(to: p)
                case UInt8(ascii: "C"):
                    guard let a = point(), let b = point(), let p = point(), !path.isEmpty else {
                        return false
                    }
                    path.addCurve(to: p, control1: a, control2: b)
                case UInt8(ascii: "Z"): path.closeSubpath()
                default: return false
                }
            }
            return true
        }
        return isValid && !path.isEmpty ? path : nil
    }
}
