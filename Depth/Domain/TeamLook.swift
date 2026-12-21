import Foundation

/// One stripe segment, in catalog units (the same units the uniform catalog draws sleeve
/// stripes in: bands 11/16/28, gaps 3/6/12/18).
struct StripeSegment: Equatable, Sendable {
    /// A band's `#rrggbb` color, or nil for a gap that shows the ground.
    let hex: String?
    let units: Int

    static func band(_ hex: String, _ units: Int) -> StripeSegment {
        StripeSegment(hex: hex, units: units)
    }

    static func gap(_ units: Int) -> StripeSegment {
        StripeSegment(hex: nil, units: units)
    }
}

/// A team's one app-wide stripe, taken from its current home uniform. Segments run in order
/// across the stripe's thickness; the stripe repeats along its length.
struct UniformStripe: Equatable, Sendable {
    let segments: [StripeSegment]

    var totalUnits: Int { segments.reduce(0) { $0 + $1.units } }
}

/// The colors and stripe the uniform look paints a team with.
struct TeamLook: Equatable, Sendable {
    /// The team's own dark color: the ground of every screen.
    let surface: String
    /// Selected tabs and primary buttons. The team's bright color, or its light color when it
    /// has none.
    let bright: String
    /// Text and glyphs on `bright`.
    let onBright: String
    /// Nil for a team whose home uniform has no stripe: it gets plain color.
    let stripe: UniformStripe?

    init(colors: JerseyColors, teamId: String?) {
        let surface = Self.darkSurface(colors)
        self.surface = surface
        let bright =
            teamId.flatMap { Self.boardBright[$0] }
            ?? Self.brightColor(colors, surface: surface)
        self.bright = bright
        self.onBright = readableTextOn(bright)
        self.stripe = teamId.flatMap { UniformStripes.byTeam[$0] }
    }

    private static let surfaceLuminanceMax = 0.06
    private static let brightContrastMin = 3.0
    private static let white = "#FFFFFF"

    /// Teams whose bright color is fixed by the design boards rather than derived from the kit:
    /// the Bills' royal blue (their kit's only vivid color is red), the Colts' white (the kit
    /// carries silver) and the Raiders' silver.
    private static let boardBright = [
        "bills": "#1F5CF0", "colts": white, "raiders": "#C4CACE", "seahawks": "#69BE28",
    ]

    /// The jersey body, darkened until it is a ground. A white body (every away kit) falls back
    /// to the kit's contrast color first.
    private static func darkSurface(_ colors: JerseyColors) -> String {
        let base = relativeLuminance(colors.primary) > 0.5 ? colors.secondary : colors.primary
        guard var rgb = RGB(hex: base) else { return darkBackgroundHex }
        var steps = 0
        while relativeLuminance(rgb.hex) > surfaceLuminanceMax && steps < 40 {
            rgb = rgb.scaled(by: 0.92)
            steps += 1
        }
        return rgb.hex
    }

    /// The first of the kit's own colors that is saturated and reads on the ground; otherwise
    /// the lightest of them (white for the Colts, silver for the Raiders).
    private static func brightColor(
        _ colors: JerseyColors, surface: String
    ) -> String {
        let candidates = [colors.secondary, colors.accent, colors.primary]
        if let vivid = candidates.first(where: {
            (RGB(hex: $0)?.saturation ?? 0) >= 0.5
                && contrastRatio($0, surface) >= brightContrastMin
        }) {
            return vivid
        }
        let lightest = candidates.max { relativeLuminance($0) < relativeLuminance($1) } ?? white
        return contrastRatio(lightest, surface) >= brightContrastMin ? lightest : white
    }
}

extension TeamLook {
    /// How much of the surface color covers the header texture, so white text on it stays
    /// readable over the brightest stripe.
    static let textureScrim = 0.75

    /// A stripe color as it appears under the scrim.
    static func scrimmed(_ stripeHex: String, over surface: String) -> String {
        guard let stripe = RGB(hex: stripeHex), let ground = RGB(hex: surface) else {
            return surface
        }
        let keep = 1 - textureScrim
        return RGB(
            r: stripe.r * keep + ground.r * textureScrim,
            g: stripe.g * keep + ground.g * textureScrim,
            b: stripe.b * keep + ground.b * textureScrim
        ).hex
    }
}

private struct RGB {
    init(r: Double, g: Double, b: Double) {
        self.r = r
        self.g = g
        self.b = b
    }

    var r: Double
    var g: Double
    var b: Double

    init?(hex: String) {
        let cleaned = hex.replacingOccurrences(of: "#", with: "")
        guard cleaned.count == 6, let value = UInt64(cleaned, radix: 16) else { return nil }
        r = Double((value >> 16) & 0xFF)
        g = Double((value >> 8) & 0xFF)
        b = Double(value & 0xFF)
    }

