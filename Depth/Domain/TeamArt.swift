import Foundation

/// One drawing in `TeamArt.json`, by its key there. The part before the dot is the team's id.
enum TeamImage: String, CaseIterable, Sendable {
    case billsTable = "bills.table"
    case dolphinsPalms = "dolphins.palms"
    case patriotsLighthouse = "patriots.lighthouse"
    case jetsClimb = "jets.climb"
    case ravensFlag = "ravens.flag"
    case bengalsStripes = "bengals.stripes"
    case brownsBones = "browns.bones"
    case brownsBone = "browns.bone"
    case steelersTowel = "steelers.towel"
    case texansSpace = "texans.space"
    case texansStar = "texans.star"
    case coltsCheckers = "colts.checkers"
    case coltsHorseshoe = "colts.horseshoe"
    case jaguarsPrint = "jaguars.print"
    case titansTristar = "titans.tristar"
    case broncosMountains = "broncos.mountains"
    case chiefsCrowd = "chiefs.crowd"
    case raidersSwords = "raiders.swords"
    case raidersSuits = "raiders.suits"
    case chargersLightning = "chargers.lightning"
    case chargersBolt = "chargers.bolt"
    case cowboysStar = "cowboys.star"
    case giantsSkyline = "giants.skyline"
    case giantsQuarterback = "giants.quarterback"
    case eaglesWing = "eagles.wing"
    case commandersFlag = "commanders.flag"
    case commandersSnout = "commanders.snout"
    case bearsFlag = "bears.flag"
    case bearsC = "bears.c"
    case lionsTread = "lions.tread"
    case packersCheese = "packers.cheese"
    case packersLeap = "packers.leap"
    case vikingsLongship = "vikings.longship"
    case falconsFalcon = "falcons.falcon"
    case panthersClaws = "panthers.claws"
    case saintsFleurs = "saints.fleurs"
    case saintsFleur = "saints.fleur"
    case buccaneersFlag = "buccaneers.flag"
    case buccaneersPirate = "buccaneers.pirate"
    case buccaneersShip = "buccaneers.ship"
    case ramsHorns = "rams.horns"
    case ramsHelmetHorn = "rams.helmetHorn"
    case ninersPickaxe = "49ers.pickaxe"
    case ninersPickaxes = "49ers.pickaxes"
    case seahawksTwelves = "seahawks.twelves"

    var teamId: String { String(rawValue.prefix { $0 != "." }) }
}

/// Something fans tie to a team: a drawing, or a phrase set in the app's own type.
enum TeamAssociation: Hashable, Sendable {
    case image(TeamImage)
    case words(String)
}

/// Where team art is drawn. Each one has its own canvas, which scales to fill the view.
enum ArtSurface: CaseIterable, Sendable {
    case header, unitStats, uniformCard, playerCard

    var canvas: (width: Double, height: Double) {
        switch self {
        case .header, .unitStats: (402, 176)
        case .uniformCard: (180, 104)
        case .playerCard: (310, 300)
        }
    }

    /// Opacity of the whole composition. Unit stats sets small numbers over its art.
    var strength: Double { self == .unitStats ? 0.2 : 1 }
}

/// Places a drawing, which is drawn on a 402 by 236 canvas, on a surface's canvas.
struct ArtPlacement: Hashable, Sendable {
    var x: Double = 0
    var y: Double = 0
    var scale: Double = 1
    /// Degrees, around the middle of the drawing's canvas.
    var rotation: Double = 0
    var opacity: Double = 1
}

/// Places a phrase, stretched so its capitals fill a box standing on `baseline`.
struct WordPlacement: Hashable, Sendable {
    let x: Double
    let baseline: Double
    let width: Double
    let height: Double
    let hex: String
    let opacity: Double
    /// Degrees, around the middle of the baseline.
    var rotation: Double = 0
    /// Line width of an outlined phrase; nil fills it.
    var outline: Double?
}

