import Foundation

/// How one team's home end zones are painted. The shapes live in `EndZoneArt.json` and carry
/// no color; everything a repaint would change is here. A team without a spec gets the
/// plain end zone built from its `TeamLook`.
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
        /// Where to put a mark that several teams share. Nil draws the art where it lies.
        var placement: Placement? = nil
        /// Stretches to the whole band rather than keeping the lettering's proportions.
        var fillsBand = false
    }

    /// A shared mark's center and scale, in art units. `anchor` is the mark's outermost shape,
    /// whose center all of its layers are placed by.
    struct Placement: Equatable, Sendable {
        let anchor: String
        let x: Double
        let y: Double
        let scale: Double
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

    private static func shield(x: Double, y: Double = 131, height: Double) -> [Layer] {
        let placement = Placement(anchor: "nfl.shape", x: x, y: y, scale: height / 190)
        return [("shape", white), ("navy", "#013369"), ("red", "#D50A0A")].map {
            Layer(art: "nfl.\($0.0)", fill: $0.1, placement: placement)
        }
    }

    private static func conferenceA(x: Double, y: Double = 131, height: Double = 125) -> [Layer] {
        let placement = Placement(anchor: "afc.shape", x: x, y: y, scale: height / 125)
        return [("shape", white), ("red", "#D50A0A")].map {
            Layer(art: "afc.\($0.0)", fill: $0.1, placement: placement)
        }
    }

    private static let steelersMarks =
        conferenceA(x: 131) + shield(x: 1262, y: 140, height: 150)

    static let byTeam: [String: EndZoneSpec] = [
        "49ers": EndZoneSpec([
            Layer(art: "49ers.shadow", fill: "#B3995D"),
            word("49ers", "#AA0000", outline: white, width: 5.5),
            Layer(art: "49ers.mask", fill: "#A7A9AC"),
            Layer(art: "49ers.helmet", fill: "#B3995D"),
            Layer(art: "49ers.helmetOval", fill: "#AA0000"),
            Layer(art: "49ers.helmetSF", fill: white),
            Layer(art: "49ers.nfc", fill: "#003A70", outline: white, outlineWidth: 6),
            Layer(art: "49ers.nfcStars", fill: white),
        ]),
        "bengals": EndZoneSpec(
            ground: "#FB4F14",
            [
                Layer(art: "bengals.stripes", fill: "#000000", fillsBand: true),
                word("bengals", "#000000", outline: white, width: 4.5),
            ]),
        "broncos": EndZoneSpec(
            ground: "#FB4F14", [word("broncos", "#002244", outline: white, width: 3.5)]),
        "browns": EndZoneSpec(
            [
                word("browns", white, outline: "#FF3C00", width: 3.5),
                Layer(art: "browns.helmetShape", fill: "#311D00"),
                Layer(art: "browns.helmetOrange", fill: "#FF3C00"),
                Layer(art: "browns.helmetWhite", fill: white),
            ] + conferenceA(x: 1238, y: 130, height: 140)),
        "cardinals": EndZoneSpec([word("cardinals", "#97233F", outline: white, width: 9)]),
        "chargers": EndZoneSpec(
            ground: "#0080C6", grassBorder: true,
            [word("chargers", white), Layer(art: "chargers.bolts", fill: "#FFC20E")]),
        "chiefs": EndZoneSpec([word("chiefs", "#E31837", outline: white, width: 7)]),
        "colts": EndZoneSpec(
            ground: "#002C5F",
            [word("colts", white)] + conferenceA(x: 200) + shield(x: 1210, height: 150)),
        "commanders": EndZoneSpec([
            word("commanders", "#5A1414", outline: "#FFB612", width: 3)
        ]),
        "cowboys": EndZoneSpec(
            ground: "#003594", [word("cowboys", "#869397", outline: white, width: 5.5)]),
        "dolphins": EndZoneSpec([word("dolphins", white, outline: "#FC4C02", width: 5)]),
        "eagles": EndZoneSpec(ground: "#004C54", [word("eagles", white)]),
        "falcons": EndZoneSpec([
            word("falcons", "#A71930", outline: white, width: 5.5),
            Layer(art: "falcons.birdShape", fill: white),
            Layer(art: "falcons.birdBlack", fill: "#000000"),
        ]),
        "giants": EndZoneSpec(
            ground: "#0B2265",
            [
                word("giants", white),
                Layer(art: "giants.ny", fill: white, outline: "#A71930", outlineWidth: 4),
            ]),
        "jets": EndZoneSpec(
            ground: "#125740", [word("jets", white), Layer(art: "jets.logo", fill: white)]),
        "lions": EndZoneSpec(ground: "#0264AE", [Layer(art: "lions.outline", fill: white)]),
        "patriots": EndZoneSpec([
            word("patriots", white),
            Layer(art: "patriots.elvisShape", fill: white),
            Layer(art: "patriots.elvisNavy", fill: "#002244"),
            Layer(art: "patriots.elvisRed", fill: "#C60C30"),
            Layer(art: "patriots.elvisFace", fill: "#B0B7BC"),
            Layer(art: "patriots.elvisStar", fill: white),
        ]),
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
            ] + shield(x: 1240, y: 138, height: 190)),
        "ravens": EndZoneSpec(
            ground: "#241773", [word("ravens", white, outline: "#9E7C0C", width: 5)],
            far: Paint(
                ground: "#241773",
                layers: [
                    Layer(
                        art: "ravens.farWord", fill: white, outline: "#9E7C0C", outlineWidth: 4.5)
                ])),
        "saints": EndZoneSpec([word("saints", "#101820", outline: "#D3BC8D", width: 5)]),
        "seahawks": EndZoneSpec(
            ground: "#002244",
            [
                word("seahawks", white),
                Layer(art: "seahawks.hawkShape", fill: white),
                Layer(art: "seahawks.hawkNavy", fill: "#002244"),
                Layer(art: "seahawks.hawkGray", fill: "#A5ACAF"),
                Layer(art: "seahawks.hawkEye", fill: "#69BE28"),
            ] + shield(x: 127, y: 130, height: 140)),
        "steelers": EndZoneSpec(
            ground: "#FFB612", [word("steelers", "#101820")] + steelersMarks,
            far: Paint(
                ground: "#FFB612",
                layers: [Layer(art: "steelers.farWord", fill: "#101820")] + steelersMarks)),
        "texans": EndZoneSpec(
            ground: "#03202F", [word("texans", "#A71930", outline: white, width: 4.5)]),
        "vikings": EndZoneSpec(ground: "#4F2683", grassBorder: true, [word("vikings", white)]),
    ]
}
