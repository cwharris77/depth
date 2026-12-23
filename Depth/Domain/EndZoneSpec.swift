import Foundation

/// How one team's home end zones are painted. The shapes live in `EndZoneArt.json` and carry
/// no color; everything a repaint would change is here. An unknown team gets the plain end
/// zone built from its `TeamLook`.
struct EndZoneSpec: Equatable, Sendable {
    /// Which of the two end zones: the one the offense is driving at, or the one the defense
    /// has its back to.
    enum End: CaseIterable, Sendable { case near, far }

    /// One shape, filled, with an optional outline outside its edge.
    struct Layer: Equatable, Sendable {
        /// Key into `EndZoneArt.json`.
        let art: String
        let fill: String
        var outline: String? = nil
        /// Outline thickness in art units.
        var outlineWidth: Double = 0
        /// Where to put art that is drawn in more than one place. Nil draws the art where it lies.
        var placement: Placement? = nil
        /// Stretches to the whole band rather than keeping the lettering's proportions.
        var fillsBand = false
    }

    /// Where to move art from the origin, around which shared marks are centered.
    struct Placement: Equatable, Sendable {
        let x: Double
        let y: Double
        var scale: Double = 1
        /// Mirrored left to right.
        var flipped = false
    }

    struct Paint: Equatable, Sendable {
        /// Nil leaves the grass bare.
        let ground: String?
        let layers: [Layer]
    }

    let near: Paint
    /// Nil when both ends match.
    var far: Paint? = nil
    /// Whether a strip of grass shows between the white border and the painted ground.
    var grassBorder = false

    func paint(for end: End) -> Paint { end == .far ? far ?? near : near }

    /// The art's coordinate space: an end zone is 160 by 30 feet.
    static let artWidth: Double = 1400
    static let artHeight: Double = 262.5
}

extension EndZoneSpec {
    private static let white = "#FFFFFF"

    private init(
        ground: String? = nil, grassBorder: Bool = false, _ layers: [Layer], far: Paint? = nil
    ) {
        self.init(
            near: Paint(ground: ground, layers: layers), far: far, grassBorder: grassBorder)
    }

    private static func word(
        _ team: String, _ fill: String, outline: String? = nil, width: Double = 0
    ) -> Layer {
        Layer(art: "\(team).word", fill: fill, outline: outline, outlineWidth: width)
    }

    /// A mark drawn in several colors, back to front: `name` followed by the layer's index.
    private static func mark(
        _ name: String, _ fills: [String], at placement: Placement? = nil
    ) -> [Layer] {
        fills.enumerated().map {
            Layer(art: "\(name)\($0.offset)", fill: $0.element, placement: placement)
        }
    }

    private static func shield(x: Double, y: Double = 131, height: Double) -> [Layer] {
        mark(
            "nfl.", [white, "#013369", white, "#D50A0A", white],
            at: Placement(x: x, y: y, scale: height / 190))
    }

    private static func conferenceA(x: Double, y: Double = 131, height: Double = 125) -> [Layer] {
        mark(
            "afc.", [white, "#CE1126", white],
            at: Placement(x: x, y: y, scale: height / 125))
    }

    private static func conferenceN(x: Double, y: Double, height: Double = 126) -> [Layer] {
        mark(
            "nfc.", [white, "#003B66", white],
            at: Placement(x: x, y: y, scale: height / 126))
    }

    private static let bearsMarks =
        shield(x: 135, height: 150) + conferenceN(x: 1265, y: 131, height: 119.7)

    private static let steelersMarks =
        conferenceA(x: 131) + shield(x: 1262, y: 140, height: 150)

    private static let commandersHelmets = [(160.0, 118.0, false), (1240, 1282, true)].flatMap {
        mark(
            "helmet.", ["#101820", "#5A1414", "#FFB612"],
            at: Placement(x: $0.0, y: 130, scale: 0.9, flipped: $0.2))
            + mark("commanders.w", ["#FFB612"], at: Placement(x: $0.1, y: 108))
    }

