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
    /// True when the uniform repeats a feather along the stripe rather than running a band.
    var isFeathered = false

    var totalUnits: Int { segments.reduce(0) { $0 + $1.units } }
}

/// The colors and stripe the uniform look paints a team with.
struct TeamLook: Equatable, Sendable {
    /// The team's own dark color: the header, the end zone and the tab bars.
    let surface: String
    /// `surface` toned down until faint text reads on it: the ground of the page under the
    /// header.
    let page: String
    /// The light corner of the header's gradient, which runs from here into `surface`.
    let highlight: String
    /// Selected tabs and primary buttons. The team's bright color, or its light color when it
    /// has none.
    let bright: String
    /// Text and glyphs on `bright`.
    let onBright: String
    /// Nil for a team whose home uniform has no stripe: it gets plain color.
    let stripe: UniformStripe?
    /// The end zone's team name and its outline.
    let wordmark: String
    let wordmarkOutline: String
    /// The thin line under a team's name plate, in two of its uniform colors.
    let trim: UniformStripe

    init(colors: JerseyColors, teamId: String?) {
        let surface = teamId.flatMap { Self.boardSurface[$0] } ?? Self.darkSurface(colors)
        self.surface = surface
        self.page = Self.darkened(surface, toLuminance: Self.pageLuminanceMax)
        self.highlight = Self.darkened(
            teamId.flatMap { Self.boardHighlight[$0] }
                ?? RGB(hex: surface)?.lightened(by: 0.17).hex ?? surface,
            toLuminance: Self.highlightLuminanceMax)
        let bright =
            teamId.flatMap { Self.boardBright[$0] }
            ?? Self.brightColor(colors, surface: surface)
        self.bright = bright
        // The app's text colors just miss 4.5:1 on a mid-tone such as the Panthers' blue.
        let label = readableTextOn(bright)
        self.onBright = contrastRatio(label, bright) >= 4.5 ? label : "#000000"
        self.stripe = teamId.flatMap { UniformStripes.byTeam[$0] }
        let wordmark = teamId.flatMap { Self.boardWordmark[$0] }
        self.wordmark = wordmark?.fill ?? bright
        self.wordmarkOutline = wordmark?.outline ?? Self.white
        self.trim = Self.trim(colors, lead: Self.underline(bright, on: surface), surface: surface)
    }

    /// White text reads at 4.5:1 or better on any ground up to 0.18, which leaves room for
    /// the header's lighter corner and its texture.
    private static let surfaceLuminanceMax = 0.10
    private static let highlightLuminanceMax = 0.12
    private static let pageLuminanceMax = 0.02
    /// A body brighter than this (orange, gold, white) is not a ground even when darkened, so
    /// the kit's own dark color is used when it has one.
    private static let bodyLuminanceMax = 0.20
    private static let brightContrastMin = 3.0
    private static let white = "#FFFFFF"

    /// Teams whose bright color is fixed by the design boards rather than derived from the kit:
    /// the Bills' royal blue (their kit's only vivid color is red), the Colts' white (the kit
    /// carries silver) and the Raiders' silver.
    private static let boardBright = [
        "bills": "#1F5CF0", "colts": white, "raiders": "#C4CACE", "seahawks": "#69BE28",
    ]

    /// Teams whose dark color is fixed by the design boards, whichever kit is picked.
    private static let boardSurface = [
        "bills": "#0A3A96", "colts": "#002C5F", "raiders": "#0B0C0E", "seahawks": "#0B2545",
    ]

    /// The light corner of the header on the design boards.
    private static let boardHighlight = [
        "bills": "#2A63E0", "colts": "#0F56A3", "raiders": "#565C61", "seahawks": "#1B5A94",
    ]

    /// Teams whose end zone is not the bright color outlined in white.
    private static let boardWordmark: [String: (fill: String, outline: String)] = [
        "bills": (white, "#C60C30"), "raiders": ("#0B0C0E", "#C4CACE"),
    ]

    /// The jersey body, darkened only as far as white text needs. A bright body uses the kit's
    /// own dark color instead, and a white one (every away kit) its contrast color.
    private static func darkSurface(_ colors: JerseyColors) -> String {
        let body = relativeLuminance(colors.primary)
        var base = colors.primary
        if body > bodyLuminanceMax {
            base =
                [colors.secondary, colors.accent].first {
                    relativeLuminance($0) <= surfaceLuminanceMax
                } ?? (body > 0.5 ? colors.secondary : colors.primary)
        }
        return darkened(base, toLuminance: surfaceLuminanceMax)
    }

    /// `lead` beside the first other kit color that stands apart from both it and the ground.
    /// White is edged on both sides with that color, the way a jersey number is; a colored lead
    /// runs above it.
    private static func trim(_ colors: JerseyColors, lead: String, surface: String)
        -> UniformStripe
    {
        let mate = [colors.secondary, colors.accent, colors.primary].first {
            distance($0, lead) > 90 && distance($0, surface) > 90
        }
        guard let mate else { return UniformStripe(segments: [.band(lead, 1)]) }
        if lead == white {
            return UniformStripe(segments: [.band(mate, 1), .band(lead, 2), .band(mate, 1)])
        }
        return UniformStripe(segments: [.band(lead, 3), .gap(1), .band(mate, 2)])
    }

