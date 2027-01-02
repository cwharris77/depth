import SwiftUI

// Renders one resolved `Unit` (offense/defense/special) as dots on a field, using the
// shared `resolveUnit` domain logic (T3) unchanged — this view's only job is turning
// `RenderSlot` percentages into an on-screen layout and a tap target per slot.
//
// Dot geometry comes from `DepthChartFieldLayout`: every slot targets one
// uniform dot size, and any cluster of adjacent same-row slots too tight for that size
// is re-spread around its own centroid. The *visual* dot shrinks only for a still-too-
// tight cluster after re-spread; the *tap target* stays at the 44-point minimum via
// `.frame(minWidth:minHeight:)` + `.contentShape` — the same 30px-visual/44px-hit-slop
// contract the web uses. Accessibility sizes render the same resolved slots
// as full-width rows, since positioned dots cannot reflow. No Dynamic Type cap is
// needed; names, positions, and player actions remain readable and reachable.
//
// On top of #378's geometry, the field now renders a real green surface — gradient +
// yard-line/hash-mark/end-zone markings (FieldMarkings) — in place of the old flat
// team-tinted rect, and dots fill `primary` with a `secondary` ring (web's PlayerDot
// semantics) instead of a flat `uiAccent` fill. Each
// filled dot also carries the player's last name under the position tag. A slot the
// layout put in `nameCallouts` (a row too tight for a name under the dot even at the
// uniform size) instead gets its name via a leader line into the field's free space,
// replacing the old per-unit width-breakpoint gate (DepthChartFieldLayout.showsNames,
// still defined/tested but no longer consulted here). The chosen presentation style
// (Settings › Settings) decides whether those leader lines draw, whether a name
// with no room is simply hidden, or whether names are skipped entirely.
struct DepthChartFieldView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.teamLook) private var look

    /// The painted field runs edge to edge with square corners; the classic card is rounded.
    private var fieldCorner: CGFloat { look == nil ? DesignTokens.Radius.md : 0 }

    let snapshot: TeamSnapshot
    let unit: Unit
    /// Overrides the dot fill/ring colors (web's kit selection recolors the field dots
    /// with the chosen uniform's palette). Nil falls back to the team's own colors.
    /// Declared before `onSelectPlayer` so callers keep the trailing-closure style.
    var colors: TeamColors? = nil
    /// The unit's selected real formation to render (web's active formation, owned by the
    /// caller). Nil falls back to the generic synthetic layout — used when the unit has no
    /// formation data, is special teams, or is a historical season.
    var formation: TeamFormation? = nil
    /// Which of the three name-presentation styles to draw (chosen in Settings).
    var nameMode: FieldNameMode = .callouts
    /// Active full-team edit mode gently wiggles only the existing solid player
    /// dots. Labels, hit targets, field geometry, and empty special-team slots stay put.
    var isEditing = false
    var showsAvailability = false
    /// Lights the player an event is about and dims the rest. The field still takes taps.
    var highlight: FieldHighlight? = nil
    /// Called when the reader taps the grass while a player is lit.
    var onClearHighlight: () -> Void = {}
    /// Each player's own position, by id. When given, a nickel slot's dot prints its
    /// holder's own position and wears the nickel patch; nil keeps the slot's label.
    var ownPositions: [String: Position]? = nil
    /// Kept clear at the bottom edge for the data credit.
    var creditInset: CGFloat = 0
    /// Lights one slot and dims the rest, for a picture of a single lineup change. The field
    /// then takes no taps and stays out of the tab bar's backing and the tutorial.
    var spotlight: FieldSpotlight? = nil
    let onSelectPlayer: (Player) -> Void

    // nameFontSize's 7-9pt clamp was a plain `.system(size:)` literal that never
    // grew with Dynamic Type — the field's only text ignoring accessibility settings.
    // Scaling the clamp's own bounds (not the computed size directly, since it's also
    // field-height-driven) keeps the field-height-based shrink behavior while letting the
    // label grow at larger text sizes, same as every other label on the field.
    @ScaledMetric(relativeTo: .caption2) private var minNameFontSize: CGFloat = 7
    @ScaledMetric(relativeTo: .caption2) private var maxNameFontSize: CGFloat = 9

    private var dotColors: TeamColors {
        colors ?? snapshot.team.colors
    }

    /// The one slot the "tap any player" coachmark points at. See the
    /// `.coachmarkTarget` call site in `body` for why it's "whichever renders first"
    /// rather than a fixed position.
    private var firstFilledSlotKey: String? {
        slots.first(where: { $0.player != nil })?.key
    }

    private var slots: [RenderSlot] {
        Self.resolvedSlots(
            snapshot: snapshot, unit: unit, formation: formation,
            showsAvailability: showsAvailability)
    }

    /// The holder's own position for a nickel slot, nil for every other slot.
    private func nickelLabel(_ slot: RenderSlot) -> String? {
        guard unit == .defense, let ownPositions else { return nil }
        return nickelHolderLabel(
            slotLabel: slot.label, playerId: slot.player?.id, ownPositions: ownPositions)
    }

    private var showsNickelKey: Bool {
        slots.contains { nickelLabel($0) != nil }
    }

    private static func endZoneIsBelow(_ painting: FieldPainting?) -> Bool {
        painting.map { $0.showsEndZone && !$0.goalIsAbove } ?? false
    }

    /// How far a control in the field's bottom corner sits above the edge, so it lands on
    /// grass and not on the end zone's lettering.
    static func bottomControlInset(unit: Unit, isPainted: Bool) -> CGFloat {
        endZoneIsBelow(isPainted ? FieldPainting(unit: unit) : nil)
            ? DepthChartFieldLayout.endZoneHeight : 0
    }

    /// Shared with `TrueScaleFieldView` so the true-scale mode draws exactly the players
    /// the chart it was opened from shows.
    static func resolvedSlots(
        snapshot: TeamSnapshot, unit: Unit, formation: TeamFormation?,
        showsAvailability: Bool = false
    )
        -> [RenderSlot]
    {
        snapshot.fieldSlots(unit: unit, formation: formation, showsAvailability: showsAvailability)
    }

    /// How far down a field of `size` one slot's dot is drawn, for a picture cropped to it.
    static func spotCenterY(
        _ slotKey: String, snapshot: TeamSnapshot, unit: Unit, formation: TeamFormation?,
        size: CGSize, showsAvailability: Bool = false
    ) -> CGFloat {
        let slots = resolvedSlots(
            snapshot: snapshot, unit: unit, formation: formation,
            showsAvailability: showsAvailability)
        let painting = FieldPainting(unit: unit)
        let layout = DepthChartFieldLayout.compute(
            slots: slots, fieldSize: size, fillWidth: unit == .offense, nameMode: .inlineOnly,
            zoomToUnit: unit != .offense,
            goalYardsBehind: endZoneIsBelow(painting) ? painting.lineOfScrimmage : nil)
        guard let slot = slots.first(where: { $0.key == slotKey }),
            let point = layout.positions[slotKey]
        else { return size.height / 2 }
        return point.y
            + DepthChartFieldLayout.lineOffset(
                y: slot.y, onLine: slot.onLine, dotSize: layout.dotSize)
    }

    @ViewBuilder
    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            // Positioned dots cannot grow into readable paragraphs. Keep
            // the resolved formation order and the same player actions in native rows.
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
                ForEach(slots, id: \.key) { slot in
                    if let player = slot.player {
                        Button {
                            onSelectPlayer(player)
                        } label: {
                            VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                                Text(
                                    (nickelLabel(slot).map { "\($0) · Nickel · #\(player.number)" }
                                        ?? "\(slot.label) · #\(player.number)")
                                        + (player.id == highlight?.playerId
                                            ? " · \(highlight?.label ?? "")" : "")
                                )
                                .font(.caption.bold())
                                if showsAvailability, let designation = player.fieldDesignation {
                                    Text(designation).font(.caption.bold())
                                }
                                if showsAvailability, let listed = slot.replaced {
                                    Text("Moved up for \(listed.name)").font(.caption)
                                }
                                Text(player.name)
                                    .font(.body)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(DesignTokens.Colors.textPrimary)
                        .accessibilityIdentifier("player-slot-\(slot.key)")
                        .accessibilityHint("Opens player detail")
                        .depthCard(dense: true)
                        .coachmarkTarget(if: slot.key == firstFilledSlotKey, id: .playerDot)
                    } else if unit == .special {
                        Text("\(slot.label), unfilled").font(.body)
                    }
                }
            }
            .padding(.horizontal)
        } else {
            field
        }
    }

    /// Nil when no spot in this formation is his.
    private var liveSpotlight: FieldSpotlight? {
        guard let highlight, spotlight == nil,
            let slot = slots.first(where: { $0.player?.id == highlight.playerId })
        else { return nil }
        return FieldSpotlight(
            slotKey: slot.key, incomingName: highlight.label,
            outgoingLabel: highlight.outgoingLabel, isSettled: true, isTagged: true)
    }

    private func calloutOpacity(_ slotKey: String) -> Double {
        guard let lit = spotlight ?? liveSpotlight else { return 1 }
        return lit.slotKey == slotKey ? 1 : 0.3
    }

    private var field: some View {
        GeometryReader { proxy in
            // The offense always fills the field's full width (and its dots run
            // larger) whatever formation is active; defense/special keep their spread.
            let painting = look == nil ? nil : FieldPainting(unit: unit)
            let layout = DepthChartFieldLayout.compute(
                slots: slots,
                fieldSize: proxy.size,
                fillWidth: unit == .offense,
                nameMode: nameMode,
                // Defense and special teams are cropped to the unit; the offense keeps the
                // whole field (see FieldYardScale.fullField).
                zoomToUnit: unit != .offense,
                goalYardsBehind: Self.endZoneIsBelow(painting) ? painting?.lineOfScrimmage : nil,
                textScale: maxNameFontSize / DepthChartFieldLayout.nameFontSize
            )
            ZStack {
                LinearGradient(
                    colors: [
                        DesignTokens.Colors.surfaceField1,
                        DesignTokens.Colors.surfaceField2,
                        DesignTokens.Colors.surfaceField1,
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .clipShape(RoundedRectangle(cornerRadius: fieldCorner))

                let markings = FieldMarkings(
                    yardScale: layout.yardScale,
                    paint: look.map {
                        .init(
                            look: $0, teamName: snapshot.team.name, teamId: snapshot.team.id,
                            painting: FieldPainting(unit: unit))
                    }
                )
                markings
                    .modifier(
                        TabBarFieldPublisher(
                            field: look == nil || spotlight != nil
                                ? nil
                                : FieldUnderTabBar(
                                    markings: markings, height: proxy.size.height))
                    )
                    .clipShape(RoundedRectangle(cornerRadius: fieldCorner))
                    .contentShape(Rectangle())
                    .onTapGesture { onClearHighlight() }
                    .allowsHitTesting(liveSpotlight != nil)

                ZStack {
                    // Leader lines + name tags for slots the layout
                    // routed through `nameCallouts` (a row too tight for a name under the
                    // dot even at the uniform size). Drawn first so dots layer on top.
                    // Slot order, not dictionary order: `nameCallouts` is a Dictionary, whose
                    // iteration order is randomized per process, and overlapping leader
                    // lines/tags blend differently depending on which draws first — that
                    // made the offense snapshot render nondeterministically between runs.
                    ForEach(slots.filter { layout.nameCallouts[$0.key] != nil }, id: \.key) {
                        slot in
                        let key = slot.key
                        if let position = layout.positions[key],
                            let callout = layout.nameCallouts[key],
                            let name = slot.player?.name, !name.isEmpty
                        {
                            // The line ends at the dot as drawn, which on-line slots offset.
                            let dot = CGPoint(
                                x: position.x,
                                y: position.y + lineOffset(for: slot, dotSize: layout.dotSize))
                            // A leader line to a
                            // dot deep in the formation used to be drawn straight through
                            // every dot between the two. It's now broken around them — the
                            // line is only stroked where it isn't passing over another dot,
                            // so it reads as running behind the formation instead of
                            // striking through it.
                            leaderLine(
                                from: callout,
                                to: dot,
                                avoiding: key,
                                layout: layout
                            )
                            .stroke(Color.white.opacity(0.3), lineWidth: 1)
                            .opacity(calloutOpacity(key))

                            Text(verbatim: formatLastName(name))
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(DesignTokens.Colors.textPrimary)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(
                                    Color.black.opacity(0.5), in: RoundedRectangle(cornerRadius: 6)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6)
                                        .strokeBorder(Color.white.opacity(0.16))
                                )
                                .fixedSize()
                                .opacity(calloutOpacity(key))
                                .allowsHitTesting(false)
                                .position(callout)
                        }
                    }

                    ForEach(Array(slots.enumerated()), id: \.element.key) { index, slot in
                        slotView(
                            slot,
                            index: index,
                            dotSize: layout.dotSize,
                            showsName: layout.showsInlineName(slot.key),
                            fieldHeight: proxy.size.height
                        )
                        // The first-run tutorial's "tap any player" coachmark points at
                        // whichever filled slot renders first — the field has no single
                        // fixed "the QB dot", so the first resolved player stands in for
                        // "any dot" rather than hard-coding a position that may be missing
                        // on some team/unit. Tagged *before* `.position()` deliberately:
                        // `.position()` makes a view accept/report whatever size its parent
                        // proposes (here, the whole field's `ZStack`) rather than its own
                        // small content size, so an anchor read after `.position()` resolves
                        // to that inflated frame (measured directly: a "player dot" ring
                        // that covered the entire field) instead of the ~44pt dot.
                        .coachmarkTarget(
                            if: spotlight == nil && slot.key == firstFilledSlotKey, id: .playerDot
                        )
                        .modifier(
                            SpotlitSlotModifier(
                                spotlight: spotlight ?? liveSpotlight, slotKey: slot.key,
                                dotSize: layout.dotSize,
                                point: layout.positions[slot.key] ?? .zero, field: proxy.size,
                                isOffense: unit == .offense, colors: dotColors)
                        )
                        .position(layout.positions[slot.key] ?? .zero)
                        // Web parity: on-line players would
                        // straddle the line of scrimmage, so push the drawn dot a
                        // circle-radius (+ a hair) onto its own side — offense (y past 50)
                        // down, defense (y before 50) up. Keeps the whole circle behind
                        // the line. Applied at render time so the formation coordinates
                        // and geometry layer stay untouched (Formations parity oracle).
                        .offset(y: lineOffset(for: slot, dotSize: layout.dotSize))
                        .transition(
                            substitution(
                                from: layout.positions[slot.key] ?? .zero, dotSize: layout.dotSize)
                        )
                    }
                }
                .animation(
                    DesignTokens.Motion.formation.respectingReduceMotion(reduceMotion),
                    value: formation
                )
                // Outside the formation animation, so a unit switch, which changes the
                // formation too, rebuilds the dots in place.
                .id(unit)
            }
            // A name near the field's edge
            // (a pinned WR, an outer callout tag) can still run past the card's rounded
            // corner despite the wider margin above — clip so it's cropped at the field
            // boundary instead of visibly bleeding onto the surrounding screen.
            .clipShape(RoundedRectangle(cornerRadius: fieldCorner))
            .overlay {
                RoundedRectangle(cornerRadius: fieldCorner)
                    .strokeBorder(
                        DesignTokens.Colors.borderStrong, lineWidth: look == nil ? 1 : 0)
            }
            .overlay(alignment: .bottomLeading) {
                if showsNickelKey {
                    nickelKey
                        .padding(DesignTokens.Spacing.sm)
                        .padding(.bottom, creditInset)
                        .padding(
                            .bottom, Self.bottomControlInset(unit: unit, isPainted: look != nil))
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    /// Verbatim web port of PlayerDot's line offset: `slot.onLine ? (slot.y >= 50 ? 18
    /// : -18) : 0`, scaled from the web's fixed 30px dot to whatever the geometry layer
    /// drew (`dotSize / 2 + 3` = circle radius + a hair, web's 15px + 3). Offense dots
    /// (y ≥ 50, on their side of the line) shift down; defense dots shift up.
    /// The visible parts of a leader line: the segment from a callout tag to its dot, minus
    /// the stretches where it would cross any OTHER dot (plus a small clearance, so the line
    /// visibly stops short rather than kissing the dot's edge). Walks the segment and emits
    /// the runs that stay clear — a straight line can pass over several dots on the way in.
    private func leaderLine(
        from callout: CGPoint,
        to dot: CGPoint,
        avoiding key: String,
        layout: DepthChartFieldLayout
    ) -> Path {
        let clearance = DepthChartFieldLayout.leaderLineClearance(dotSize: layout.dotSize)
        let blockers = slots.compactMap { slot -> CGPoint? in
            guard slot.key != key, let p = layout.positions[slot.key] else { return nil }
            return CGPoint(x: p.x, y: p.y + lineOffset(for: slot, dotSize: layout.dotSize))
        }
        // The placement search prefers a route that clears the other slots' text outright,
        // but it falls back to allowing crossings when a crowded field leaves no clean
        // spot — so the stroke breaks around those label blocks the same way it breaks
        // around dots, rather than striking through a position tag.
        let labelBlockers = slots.compactMap { slot -> CGRect? in
            guard slot.key != key, let p = layout.positions[slot.key] else { return nil }
            let center = CGPoint(x: p.x, y: p.y + lineOffset(for: slot, dotSize: layout.dotSize))
            let name = slot.player?.name ?? ""
            return DepthChartFieldLayout.labelZone(
                center: center,
                inlineName: layout.showsInlineName(slot.key) && !name.isEmpty
                    ? formatLastName(name) : nil,
                dotSize: layout.dotSize
            )
        }

        let steps = 60
        var path = Path()
        var runStart: CGPoint?
        var previous: CGPoint?
        for step in 0...steps {
            let t = CGFloat(step) / CGFloat(steps)
            let point = CGPoint(
                x: callout.x + (dot.x - callout.x) * t,
                y: callout.y + (dot.y - callout.y) * t
            )
            let blocked =
                blockers.contains { hypot(point.x - $0.x, point.y - $0.y) < clearance }
                || labelBlockers.contains { $0.contains(point) }
            if blocked {
                if let start = runStart, let end = previous {
                    path.move(to: start)
                    path.addLine(to: end)
                }
                runStart = nil
            } else if runStart == nil {
                runStart = point
            }
            previous = point
        }
        if let start = runStart, let end = previous {
            path.move(to: start)
            path.addLine(to: end)
        }
        return path
    }

    private func lineOffset(for slot: RenderSlot, dotSize: CGFloat) -> CGFloat {
        // Shared with the geometry layer so the collision math and the drawn dot can't
        // disagree about where an on-line slot actually sits.
        DepthChartFieldLayout.lineOffset(y: slot.y, onLine: slot.onLine, dotSize: dotSize)
    }

    /// A player entering or leaving the formation runs on from, or off to, the left sideline.
    /// The distance clears the dot and its name; the field's clip shape hides the rest.
    private func substitution(from position: CGPoint, dotSize: CGFloat) -> AnyTransition {
        guard !reduceMotion else { return .opacity }
        let distance = position.x + dotSize * 2
        // A custom effect keeps its own timing; the built-in `.offset` transition takes the
        // formation animation applied to the field instead.
        return .modifier(
            active: SidelineSlideEffect(x: -distance), identity: SidelineSlideEffect(x: 0)
        )
        .animation(DesignTokens.Motion.substitution)
    }

    @ViewBuilder
    private func slotView(
        _ slot: RenderSlot,
        index: Int,
        dotSize: CGFloat,
        showsName: Bool,
        fieldHeight: CGFloat
    ) -> some View {
        if let player = slot.player {
            let nickel = nickelLabel(slot)
            Button {
                onSelectPlayer(player)
            } label: {
                slotDot(
                    label: nickel ?? slot.label,
                    number: player.number,
                    isNickel: nickel != nil,
                    wiggleIndex: index,
                    dotSize: dotSize,
                    playerName: player.name,
                    showsName: showsName,
                    fieldHeight: fieldHeight
                )
                .overlay {
                    if showsAvailability {
                        AvailabilityMarks(
                            designation: player.fieldDesignation, movedUp: slot.replaced != nil)
                    }
                }
                // The visual dot shrinks with the geometry; the hit area
                // stays at the 44-point minimum, mirroring the web's 30px dot +
                // 44px hit-slop.
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(
                "\(nickel.map { "\($0), nickel back" } ?? slot.label), \(player.name.isEmpty ? "number \(player.number)" : player.name)"
            )
            .accessibilityHint("Opens player detail")
            .accessibilityIdentifier("player-slot-\(slot.key)")
            .accessibilityValue(
                [
                    player.id == highlight?.playerId ? highlight?.label : nil,
                    showsAvailability && player.fieldDesignation != nil
                        ? player.injuryDesignation : nil,
                    slot.replaced.map { "Moved up for \($0.name)" },
                ].compactMap { $0 }.joined(separator: ", ")
            )
            .buttonStyle(FieldPlayerButtonStyle())
        } else if unit == .special {
            // Web parity gap, deliberately kept: a special-teams slot exists only because
            // the roster explicitly assigned that spot, so "assigned but the player is
            // gone" is a real state worth marking rather than a resolution gap. History
            // no longer reaches here — HistoricalRosterMapper omits a slot it can't seat
            // instead of shipping a permanently empty one.
            slotDot(
                label: slot.label,
                number: nil,
                wiggleIndex: nil,
                dotSize: dotSize,
                playerName: nil,
                showsName: false,
                fieldHeight: fieldHeight
            )
            .accessibilityLabel("\(slot.label), unfilled")
        } else {
            // Offense/defense: an unresolved slot is a data/formation gap, not a real
            // "no player" state, so it renders nothing — matching web's DepthChartFieldSurface
            // (`if (!player) return null`). A "?" placeholder here would look exactly like a
            // real player circle but do nothing when tapped, which reads as a broken dot
            // rather than an empty one.
            EmptyView()
        }
    }

    private func slotDot(
        label: String,
        number: Int?,
        isNickel: Bool = false,
        wiggleIndex: Int?,
        dotSize: CGFloat,
        playerName: String?,
        showsName: Bool,
        fieldHeight: CGFloat
    ) -> some View {
        // The dot is its own fixed-size view
        // and the label block hangs BELOW it in an overlay, rather than all three sharing
        // one centered VStack. In the stack version the whole stack was centered on the
        // slot's position, so the circle's real y depended on whether a name happened to
        // render under it — a dot visibly shifted when its name moved to a callout, and
        // the layout's collision math could not predict where anything actually landed.
        // Now the circle sits exactly on the computed position and the label occupies the
        // rectangle DepthChartFieldLayout reserves for it (labelTopGap/labelBlockHeight).
        Circle()
            .fill(Color(hex: dotColors.primary))
            .overlay {
                Circle().strokeBorder(Color(hex: dotColors.secondary), lineWidth: 2)
            }
            .overlay {
                if let number {
                    // Verbatim: a jersey number is an identifier, not a quantity —
                    // LocalizedStringKey interpolation would group it ("1,000"), the
                    // same bug class already fixed for the season year elsewhere.
                    Text(verbatim: "\(number)")
                        .font(.caption.bold())
                        .foregroundStyle(Color(hex: readableTextOn(dotColors.primary)))
                } else {
                    Image(systemName: "questionmark")
                        .font(.caption2)
                        .foregroundStyle(Color(hex: readableTextOn(dotColors.primary)))
                }
            }
            .frame(width: dotSize, height: dotSize)
            .overlay(alignment: .bottomTrailing) {
                if isNickel {
                    // The top corners belong to the injury and moved-up marks.
                    RolePatch(letter: "N", size: dotSize * DepthChartFieldLayout.rolePatchScale)
                        .offset(
                            x: DepthChartFieldLayout.markOverhang,
                            y: DepthChartFieldLayout.markOverhang)
                }
            }
            .modifier(
                PlayerDotWiggleModifier(
                    isEditing: isEditing && wiggleIndex != nil,
                    index: wiggleIndex ?? 0
                )
            )
            .overlay(alignment: .top) {
                VStack(spacing: 2) {
                    // Web parity: the position tag renders in
                    // the app's muted gray (textMuted), not the system `.secondary` gray,
                    // so the field matches the web app's label color exactly.
                    Text(label)
                        .font(.caption2.weight(.semibold))
                        // The painted turf is too light for the gray.
                        .foregroundStyle(
                            look == nil
                                ? DesignTokens.Colors.textMuted : DesignTokens.Colors.textSecondary)

                    // Web's PlayerDot name row — the player's last name under the
                    // position tag, rendered here only when the layout found room for it;
                    // otherwise the name is drawn as a leader-line callout instead.
                    if showsName, let playerName, !playerName.isEmpty {
                        Text(verbatim: formatLastName(playerName))
                            .font(
                                .system(
                                    size: nameFontSize(fieldHeight: fieldHeight), weight: .bold)
                            )
                            .foregroundStyle(DesignTokens.Colors.textPrimary)
                            .lineLimit(1)
                            .fixedSize()
                    }
                }
                .frame(height: DepthChartFieldLayout.labelBlockHeight, alignment: .top)
                // White text over chalk needs an edge to read.
                .shadow(color: .black.opacity(look == nil ? 0 : 0.9), radius: 1.5, y: 0.5)
                .offset(y: dotSize + DepthChartFieldLayout.labelTopGap)
            }
    }

    /// Names the patch for anyone who has not met it. Drawn only while a dot wears one.
    private var nickelKey: some View {
        RoleKeyEntry(letter: "N", name: "Nickel back")
            .padding(.leading, 4)
            .padding(.trailing, DesignTokens.Spacing.sm)
            .padding(.vertical, 3)
            .background(Color.black.opacity(0.5), in: Capsule())
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.16)))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("N marks the nickel back")
            .accessibilityIdentifier("field-nickel-key")
    }

    /// Web parity: the name size is clamped to the field's
    /// height (`clamp(7px, 1.3dvh, 9px)` — dvh proxies to the field's own height here)
    /// so labels shrink ahead of colliding when the field's available height shrinks
    /// (short/landscape or split-screen viewports), while staying ≥7pt readable. The
    /// 7/9 bounds are Dynamic-Type-scaled so the field-height clamp still
    /// applies, but the whole range grows at larger accessibility text sizes.
    private func nameFontSize(fieldHeight: CGFloat) -> CGFloat {
        min(maxNameFontSize, max(minNameFontSize, fieldHeight * 1.3 / 100))
    }
}

/// The change a field picture is about.
struct FieldSpotlight: Equatable {
    let slotKey: String
    /// The new starter's name, or why he is lit where the field names him already.
    let incomingName: String
    /// Who left the slot and why, "BELL, OUT". Nil when nobody did.
    let outgoingLabel: String?
    /// False before the change plays: the old starter still has the slot.
    let isSettled: Bool
    /// Prints `incomingName` as a solid tag, to stand out on the full depth chart.
    var isTagged = false
    /// The slot's own player isn't the news, only the one standing beside it.
    var isBench = false
    var benchNumber: Int?
    /// Draws the player beside the slot in his team's colors, not as one who left.
    var isOnTeam = false
    /// The lit player's name is a button to his page. The field only leaves room for it and
    /// reports where; whoever owns the action draws a `SpotlightPageTag` there.
    var opensPage = false
    /// False until the player has first taken the spot, so the button doesn't name him early.
    var isArrived = true

    /// Where the player who left stands, from the slot he had: behind his own side of the ball,
    /// or beside the slot when the field ends too soon.
    static func outgoingOffset(
        from point: CGPoint, in field: CGSize, dotSize: CGFloat, isOffense: Bool,
        opensPage: Bool = false
    )
        -> CGSize
    {
        // A defender's name button sits between him and the player behind him.
        let distance = dotSize * (opensPage && !isOffense ? 2.8 : 2.4)
        let y = point.y + (isOffense ? distance : -distance)
        // The dot, with his name under it.
        if y - dotSize / 2 >= 0, y + dotSize / 2 + 20 <= field.height {
            return CGSize(width: 0, height: isOffense ? distance : -distance)
        }
        // A deep back has room toward his sideline, a deep defender toward the middle.
        let isLeft = point.x <= field.width / 2
        return CGSize(width: isLeft == isOffense ? -distance : distance, height: 0)
    }

    /// Keeps a name wider than its dot on the field at either sideline.
    static func labelAlignment(at x: CGFloat, in field: CGSize) -> HorizontalAlignment {
        if x < field.width * 0.2 { return .leading }
        return x > field.width * 0.8 ? .trailing : .center
    }

    /// A player standing beside the slot has his name run away from it.
    static func outgoingLabelAlignment(at point: CGPoint, away: CGSize, in field: CGSize)
        -> HorizontalAlignment
    {
        if away.width == 0 { return labelAlignment(at: point.x, in: field) }
        return away.width > 0 ? .leading : .trailing
    }
}

/// The lit player's name, as the button that opens his page. It shrinks its name to fit a width
/// narrower than its own.
struct SpotlightPageTag: View {
    let name: String

    var body: some View {
        HStack(spacing: 3) {
            Text(verbatim: name).font(.caption.weight(.heavy))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Image(systemName: "chevron.right").font(.caption2.weight(.heavy))
        }
        .foregroundStyle(.black)
        .padding(.horizontal, DesignTokens.Spacing.sm)
        .padding(.vertical, DesignTokens.Spacing.xs)
        .background(.white, in: Capsule())
        .shadow(color: .black.opacity(0.4), radius: 3, y: 1)
    }
}

/// Where the field left room for the lit player's `SpotlightPageTag`.
struct SpotlightTagBounds: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil

    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = value ?? nextValue()
    }
}

