import SwiftUI
import UIKit

/// Tiling grain for the painted field: blades over the turf, and the thin patches where the
/// paint has worn through. Drawn once from a fixed seed, so the field never shimmers.
@MainActor
enum FieldGrain {
    /// Dark, upright flecks to lay over grass and paint together.
    static let blades = tile { noise in
        noise.fleck(across: 1, down: 4).map { UInt8(max(0, $0 - 0.45) * 130) }
    }

    /// An alpha mask for paint: solid, with small worn spots.
    static let wear = tile { noise in
        zip(noise.fleck(across: 1, down: 2), noise.fleck(across: 9, down: 7)).map { fine, patch in
            let worn = max(0, fine * 0.5 + patch * 0.5 - 0.6) * 5
            return UInt8(255 - min(0.55, worn) * 255)
        }
    }

    private static let side = 192

    private static func tile(_ alpha: (inout Noise) -> [UInt8]) -> Image {
        var noise = Noise(side: side)
        let pixels = alpha(&noise).flatMap { value -> [UInt8] in [0, 0, 0, value] }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData),
            let image = CGImage(
                width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32,
                bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        else { return Image(uiImage: UIImage()) }
        return Image(decorative: image, scale: 2)
    }

    /// Value noise that wraps at the tile's edges.
    private struct Noise {
        let side: Int
        var state: UInt64 = 0x9E37_79B9_7F4A_7C15

        mutating func next() -> Double {
            state ^= state << 13
            state ^= state >> 7
            state ^= state << 17
            return Double(state % 10_000) / 10_000
        }

        /// 0...1 per pixel, in flecks about `across` by `down` pixels.
        mutating func fleck(across: Int, down: Int) -> [Double] {
            let columns = max(1, side / across)
            let rows = max(1, side / down)
            let cells = (0..<columns * rows).map { _ in next() }
            func ease(_ t: Double) -> Double { t * t * (3 - 2 * t) }
            return (0..<side * side).map { index in
                let x = Double(index % side) / Double(side) * Double(columns)
                let y = Double(index / side) / Double(side) * Double(rows)
                let (x0, y0) = (Int(x), Int(y))
                let (tx, ty) = (ease(x - Double(x0)), ease(y - Double(y0)))
                func cell(_ cx: Int, _ cy: Int) -> Double {
                    cells[(cy % rows) * columns + cx % columns]
                }
                let top = cell(x0, y0) * (1 - tx) + cell(x0 + 1, y0) * tx
                let bottom = cell(x0, y0 + 1) * (1 - tx) + cell(x0 + 1, y0 + 1) * tx
                return top * (1 - ty) + bottom * ty
            }
        }
    }
}
