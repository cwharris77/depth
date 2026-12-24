import SwiftUI

/// An event's card with the story behind it, which is read once the card is on screen.
struct EventStoryCard: View {
    let event: TeamEvent
    let accent: Color
    let repository: DepthRepository

    @State private var story: EventStory?

    var body: some View {
        // What the event itself carries shows at once; the rest joins it.
        TeamEventCard(event: event, accent: accent, story: story ?? .make(event: event))
            .task(id: event.id) { story = await load() }
    }

    private func load() async -> EventStory {
        let teamId = event.teamId
        switch event.kind {
        case .injuries, .lineups:
            return .make(event: event, report: try? await repository.injuryReport(teamId: teamId))
        case .games, .records:
            return .make(
                event: event,
                schedule: try? await repository.teamSchedule(
                    teamId: teamId, season: event.payload.season))
        case .trades, .transactions:
            async let snapshot = try? repository.teamSnapshot(teamId: teamId)
            async let teams = try? repository.teams()
            let otherId = event.payload.otherTeamId
            return .make(
                event: event, snapshot: await snapshot,
                otherTeam: await teams?.first { $0.id == otherId })
        case .depth, .other: return .make(event: event)
        }
    }
}