    private static let cowboysHelmets = [(160.0, 116.0, false), (1240, 1284, true)].flatMap {
        mark(
            "helmet.", ["#101820", "#B0B7BC", "#D8DBDD"],
            at: Placement(x: $0.0, y: 130, scale: 0.9, flipped: $0.2))
            + mark("cowboys.star", ["#002244", white, "#002244"], at: Placement(x: $0.1, y: 110))
    }

    static let byTeam: [String: EndZoneSpec] = [
        "49ers": EndZoneSpec(
            [
                Layer(art: "49ers.shadow", fill: "#B3995D"),
                Layer(art: "49ers.edge", fill: white),
                word("49ers", "#AA0000"),
                Layer(art: "49ers.mask", fill: "#A7A9AC"),
                Layer(art: "49ers.helmet", fill: "#B3995D"),
            ] + mark("49ers.logo", [white, "#000000", "#B3995D", "#AA0000", "#000000", white])
                + conferenceN(x: 1231, y: 134)),
        "bears": EndZoneSpec(
            ground: "#0B162A",
            [word("bears", "#C83803", outline: white, width: 5)] + bearsMarks,
            far: Paint(
                ground: "#0B162A",
                layers: [
                    Layer(art: "bears.farWord", fill: "#C83803", outline: white, outlineWidth: 5)
                ] + bearsMarks)),
        "bengals": EndZoneSpec(
            ground: "#FB4F14",
            [
                Layer(art: "bengals.stripes", fill: "#000000", fillsBand: true),
                word("bengals", "#000000", outline: white, width: 4.5),
            ]),
        "bills": EndZoneSpec(
            ground: "#C60C30",
            [word("bills", white), Layer(art: "bills.disc", fill: white)]
                + conferenceA(x: 168, y: 130, height: 75)
                + shield(x: 1290, y: 122, height: 142)),
        "broncos": EndZoneSpec(
            ground: "#FB4F14", [word("broncos", "#002244", outline: white, width: 3.5)]),
        "browns": EndZoneSpec(
            [word("browns", white, outline: "#FF3C00", width: 4)]
                + mark(
                    "helmet.", ["#311D00", "#FF3C00", white], at: Placement(x: 160, y: 136))
                + conferenceA(x: 1238, y: 130, height: 140)),
        "buccaneers": EndZoneSpec(
            [
                // The letters' drop shadow: the same art, offset, with a wider outline.
                Layer(
                    art: "buccaneers.word", fill: "#101820", outline: "#101820", outlineWidth: 9,
                    placement: Placement(x: 6, y: 7)),
                word("buccaneers", "#D50A0A", outline: white, width: 5),
            ] + shield(x: 135, y: 134, height: 146)
                + mark(
                    "buccaneers.ship.", ["#A71930", "#0A0203", "#B1BABF", white, "#DB4507"],
                    at: Placement(x: 1267, y: 134))),
        "cardinals": EndZoneSpec([word("cardinals", "#97233F", outline: white, width: 8)]),
        "chargers": EndZoneSpec(
            ground: "#0080C6", grassBorder: true,
            [word("chargers", white), Layer(art: "chargers.bolts", fill: "#FFC20E")]),
        "chiefs": EndZoneSpec([word("chiefs", "#E31837", outline: white, width: 7)]),
        "colts": EndZoneSpec(
            ground: "#002C5F",
            [word("colts", white)] + conferenceA(x: 200) + shield(x: 1210, height: 150)),
        "commanders": EndZoneSpec(
            [word("commanders", "#5A1414", outline: "#FFB612", width: 3)] + commandersHelmets),
        "cowboys": EndZoneSpec(
            ground: "#003594",
            [word("cowboys", "#869397", outline: white, width: 5.5)] + cowboysHelmets),
        "dolphins": EndZoneSpec([word("dolphins", white, outline: "#FC4C02", width: 5)]),
        "eagles": EndZoneSpec(ground: "#004C54", [word("eagles", white)]),
        "falcons": EndZoneSpec(
            [word("falcons", "#A71930", outline: white, width: 5.5)]
                + mark("falcons.bird", [white, "#000000"], at: Placement(x: 1312, y: 137))
                + mark(
                    "falcons.bird", [white, "#000000"],
                    at: Placement(x: 88, y: 137, flipped: true))),
        "giants": EndZoneSpec(
            ground: "#0B2265",
            [word("giants", white)]
                + mark("giants.ny", ["#A71930", white], at: Placement(x: 182, y: 119))
                + mark("giants.ny", ["#A71930", white], at: Placement(x: 1212, y: 119))),
        "jaguars": EndZoneSpec([word("jaguars", white)]),
        "jets": EndZoneSpec(
            ground: "#125740",
            [word("jets", white)] + mark("jets.logo", [white, "#125740", white])),
        // The letters are the color of the ground, defined only by their outline.
        "lions": EndZoneSpec(
            ground: "#0264AE", [word("lions", "#0264AE", outline: white, width: 11)]),
        "packers": EndZoneSpec(
            [word("packers", "#FFB612", outline: white, width: 5)],
            far: Paint(
                ground: nil,
                layers: [
                    Layer(art: "packers.farWord", fill: "#FFB612", outline: white, outlineWidth: 5)
                ])),
        "panthers": EndZoneSpec(
            ground: "#101820", [word("panthers", "#0085CA")],
            far: Paint(
                ground: "#101820", layers: [Layer(art: "panthers.farWord", fill: "#0085CA")])),
        "patriots": EndZoneSpec(
            [word("patriots", white)]
                + mark("patriots.logo", [white, "#002244", "#C60C30", "#B0B7BC", white])),
        "raiders": EndZoneSpec(
            ground: "#000000", [word("raiders", "#A5ACAF")],
            far: Paint(
                ground: "#A5ACAF", layers: [Layer(art: "raiders.farWord", fill: "#000000")])),
        "rams": EndZoneSpec(
            ground: "#003594", grassBorder: true,
            [
                word("rams", "#FFD100"),
                Layer(art: "rams.ramFace", fill: white),
                Layer(art: "rams.ramHorn", fill: "#FFD100"),
                Layer(art: "rams.ramShade", fill: "#FFA300"),
            ] + shield(x: 1240, y: 138, height: 190)),
        "ravens": EndZoneSpec(
            ground: "#241773",
            [Layer(art: "ravens.wordEdge", fill: "#9E7C0C"), word("ravens", white)],
            far: Paint(
                ground: "#241773",
                layers: [
                    Layer(
                        art: "ravens.farWord", fill: white, outline: "#9E7C0C", outlineWidth: 4.5)
                ])),
        "saints": EndZoneSpec([word("saints", "#101820", outline: "#D3BC8D", width: 5)]),
        "seahawks": EndZoneSpec(
            ground: "#002244",
            [word("seahawks", white)]
                + mark("seahawks.logo", [white, "#002244", white, "#69BE28", "#A5ACAF"])
                + shield(x: 127, y: 130, height: 140)),
        "steelers": EndZoneSpec(
            ground: "#FFB612", [word("steelers", "#101820")] + steelersMarks,
            far: Paint(
                ground: "#FFB612",
                layers: [Layer(art: "steelers.farWord", fill: "#101820")] + steelersMarks)),
        "texans": EndZoneSpec(
            ground: "#03202F", [word("texans", "#A71930", outline: white, width: 4.5)]),
        "titans": EndZoneSpec(ground: "#4B92DB", [word("titans", white)]),
        "vikings": EndZoneSpec(ground: "#4F2683", grassBorder: true, [word("vikings", white)]),
    ]
}