/// Dims a slot the change isn't about. On the one it is about, moves the new starter in and
/// stands the old one behind it.
private struct SpotlitSlotModifier: ViewModifier {
    let spotlight: FieldSpotlight?
    let slotKey: String
    let dotSize: CGFloat
    let point: CGPoint
    let field: CGSize
    let isOffense: Bool
    let colors: TeamColors

    func body(content: Content) -> some View {
        if let spotlight {
            if spotlight.slotKey == slotKey, spotlight.isBench {
                content.opacity(0.3).background { beside(spotlight) }.zIndex(1)
            } else if spotlight.slotKey == slotKey {
                content
                    // Behind the dot, so its marks and position tag are drawn over the ring.
                    .background {
                        Circle().strokeBorder(.white, lineWidth: 2)
                            .frame(width: dotSize + 10, height: dotSize + 10)
                    }
                    .overlay(alignment: nameAlignment) {
                        if !spotlight.opensPage { incomingName(spotlight) }
                    }
                    .offset(x: spotlight.isSettled ? 0 : -dotSize * 2)
                    .opacity(spotlight.isSettled ? 1 : 0)
                    .overlay(alignment: nameAlignment) {
                        if spotlight.opensPage { incomingName(spotlight) }
                    }
                    .background { beside(spotlight) }
                    .zIndex(1)
            } else {
                content.opacity(0.3)
            }
        } else {
            content
        }
    }

