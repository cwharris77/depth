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

/// Bands and gaps in order across a stripe's thickness.
struct UniformStripe: Equatable, Sendable {
    let segments: [StripeSegment]

    var totalUnits: Int { segments.reduce(0) { $0 + $1.units } }
}

/// The colors the uniform look paints a team with.
struct TeamLook: Equatable, Sendable {
    /// Finds the team's art in `TeamArt`.
    let teamId: String?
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
    /// The end zone's team name and its outline.
    let wordmark: String
    let wordmarkOutline: String
    /// The thin line under a team's name plate, in two of its uniform colors.
    let trim: UniformStripe

    /// True only for `neutral`. A team's look can lack an id while its page loads.
    private let isNeutral: Bool

    init(colors: JerseyColors, teamId: String?) {
        self.init(colors: colors, teamId: teamId, isNeutral: false)
    }

    private init(colors: JerseyColors, teamId: String?, isNeutral: Bool) {
        self.isNeutral = isNeutral
        let surface = teamId.flatMap { Self.boardSurface[$0] } ?? Self.darkSurface(colors)
        self.teamId = teamId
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
        self.onBright = Self.label(on: bright)
        let wordmark = teamId.flatMap { Self.boardWordmark[$0] }
        self.wordmark = wordmark?.fill ?? bright
        self.wordmarkOutline = wordmark?.outline ?? Self.white
        self.trim = Self.trim(colors, lead: Self.underline(bright, on: surface), surface: surface)
    }

    /// For a page that is not about one team: navy and white, with red on its controls.
    static let neutral = TeamLook(
        colors: JerseyColors(primary: "#013369", secondary: "#FFFFFF", accent: "#FFFFFF"),
        teamId: nil, isNeutral: true)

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
    /// The lightest color text can sit on where there is no art, a step above the gradient's
    /// light corner.
    var lightestGround: String {
        RGB(hex: highlight)?.mixedWithWhite(0.09).hex ?? highlight
    }

    /// Unselected labels in the header: gray, lightened until it reads on `lightestGround`.
    var mutedText: String { lightened("#A5ACAF", on: lightestGround, toContrast: 4.5) }

    /// The lightest pixel team art can have, `TeamArtRenderer.luminanceMax`, as the gray that
    /// bright, since contrast depends on luminance alone.
    static let lightestArt = "#707070"

    /// Unselected labels over team art.
    var artMutedText: String { artText("#A5ACAF") }

    /// `hex` as text over team art.
    func artText(_ hex: String) -> String { lightened(hex, on: Self.lightestArt, toContrast: 4.5) }

    /// Secondary figures in an inset table. The inset is as dark on every team, so its gray stays
    /// darker than `mutedText` and apart from the primary figures beside it.
    static var insetMutedText: String {
        neutral.lightened("#A5ACAF", on: stripedInset, toContrast: 4.5)
    }

    /// `hex` lightened until an icon in it reads on the art behind a page's header.
    func artGlyph(_ hex: String) -> String { lightened(hex, on: Self.lightestArt, toContrast: 3) }

    /// `hex` lightened until a mark in it reads on `surface`, for a kit color such as the Bills'
    /// red that sinks into the team's own ground.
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

    /// The lightest quiet ground text sits on: `card`, or a highlighted row on `page`.
    private var lightestPanel: String { RGB(hex: page)?.mixedWithWhite(0.08).hex ?? card }

    /// `bright` for links, checkmarks and outlines, lightened until it reads as text on `card`
    /// (the Bills' royal does not on its own).
    var brightMark: String { lightened(bright, on: lightestPanel, toContrast: 4.5) }

    /// A status red or other fixed color, lightened until it reads as text on `page`, on `card`
    /// and on a striped row of a table inset over the team's art.
    func statusText(_ hex: String) -> String {
        lightened(
            lightened(hex, on: lightestPanel, toContrast: 4.5), on: Self.stripedInset,
            toContrast: 4.5)
    }

    /// `hex` as text on the header's lit ground.
    func headerText(_ hex: String) -> String { lightened(hex, on: lightestGround, toContrast: 4.5) }

    /// How much of the app's near-black covers what is under an inset table.
    static let insetOpacity = 0.85
    /// White laid over every other row of an inset table.
    static let stripeOpacity = 0.08
    /// A striped row where the inset covers the lightest pixel team art can have.
    static var stripedInset: String {
        (RGB(hex: lightestArt)?.mixed(with: darkBackgroundHex, insetOpacity)
            .mixedWithWhite(stripeOpacity).hex) ?? darkBackgroundHex
    }

    /// Text on a solid `ground`, at 4.5:1 or better on any color. The app's own text colors just
    /// miss that on a mid-tone such as the Panthers' blue, where black does not.
    static func label(on ground: String) -> String {
        let label = readableTextOn(ground)
        return contrastRatio(label, ground) >= 4.5 ? label : "#000000"
    }

    /// `hex`, darkened only as far as white text on it needs.
    static func groundForWhiteText(_ hex: String) -> String { darkened(hex, toLuminance: 0.18) }

    /// The ground of the reader's own team's rows in a list of every team's: the header's light
    /// corner worked into the page.
    var ownRow: String {
        guard let page = RGB(hex: page), let highlight = RGB(hex: highlight) else { return card }
        return RGB(
            r: (page.r + highlight.r) / 2, g: (page.g + highlight.g) / 2,
            b: (page.b + highlight.b) / 2
        ).hex
    }

    /// `bright` as text on `ownRow`.
    var ownRowMark: String { lightened(bright, on: ownRow, toContrast: 4.5) }

    /// `bright` for type on `surface`, such as the number on a player card.
    var brightOnSurface: String { lightened(bright, on: surface, toContrast: 4.5) }

    /// Another team's color, lightened until it reads as text on this team's page and cards.
    func readable(_ hex: String) -> String { lightened(hex, on: card, toContrast: 4.5) }

    /// The red that marks the neutral look's selected tabs and switches, so that its navy and
    /// white do not read as one team's. Nil for a team.
    var leagueRed: String? { isNeutral ? "#D50A0A" : nil }

    /// A switch that is on: `leagueRed`, or else `bright` toned down until its white knob shows
    /// (the Colts' white, the Raiders' silver).
    var switchOn: String { leagueRed ?? Self.darkened(bright, toLuminance: 0.45) }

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

    /// The Seahawks' pants repeat a feather, so their card carries a row of them for a stripe.
    var cardHasFeathers: Bool { teamId == "seahawks" }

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

    /// `amount` of `hex` laid over this color.
    func mixed(with hex: String, _ amount: Double) -> RGB {
        guard let top = RGB(hex: hex) else { return self }
        return RGB(
            r: r + (top.r - r) * amount, g: g + (top.g - g) * amount, b: b + (top.b - b) * amount)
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
