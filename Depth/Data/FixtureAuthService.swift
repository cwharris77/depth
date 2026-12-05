#if UITEST_FIXTURES
    import Foundation

    actor FixtureAuthService: DepthAuthServicing {
        private enum Failure: String {
            case rateLimited, expiredCode, offline
        }

        private let acceptedCode: String
        private let failure: Failure?
        private var user: DepthUser?
        private var accounts: [String: DepthUser] = [:]
        private var pendingEmail: String?
        private var observers: [UUID: AsyncStream<DepthUser?>.Continuation] = [:]

        init(arguments: [String]) {
            func value(after prefix: String) -> String? {
                arguments.first { $0.hasPrefix(prefix) }.map { String($0.dropFirst(prefix.count)) }
            }
            acceptedCode = value(after: "UI_TESTING_AUTH_CODE=") ?? "246802"
            failure = value(after: "UI_TESTING_AUTH_ERROR=").flatMap(Failure.init(rawValue:))
            if arguments.contains("UI_TESTING_AUTH_SIGNED_IN") {
                let seededUser = DepthUser(id: UUID(), email: "fixture@example.com")
                user = seededUser
                accounts[seededUser.email] = seededUser
            }
        }

        func sessionChanges() -> AsyncStream<DepthUser?> {
            let id = UUID()
            let (stream, continuation) = AsyncStream<DepthUser?>.makeStream(
                bufferingPolicy: .bufferingNewest(1))
            observers[id] = continuation
            continuation.yield(user)
            continuation.onTermination = { [weak self] _ in
                Task { await self?.removeObserver(id) }
            }
            return stream
        }

        func currentUser() -> DepthUser? { user }

        func sendEmailOtp(to email: String, shouldCreateUser: Bool) throws {
            if failure == .offline { throw DepthAuthError.offline }
            guard shouldCreateUser || accounts[email] != nil else {
                throw DepthAuthError.invalidEmail
            }
            // A rate-limited send simulates an earlier request whose code is still usable.
            pendingEmail = email
            if failure == .rateLimited { throw DepthAuthError.rateLimited() }
        }

        func verifyEmailOtp(email: String, code: String) throws -> DepthUser {
            if failure == .offline { throw DepthAuthError.offline }
            if failure == .expiredCode { throw DepthAuthError.expiredCode }
            guard pendingEmail == email, code == acceptedCode else {
                throw DepthAuthError.invalidCode
            }
            pendingEmail = nil
            let verified = accounts[email] ?? DepthUser(id: UUID(), email: email)
            accounts[email] = verified
            setUser(verified)
            return verified
        }

        func refreshSession() throws -> DepthUser {
            guard let user else { throw DepthAuthError.unauthenticated }
            return user
        }

        func signOut() { setUser(nil) }

        func deleteAccount() throws {
            guard let user else { throw DepthAuthError.unauthenticated }
            accounts.removeValue(forKey: user.email)
            pendingEmail = nil
            signOut()
        }

        private func setUser(_ user: DepthUser?) {
            self.user = user
            for observer in observers.values { observer.yield(user) }
        }

        private func removeObserver(_ id: UUID) { observers.removeValue(forKey: id) }
    }

    // The local-first writer retains edits; there is no remote account in a fixture process.
    /// Fails every request, so orders stay local. An empty successful listing would instead
    /// read as every synced order having been deleted.
    struct UnavailableOverrideSyncRemote: OverrideSyncRemote {
        func list(userId: UUID) async throws -> [ServerOverride] { throw DepthError.offline }
        func apply(userId: UUID, key: OverrideKey, ids: [String], editedAt: Int64) async throws
            -> ServerOverride
        {
            throw DepthError.offline
        }
    }

    struct NoOpDepthOverrideService: DepthOverrideServicing {
        func load(teamId: String) async throws -> [Position: [String]] { [:] }
        func loadAll() async throws -> [String: [Position: [String]]] { [:] }
        func save(teamId: String, position: String, playerIds: [String]) async throws {}
        func clear(teamId: String, position: String) async throws {}
    }
#endif