    private var away: CGSize {
        FieldSpotlight.outgoingOffset(
            from: point, in: field, dotSize: dotSize, isOffense: isOffense,
            opensPage: spotlight?.opensPage == true)
    }

    /// From the near edge of the player who left to the sideline his name runs toward.
    private var roomBeside: CGFloat {
        let x = point.x + away.width
        return max(0, (away.width > 0 ? field.width - x : x) + dotSize / 2 - 4)
    }

    /// False for the deepest defenders, whose name goes beside the dot.
    private var hasRoomAbove: Bool {
        point.y - dotSize / 2 >= (isRaised ? 40 : 24)
    }

    /// A tag with a background is taller than bare text, so it sits further off the dot.
    private var isRaised: Bool {
        spotlight?.isTagged == true || spotlight?.opensPage == true
    }

    /// The button is lifted less than the painted tag, which leaves the name behind it clear.
    private var nameLift: CGFloat {
        if spotlight?.opensPage == true { return -24 }
        return spotlight?.isTagged == true ? -30 : -18
    }

    private var nameAlignment: Alignment {
        guard hasRoomAbove else { return away.width > 0 ? .leading : .trailing }
        return Alignment(
            horizontal: FieldSpotlight.labelAlignment(at: point.x, in: field), vertical: .top)
    }

