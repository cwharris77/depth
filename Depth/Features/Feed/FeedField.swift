import SwiftUI

/// The field over the feed, playing the story the list is on. Tapping it opens that team's
/// depth chart.
struct FeedField: View {
    /// The whole field is drawn, and the part around the player shows.
    private static let fieldHeight: CGFloat = 330
    private static let height: CGFloat = 230

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let model: FeedTabModel
    /// Whether scrolling changes what the field shows.
    let followsList: Bool
    let onOpenOnField: (TeamEvent) -> Void

    @State private var settled: FieldCue?

    private var showsAvailability: Bool {
        DepthEnvironment.featureFlags.isEnabled(.personalChart)
            && DepthEnvironment.featureFlags.isEnabled(.fieldAvailability)
    }

    var body: some View {
        // The list says the same in words, which is all that fits at the largest sizes.
        if !dynamicTypeSize.isAccessibilitySize {
            if let cue = model.fieldCue {
                tappable(cue.event.teamId, cue: cue)
                    .overlay(alignment: .bottomTrailing) {
                        if followsList, model.topic == .lineups { pauseButton }
                    }
                    .task(
                        id: Playback(
                            cue: cue, isReady: model.rosters[cue.event.teamId] != nil,
                            repeats: followsList && model.isAutoplayOn)
                    ) { await play(cue) }
            } else if model.list.state == .loading {
                // Holds the field's place, so the tabs under it stay put.
                Color.white.opacity(0.04).frame(height: Self.height).accessibilityHidden(true)
            } else if let teamId = model.restingTeamId {
                // A topic with no news keeps the field, so the page is the same height on each.
                tappable(teamId, cue: nil)
            }
        }
    }

    @ViewBuilder private func tappable(_ teamId: String, cue: FieldCue?) -> some View {
        let label = "\(model.teams[teamId]?.name ?? "Team") depth chart"
        Group {
            if let cue {
                Button {
                    onOpenOnField(cue.event)
                } label: {
                    field(teamId, cue: cue).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } else {
                field(teamId, cue: nil)
                    .accessibilityElement(children: .ignore)
            }
        }
        .coachmarkAnchor(.feedField)
        .accessibilityLabel(label)
        .accessibilityIdentifier("feed-field")
        .task(id: teamId) { await model.loadFieldRoster(teamId) }
    }

    private struct Playback: Hashable {
        let cue: FieldCue
        let isReady: Bool
        let repeats: Bool
    }

    private func play(_ cue: FieldCue) async {
        guard model.rosters[cue.event.teamId] != nil, cue.event.isLineupChange else { return }
        repeat {
            if settled != cue {
                guard (try? await Task.sleep(for: .milliseconds(350))) != nil else { return }
                withAnimation(reduceMotion ? nil : DesignTokens.Motion.formation) { settled = cue }
            }
            // Pausing or scrolling on cancels this. A paused change rests on the new lineup.
            guard followsList, model.isAutoplayOn, !reduceMotion,
                (try? await Task.sleep(for: .seconds(3))) != nil
            else { return }
            withAnimation(DesignTokens.Motion.formation) { settled = nil }
            guard (try? await Task.sleep(for: .milliseconds(650))) != nil else { return }
        } while !Task.isCancelled
    }

    private var pauseButton: some View {
        Button {
            model.toggleAutoplay()
        } label: {
            Image(systemName: model.isAutoplayOn ? "pause.fill" : "play.fill")
                .font(.footnote.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(.black.opacity(0.6), in: Circle())
                .frame(width: 48, height: 48)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(model.isAutoplayOn ? "Pause autoplay" : "Resume autoplay")
        .accessibilityIdentifier("feed-autoplay")
    }

    private func field(_ teamId: String, cue: FieldCue?) -> some View {
        GeometryReader { proxy in
            if let snapshot = model.rosters[teamId] {
                let event = cue?.event
                let lineup = event.flatMap {
                    FeedLineup.make(
                        event: $0, snapshot: snapshot, showsAvailability: showsAvailability)
                }
                DepthChartFieldView(
                    snapshot: snapshot,
                    unit: lineup?.unit ?? event.map { unit(of: $0) } ?? .offense,
                    formation: lineup?.formation, nameMode: .inlineOnly,
                    showsAvailability: showsAvailability,
                    spotlight: lineup.map {
                        FieldSpotlight(
                            slotKey: $0.slotKey, incomingName: $0.incomingName,
                            outgoingLabel: $0.outgoingLabel,
                            isSettled: settled == cue || reduceMotion
                                || event?.isLineupChange != true,
                            isBench: $0.isBench, benchNumber: $0.benchNumber,
                            isOnTeam: $0.isBench && !$0.hasLeft)
                    },
                    onSelectPlayer: { _ in }
                )
                .frame(height: Self.fieldHeight)
                .offset(y: -top(lineup, snapshot: snapshot, width: proxy.size.width))
                // Each change starts from the lineup before it, not from the last one's end.
                .id(cue)
            } else {
                Color.white.opacity(0.04)
            }
        }
        .frame(height: Self.height)
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func unit(of event: TeamEvent) -> Unit {
        event.payload.position.flatMap(Position.init(chartKey:))?.unit ?? .offense
    }

    /// Where the visible part of the field starts. The player who left stands behind his own
    /// side of the ball, so the spot sits high on offense and low on defense.
    private func top(_ lineup: FeedLineup?, snapshot: TeamSnapshot, width: CGFloat) -> CGFloat {
        guard let lineup else { return 0 }
        let spot = DepthChartFieldView.spotCenterY(
            lineup.slotKey, snapshot: snapshot, unit: lineup.unit, formation: lineup.formation,
            size: CGSize(width: width, height: Self.fieldHeight),
            showsAvailability: showsAvailability)
        let share = lineup.unit == .offense ? 0.3 : 0.68
        return min(max(spot - Self.height * share, 0), Self.fieldHeight - Self.height)
    }
}
