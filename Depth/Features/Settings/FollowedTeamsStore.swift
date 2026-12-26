import Foundation
import Observation

/// Whose news the feed opens on, kept on this device: every team, or the favorite and the
/// teams picked beside it. Each picked team has its own notification level, which it keeps
/// until it is unfollowed.
@Observable
@MainActor
final class FollowedTeamsStore {
    /// How many teams it takes before All teams is suggested.
    static let manyTeams = 10

    /// The teams picked beside the favorite, oldest first. Kept while `showsAll` is on.
    private(set) var picked: [String]
    /// The levels that aren't Big moments, by picked team.
    private var tiers: [String: NotificationTier]
    private var showsAll: Bool
    private let preferences: UserPreferences

    init(preferences: UserPreferences) {
        self.preferences = preferences
        picked = preferences.followedTeamIds
        tiers = preferences.followedTeamTiers
        showsAll = preferences.feedShowsAllTeams
    }

    /// The favorite, which is always followed, then the picked teams.
    func teamIds(favorite: String?) -> [String] {
        guard let favorite else { return picked }
        return [favorite] + picked.filter { $0 != favorite }
    }

    /// The notification level of each team picked beside the favorite.
    func pickedTiers(favorite: String?) -> [String: NotificationTier] {
        Dictionary(
            uniqueKeysWithValues: Set(picked).subtracting([favorite].compactMap { $0 })
                .map { ($0, tiers[$0] ?? .bigMoments) })
    }

    /// Does nothing for a team that isn't picked.
    func setTier(_ tier: NotificationTier, for teamId: String) {
        guard picked.contains(teamId) else { return }
        tiers[teamId] = tier == .bigMoments ? nil : tier
        preferences.followedTeamTiers = tiers
    }

    /// Following nobody leaves nothing else to show.
    func showsAll(favorite: String?) -> Bool { showsAll || teamIds(favorite: favorite).isEmpty }

    func scope(favorite: String?) -> FeedScope {
        let ids = teamIds(favorite: favorite)
        if showsAll(favorite: favorite) { return .all }
        return ids.count == 1 ? .team(ids[0]) : .teams(ids.sorted())
    }

    /// "All teams", a division when it is exactly that, or a count.
    func summary(favorite: String?, teams: [Team]) -> String {
        let ids = Set(teamIds(favorite: favorite))
        if showsAll(favorite: favorite) { return "All teams" }
        if let one = teams.first(where: { ids.contains($0.id) }) {
            let division = teams.filter {
                $0.conference == one.conference && $0.division == one.division
            }
            if Set(division.map(\.id)) == ids, ids.count > 1 {
                return "\(one.conference) \(one.division)"
            }
        }
        return ids.count == 1 ? "1 team" : "\(ids.count) teams"
    }

    /// Following a team narrows the feed to the teams followed.
    func toggle(_ teamId: String, favorite: String?) {
        if let index = picked.firstIndex(of: teamId) {
            picked.remove(at: index)
            forgetUnpickedTiers()
            if teamIds(favorite: favorite).isEmpty { setShowsAll(true) }
        } else {
            picked.append(teamId)
            setShowsAll(false)
        }
        preferences.followedTeamIds = picked
    }

    /// Drops teams the league no longer lists, which have no card to unfollow them on.
    func keep(only teams: [Team], favorite: String?) {
        let known = Set(teams.map(\.id))
        guard !picked.allSatisfy(known.contains) else { return }
        picked.removeAll { !known.contains($0) }
        forgetUnpickedTiers()
        preferences.followedTeamIds = picked
        if teamIds(favorite: favorite).isEmpty { setShowsAll(true) }
    }

    private func forgetUnpickedTiers() {
        tiers = tiers.filter { picked.contains($0.key) }
        preferences.followedTeamTiers = tiers
    }

    func setShowsAll(_ on: Bool) {
        showsAll = on
        preferences.feedShowsAllTeams = on
    }
}