    private func incomingName(_ spotlight: FieldSpotlight) -> some View {
        // Clear of the ring, on the side away from the player who left.
        let gap: CGFloat = 8
        return Group {
            if spotlight.opensPage {
                tagSpace(spotlight.incomingName).fixedSize()
            } else {
                Text(verbatim: spotlight.incomingName)
                    .font((spotlight.isTagged ? Font.subheadline : .caption).weight(.heavy))
                    .foregroundStyle(spotlight.isTagged ? .black : .white)
                    .shadow(
                        color: .black.opacity(spotlight.isTagged ? 0 : 0.9), radius: 1.5, y: 0.5
                    )
                    .padding(.horizontal, spotlight.isTagged ? DesignTokens.Spacing.sm : 0)
                    .padding(.vertical, spotlight.isTagged ? DesignTokens.Spacing.xs : 0)
                    .background {
                        if spotlight.isTagged { RoundedRectangle(cornerRadius: 4).fill(.white) }
                    }
                    .fixedSize()
            }
        }
        .alignmentGuide(.leading) { hasRoomAbove ? $0[.leading] - gap : $0[.trailing] + gap }
        .alignmentGuide(.trailing) { hasRoomAbove ? $0[.trailing] + gap : $0[.leading] - gap }
        .offset(y: hasRoomAbove ? nameLift : 0)
        .allowsHitTesting(false)
    }

