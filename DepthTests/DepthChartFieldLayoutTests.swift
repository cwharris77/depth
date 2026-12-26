import CoreGraphics
import Foundation
import Testing
@testable import Depth

// Geometry regression tests for /. They assert the field's durable
// legibility guarantees — uniform readable dots, collision clearance, receiver separation,
// and honest on/off-line depth — without pinning the tuning constants to duplicate literals.
struct DepthChartFieldLayoutTests {
    // The field on a typical iPhone: screen width minus horizontal padding, height set
    // by `frame(maxHeight: .infinity)` in TeamDetailView (it flexes to the remaining
    // space below the page chrome, above the tab bar).
    private let iphoneField = CGSize(width: 370, height: 650)

    private func slot(_ key: String, _ x: Double, _ y: Double) -> RenderSlot {
        RenderSlot(key: key, x: x, y: y, label: key, player: nil, onLine: nil)
    }

    /// Asserts no two dots anywhere on the field are closer than `dotSize + gap` —
    /// stronger than the same-row guarantee and exactly "dots never touch".
    private func assertNoTouching(
        _ slots: [RenderSlot], layout: DepthChartFieldLayout,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        for (i, a) in slots.enumerated() {
            for b in slots.dropFirst(i + 1) {
                let pa = renderedPoint(for: a, layout: layout)
                let pb = renderedPoint(for: b, layout: layout)
                let distance = hypot(pa.x - pb.x, pa.y - pb.y)
                #expect(
                    distance + 0.001 >= layout.dotSize + DepthChartFieldLayout.gap,
                    "\(a.key) and \(b.key) are too close: \(distance)pt",
                    sourceLocation: sourceLocation)
            }
        }
    }

    private func renderedPoint(for slot: RenderSlot, layout: DepthChartFieldLayout) -> CGPoint {
        let point = layout.positions[slot.key] ?? .zero
        return CGPoint(
            x: point.x,
            y: point.y
                + DepthChartFieldLayout.lineOffset(
                    y: slot.y, onLine: slot.onLine, dotSize: layout.dotSize
                )
        )
    }

    /// Asserts no off-line slot ever renders on the wrong side of the on-line row — the
    /// LOS-crossing shape `resolvingLabelOverlaps` shipped once: an unclamped vertical push
    /// chained through a column of slots stacked at the same x (a 3-3-5's nickel back,
    /// middle linebacker, and nose tackle all sit at x=50) compounded across iterations far
    /// enough to render a linebacker past the defensive line, on the offense's side of the
    /// line of scrimmage. The geometry suite must assert both non-overlap and the correct side
    /// of the line.
    private func assertNoLineCrossing(
        _ slots: [RenderSlot], layout: DepthChartFieldLayout,
        context: String = "",
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        guard
            let lineY = slots.first(where: { $0.onLine == true })
                .map({ renderedPoint(for: $0, layout: layout).y })
        else { return }
        for slot in slots where slot.onLine != true {
            let y = renderedPoint(for: slot, layout: layout).y
            #expect(
                y < lineY,
                "\(context.isEmpty ? "" : "[\(context)] ")\(slot.key) rendered at y=\(y), past the on-line row at y=\(lineY)",
                sourceLocation: sourceLocation
            )
        }
    }

    @Test("no defensive slot ever renders past the line of scrimmage")
    func noDefensiveSlotCrossesTheLine() {
        let sizes = [
            CGSize(width: 370, height: 650), CGSize(width: 370, height: 470),
            CGSize(width: 402, height: 580), CGSize(width: 402, height: 420),
        ]
        for code in ["3-4-4", "4-3-4", "2-4-5", "1-4-6", "4-2-5", "4-1-6", "4-0-7", "3-3-5"] {
            for size in sizes {
                let formation = buildRealDefenseFormation(code)
                let slots = formation.map {
                    RenderSlot(
                        key: $0.id, x: $0.x, y: $0.y, label: $0.label, player: nil,
                        onLine: $0.onLine)
                }
                for goal in [nil, 10] {
                    let layout = DepthChartFieldLayout.compute(
                        slots: slots, fieldSize: size, goalYardsBehind: goal)
                    assertNoLineCrossing(
                        slots, layout: layout,
                        context: "\(code) at \(size.width)x\(size.height), goal \(goal ?? 0)")
                }
            }
        }
    }

    @Test("a defense with a goal line behind it keeps the end zone in frame and its dots apart")
    func defenseWithAGoalLineFitsTheCard() {
        for code in ["3-4-4", "4-3-4", "2-4-5", "1-4-6", "4-2-5", "4-1-6", "4-0-7", "3-3-5"] {
            for size in [CGSize(width: 402, height: 580), CGSize(width: 370, height: 470)] {
                let slots = buildRealDefenseFormation(code).map {
                    RenderSlot(
                        key: $0.id, x: $0.x, y: $0.y, label: $0.label, player: nil,
                        onLine: $0.onLine)
                }
                let layout = DepthChartFieldLayout.compute(
                    slots: slots, fieldSize: size, zoomToUnit: true, goalYardsBehind: 10)
                let context = "\(code) at \(size.width)x\(size.height)"
                let goal = layout.yardScale.screenY(
                    charted: FieldYardScale.charted(yardsFromLine: 10))
                #expect(
                    abs(size.height - goal - DepthChartFieldLayout.endZoneHeight) < 0.5,
                    "\(context): goal line at \(goal)")
                #expect(layout.positions.values.allSatisfy { $0.y >= layout.dotSize / 2 })
                assertNoTouching(slots, layout: layout)
            }
        }
    }

    /// Every real per-team offensive alignment (`buildRealFormation`'s alignment ×
    /// personnel space) across a spread of plausible field sizes never lets a tag reach a
    /// neighboring dot. Regression coverage for the shotgun QB/RB case and, more
    /// importantly, for the overlap algorithm: a narrow QB/RB case can pass while an
    /// under-center running back is displaced from the QB directly behind it, so this sweep
    /// covers every real alignment.
    @Test("no real offensive alignment ever lets a tag reach a neighboring dot")
    func noOffensiveAlignmentEverLabelOverlaps() {
        let sizes = [
            CGSize(width: 370, height: 650), CGSize(width: 370, height: 470),
            CGSize(width: 402, height: 580), CGSize(width: 402, height: 420),
        ]
        for alignment in ["UNDER CENTER", "SHOTGUN", "PISTOL"] {
            for code in ["10", "11", "12", "20", "21", "01", "02", "22"] {
                for size in sizes {
                    let formation = buildRealFormation(alignment: alignment, code: code)
                    let slots = formation.map {
                        RenderSlot(
                            key: $0.id, x: $0.x, y: $0.y, label: $0.label, player: nil,
                            onLine: $0.onLine)
                    }
                    let layout = DepthChartFieldLayout.compute(slots: slots, fieldSize: size)
                    assertNoLabelOverlap(
                        slots, layout: layout,
                        context: "\(alignment) \(code) at \(size.width)x\(size.height)"
                    )
                }
            }
        }
    }

    @Test(arguments: ["12", "13", "22", "23"], [400.0, 500.0, 650.0])
    func compactTightEndHeavyFormationsKeepDotsAndTagsClear(code: String, height: Double) {
        for alignment in ["UNDER CENTER", "SHOTGUN", "PISTOL"] {
            let slots = buildRealFormation(alignment: alignment, code: code).map {
                RenderSlot(
                    key: $0.id, x: $0.x, y: $0.y, label: $0.label,
                    player: nil, onLine: $0.onLine)
            }
            let layout = DepthChartFieldLayout.compute(
                slots: slots, fieldSize: CGSize(width: 370, height: height),
                fillWidth: true, zoomToUnit: false)
            assertNoTouching(slots, layout: layout)
            assertNoLabelOverlap(
                slots, layout: layout,
                context: "\(alignment) \(code) at height \(height)")
        }
    }

    @Test("phone layouts use one readable dot size across units")
    func offenseDotsNeverTouch() {
        let offense = offenseFormation.map {
            RenderSlot(
                key: $0.id, x: $0.x, y: $0.y, label: $0.label, player: nil, onLine: $0.onLine)
        }
        let defense = baseDefense.map {
            RenderSlot(
                key: $0.id, x: $0.x, y: $0.y, label: $0.label, player: nil, onLine: $0.onLine)
        }
        let special = [
            slot("st-kr", 30, 18), slot("st-pr", 70, 18), slot("st-ls", 50, 68),
            slot("st-k", 38, 80), slot("st-p", 62, 80),
        ]
        let layouts = [offense, defense, special].map {
            DepthChartFieldLayout.compute(slots: $0, fieldSize: iphoneField)
        }

        #expect(
            Set(layouts.map(\.dotSize)).count == 1, "every unit should use one uniform dot size")
        #expect(layouts.allSatisfy { $0.dotSize >= DepthChartFieldLayout.minDotSize })
        assertNoTouching(offense, layout: layouts[0])
        assertNoTouching(defense, layout: layouts[1])
        assertNoTouching(special, layout: layouts[2])
    }

    @Test("base defense dots never touch and cap at the max size")
    func defenseDotsCapAtMax() {
        let slots = baseDefense.map {
            RenderSlot(
                key: $0.id, x: $0.x, y: $0.y, label: $0.label, player: nil, onLine: $0.onLine)
        }
        let layout = DepthChartFieldLayout.compute(slots: slots, fieldSize: iphoneField)

        // The LB row (16% apart) is the tightest pair: 16% of 370 = 59.2 → clamped to 36.
        #expect(layout.dotSize == DepthChartFieldLayout.maxDotSize)
        assertNoTouching(slots, layout: layout)
    }

    @Test("special teams dots never touch and cap at the max size")
    func specialTeamsDotsCapAtMax() {
        // Real special-teams layout shared by every team (backend/lib/teams/_build.ts).
        let slots = [
            slot("st-kr", 30, 18), slot("st-pr", 70, 18), slot("st-ls", 50, 68),
            slot("st-k", 38, 80), slot("st-p", 62, 80),
        ]
        let layout = DepthChartFieldLayout.compute(slots: slots, fieldSize: iphoneField)

        // K/P at y=80 are 24% apart → 88.8pt, clamped to 36.
        #expect(layout.dotSize == DepthChartFieldLayout.maxDotSize)
        assertNoTouching(slots, layout: layout)
    }

    @Test("a tight offense preserves receiver clearance and line depth")
    func tightRowIsReSpread() {
        let size = CGSize(width: 300, height: 650)
        // Both off-line receivers are charted in the same tight row as the five-man
        // interior. This is the exact shape that must split into receiver strips rather
        // than flattening all seven slots into one evenly spaced wall.
        let slots = [
            RenderSlot(key: "wr-left", x: 24, y: 54, label: "WR", player: nil, onLine: false),
            RenderSlot(key: "lt", x: 34, y: 51, label: "LT", player: nil, onLine: true),
            RenderSlot(key: "lg", x: 42, y: 51, label: "LG", player: nil, onLine: true),
            RenderSlot(key: "c", x: 50, y: 51, label: "C", player: nil, onLine: true),
            RenderSlot(key: "rg", x: 58, y: 51, label: "RG", player: nil, onLine: true),
            RenderSlot(key: "rt", x: 66, y: 51, label: "RT", player: nil, onLine: true),
            RenderSlot(key: "wr-right", x: 76, y: 54, label: "WR", player: nil, onLine: false),
        ]
        let layout = DepthChartFieldLayout.compute(slots: slots, fieldSize: size)

        assertNoTouching(slots, layout: layout)

        let onLine = slots.filter { $0.onLine == true }
        let lineYs = onLine.map { renderedPoint(for: $0, layout: layout).y }
        #expect(
            lineYs.allSatisfy { abs($0 - lineYs[0]) < 0.001 },
            "on-line slots should render on one row")

        let offLine = slots.filter { $0.onLine != true }
        for slot in offLine {
            let y = renderedPoint(for: slot, layout: layout).y
            #expect(
                lineYs.allSatisfy { abs(y - $0) >= layout.dotSize / 2 },
                "\(slot.key) should remain visibly off the line"
            )
        }

        let interior = onLine.filter { $0.label != "WR" }
        for receiver in slots.filter({ $0.label == "WR" && $0.onLine != true }) {
            let receiverX = renderedPoint(for: receiver, layout: layout).x
            guard
                let nearest = interior.min(by: {
                    abs(renderedPoint(for: $0, layout: layout).x - receiverX)
                        < abs(renderedPoint(for: $1, layout: layout).x - receiverX)
                })
            else { continue }
            let interiorX = renderedPoint(for: nearest, layout: layout).x
            #expect(
                abs(receiverX - interiorX) - layout.dotSize
                    >= DepthChartFieldLayout.receiverClearance,
                "\(receiver.key) should keep a real gap from \(nearest.key)"
            )
        }
    }

    /// Asserts no slot's unconditional position-tag block (drawn below every dot
    /// regardless of crowding) intersects another slot's dot — the "LB tag over
    /// DL dot" shape and its offense analog, a shotgun QB's tag over the RB behind it.
    private func assertNoLabelOverlap(
        _ slots: [RenderSlot], layout: DepthChartFieldLayout,
        context: String = "",
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        for a in slots {
            let pa = renderedPoint(for: a, layout: layout)
            let tagZone = CGRect(
                x: pa.x - DepthChartFieldLayout.nameMinWidth / 2,
                y: pa.y + layout.dotSize / 2 + DepthChartFieldLayout.labelTopGap,
                width: DepthChartFieldLayout.nameMinWidth,
                height: DepthChartFieldLayout.labelBlockHeight
            )
            for b in slots where b.key != a.key {
                let pb = renderedPoint(for: b, layout: layout)
                let dotRect = CGRect(
                    x: pb.x - layout.dotSize / 2, y: pb.y - layout.dotSize / 2,
                    width: layout.dotSize, height: layout.dotSize
                )
                #expect(
                    !tagZone.intersects(dotRect),
                    "\(context.isEmpty ? "" : "[\(context)] ")\(a.key)'s position tag overlaps \(b.key)'s dot",
                    sourceLocation: sourceLocation
                )
            }
        }
    }

    @Test("shotgun QB's position tag never overlaps the RB dot behind it")
    func shotgunQbTagClearsRbDot() {
        for code in ["10", "11", "20", "21"] {
            let formation = buildRealFormation(alignment: "SHOTGUN", code: code)
            let slots = formation.map {
                RenderSlot(
                    key: $0.id, x: $0.x, y: $0.y, label: $0.label, player: nil, onLine: $0.onLine)
            }
            let layout = DepthChartFieldLayout.compute(slots: slots, fieldSize: iphoneField)
            assertNoTouching(slots, layout: layout)
            assertNoLabelOverlap(slots, layout: layout)
        }
    }

    @Test("a 4-3 front's edge linebacker tag never overlaps the DL dot behind it (DEP-427)")
    func baseFourThreeLbTagClearsDlDot() {
        // The Jets' base 4-3 from dl=4 spreads x 24...76, lb=3 spreads x
        // 26...74 — the outer LB slots land almost directly above the edge DL slots.
        let formation = buildRealDefenseFormation("4-3-4")
        let slots = formation.map {
            RenderSlot(
                key: $0.id, x: $0.x, y: $0.y, label: $0.label, player: nil, onLine: $0.onLine)
        }
        // The shorter height forces the same crowded layout as a narrow phone.
        let size = CGSize(width: 370, height: 470)
        let layout = DepthChartFieldLayout.compute(slots: slots, fieldSize: size)
        assertNoTouching(slots, layout: layout)
        assertNoLabelOverlap(slots, layout: layout)
    }

    @Test("dot size stays in the safe range across plausible field widths")
    func dotSizeStaysInRange() {
        for width in stride(from: 300.0, through: 430.0, by: 10.0) {
            let size = CGSize(width: width, height: 650)
            let slots = offenseFormation.map {
                RenderSlot(
                    key: $0.id, x: $0.x, y: $0.y, label: $0.label, player: nil, onLine: $0.onLine)
            }
            let layout = DepthChartFieldLayout.compute(slots: slots, fieldSize: size)
            #expect(layout.dotSize >= DepthChartFieldLayout.minDotSize)
            #expect(layout.dotSize <= DepthChartFieldLayout.maxDotSize)
            assertNoTouching(slots, layout: layout)
        }
    }

    @Test("offense with fillWidth reaches the field edges (DEP-244)")
    func offenseFillWidthReachesEdges() {
        let slots = offenseFormation.map {
            RenderSlot(
                key: $0.id, x: $0.x, y: $0.y, label: $0.label, player: nil, onLine: $0.onLine)
        }
        let plain = DepthChartFieldLayout.compute(slots: slots, fieldSize: iphoneField)
        let filled = DepthChartFieldLayout.compute(
            slots: slots, fieldSize: iphoneField, fillWidth: true, zoomToUnit: false)

        // The outermost WRs (flanker off-wr-1 at x=10, split end off-wr-0 at x=88) are
        // pinned to the field edges — the offense takes the full width.
        let leftWR = filled.positions["off-wr-1"]?.x ?? .zero
        let rightWR = filled.positions["off-wr-0"]?.x ?? .zero
        #expect(leftWR < 40, "leftmost WR should be pinned to the left edge, got \(leftWR)")
        #expect(
            rightWR > iphoneField.width - 40,
            "rightmost WR should be pinned to the right edge, got \(rightWR)")

        // The line keeps its real (clustered) spacing — the center is unchanged and the
        // dots stay as large as that spacing allows (same as plain, since the line isn't
        // re-spread at this width).
        let centerFilled = filled.positions["off-c-0"]?.x ?? .zero
        let centerPlain = plain.positions["off-c-0"]?.x ?? .zero
        #expect(
            abs(centerFilled - centerPlain) < 2,
            "the offensive line should keep its original spacing")
        #expect(
            filled.dotSize == plain.dotSize, "dots stay as large as the real line spacing allows")

        // The no-touch guarantee still holds.
        assertNoTouching(slots, layout: filled)

        // Omitting fillWidth remains equivalent to the explicit default.
        let `default` = DepthChartFieldLayout.compute(slots: slots, fieldSize: iphoneField)
        #expect(`default` == plain)
    }

    @Test("real Shotgun 11 fills the field width too (DEP-244, Raiders case)")
    func realShotgun11FillsWidth() {
        let formation = buildRealFormation(alignment: "SHOTGUN", code: "11")
        let slots = formation.map {
            RenderSlot(
                key: $0.id, x: $0.x, y: $0.y, label: $0.label, player: nil, onLine: $0.onLine)
        }
        let filled = DepthChartFieldLayout.compute(
            slots: slots, fieldSize: iphoneField, fillWidth: true, zoomToUnit: false)

        // The split end (off-wr-0, left) and flanker (off-wr-1, right) reach the field
        // edges — the tight on-line row (TE 5% from RT) must not be re-spread around its
        // centroid and pull the split end back in.
        let leftWR = filled.positions["off-wr-0"]?.x ?? .zero
        let rightWR = filled.positions["off-wr-1"]?.x ?? .zero
        #expect(leftWR < 40, "split end should be near the left edge, got \(leftWR)")
        #expect(
            rightWR > iphoneField.width - 40,
            "flanker should be near the right edge, got \(rightWR)")

        // Dots stay as large as the real (clustered) line spacing allows — within the
        // safe range, not the max: the RT/TE gap is tight, so offense stays at the floor.
        #expect(filled.dotSize >= DepthChartFieldLayout.minDotSize)
        #expect(filled.dotSize <= DepthChartFieldLayout.maxDotSize)

        assertNoTouching(slots, layout: filled)
    }

    @Test("generic offense places the left X on the line and slot close behind")
    func genericSlotReceiverMovesCloserToLine() throws {
        // Past seasons have no formation rows and fall back to offenseFormation.
        // Keep seven on the line by moving the right flanker off it.
        let realOffLine = buildRealFormation(alignment: "SHOTGUN", code: "11")
            .filter { $0.label == "WR" && !$0.onLine }
        let deepestReal = try #require(realOffLine.map(\.y).max())
        let left = try #require(offenseFormation.first { $0.id == "off-wr-1" })
        let slot = try #require(offenseFormation.first { $0.id == "off-wr-2" })
        let right = try #require(offenseFormation.first { $0.id == "off-wr-0" })
        #expect(left.x == 12 && left.y == 51 && left.onLine)
        #expect(right.x == 88 && right.y == 54 && !right.onLine)
        #expect(slot.y <= deepestReal + 1, "slot receiver at y=\(slot.y) is too deep")
        #expect(offenseFormation.filter(\.onLine).count == 7)
    }

    @Test("empty input yields a safe default layout")
    func emptyInputDefaults() {
        let layout = DepthChartFieldLayout.compute(slots: [], fieldSize: iphoneField)
        #expect(layout.dotSize == DepthChartFieldLayout.maxDotSize)
        #expect(layout.positions.isEmpty)
    }

    @Test("name labels follow web's LABEL_VISIBILITY breakpoints per unit (DEP-250)")
    func nameLabelVisibility() {
        // Special teams (~5 dots spread the full field) never collide — names always
        // on, even at narrow widths.
        #expect(DepthChartFieldLayout.showsNames(unit: .special, fieldWidth: 320))
        #expect(DepthChartFieldLayout.showsNames(unit: .special, fieldWidth: 1000))

        // Defense mid: off on a portrait phone, on once the field passes ~520pt
        // (landscape phones, iPads).
        #expect(!DepthChartFieldLayout.showsNames(unit: .defense, fieldWidth: 370))
        #expect(!DepthChartFieldLayout.showsNames(unit: .defense, fieldWidth: 519))
        #expect(DepthChartFieldLayout.showsNames(unit: .defense, fieldWidth: 520))
        #expect(DepthChartFieldLayout.showsNames(unit: .defense, fieldWidth: 600))

        // Offense packs tightest (OL shoulder-to-shoulder) — the highest threshold:
        // still off where defense is on, on once the field passes ~720pt (iPad widths).
        #expect(!DepthChartFieldLayout.showsNames(unit: .offense, fieldWidth: 719))
        #expect(DepthChartFieldLayout.showsNames(unit: .offense, fieldWidth: 720))
        #expect(DepthChartFieldLayout.showsNames(unit: .offense, fieldWidth: 800))
    }
}

