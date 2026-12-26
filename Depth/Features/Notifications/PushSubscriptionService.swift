import Foundation
import Supabase

/// Everything the server should hold for this device. `token` is lowercase hex.
struct PushRegistration: Sendable, Equatable {
    let token: String
    /// The level of each team to notify about. A team that is off is left out, so an empty
    /// set turns the device off.
    let teams: [String: NotificationTier]
    let bundleId: String
    /// "sandbox" or "production": which APNs host can reach this build's token.
    let environment: String

    /// Internal builds are signed for development, so their tokens are only reachable
    /// through the APNs sandbox; store builds use production.
    static func apnsEnvironment(isInternalBuild: Bool) -> String {
        isInternalBuild ? "sandbox" : "production"
    }

    /// Identifies this registration in preferences. Teams are sorted because a dictionary
    /// has no stable order.
    var marker: String {
        let levels = teams.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value.rawValue)" }
        return "\(token)|\(levels.joined(separator: ","))"
    }
}

protocol PushSubscriptionServicing: Sendable {
    /// Replaces this device's whole set of teams. Safe to repeat.
    func register(_ registration: PushRegistration) async throws
}

/// The arguments of the `register_push_device_teams` function.
struct PushRegistrationParameters: Encodable {
    let token: String
    let teams: [String: String]
    let bundleId: String
    let environment: String

    init(_ registration: PushRegistration) {
        token = registration.token
        teams = registration.teams.mapValues(\.rawValue)
        bundleId = registration.bundleId
        environment = registration.environment
    }

    enum CodingKeys: String, CodingKey {
        case token = "p_token"
        case teams = "p_teams"
        case bundleId = "p_bundle_id"
        case environment = "p_environment"
    }
}

/// Calls the `register_push_device_teams` function, this build's only server entry point
/// for a device. No account is involved, so this works signed out.
struct SupabasePushSubscriptionService: PushSubscriptionServicing {
    let client: SupabaseClient

    func register(_ registration: PushRegistration) async throws {
        do {
            try await client.rpc(
                "register_push_device_teams", params: PushRegistrationParameters(registration)
            ).execute()
        } catch let error as URLError {
            throw error.isNetworkUnavailable
                ? DepthError.offline : DepthError.server(error.localizedDescription)
        } catch {
            throw DepthError.server("\(error)")
        }
    }
}

/// Test, preview and fixture-backend double: registers nothing.
struct NoOpPushSubscriptionService: PushSubscriptionServicing {
    func register(_ registration: PushRegistration) async throws {}
}