    @ViewBuilder private func tagSpace(_ name: String) -> some View {
        if spotlight?.isArrived == true {
            SpotlightPageTag(name: name).hidden()
                .anchorPreference(key: SpotlightTagBounds.self, value: .bounds) { $0 }
        }
    }

    /// Who left the slot, or the backup the news is about.
    @ViewBuilder private func beside(_ spotlight: FieldSpotlight) -> some View {
        if let label = spotlight.outgoingLabel {
            dotBeside(spotlight)
                .frame(width: dotSize, height: dotSize)
                .overlay(
                    alignment: Alignment(
                        horizontal: FieldSpotlight.outgoingLabelAlignment(
                            at: point, away: away, in: field),
                        vertical: .bottom)
                ) {
                    if spotlight.isBench, spotlight.opensPage {
                        tagSpace(label)
                            .frame(
                                width: away.width == 0 ? nil : roomBeside,
                                alignment: away.width > 0 ? .leading : .trailing
                            )
                            .fixedSize()
                            .offset(y: spotlight.isOnTeam ? 28 : 22)
                    } else {
                        Text(verbatim: label)
                            .font(
                                spotlight.isBench
                                    ? .caption.weight(.heavy) : .caption2.weight(.bold)
                            )
                            .foregroundStyle(.white.opacity(spotlight.isBench ? 1 : 0.85))
                            .shadow(color: .black.opacity(0.9), radius: 1.5, y: 0.5)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .frame(
                                width: away.width == 0 ? nil : roomBeside,
                                alignment: away.width > 0 ? .leading : .trailing
                            )
                            .fixedSize()
                            .offset(y: spotlight.isOnTeam ? 22 : 16)
                    }
                }
                .offset(spotlight.isSettled ? away : .zero)
        }
    }
}

