import Foundation

// Joins one team's current players to the season leaders file (RosterLeadersDTO) into the
// LeaderEntry list the pure `selectRosterLeaders` (Domain/RosterLeaders.swift) selects from.
// A rostered player with no line in the file gets no entry, so a season with no production
// yields an empty list rather than a card of blank categories.
// Each entry also carries the decoded Player so a leader row can open the profile. The
// leaders read has no depth-chart seat, so the player is mapped at rank 3, the same
// fallback the snapshot gives a special-teams-only player.
enum RosterLeadersMapper {
    static func map(players: [PlayerDTO], file: SeasonLeadersFileDTO) -> [LeaderEntry] {
        var dropped: [TeamSnapshotMapper.DroppedRow] = []
        return players.compactMap { dto in
            guard let line = file.players[dto.id] else { return nil }
            let total = { (field: String) in file.total(field, in: line) }
            return LeaderEntry(
                playerId: dto.id,
                name: dto.name,
                player: TeamSnapshotMapper.mapPlayer(dto, depthRank: 3, dropped: &dropped),
                stats: PlayerSeasonStats(
                    season: file.season, seasonType: .regular, teamAbbrev: nil, games: nil,
                    completions: total("completions"), attempts: total("attempts"),
                    passingYards: total("passing_yards"), passingTds: total("passing_tds"),
                    passingInterceptions: nil, carries: total("carries"),
                    rushingYards: total("rushing_yards"), rushingTds: total("rushing_tds"),
                    receptions: total("receptions"), targets: nil,
                    receivingYards: total("receiving_yards"),
                    receivingTds: total("receiving_tds"),
                    defTacklesSolo: nil, defSacks: nil, defInterceptions: nil, fgMade: nil,
                    fgAtt: nil,
                    defTackleAssists: nil, defTacklesForLoss: nil, defQbHits: nil,
                    defPassDefended: nil, defFumblesForced: nil, defTds: nil, defSafeties: nil,
                    fumbleRecoveries: nil, fumbleRecoveryTds: nil, puntReturns: nil,
                    puntReturnYards: nil, kickoffReturns: nil, kickoffReturnYards: nil,
                    specialTeamsTds: nil, penalties: nil, penaltyYards: nil, patMade: nil,
                    patAtt: nil, fgLong: nil, offenseSnaps: nil, offensePct: nil, defenseSnaps: nil,
                    defensePct: nil, specialTeamsSnaps: nil, specialTeamsPct: nil
                )
            )
        }
    }
}
