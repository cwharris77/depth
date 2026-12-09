import Foundation
import Observation
import Supabase

protocol OverrideSyncRemote: Sendable {
    /// Every row `userId` has. Throws, never returns a partial or empty list, when the
    /// session is not that user's.
    func list(userId: UUID) async throws -> [ServerOverride]
    /// Writes the position if the edit is newer than the stored one, and returns the row
    /// that won. Empty `ids` is a reset.
    func apply(userId: UUID, key: OverrideKey, ids: [String], editedAt: Int64) async throws
        -> ServerOverride
}

/// Owns custom depth orders when they are synced by edit time: records each change with the
/// time it was made, keeps it until the server answers, and mirrors the result into
/// `UserPreferences`, which the field renders from.
@MainActor
@Observable
final class OverrideSyncService {
    /// Increments when a sync or edit changes the visible orders.
    private(set) var revision = 0

    private(set) var isSyncEnabled: Bool

    @ObservationIgnored private var state: OverrideSyncState
    @ObservationIgnored private var user: UUID?
    @ObservationIgnored private var running: Task<Void, Never>?
    @ObservationIgnored private var runAgain = false
    // Responses from before an account or preference change are no longer current.
    @ObservationIgnored private var syncGeneration = 0
    @ObservationIgnored private let preferences: UserPreferences
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let remote: any OverrideSyncRemote
    @ObservationIgnored private let now: () -> Date

    private static let key = "preferences.depthOverrideSync"
    private static let enabledKey = "preferences.depthOverrideSyncEnabled"

    init(
        preferences: UserPreferences,
        defaults: UserDefaults = .standard,
        remote: any OverrideSyncRemote,
        now: @escaping () -> Date = Date.init
    ) {
        self.preferences = preferences
        self.defaults = defaults
        self.remote = remote
        self.now = now
        isSyncEnabled =
            defaults.object(forKey: Self.enabledKey) == nil
            || defaults.bool(forKey: Self.enabledKey)
        state =
            defaults.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode(OverrideSyncState.self, from: $0) }
            ?? OverrideSyncState()
    }

    /// Saves a change locally. Empty `ids` is a reset. Call `sync` to send it.
    func record(teamId: String, position: Position, ids: [String], userId: UUID?) {
        updateUser(userId)
        state.reconcile(visible: preferences.rawOverrides)
        state.edit(
            OverrideKey(teamId: teamId, position: position.rawValue), ids: ids,
            at: Int64((now().timeIntervalSince1970 * 1000).rounded()), owner: userId)
        persist()
    }

    /// Stops any sync in progress from applying. Local orders stay as they are.
    func signedOut() {
        updateUser(nil)
    }

    /// Sets the device's preference, including while signed out. Enabling sync retries
    /// local changes and reconciles them against the current account.
    func setSyncEnabled(_ enabled: Bool, userId: UUID?) async {
        guard enabled != isSyncEnabled else { return }
        isSyncEnabled = enabled
        defaults.set(enabled, forKey: Self.enabledKey)
        syncGeneration += 1
        if let userId {
            await sync(userId: userId)
        } else {
            signedOut()
        }
    }

    private func updateUser(_ userId: UUID?) {
        guard user != userId else { return }
        user = userId
        syncGeneration += 1
    }

    /// Sends unsent changes, then applies the server's rows. Only one pass runs at a time; a
    /// call made during a pass queues one more. Failures leave changes unsent for next time.
    func sync(userId: UUID) async {
        updateUser(userId)
        // Establish ownership even while offline or disabled. Signed-out edits join the
        // account that signs in first, even if a different account enables sync later.
        state.reconcile(visible: preferences.rawOverrides)
        state.activate(userId)
        persist()
        guard isSyncEnabled else { return }
        if let running {
            runAgain = true
            await running.value
            return
        }
        let task = Task {
            repeat {
                runAgain = false
                await pass()
            } while runAgain
            running = nil
        }
        running = task
        await task.value
    }

    private func pass() async {
        guard isSyncEnabled, let user else { return }
        let generation = syncGeneration
        for (key, record) in state.pending(for: user) {
            guard syncGeneration == generation else { return }
            guard state.records[key] == record else { continue }
            guard
                let saved = try? await remote.apply(
                    userId: user, key: key, ids: record.ids, editedAt: record.editedAt)
            else { continue }
            guard syncGeneration == generation else { return }
            state.reconcile(visible: preferences.rawOverrides)
            state.acknowledge(record, with: saved)
            persist()
        }

        guard syncGeneration == generation else { return }
        let before = state.records
        guard let rows = try? await remote.list(userId: user), syncGeneration == generation else {
            return
        }
        state.reconcile(visible: preferences.rawOverrides)
        state.merge(rows, requestedWith: before, user: user)
        persist()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(state) {
            defaults.set(data, forKey: Self.key)
        }
        let visible = state.visible
        if visible != preferences.rawOverrides {
            preferences.replaceOverrides(visible)
            revision += 1
        }
    }
}

struct SupabaseOverrideSyncRemote: OverrideSyncRemote {
    let client: SupabaseClient

    private struct Row: Decodable {
        let teamId: String
        let position: String
        let playerIds: [String]
        let editedAtMs: Int64

        enum CodingKeys: String, CodingKey {
            case teamId = "team_id"
            case position
            case playerIds = "player_ids"
            case editedAtMs = "edited_at_ms"
        }

        var override: ServerOverride {
            ServerOverride(
                key: OverrideKey(teamId: teamId, position: position), ids: playerIds,
                editedAt: editedAtMs)
        }
    }

    func list(userId: UUID) async throws -> [ServerOverride] {
        struct Parameters: Encodable {
            let userId: UUID

            enum CodingKeys: String, CodingKey {
                case userId = "p_user_id"
            }
        }
        let rows: [Row] = try await client.rpc(
            "list_depth_overrides", params: Parameters(userId: userId)
        ).execute().value
        return rows.map(\.override)
    }

    func apply(userId: UUID, key: OverrideKey, ids: [String], editedAt: Int64) async throws
        -> ServerOverride
    {
        struct Parameters: Encodable {
            let userId: UUID
            let teamId: String
            let position: String
            let playerIds: [String]
            let editedAtMs: Int64

            enum CodingKeys: String, CodingKey {
                case userId = "p_user_id"
                case teamId = "p_team_id"
                case position = "p_position"
                case playerIds = "p_player_ids"
                case editedAtMs = "p_edited_at_ms"
            }
        }
        let row: Row = try await client.rpc(
            "sync_depth_override",
            params: Parameters(
                userId: userId, teamId: key.teamId, position: key.position, playerIds: ids,
                editedAtMs: editedAt)
        ).execute().value
        return row.override
    }
}