// A callout's leader line must not run straight
// across two other dots and through their position tags. The placement search only ever
// checked where the name TAG landed — nothing looked at the line that had to reach it, so
// a tag in genuinely free grass could still be wired up through the middle of the
// formation. These assert the line's route, not just the tag's spot.
struct LeaderLineRoutingTests {
    /// An iPhone SE — the narrowest supported device — with the chart squeezed short.
    ///
    /// At a taller device height the extra room means every name in this nickel front fits
    /// inline and the layout emits *zero* callouts, so the leader-line assertions below
    /// would pass vacuously and stop covering the routing logic entirely. Callouts are
    /// driven by horizontal crowding, which the yard scale doesn't affect, so a narrower
    /// card still produces them: measured on this fixture, 340pt wide yields several
    /// callouts at any height, while 367pt needs a short card to force even one.
    private let phoneField = CGSize(width: 340, height: 300)

    /// A nickel front with five defensive backs, a three-man line, and realistic name lengths.
    /// Name width is what decides whether a name goes inline
    /// or to a callout, so a fixture with one repeated name doesn't reproduce this: the
    /// crowding depends on "Hendrickson" being wide while "Smith" is narrow.
    private func nickelDefenseSlots() -> [(String, Double, Double, String, Bool)] {
        [
            ("def-ss-0", 34, 14, "Kyle Hawkins", false),
            ("def-fs-0", 66, 14, "Malaki Starks", false),
            ("def-lcb-0", 10, 26, "Nate Wiggins", false),
            ("def-nb-0", 50, 26, "Kyle Hamilton", false),
            ("def-rcb-0", 90, 26, "Marlon Humphrey", false),
            ("def-wlb-0", 22, 37, "Teddye Robinson", false),
            ("def-lilb-0", 42, 37, "Roquan Smith", false),
            ("def-rilb-0", 58, 37, "Jay Buchanan", false),
            ("def-slb-0", 78, 37, "Trey Hendrickson", false),
            ("def-lde-0", 26, 49, "Nnamdi Madubuike", true),
            ("def-rde-0", 74, 49, "Calais Campbell", true),
        ]
    }