    private static func distance(_ a: String, _ b: String) -> Double {
        guard let a = RGB(hex: a), let b = RGB(hex: b) else { return 0 }
        return abs(a.r - b.r) + abs(a.g - b.g) + abs(a.b - b.b)
    }

    private static func underline(_ bright: String, on surface: String) -> String {
        contrastRatio(bright, surface) >= 3 ? bright : white
    }

    private static func darkened(_ hex: String, toLuminance limit: Double) -> String {
        guard var rgb = RGB(hex: hex) else { return darkBackgroundHex }
        var steps = 0
        while relativeLuminance(rgb.hex) > limit && steps < 60 {
            rgb = rgb.scaled(by: 0.96)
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
    /// Opacity of the white and black the header texture is drawn in. Low enough that the
    /// stripe reads as woven into the ground rather than printed on it.
    static let textureLight = 0.09
    static let textureDark = 0.20

    /// The lightest color text in the header can sit on: a light thread over the gradient's
    /// light corner.
    var lightestGround: String {
        RGB(hex: highlight)?.mixedWithWhite(Self.textureLight).hex ?? highlight
    }

    /// Unselected labels in the header: gray, lightened until it reads on `lightestGround`.
    var mutedText: String { lightened("#A5ACAF", on: lightestGround, toContrast: 4.5) }

    /// `hex` lightened until an icon in it reads on `surface`, for a kit color such as the
    /// Bills' red that sinks into the team's own ground. The tinted icons sit at the trailing
    /// end of the header, past the gradient's light corner.
    func headerGlyph(_ hex: String) -> String { lightened(hex, on: surface, toContrast: 3) }

    private func lightened(_ hex: String, on ground: String, toContrast minimum: Double)
        -> String
    {
        guard var rgb = RGB(hex: hex) else { return Self.white }
        var steps = 0
        while contrastRatio(rgb.hex, ground) < minimum && steps < 60 {
            rgb = rgb.mixedWithWhite(0.05)
            steps += 1
        }
        return rgb.hex
    }

    /// A bounded panel on `page`: an opaque step up from it.
    var card: String { RGB(hex: page)?.mixedWithWhite(0.07).hex ?? page }

    /// `bright` for links, checkmarks and outlines, lightened until it reads as text on `card`
    /// (the Bills' royal does not on its own).
    var brightMark: String { lightened(bright, on: card, toContrast: 4.5) }

    /// `bright` for type on `surface`, such as the number on a player card.
    var brightOnSurface: String { lightened(bright, on: surface, toContrast: 4.5) }

    /// Another team's color, lightened until it reads as text on this team's page and cards.
    func readable(_ hex: String) -> String { lightened(hex, on: card, toContrast: 4.5) }

    /// `bright` for a switch that is on, toned down until its white knob shows (the Colts'
    /// white, the Raiders' silver).
    var switchOn: String { Self.darkened(bright, toLuminance: 0.45) }

    /// The selected underline in the header: the bright color, or white where that color is
    /// too close to the ground (the Bills' royal on royal).
    var underline: String { Self.underline(bright, on: surface) }

    /// Text and glyphs on a selected tab filled with `underline`.
    var onUnderline: String { underline == bright ? onBright : "#000000" }
}

extension TeamLook {
    /// The big team name and the stripe on a player card: the bright color, or the kit's other
    /// color for a team whose bright one matches its ground (the Bills' red).
    var cardAccent: String {
        underline == bright ? bright : trim.segments.first?.hex ?? bright
    }

    /// A thin white line under a card's stripe, for a team with a color besides its ground and
    /// its accent; the Raiders' silver runs alone.
    var cardStripeHasLine: Bool {
        (RGB(hex: cardAccent)?.saturation ?? 0) > 0.2 || cardAccent == Self.white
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

    func mixedWithWhite(_ amount: Double) -> RGB {
        RGB(
            r: r + (255 - r) * amount, g: g + (255 - g) * amount, b: b + (255 - b) * amount)
    }

    /// Raises HSL lightness by `amount` (0...1), keeping hue and saturation.
    func lightened(by amount: Double) -> RGB {
        let mid = (max(r, g, b) + min(r, g, b)) / 510
        let target = min(1, mid + amount)
        let spread = 1 - abs(2 * mid - 1)
        let scale = spread > 0 ? (1 - abs(2 * target - 1)) / spread : 0
        func shift(_ v: Double) -> Double { (target + (v / 255 - mid) * scale) * 255 }
        return RGB(r: shift(r), g: shift(g), b: shift(b))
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
        // Home pants carry a feather repeat; `segments` holds the plain
        // band drawn where there is no room for the feathers.
        "seahawks": UniformStripe(segments: [.band("#69BE28", 16)], isFeathered: true),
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
