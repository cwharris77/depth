import Foundation

/// One position on one team.
struct OverrideKey: Codable, Hashable, Sendable {
    let teamId: String
    let position: String
}

/// A position's custom order and when it was chosen. Empty `ids` is a reset.
struct OverrideRecord: Codable, Equatable, Sendable {
    var ids: [String]
    /// Epoch milliseconds. Zero for an order saved before edit times were kept.
    var editedAt: Int64
    var unsent: Bool
    /// The account the order belongs to, or nil if it was made signed out.
    var owner: UUID?
}

/// The server's copy of one position.
struct ServerOverride: Equatable, Sendable {
    let key: OverrideKey
    let ids: [String]
    let editedAt: Int64
}

/// Reconciliation rules for custom depth orders: per position the newest edit wins, resets
/// are kept as records, and one account's orders are never sent as another's.
struct OverrideSyncState: Codable, Equatable, Sendable {
    /// team id -> position -> player ids, the shape the field renders from.
    typealias Visible = [String: [String: [String]]]

    private(set) var records: [OverrideKey: OverrideRecord] = [:]
    /// Records set aside while a different account is signed in.
    private(set) var stash: [UUID: [OverrideKey: OverrideRecord]] = [:]

    var visible: Visible {
        var result: Visible = [:]
        for (key, record) in records where !record.ids.isEmpty {
            result[key.teamId, default: [:]][key.position] = record.ids
        }
        return result
    }

    /// Adopts orders written to the visible store without going through this state. Their
    /// edit time is unknown, so any server copy is newer.
    mutating func reconcile(visible: Visible) {
        for (teamId, positions) in visible {
            for (position, ids) in positions {
                let key = OverrideKey(teamId: teamId, position: position)
                if records[key]?.ids != ids {
                    records[key] = OverrideRecord(ids: ids, editedAt: 0, unsent: true, owner: nil)
                }
            }
        }
        for (key, record) in records
        where !record.ids.isEmpty && visible[key.teamId]?[key.position] == nil {
            records[key] = nil
        }
    }

    mutating func edit(_ key: OverrideKey, ids: [String], at now: Int64, owner: UUID?) {
        if let owner { activate(owner) }
        let previous = records[key]
        if owner == nil, let previous, let previousOwner = previous.owner, previous.unsent {
            setAside(previous, key, for: previousOwner)
        }
        // Never earlier than the value it replaces, even if the device clock moved back.
        records[key] = OverrideRecord(
            ids: ids, editedAt: max(now, (previous?.editedAt ?? 0) + 1), unsent: true, owner: owner)
    }

    /// Makes `user` the account the active records belong to: other accounts' records are set
    /// aside, this account's are restored, and signed-out edits join it.
    mutating func activate(_ user: UUID) {
        for (key, record) in records {
            if let owner = record.owner, owner != user {
                setAside(record, key, for: owner)
                records[key] = nil
            }
        }
        for (key, record) in stash.removeValue(forKey: user) ?? [:] {
            if let current = records[key], current.editedAt >= record.editedAt { continue }
            records[key] = record
        }
        for (key, record) in records where record.owner == nil {
            records[key]?.owner = user
            records[key]?.unsent = true
        }
    }

    func pending(for user: UUID) -> [(key: OverrideKey, record: OverrideRecord)] {
        records.filter { $0.value.owner == user && $0.value.unsent }
            .map { (key: $0.key, record: $0.value) }
            .sorted { ($0.key.teamId, $0.key.position) < ($1.key.teamId, $1.key.position) }
    }

    /// Settles the record that was sent with whatever the server answered. A record edited
    /// since it was sent stays unsent.
    mutating func acknowledge(_ sent: OverrideRecord, with server: ServerOverride) {
        guard records[server.key] == sent else { return }
        records[server.key] = OverrideRecord(
            ids: server.ids, editedAt: server.editedAt, unsent: false, owner: sent.owner)
    }

    /// Applies a full listing of `user`'s rows. `before` is the records as they were when the
    /// listing was requested.
    mutating func merge(
        _ rows: [ServerOverride], requestedWith before: [OverrideKey: OverrideRecord], user: UUID
    ) {
        for row in rows {
            if let local = records[row.key] {
                let newer = row.editedAt > local.editedAt
                guard newer || (!local.unsent && row.editedAt == local.editedAt) else { continue }
            }
            records[row.key] = OverrideRecord(
                ids: row.ids, editedAt: row.editedAt, unsent: false, owner: user)
        }
        // An order the server had acknowledged and no longer lists was deleted by a client
        // that removes rows to reset them.
        let listed = Set(rows.map(\.key))
        for (key, record) in records
        where record.owner == user && !record.unsent && !record.ids.isEmpty
            && before[key] == record && !listed.contains(key)
        {
            records[key] = nil
        }
    }

    private mutating func setAside(_ record: OverrideRecord, _ key: OverrideKey, for owner: UUID) {
        if let kept = stash[owner]?[key], kept.editedAt >= record.editedAt { return }
        stash[owner, default: [:]][key] = record
    }
}