    private func defenseSlots() -> [RenderSlot] {
        nickelDefenseSlots().enumerated().map { index, spec in
            let (key, x, y, name, onLine) = spec
            return RenderSlot(
                key: key,
                x: x,
                y: y,
                label: String(key.dropFirst(4).dropLast(2)).uppercased(),
                player: Player(
                    id: "p\(index)", name: name, position: .lb, depthRank: 1, number: 90 + index
                ),
                onLine: onLine
            )
        }
    }

    @Test("no leader line passes through another player's dot")
    func leaderLinesClearOtherDots() {
        let slots = defenseSlots()
        let layout = DepthChartFieldLayout.compute(slots: slots, fieldSize: phoneField)
        let clearance = DepthChartFieldLayout.leaderLineClearance(dotSize: layout.dotSize)

        #expect(
            !layout.nameCallouts.isEmpty, "a phone-width 3-4 should route some names to callouts")

        for (key, callout) in layout.nameCallouts {
            guard let raw = layout.positions[key],
                let slot = slots.first(where: { $0.key == key })
            else { continue }
            let dot = CGPoint(
                x: raw.x,
                y: raw.y
                    + DepthChartFieldLayout.lineOffset(
                        y: slot.y, onLine: slot.onLine, dotSize: layout.dotSize
                    )
            )
            for other in slots where other.key != key {
                guard let otherRaw = layout.positions[other.key] else { continue }
                let otherDot = CGPoint(
                    x: otherRaw.x,
                    y: otherRaw.y
                        + DepthChartFieldLayout.lineOffset(
                            y: other.y, onLine: other.onLine, dotSize: layout.dotSize
                        )
                )
                let distance = DepthChartFieldLayout.distance(
                    from: otherDot, toSegment: dot, callout
                )
                #expect(
                    distance >= clearance,
                    "\(key)'s leader line passes \(distance)pt from \(other.key)'s dot"
                )
                // The reported symptom: the line missed the dots but ran straight through
                // the position tag and name printed under one of them.
                let name = other.player?.name ?? ""
                let zone = DepthChartFieldLayout.labelZone(
                    center: otherDot,
                    inlineName: layout.showsInlineName(other.key) && !name.isEmpty
                        ? formatLastName(name) : nil,
                    dotSize: layout.dotSize
                )
                #expect(
                    DepthChartFieldLayout.segment(dot, callout, avoids: zone),
                    "\(key)'s leader line crosses \(other.key)'s label text"
                )
            }
        }
    }

    @Test("every crowded name still gets a callout")
    func everyCrowdedNameKeepsItsCallout() {
        let slots = defenseSlots()
        let layout = DepthChartFieldLayout.compute(slots: slots, fieldSize: phoneField)

        // A crowded slot draws no inline name, so losing its callout loses the name
        // outright — the line-clearance preference must never cost a placement.
        for slot in slots where !layout.showsInlineName(slot.key) {
            #expect(
                layout.nameCallouts[slot.key] != nil,
                "\(slot.key) renders no inline name and no callout — its name would vanish"
            )
        }
    }

    @Test("point-to-segment distance measures the segment, not its endpoints")
    func distanceMeasuresTheWholeSegment() {
        let a = CGPoint(x: 0, y: 0)
        let b = CGPoint(x: 100, y: 0)
        // Directly above the midpoint: far from both endpoints, 10pt from the line.
        #expect(
            abs(DepthChartFieldLayout.distance(from: CGPoint(x: 50, y: 10), toSegment: a, b) - 10)
                < 0.001)
        // Past the far endpoint: clamped to it rather than projected onto the infinite line.
        #expect(
            abs(DepthChartFieldLayout.distance(from: CGPoint(x: 130, y: 0), toSegment: a, b) - 30)
                < 0.001)
        // Degenerate segment falls back to a plain point distance.
        #expect(
            abs(DepthChartFieldLayout.distance(from: CGPoint(x: 3, y: 4), toSegment: a, a) - 5)
                < 0.001)
    }

    @Test("a crowded offensive name can take a shorter clear path above its dot")
    func crowdedOffensiveNamesTakeShortestClearPath() {
        let names = [
            "Justin Jefferson", "Jordan Addison", "T.J. Hockenson", "Sam Darnold",
            "Aaron Jones", "Christian Darrisaw", "Blake Brandel", "Garrett Bradbury",
            "Ed Ingram", "Brian O'Neill", "Josh Oliver", "Jalen Nailor",
        ]
        var shorterPathsAbove = 0
        for alignment in ["UNDER CENTER", "SHOTGUN", "PISTOL"] {
            for code in ["11", "12", "21"] {
                let slots = buildRealFormation(alignment: alignment, code: code).enumerated()
                    .map { index, formationSlot in
                        RenderSlot(
                            key: formationSlot.id, x: formationSlot.x, y: formationSlot.y,
                            label: formationSlot.label,
                            player: Player(
                                id: "p\(index)", name: names[index % names.count], position: .wr,
                                depthRank: 1, number: index),
                            onLine: formationSlot.onLine)
                    }
                let layout = DepthChartFieldLayout.compute(
                    slots: slots, fieldSize: CGSize(width: 370, height: 650), fillWidth: true,
                    zoomToUnit: false)
                #expect(!layout.nameCallouts.isEmpty, "\(alignment) \(code) should crowd names")
                for slot in slots where ["WR", "TE"].contains(slot.label) {
                    guard let callout = layout.nameCallouts[slot.key],
                        let dot = layout.positions[slot.key]
                    else { continue }
                    if callout.y < dot.y {
                        let belowDistance =
                            layout.dotSize / 2 + DepthChartFieldLayout.labelTopGap
                            + DepthChartFieldLayout.labelBlockHeight + 12
                        #expect(
                            hypot(callout.x - dot.x, callout.y - dot.y) < belowDistance,
                            "\(alignment) \(code): \(slot.key)'s route above should be shorter")
                        shorterPathsAbove += 1
                    }
                }
            }
        }
        #expect(shorterPathsAbove > 0, "a clear, shorter route above should be available")
    }

    @Test("segment/rect test catches a crossing that misses both endpoints")
    func segmentAvoidanceCatchesMidCrossings() {
        let rect = CGRect(x: 40, y: -5, width: 20, height: 10)
        #expect(
            !DepthChartFieldLayout.segment(CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 0), avoids: rect)
        )
        #expect(
            DepthChartFieldLayout.segment(
                CGPoint(x: 0, y: 40), CGPoint(x: 100, y: 40), avoids: rect))
    }
}