extension SpotlitSlotModifier {
    @ViewBuilder fileprivate func dotBeside(_ spotlight: FieldSpotlight) -> some View {
        if spotlight.isOnTeam {
            Circle().fill(Color(hex: colors.primary))
                .overlay { Circle().strokeBorder(Color(hex: colors.secondary), lineWidth: 2) }
                .overlay {
                    Text(verbatim: spotlight.benchNumber.map(String.init) ?? "").font(
                        .caption.bold()
                    )
                    .foregroundStyle(Color(hex: readableTextOn(colors.primary)))
                }
                .overlay { Circle().strokeBorder(.white, lineWidth: 2).padding(-5) }
        } else {
            Circle().fill(Color.gray.opacity(0.7))
        }
    }
}

/// Keeps the tab bar's backing painted as the rest of this field while it is on screen.
private struct TabBarFieldPublisher: ViewModifier {
    @Environment(\.tabBarStore) private var store
    let field: FieldUnderTabBar?
    @State private var isVisible = false
    @State private var owner = UUID()

    func body(content: Content) -> some View {
        content
            .onAppear {
                isVisible = true
                store?.publishField(field, from: owner)
            }
            .onChange(of: field) { _, field in
                if isVisible { store?.publishField(field, from: owner) }
            }
            .onDisappear {
                isVisible = false
                store?.withdrawField(from: owner)
            }
    }
}