enum ArtLayer: Hashable, Sendable {
    case image(TeamImage, ArtPlacement = ArtPlacement())
    case words(String, WordPlacement)

    var association: TeamAssociation {
        switch self {
        case .image(let image, _): .image(image)
        case .words(let text, _): .words(text)
        }
    }
}

/// A team's art: what it uses on each surface, and what else is ready to swap in.
struct TeamArt: Sendable {
    /// Layers back to front.
    let header: [ArtLayer]
    let uniformCard: [ArtLayer]
    let playerCard: [ArtLayer]
    /// Phrases no surface uses at the moment.
    var spareWords: [String] = []

    func layers(for surface: ArtSurface) -> [ArtLayer] {
        switch surface {
        case .header, .unitStats: header
        case .uniformCard: uniformCard
        case .playerCard: playerCard
        }
    }

    /// Everything on hand for a team, used or not.
    static func associations(teamId: String) -> [TeamAssociation] {
        guard let art = byTeam[teamId] else { return [] }
        let words = (art.header + art.uniformCard + art.playerCard).map(\.association).filter {
            if case .words = $0 { true } else { false }
        }
        var seen = Set<TeamAssociation>()
        return
            (TeamImage.allCases.filter { $0.teamId == teamId }.map(TeamAssociation.image)
            + words + art.spareWords.map(TeamAssociation.words)).filter { seen.insert($0).inserted }
    }
}