// the field is drawn in real yards, validated against 137 measured snaps of NFL
// tracking data. These assert the render no longer distorts charted depth — the defect that
// made an under-centre quarterback read as if he stood 25 yards deep.
struct FieldYardScaleTests {
    private let phone = CGSize(width: 370, height: 650)

    private func slots(_ f: [FormationSlot]) -> [RenderSlot] {
        f.map {
            RenderSlot(
                key: $0.id, x: $0.x, y: $0.y, label: $0.label, player: nil, onLine: $0.onLine)
        }
    }

    /// Depth in real yards from the on-line row, read off the points actually drawn.
    ///
    /// Both sides must include `lineOffset`. An on-line dot is drawn a radius onto its own
    /// side of the line and `settingOffLineDepth` shifts off-line slots by the same amount
    /// to preserve the gap, so the two cancel — but only if the on-line row is measured
    /// where it is *drawn* rather than where it is stored. Measuring against the stored
    /// position double-counts that shift, which is worth a whole yard once the window is
    /// wide enough that 21pt buys one.
    private func renderedYards(
        _ key: String, _ slots: [RenderSlot], _ layout: DepthChartFieldLayout
    ) -> CGFloat? {
        func drawn(_ slot: RenderSlot) -> CGFloat? {
            layout.positions[slot.key].map {
                $0.y
                    + DepthChartFieldLayout.lineOffset(
                        y: slot.y, onLine: slot.onLine, dotSize: layout.dotSize
                    )
            }
        }
        guard let slot = slots.first(where: { $0.key == key }), let p = drawn(slot),
            let line = slots.first(where: { $0.onLine == true }), let lineY = drawn(line)
        else { return nil }
        return abs(p - lineY) / layout.yardScale.pointsPerYard
    }

