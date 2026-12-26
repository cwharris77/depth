import ImageIO
import SwiftUI

/// Player photos, fetched once at the size they are drawn and kept decoded.
///
/// The league's photo host serves originals up to 3400 pixels wide, several megabytes each,
/// unless the address asks for a width, so the address is rewritten before the request.
@MainActor
enum PlayerPhoto {
    /// How large the photo is drawn. One width per use keeps the number of variants, and so
    /// the misses at the host's edge cache, small.
    enum Size: Int {
        case avatar = 240
        case card = 1200
    }

    private final class Key: NSObject {
        let url: URL
        let size: Size
        init(_ url: URL, _ size: Size) { (self.url, self.size) = (url, size) }
        override var hash: Int { url.hashValue ^ size.rawValue }
        override func isEqual(_ object: Any?) -> Bool {
            (object as? Key).map { $0.url == url && $0.size == size } ?? false
        }
    }

    private static let cache: NSCache<Key, UIImage> = {
        let cache = NSCache<Key, UIImage>()
        cache.totalCostLimit = 48 * 1024 * 1024
        return cache
    }()
    private static var inFlight: [Key: Task<UIImage?, Never>] = [:]

    /// The decoded photo when it is already in memory, for drawing it on the first frame.
    static func cached(_ url: URL, size: Size) -> UIImage? {
        cache.object(forKey: Key(url, size))
    }

    /// Views asking for the same photo share one download and one decode.
    static func image(_ url: URL, size: Size) async -> UIImage? {
        let key = Key(url, size)
        if let cached = cache.object(forKey: key) { return cached }
        if let task = inFlight[key] { return await task.value }
        let task = Task.detached(priority: .userInitiated) { await fetch(url, size: size) }
        inFlight[key] = task
        let image = await task.value
        inFlight[key] = nil
        if let image, let cgImage = image.cgImage {
            cache.setObject(image, forKey: key, cost: cgImage.bytesPerRow * cgImage.height)
        }
        return image
    }

    /// Falls back to the address as given if the host refuses the sized one.
    private nonisolated static func fetch(_ url: URL, size: Size) async -> UIImage? {
        for address in [sized(url, size: size), url] {
            var request = URLRequest(url: address)
            // This host names each photo by its content but marks it `no-cache`, which would
            // cost a round trip every time.
            if address.host() == leagueHost { request.cachePolicy = .returnCacheDataElseLoad }
            guard let (data, response) = try? await URLSession.shared.data(for: request),
                (response as? HTTPURLResponse).map({ (200..<300).contains($0.statusCode) }) ?? true,
                let image = downsample(data: data, maxPixel: CGFloat(size.rawValue))
            else {
                if address == url { return nil }
                continue
            }
            return image
        }
        return nil
    }

    private nonisolated static let leagueHost = "static.www.nfl.com"

    /// The address of the photo at `size`, or `url` itself for a host with no such option.
    nonisolated static func sized(_ url: URL, size: Size) -> URL {
        let path = url.path()
        switch url.host() {
        case leagueHost:
            // /image/upload/<options>/league/<id>
            var parts = path.split(separator: "/").map(String.init)
            guard parts.count == 5, parts[0] == "image", parts[2].contains("f_auto") else {
                return url
            }
            parts[2] = "f_webp,q_auto,w_\(size.rawValue)"
            return URL(string: "https://\(leagueHost)/\(parts.joined(separator: "/"))") ?? url
        case "a.espncdn.com" where size == .avatar && path.hasPrefix("/i/headshots/"):
            // The originals are 600 wide, which is already right for a card.
            return URL(
                string: "https://a.espncdn.com/combiner/i?img=\(path)&w=\(size.rawValue)") ?? url
        default: return url
        }
    }

    /// Decodes straight to a thumbnail no larger than `maxPixel` on its longest side,
    /// instead of decoding the full image and scaling it down at draw time.
    nonisolated static func downsample(data: Data, maxPixel: CGFloat) -> UIImage? {
        let options = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, options) else {
            return nil
        }
        let thumbnailOptions =
            [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceThumbnailMaxPixelSize: max(maxPixel, 1),
            ] as CFDictionary
        guard
            let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnailOptions)
        else {
            return nil
        }
        return UIImage(cgImage: cgImage)
    }
}

/// A small player photo filling its frame, with `placeholder` until it arrives. The
/// placeholder fills the frame too, so callers that clip this view to a circle clip to the
/// avatar's size rather than to the text's size.
struct PlayerAvatarPhoto<Placeholder: View>: View {
    let url: URL
    @ViewBuilder let placeholder: Placeholder
    @State private var loaded: (url: URL, image: UIImage)?

    var body: some View {
        let image =
            loaded?.url == url ? loaded?.image : PlayerPhoto.cached(url, size: .avatar)
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                placeholder
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task(id: url) {
            guard let image = await PlayerPhoto.image(url, size: .avatar), !Task.isCancelled
            else { return }
            loaded = (url, image)
        }
    }
}