extension TeamArt {
    static let byTeam: [String: TeamArt] = [
        "bills": TeamArt(
            header: [
                .words(
                    "BILLS",
                    WordPlacement(
                        x: 49, baseline: 86.4, width: 300, height: 72.72, hex: "#FFFFFF",
                        opacity: 0.13)),
                .words(
                    "MAFIA",
                    WordPlacement(
                        x: 37, baseline: 167.04, width: 330, height: 72.72, hex: "#FFFFFF",
                        opacity: 0.13)),
                .image(.billsTable, ArtPlacement(x: 44, y: -6, scale: 0.78)),
            ],
            uniformCard: [
                .words(
                    "BILLS",
                    WordPlacement(
                        x: 6, baseline: 50, width: 150, height: 43, hex: "#FFFFFF", opacity: 0.24)),
                .words(
                    "MAFIA",
                    WordPlacement(
                        x: 6, baseline: 100, width: 150, height: 43, hex: "#FFFFFF", opacity: 0.24)),
            ],
            playerCard: [
                .image(.billsTable, ArtPlacement(x: -100, scale: 1.27))
            ],
            spareWords: ["SHOUT"]
        ),
        "dolphins": TeamArt(
            header: [
                .image(.dolphinsPalms, ArtPlacement(y: -46))
            ],
            uniformCard: [
                .words(
                    "FINS",
                    WordPlacement(
                        x: 6, baseline: 50, width: 150, height: 43, hex: "#FFFFFF", opacity: 0.3)),
                .words(
                    "UP",
                    WordPlacement(
                        x: 6, baseline: 100, width: 150, height: 43, hex: "#FF8A3C", opacity: 0.3)),
            ],
            playerCard: [
                .image(.dolphinsPalms, ArtPlacement(x: -100, scale: 1.27))
            ]
        ),
        "patriots": TeamArt(
            header: [
                .image(.patriotsLighthouse, ArtPlacement(y: -22))
            ],
            uniformCard: [
                .image(.patriotsLighthouse, ArtPlacement(x: -150, y: -8, scale: 0.75))
            ],
            playerCard: [
                .image(.patriotsLighthouse, ArtPlacement(x: -105, scale: 1.27))
            ]
        ),
        "jets": TeamArt(
            header: [
                .image(.jetsClimb, ArtPlacement(y: -30))
            ],
            uniformCard: [
                .words(
                    "JETS!",
                    WordPlacement(
                        x: 6, baseline: 50, width: 150, height: 43, hex: "#FFFFFF", opacity: 0.26)),
                .words(
                    "JETS!",
                    WordPlacement(
                        x: 6, baseline: 100, width: 150, height: 43, hex: "#FFFFFF", opacity: 0.26)),
            ],
            playerCard: [
                .image(.jetsClimb, ArtPlacement(x: -190, scale: 1.27))
            ]
        ),
        "ravens": TeamArt(
            header: [
                .image(.ravensFlag, ArtPlacement(y: -30))
            ],
            uniformCard: [
                .image(.ravensFlag, ArtPlacement(y: -18, scale: 0.62))
            ],
            playerCard: [
                .image(.ravensFlag, ArtPlacement(x: -100, scale: 1.27))
            ],
            spareWords: ["RAVENS", "FLOCK"]
        ),
        "bengals": TeamArt(
            header: [
                .image(.bengalsStripes, ArtPlacement(y: -30)),
                .words(
                    "WHO",
                    WordPlacement(
                        x: 76, baseline: 86.4, width: 250, height: 67.12, hex: "#0B0B0B",
                        opacity: 0.9)),
                .words(
                    "DEY",
                    WordPlacement(
                        x: 76, baseline: 162.72, width: 250, height: 67.12, hex: "#0B0B0B",
                        opacity: 0.9)),
                .words(
                    "WHO",
                    WordPlacement(
                        x: 76, baseline: 86.4, width: 250, height: 67.12, hex: "#FB4F14",
                        opacity: 0.32)),
                .words(
                    "DEY",
                    WordPlacement(
                        x: 76, baseline: 162.72, width: 250, height: 67.12, hex: "#FB4F14",
                        opacity: 0.32)),
            ],
            uniformCard: [
                .image(.bengalsStripes, ArtPlacement(y: -8, scale: 0.62)),
                .words(
                    "WHO",
                    WordPlacement(
                        x: 6, baseline: 50, width: 150, height: 43, hex: "#FFFFFF", opacity: 0.42)),
                .words(
                    "DEY",
                    WordPlacement(
                        x: 6, baseline: 100, width: 150, height: 43, hex: "#FFFFFF", opacity: 0.42)),
            ],
            playerCard: [
                .image(.bengalsStripes, ArtPlacement(x: -100, scale: 1.27))
            ]
        ),
        "browns": TeamArt(
            header: [
                .image(.brownsBones)
            ],
            uniformCard: [
                .image(
                    .brownsBone,
                    ArtPlacement(x: -10.4, y: 11.2, scale: 0.38, rotation: -28, opacity: 0.42))
            ],
            playerCard: [
                .image(.brownsBones, ArtPlacement(x: -100, scale: 1.27))
            ],
            spareWords: ["DAWG", "POUND"]
        ),
        "steelers": TeamArt(
            header: [
                .image(.steelersTowel, ArtPlacement(x: 40, y: 6, scale: 0.78)),
                .words(
                    "MYRON COPE'S OFFICIAL",
                    WordPlacement(
                        x: 126.29, baseline: 40.3, width: 137.28, height: 11.7, hex: "#000000",
                        opacity: 0.85, rotation: -7)),
                .words(
                    "THE TERRIBLE",
                    WordPlacement(
                        x: 91.13, baseline: 90.59, width: 219.96, height: 34.32, hex: "#000000",
                        opacity: 0.85, rotation: -7)),
                .words(
                    "TOWEL",
                    WordPlacement(
                        x: 153.18, baseline: 132.2, width: 106.08, height: 34.32, hex: "#000000",
                        opacity: 0.85, rotation: -7)),
                .words(
                    "A PITTSBURGH ORIGINAL",
                    WordPlacement(
                        x: 148.4, baseline: 150.42, width: 120.12, height: 9.36, hex: "#000000",
                        opacity: 0.85, rotation: -7)),
            ],
            uniformCard: [
                .words(
                    "STEELER",
                    WordPlacement(
                        x: 6, baseline: 50, width: 150, height: 43, hex: "#FFB612", opacity: 0.5)),
                .words(
                    "NATION",
                    WordPlacement(
                        x: 6, baseline: 100, width: 150, height: 43, hex: "#FFB612", opacity: 0.5)),
            ],
            playerCard: [
                .image(.steelersTowel, ArtPlacement(x: -100, scale: 1.27))
            ]
        ),
        "texans": TeamArt(
            header: [
                .image(.texansSpace, ArtPlacement(y: -62))
            ],
            uniformCard: [
                .image(.texansStar, ArtPlacement(x: -69.2, y: -23.4, scale: 0.67, opacity: 0.5)),
                .words(
                    "H",
                    WordPlacement(
                        x: 41, baseline: 92, width: 50, height: 82, hex: "#FFFFFF", opacity: 0.3)),
            ],
            playerCard: [
                .image(.texansSpace, ArtPlacement(x: -190, scale: 1.27))
            ],
            spareWords: ["H-TOWN"]
        ),
        "colts": TeamArt(
            header: [
                .image(.coltsCheckers)
            ],
            uniformCard: [
                .image(.coltsHorseshoe, ArtPlacement(x: -70, y: -8, scale: 0.68))
            ],
            playerCard: [
                .image(.coltsHorseshoe, ArtPlacement(x: -100, scale: 1.27))
            ]
        ),
        "jaguars": TeamArt(
            header: [
                .image(.jaguarsPrint)
            ],
            uniformCard: [
                .words(
                    "DUUUVAL",
                    WordPlacement(
                        x: 5, baseline: 84, width: 172, height: 66, hex: "#D7A22A", opacity: 0.5))
            ],
            playerCard: [
                .image(.jaguarsPrint, ArtPlacement(x: -100, scale: 1.27))
            ]
        ),
        "titans": TeamArt(
            header: [
                .image(.titansTristar, ArtPlacement(y: -30))
            ],
            uniformCard: [
                .image(.titansTristar, ArtPlacement(x: -150, y: -34, scale: 0.75))
            ],
            playerCard: [
                .image(.titansTristar, ArtPlacement(x: -195, scale: 1.27))
            ],
            spareWords: ["TITAN UP"]
        ),
        "broncos": TeamArt(
            header: [
                .image(.broncosMountains, ArtPlacement(y: -42))
            ],
            uniformCard: [
                .words(
                    "ORANGE",
                    WordPlacement(
                        x: 6, baseline: 50, width: 150, height: 43, hex: "#FB4F14", opacity: 0.5)),
                .words(
                    "CRUSH",
                    WordPlacement(
                        x: 6, baseline: 100, width: 150, height: 43, hex: "#FB4F14", opacity: 0.5)),
            ],
            playerCard: [
                .image(.broncosMountains, ArtPlacement(x: -100, scale: 1.27))
            ]
        ),
        "chiefs": TeamArt(
            header: [
                .image(.chiefsCrowd, ArtPlacement(y: -55)),
                .words(
                    "SEA OF RED",
                    WordPlacement(
                        x: 16, baseline: 133.92, width: 370, height: 69.39, hex: "#FFFFFF",
                        opacity: 0.42)),
            ],
            uniformCard: [
                .words(
                    "CHIEFS",
                    WordPlacement(
                        x: 6, baseline: 50, width: 150, height: 43, hex: "#FFFFFF", opacity: 0.3)),
                .words(
                    "KINGDOM",
                    WordPlacement(
                        x: 6, baseline: 100, width: 150, height: 43, hex: "#FFB81C", opacity: 0.3)),
            ],
            playerCard: [
                .image(.chiefsCrowd, ArtPlacement(x: -100, scale: 1.27))
            ]
        ),
        "raiders": TeamArt(
            header: [
                .image(.raidersSwords, ArtPlacement(x: 40, y: -14, scale: 0.8)),
                .words(
                    "RAIDER NATION",
                    WordPlacement(
                        x: 15, baseline: 146.88, width: 372, height: 50.05, hex: "#C4CACE",
                        opacity: 0.4)),
            ],
            uniformCard: [
                .image(.raidersSuits, ArtPlacement(x: -10, y: -10, scale: 0.95))
            ],
            playerCard: [
                .image(.raidersSwords, ArtPlacement(x: -100, scale: 1.27))
            ]
        ),
        "chargers": TeamArt(
            header: [
                .image(.chargersLightning, ArtPlacement(y: -30, opacity: 0.85)),
                .words(
                    "BOLT UP",
                    WordPlacement(
                        x: 21, baseline: 133.92, width: 360, height: 78.49, hex: "#FFFFFF",
                        opacity: 0.24)),
            ],
            uniformCard: [
                .words(
                    "BO",
                    WordPlacement(
                        x: 6, baseline: 50, width: 68, height: 43, hex: "#FFFFFF", opacity: 0.3)),
                .image(.chargersBolt, ArtPlacement(x: 11.6, y: -15.2, scale: 0.4, opacity: 0.85)),
                .words(
                    "T",
                    WordPlacement(
                        x: 112, baseline: 50, width: 36, height: 43, hex: "#FFFFFF", opacity: 0.3)),
                .words(
                    "UP",
                    WordPlacement(
                        x: 6, baseline: 100, width: 84, height: 43, hex: "#FFFFFF", opacity: 0.3)),
            ],
            playerCard: [
                .image(.chargersLightning, ArtPlacement(x: -100, scale: 1.27))
            ]
        ),
        "cowboys": TeamArt(
            header: [
                .image(.cowboysStar, ArtPlacement(y: -60))
            ],
            uniformCard: [
                .image(.cowboysStar, ArtPlacement(x: -93, y: -14, scale: 0.49))
            ],
            playerCard: [
                .image(.cowboysStar, ArtPlacement(x: -255, scale: 1.27))
            ]
        ),
        "giants": TeamArt(
            header: [
                .image(.giantsSkyline, ArtPlacement(y: -45)),
                .words(
                    "BIG BLUE",
                    WordPlacement(
                        x: 18, baseline: 126.72, width: 366, height: 71.67, hex: "#7FA2FF",
                        opacity: 0.3)),
            ],
            uniformCard: [
                .words(
                    "G-MEN",
                    WordPlacement(
                        x: 5, baseline: 84, width: 170, height: 66, hex: "#7FA2FF", opacity: 0.42))
            ],
            playerCard: [
                .image(.giantsSkyline, ArtPlacement(x: -100, scale: 1.27))
            ]
        ),
        "eagles": TeamArt(
            header: [
                .image(.eaglesWing, ArtPlacement(x: 40, scale: 0.85, opacity: 0.57)),
                .words(
                    "FLY EAGLES FLY",
                    WordPlacement(
                        x: 14, baseline: 144, width: 374, height: 39.82, hex: "#FFFFFF",
                        opacity: 0.34)),
            ],
            uniformCard: [
                .image(.eaglesWing, ArtPlacement(x: -13.9, y: 8, scale: 0.46, opacity: 0.75))
            ],
            playerCard: [
                .image(.eaglesWing, ArtPlacement(x: -100, scale: 1.27, opacity: 0.7))
            ]
        ),
        "commanders": TeamArt(
            header: [
                .image(.commandersFlag, ArtPlacement(y: -20))
            ],
            uniformCard: [
                .image(.commandersSnout, ArtPlacement(x: -38.6, y: -14, scale: 0.56, opacity: 0.62))
            ],
            playerCard: [
                .image(.commandersFlag, ArtPlacement(x: -100, scale: 1.27))
            ]
        ),
        "bears": TeamArt(
            header: [
                .words(
                    "MONSTERS",
                    WordPlacement(
                        x: 16, baseline: 56.16, width: 370, height: 43.23, hex: "#C83803",
                        opacity: 0.42)),
                .words(
                    "OF THE",
                    WordPlacement(
                        x: 106, baseline: 109.44, width: 190, height: 35.27, hex: "#FFFFFF",
                        opacity: 0.3)),
                .words(
                    "MIDWAY",
                    WordPlacement(
                        x: 16, baseline: 167.04, width: 370, height: 43.23, hex: "#C83803",
                        opacity: 0.42)),
            ],
            uniformCard: [
                .image(.bearsFlag, ArtPlacement(y: -46, scale: 0.66))
            ],
            playerCard: [
                .image(.bearsFlag, ArtPlacement(x: -100, scale: 1.27))
            ],
            spareWords: ["BEAR DOWN", "DA BEARS"]
        ),
        "lions": TeamArt(
            header: [
                .image(.lionsTread, ArtPlacement(y: -20))
            ],
            uniformCard: [
                .image(.lionsTread, ArtPlacement(x: -60, y: -30, scale: 0.62, opacity: 0.7)),
                .words(
                    "GRIT",
                    WordPlacement(
                        x: 6, baseline: 88, width: 164, height: 73, hex: "#FFFFFF", opacity: 0.28)),
            ],
            playerCard: [
                .image(.lionsTread, ArtPlacement(x: -190, scale: 1.27))
            ]
        ),
        "packers": TeamArt(
            header: [
                .image(.packersCheese, ArtPlacement(x: 44, y: -4, scale: 0.78, opacity: 0.8)),
                .words(
                    "GO",
                    WordPlacement(
                        x: 145, baseline: 57.6, width: 112, height: 42.09, hex: "#0F2019",
                        opacity: 0.8)),
                .words(
                    "PACK",
                    WordPlacement(
                        x: 56, baseline: 110.88, width: 290, height: 42.09, hex: "#0F2019",
                        opacity: 0.8)),
                .words(
                    "GO",
                    WordPlacement(
                        x: 145, baseline: 164.16, width: 112, height: 42.09, hex: "#0F2019",
                        opacity: 0.8)),
            ],
            uniformCard: [
                .image(.packersCheese, ArtPlacement(x: -24, y: -26, scale: 0.62))
            ],
            playerCard: [
                .image(.packersCheese, ArtPlacement(x: -100, scale: 1.27))
            ],
            spareWords: ["TITLETOWN"]
        ),
        "vikings": TeamArt(
            header: [
                .image(.vikingsLongship, ArtPlacement(x: 52, y: 2, scale: 0.74)),
                .words(
                    "SKOL",
                    WordPlacement(
                        x: 103, baseline: 128.88, width: 196, height: 52.33, hex: "#000000",
                        opacity: 1)),
                .words(
                    "SKOL",
                    WordPlacement(
                        x: 103, baseline: 126.72, width: 196, height: 52.33, hex: "#B98A1E",
                        opacity: 1)),
            ],
            uniformCard: [
                .words(
                    "SKOL",
                    WordPlacement(
                        x: 6, baseline: 50, width: 150, height: 43, hex: "#FFFFFF", opacity: 0.26)),
                .words(
                    "SKOL",
                    WordPlacement(
                        x: 6, baseline: 100, width: 150, height: 43, hex: "#FFC62F", opacity: 0.26)),
            ],
            playerCard: [
                .image(.vikingsLongship, ArtPlacement(x: -100, scale: 1.27))
            ]
        ),
        "falcons": TeamArt(
            header: [
                .image(.falconsFalcon, ArtPlacement(x: 175.5, y: 22.6, scale: 0.52, opacity: 0.5)),
                .words(
                    "RISE",
                    WordPlacement(
                        x: 16, baseline: 80.64, width: 200, height: 55.74, hex: "#FFFFFF",
                        opacity: 0.34)),
                .words(
                    "UP",
                    WordPlacement(
                        x: 51, baseline: 152.64, width: 130, height: 55.74, hex: "#FFFFFF",
                        opacity: 0.34)),
            ],
            uniformCard: [
                .words(
                    "DIRTY",
                    WordPlacement(
                        x: 6, baseline: 50, width: 150, height: 43, hex: "#FFFFFF", opacity: 0.3)),
                .words(
                    "BIRDS",
                    WordPlacement(
                        x: 6, baseline: 100, width: 150, height: 43, hex: "#000000", opacity: 0.3)),
            ],
            playerCard: [
                .image(.falconsFalcon, ArtPlacement(x: -100, scale: 1.27, opacity: 0.5))
            ]
        ),
        "panthers": TeamArt(
            header: [
                .words(
                    "KEEP POUNDING",
                    WordPlacement(
                        x: -40, baseline: 24.48, width: 248, height: 23.76, hex: "#FFFFFF",
                        opacity: 0.09, outline: 1.2)),
                .words(
                    "KEEP POUNDING",
                    WordPlacement(
                        x: 222, baseline: 24.48, width: 248, height: 23.76, hex: "#FFFFFF",
                        opacity: 0.09, outline: 1.2)),
                .words(
                    "KEEP POUNDING",
                    WordPlacement(
                        x: -110, baseline: 61.92, width: 248, height: 23.76, hex: "#FFFFFF",
                        opacity: 0.14)),
                .words(
                    "KEEP POUNDING",
                    WordPlacement(
                        x: 152, baseline: 61.92, width: 248, height: 23.76, hex: "#FFFFFF",
                        opacity: 0.14)),
                .words(
                    "KEEP POUNDING",
                    WordPlacement(
                        x: -40, baseline: 99.36, width: 248, height: 23.76, hex: "#FFFFFF",
                        opacity: 0.09, outline: 1.2)),
                .words(
                    "KEEP POUNDING",
                    WordPlacement(
                        x: 222, baseline: 99.36, width: 248, height: 23.76, hex: "#FFFFFF",
                        opacity: 0.09, outline: 1.2)),
                .words(
                    "KEEP POUNDING",
                    WordPlacement(
                        x: -110, baseline: 136.8, width: 248, height: 23.76, hex: "#FFFFFF",
                        opacity: 0.14)),
                .words(
                    "KEEP POUNDING",
                    WordPlacement(
                        x: 152, baseline: 136.8, width: 248, height: 23.76, hex: "#FFFFFF",
                        opacity: 0.14)),
                .words(
                    "KEEP POUNDING",
                    WordPlacement(
                        x: -40, baseline: 174.24, width: 248, height: 23.76, hex: "#FFFFFF",
                        opacity: 0.09, outline: 1.2)),
                .words(
                    "KEEP POUNDING",
                    WordPlacement(
                        x: 222, baseline: 174.24, width: 248, height: 23.76, hex: "#FFFFFF",
                        opacity: 0.09, outline: 1.2)),
                .image(.panthersClaws, ArtPlacement(y: -20)),
            ],
            uniformCard: [
                .words(
                    "KEEP",
                    WordPlacement(
                        x: 6, baseline: 50, width: 150, height: 43, hex: "#FFFFFF", opacity: 0.26)),
                .words(
                    "POUNDING",
                    WordPlacement(
                        x: 6, baseline: 100, width: 150, height: 43, hex: "#0085CA", opacity: 0.26)),
            ],
            playerCard: [
                .image(.panthersClaws, ArtPlacement(x: -190, scale: 1.27))
            ]
        ),
        "saints": TeamArt(
            header: [
                .image(.saintsFleurs)
            ],
            uniformCard: [
                .image(.saintsFleur, ArtPlacement(x: 4, y: -22, scale: 0.78, opacity: 0.42))
            ],
            playerCard: [
                .image(.saintsFleurs, ArtPlacement(x: -100, scale: 1.27))
            ]
        ),
        "buccaneers": TeamArt(
            header: [
                .image(.buccaneersFlag, ArtPlacement(x: 13, y: 4, opacity: 0.6))
            ],
            uniformCard: [
                .image(.buccaneersPirate, ArtPlacement(x: -42, y: 1.6, scale: 0.44, opacity: 0.75))
            ],
            playerCard: [
                .image(.buccaneersFlag, ArtPlacement(x: -100, scale: 1.27, opacity: 0.6))
            ]
        ),
        "cardinals": TeamArt(
            header: [
                .words(
                    "BIRD",
                    WordPlacement(
                        x: 30, baseline: 86.4, width: 342, height: 84.96, hex: "#FFFFFF",
                        opacity: 0.2, rotation: -4)),
                .words(
                    "GANG",
                    WordPlacement(
                        x: 36, baseline: 175.68, width: 338, height: 84.96, hex: "#FFB612",
                        opacity: 0.2, rotation: -4)),
                .words(
                    "BIRD",
                    WordPlacement(
                        x: 36, baseline: 90.72, width: 342, height: 84.96, hex: "#000000",
                        opacity: 0.16, rotation: -4, outline: 2)),
                .words(
                    "GANG",
                    WordPlacement(
                        x: 42, baseline: 180, width: 338, height: 84.96, hex: "#000000",
                        opacity: 0.16, rotation: -4, outline: 2)),
            ],
            uniformCard: [
                .words(
                    "BIRD",
                    WordPlacement(
                        x: 6, baseline: 50, width: 150, height: 43, hex: "#FFFFFF", opacity: 0.3)),
                .words(
                    "GANG",
                    WordPlacement(
                        x: 6, baseline: 100, width: 150, height: 43, hex: "#FFB612", opacity: 0.3)),
            ],
            playerCard: [
                .words(
                    "BIRD",
                    WordPlacement(
                        x: 5, baseline: 150, width: 300, height: 130, hex: "#FFFFFF", opacity: 0.2)),
                .words(
                    "GANG",
                    WordPlacement(
                        x: 5, baseline: 292, width: 300, height: 130, hex: "#FFB612", opacity: 0.2)),
            ],
            spareWords: ["RED SEA RISE UP"]
        ),
        "rams": TeamArt(
            header: [
                .image(.ramsHorns, ArtPlacement(x: 30, y: -24, scale: 0.85)),
                .words(
                    "RAMS",
                    WordPlacement(
                        x: 103, baseline: 80.64, width: 196, height: 44.37, hex: "#FFD100",
                        opacity: 0.42)),
                .words(
                    "HOUSE",
                    WordPlacement(
                        x: 103, baseline: 136.8, width: 196, height: 44.37, hex: "#FFD100",
                        opacity: 0.42)),
            ],
            uniformCard: [
                .image(.ramsHorns, ArtPlacement(x: -128, y: -52, scale: 0.72))
            ],
            playerCard: [
                .image(.ramsHorns, ArtPlacement(x: -100, scale: 1.27))
            ]
        ),
        "49ers": TeamArt(
            header: [
                .image(.ninersPickaxe, ArtPlacement(x: 50, scale: 0.85)),
                .words(
                    "FAITHFUL",
                    WordPlacement(
                        x: 12, baseline: 141.12, width: 378, height: 85.32, hex: "#B3995D",
                        opacity: 0.5)),
            ],
            uniformCard: [
                .image(.ninersPickaxes, ArtPlacement(x: -72, y: -20, scale: 0.68))
            ],
            playerCard: [
                .image(.ninersPickaxes, ArtPlacement(x: -100, scale: 1.27))
            ]
        ),
        "seahawks": TeamArt(
            header: [
                .image(.seahawksTwelves)
            ],
            uniformCard: [
                .image(.seahawksTwelves, ArtPlacement(scale: 0.72))
            ],
            playerCard: [
                .image(.seahawksTwelves, ArtPlacement(x: -100, scale: 1.27))
            ]
        ),
    ]
}