    @Test("rendered depth matches the charted depth it claims, in yards")
    func renderedDepthIsHonest() {
        for (alignment, code) in [("UNDER CENTER", "11"), ("SHOTGUN", "11"), ("PISTOL", "11")] {
            let formation = buildRealFormation(alignment: alignment, code: code)
            let s = slots(formation)
            let layout = DepthChartFieldLayout.compute(
                slots: s, fieldSize: phone, fillWidth: true, zoomToUnit: false)
            for slot in s where slot.onLine != true {
                guard let drawn = renderedYards(slot.key, s, layout) else { continue }
                let charted = FieldYardScale.yards(between: slot.y, and: 51)
                // 2.5 yd, and the looseness is the offense's full-field scale rather than
                // sloppiness. The offense is not cropped to its own extent (the chosen behavior —
                // see FieldYardScale.fullField), so it renders at ~25 pt/yd against the
                // defense's ~46. Every adjustment expressed in points — the on-line nudge,
                // the collision passes — therefore buys twice as many yards here, and the
                // measured worst case across these alignments is 2.02 yd.
                //
                // That is the real cost of the wider view and is worth stating plainly. It
                // is still two orders off the 17-25x distortion this test exists to catch,
                // which came from a floor that scaled with nothing at all.
                #expect(
                    abs(drawn - charted) < 2.5,
                    "\(alignment) \(slot.label): charted \(charted) yd but drawn \(drawn) yd"
                )
            }
        }
    }

    @Test(arguments: ["12", "13", "22", "23"], [400.0, 500.0, 650.0])
    func wingTightEndsStayCloseToTheirChartedDepth(code: String, height: Double) throws {
        let s = slots(buildRealFormation(alignment: "UNDER CENTER", code: code))
        let layout = DepthChartFieldLayout.compute(
            slots: s, fieldSize: CGSize(width: 370, height: height), fillWidth: true,
            zoomToUnit: false)
        for slot in s where slot.label == "TE" && slot.onLine == false {
            let drawn = try #require(renderedYards(slot.key, s, layout))
            let charted = FieldYardScale.yards(between: slot.y, and: 51)
            #expect(drawn > 0)
            #expect(
                abs(drawn - charted) < 0.1,
                "\(code) \(slot.key): charted \(charted) yd but drawn \(drawn) yd")
        }
    }

    /// The specific regression: measured 1.0 yd, was being drawn at 24.8.
    @Test("an under-centre quarterback is drawn a yard off his own centre, not ten")
    func underCentreQuarterbackSitsOnTopOfTheLine() {
        let s = slots(buildRealFormation(alignment: "UNDER CENTER", code: "11"))
        let layout = DepthChartFieldLayout.compute(
            slots: s, fieldSize: phone, fillWidth: true, zoomToUnit: false)
        // Measured reality is 1.0 yd. At the offense's full-field scale the fixed on-line
        // nudge alone is worth ~0.85 yd, so ~2.5 is the floor this can reach without
        // cropping the offense; 4 leaves headroom while still failing loudly on the
        // 24.8 yd this test was written for.
        let qb = renderedYards("off-qb-0", s, layout) ?? .infinity
        #expect(qb < 4, "under-centre QB drawn \(qb) yd deep; measured reality is 1.0")

        let sg = slots(buildRealFormation(alignment: "SHOTGUN", code: "11"))
        let sgLayout = DepthChartFieldLayout.compute(
            slots: sg, fieldSize: phone, fillWidth: true, zoomToUnit: false)
        let sgQb = renderedYards("off-qb-0", sg, sgLayout) ?? 0
        // The two alignments must stay tellable apart. A ratio test is the wrong shape at
        // this scale — the fixed nudge lands on both but costs the shallow one proportionally
        // far more, so shotgun/under-centre reads ~1.75x here against ~4.4x in reality. The
        // separation in yards is what survives and is what a reader actually sees.
        #expect(
            sgQb - qb > 1.5,
            "shotgun QB (\(sgQb) yd) should read clearly deeper than under centre (\(qb) yd)")
    }

    @Test("every unit's window keeps the line of scrimmage on the card")
    func lineOfScrimmageStaysInFrame() {
        let units: [(String, [RenderSlot])] = [
            ("offense", slots(offenseFormation)),
            ("defense", slots(baseDefense)),
            (
                "special",
                [
                    RenderSlot(key: "st-kr", x: 30, y: 18, label: "KR", player: nil, onLine: nil),
                    RenderSlot(key: "st-pr", x: 70, y: 18, label: "PR", player: nil, onLine: nil),
                    RenderSlot(key: "st-ls", x: 50, y: 68, label: "LS", player: nil, onLine: nil),
                    RenderSlot(key: "st-k", x: 38, y: 80, label: "K", player: nil, onLine: nil),
                    RenderSlot(key: "st-p", x: 62, y: 80, label: "P", player: nil, onLine: nil),
                ]
            ),
        ]
        for (name, s) in units {
            let layout = DepthChartFieldLayout.compute(slots: s, fieldSize: phone)
            let los = layout.yardScale.screenY(charted: FieldYardScale.lineOfScrimmage)
            #expect(
                los >= 0 && los <= phone.height,
                "\(name) drew the line of scrimmage off-card at \(los)")
            #expect(
                layout.yardScale.pointsPerYard > 20,
                "\(name) window too wide to read: \(layout.yardScale.pointsPerYard) pt/yd")
        }
    }
}