/// Field-specific press feedback. Only the touched player moves, so the response reads
/// as direct manipulation without making the whole formation bounce or delaying the
/// system sheet transition that follows the tap.
private struct FieldPlayerButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.92 : 1)
            .brightness(configuration.isPressed ? 0.08 : 0)
            .animation(DesignTokens.Motion.feedback, value: configuration.isPressed)
    }
}

/// A dashed ring and an arrow for a player shown in an injured starter's place, and the
/// designation for one who is listed hurt. Neither takes a tap from the dot under it.
private struct AvailabilityMarks: View {
    let designation: String?
    let movedUp: Bool
    /// Shorter than the text's line, so a badge level with the dot's top stays off the number.
    private static let badgeHeight: CGFloat = 11

    var body: some View {
        ZStack {
            if movedUp {
                Circle()
                    .stroke(.white, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2.5]))
                    .padding(-DepthChartFieldLayout.gap)
                badge("↑", fill: .white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .offset(x: DepthChartFieldLayout.markOverhang)
            }
            if let designation {
                badge(
                    designation,
                    fill: designation == "Q"
                        ? DesignTokens.Colors.warning : DesignTokens.Colors.statusInjured
                )
                .frame(
                    maxWidth: .infinity, maxHeight: .infinity,
                    alignment: movedUp ? .topLeading : .topTrailing
                )
                .offset(
                    x: movedUp
                        ? -DepthChartFieldLayout.markOverhang : DepthChartFieldLayout.markOverhang)
            }
        }
        // The dot doesn't grow with the text size, so a badge that did would cover its number.
        .dynamicTypeSize(...DynamicTypeSize.large)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func badge(_ text: String, fill: Color) -> some View {
        Text(text)
            .font(.caption2.weight(.heavy))
            .foregroundStyle(.black)
            .padding(.horizontal, DesignTokens.Spacing.xs)
            .frame(minWidth: 15)
            .frame(height: Self.badgeHeight)
            .background(fill, in: Capsule())
            .fixedSize()
    }
}