    func scaled(by factor: Double) -> RGB {
        var copy = self
        copy.r *= factor
        copy.g *= factor
        copy.b *= factor
        return copy
    }

    var hex: String {
        func byte(_ v: Double) -> Int { max(0, min(255, Int(v.rounded()))) }
        return String(format: "#%02X%02X%02X", byte(r), byte(g), byte(b))
    }

    /// HSL saturation, 0...1.
    var saturation: Double {
        let hi = max(r, g, b) / 255
        let lo = min(r, g, b) / 255
        let light = (hi + lo) / 2
        guard hi != lo else { return 0 }
        return (hi - lo) / (1 - abs(2 * light - 1))
    }
}

/// One stripe per team, from the current home uniform (helmet, sleeve, shoulder or pants).
/// Widths are catalog units. A team absent here has no stripe on its home uniform: the Bengals
/// (tiger stripes are art, not a band), Cardinals, Chargers, Jaguars and Ravens.
enum UniformStripes {
    private static let white = "#FFFFFF"

    static let byTeam: [String: UniformStripe] = [
        // Home sleeve.
        "packers": UniformStripe(segments: [
            .band("#FFB612", 16), .gap(3), .band(white, 11), .gap(3), .band("#FFB612", 16),
        ]),
        "lions": UniformStripe(segments: [
            .band("#A3A6AA", 29), .band(white, 11), .band("#A3A6AA", 21), .band(white, 8),
        ]),
        "steelers": UniformStripe(segments: [
            .band("#FFB612", 13), .gap(5), .band(white, 9), .gap(6), .band("#FFB612", 42),
        ]),
        "vikings": UniformStripe(segments: [
            .band(white, 11), .gap(6), .band("#FFC62F", 11),
        ]),
        "49ers": UniformStripe(segments: [
            .band(white, 16), .gap(18), .band(white, 16), .gap(18), .band(white, 16),
        ]),
        "jets": UniformStripe(segments: [.band(white, 28), .gap(18), .band(white, 28)]),
        "bears": UniformStripe(segments: [
            .band("#C83803", 11), .gap(12), .band("#C83803", 11), .gap(12), .band("#C83803", 11),
        ]),
        "bills": UniformStripe(segments: [.band(white, 11), .gap(12), .band(white, 11)]),
        "browns": UniformStripe(segments: [
            .band(white, 16), .band("#FF3C00", 16), .band(white, 16), .band("#FF3C00", 16),
            .band(white, 16),
        ]),
        "chiefs": UniformStripe(segments: [
            .band(white, 16), .band("#FFB81C", 11), .band(white, 16),
        ]),
        "cowboys": UniformStripe(segments: [.band("#869397", 16)]),
        // Home shoulder.
        "colts": UniformStripe(segments: [.band(white, 28), .gap(18), .band(white, 28)]),
        // The shoulder fan: silver outside a black wedge, measured from the fan's drawn paths.
        "panthers": UniformStripe(segments: [
            .band("#A5ACAF", 11), .band("#101820", 24), .band("#A5ACAF", 11),
        ]),
        "broncos": UniformStripe(segments: [.band(white, 28), .band("#002244", 16)]),
        // Home pants carry a feather repeat; a single band in its green stands in for it.
        "seahawks": UniformStripe(segments: [.band("#69BE28", 16)]),
        // Home sleeve hem.
        "commanders": UniformStripe(segments: [.band(white, 11), .band("#FFB612", 11)]),
        // Home pants side seam, outer edge inward.
        "buccaneers": UniformStripe(segments: [.band("#0A0A08", 11), .band("#D50A0A", 11)]),
        "dolphins": UniformStripe(segments: [.band("#008E97", 28), .band("#FC4C02", 3)]),
        "eagles": UniformStripe(segments: [.band("#000000", 16), .band("#004C54", 11)]),
        "falcons": UniformStripe(segments: [
            .band("#A71930", 11), .band("#000000", 11), .band(white, 11), .band("#A5ACAF", 11),
        ]),
        "giants": UniformStripe(segments: [
            .band("#0B2265", 11), .band("#9A9A9A", 11), .band("#A71930", 11),
            .band("#9A9A9A", 11), .band("#0B2265", 11),
        ]),
        "patriots": UniformStripe(segments: [
            .band("#C60C30", 11), .band(white, 11), .band("#C60C30", 11),
        ]),
        "raiders": UniformStripe(segments: [.band("#A5ACAF", 11), .band("#000000", 16)]),
        "rams": UniformStripe(segments: [.band(white, 5), .band("#003594", 11)]),
        "saints": UniformStripe(segments: [.band("#101820", 11)]),
        "texans": UniformStripe(segments: [.band("#03202F", 16), .band("#A71930", 11)]),
        "titans": UniformStripe(segments: [
            .band("#D50A0A", 3), .band(white, 3), .band("#4495D2", 23), .band(white, 3),
            .band("#D50A0A", 3),
        ]),
    ]
}