// The rotation is applied before slotDot adds its position/name label overlay, so the
// circle has the familiar Home Screen jiggle without making text wobble or moving the
// 44-point Button hit target. Each modifier owns its tiny animation phase; the tested
// policy decides whether it runs and supplies the stable stagger.
private struct PlayerDotWiggleModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The dot's current rotation, and the only animated value. Driving `rotationEffect`
    /// from one number (rather than mapping a Bool through the live policy) is what lets
    /// the stop below animate the rotation back to rest.
    @State private var wiggleAngle: Double = 0

    let isEditing: Bool
    let index: Int

    private var motion: PlayerDotWiggleMotion? {
        PlayerDotWigglePolicy.motion(
            isEditing: isEditing,
            reduceMotion: reduceMotion
                || ProcessInfo.processInfo.arguments.contains("UI_TESTING_REDUCE_MOTION"),
            index: index
        )
    }

    func body(content: Content) -> some View {
        content
            .rotationEffect(.degrees(wiggleAngle), anchor: .bottom)
            .onAppear { updateAnimation() }
            .onChange(of: isEditing) { _, _ in updateAnimation() }
            .onChange(of: reduceMotion) { _, _ in updateAnimation() }
    }

    /// A `repeatForever` animation is only ended by changing the animated value
    /// again under a *non-repeating* animation. Both earlier forms — a bare
    /// `flag = false`, and `.animation(_:value:)` — left the repeating transaction
    /// attached, so the dots kept wiggling after edit mode ended. Stopping here animates
    /// this dot back to 0 and replaces the repeating animation with a one-shot.
    private func updateAnimation() {
        guard let motion else {
            withAnimation(DesignTokens.Motion.feedback) {
                wiggleAngle = 0
            }
            return
        }
        wiggleAngle = -motion.angle
        withAnimation(
            .easeInOut(duration: motion.duration)
                .delay(motion.delay)
                .repeatForever(autoreverses: true)
        ) {
            wiggleAngle = motion.angle
        }
    }
}

private struct SidelineSlideEffect: GeometryEffect {
    var x: CGFloat

    var animatableData: CGFloat {
        get { x }
        set { x = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: x, y: 0))
    }
}
