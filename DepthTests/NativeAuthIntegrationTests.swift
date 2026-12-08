import Foundation
import Supabase
import Testing

@testable import Depth

// Full native account journey against `supabase start` and Mailpit: real SDK OTP, owner RPC,
// fresh-AMR Edge Function deletion, and cascade verification. The current local CLI runtime
// auto-discovers account-delete; no separate `supabase functions serve` process is required.
// Every run owns a random user.
@Test(.enabled(if: LocalSupabase.isReachable)) func nativeOtpOverrideAndDeletionJourney()
    async throws
{
    let serviceClient = LocalSupabase.client(key: try LocalSupabase.serviceRoleKey())
    let appClient = LocalSupabase.client(key: LocalSupabase.anonKey)
    let email = "t7-native-\(UUID().uuidString)@example.com".lowercased()
    let fixtureUser = try await serviceClient.auth.admin.createUser(
        attributes: AdminUserAttributes(email: email, emailConfirm: true)
    )

    do {
        let authService = SupabaseDepthAuthService(client: appClient)
        let remote = SupabaseOverrideSyncRemote(client: appClient)
        try await authService.sendEmailOtp(to: email, shouldCreateUser: false)
        let code = try await localMailpitCode(for: email)
        let user = try await authService.verifyEmailOtp(email: email, code: code)
        #expect(user.id == fixtureUser.id)

        let key = OverrideKey(teamId: "bills", position: "QB")
        let saved = try await remote.apply(
            userId: user.id, key: key, ids: ["native-player-a", "native-player-b"],
            editedAt: 1_000)
        #expect(saved.ids == ["native-player-a", "native-player-b"])
        #expect(try await remote.list(userId: user.id) == [saved])
        try await authService.deleteAccount()

        await #expect(throws: AuthError.self) {
            _ = try await serviceClient.auth.admin.getUserById(fixtureUser.id)
        }

        struct OverrideId: Decodable { let userId: UUID }
        let remaining: [OverrideId] = try await serviceClient.from("depth_overrides")
            .select("user_id")
            .eq("user_id", value: fixtureUser.id)
            .execute().value
        #expect(remaining.isEmpty)
    } catch {
        try? await serviceClient.auth.admin.deleteUser(id: fixtureUser.id)
        throw error
    }
}

// the test account signs in with a fixed code and needs no mailbox.
// Proves both service branches against a real local GoTrue: the send step is a no-op (no
// Mailpit message for that address appears) and verification is a password grant, not an
// OTP check. `enable_confirmations` is false locally, so signUp alone yields a session and
// no service-role key is needed.
@Test(.enabled(if: LocalSupabase.isReachable))
func reviewDemoAccountSignsInWithTheFixedCodeAndNoEmail()
    async throws
{
    let email = ReviewDemoAccount.email
    let code = "123456"
    let setupClient = LocalSupabase.client(key: LocalSupabase.anonKey)
    // The address is fixed and this DB is shared across runs, so a prior run may already
    // own it — signUp then fails and a plain sign-in is the path.
    if (try? await setupClient.auth.signUp(email: email, password: code)) == nil {
        _ = try await setupClient.auth.signIn(email: email, password: code)
    }

    let service = SupabaseDepthAuthService(client: LocalSupabase.client(key: LocalSupabase.anonKey))

    try await service.sendEmailOtp(to: email, shouldCreateUser: false)

    #expect(try await localMailpitRecipients().contains(email) == false)

    let user = try await service.verifyEmailOtp(email: email, code: code)
    #expect(user.email == email)
}

private func localMailpitRecipients() async throws -> [String] {
    struct Inbox: Decodable { let messages: [Message] }
    struct Message: Decodable {
        let to: [Recipient]
        enum CodingKeys: String, CodingKey { case to = "To" }
    }
    struct Recipient: Decodable {
        let address: String
        enum CodingKeys: String, CodingKey { case address = "Address" }
    }

    let (data, response) = try await URLSession.shared.data(
        from: URL(string: "http://127.0.0.1:54324/api/v1/messages")!
    )
    guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
        throw DepthError.server("Mailpit unavailable")
    }
    return try JSONDecoder().decode(Inbox.self, from: data)
        .messages.flatMap { $0.to.map(\.address) }
}

private func localMailpitCode(for email: String) async throws -> String {
    struct Inbox: Decodable { let messages: [Message] }
    struct Message: Decodable {
        let to: [Recipient]
        let subject: String
        let snippet: String

        enum CodingKeys: String, CodingKey {
            case to = "To"
            case subject = "Subject"
            case snippet = "Snippet"
        }
    }
    struct Recipient: Decodable {
        let address: String
        enum CodingKeys: String, CodingKey { case address = "Address" }
    }

    for _ in 0..<30 {
        let (data, response) = try await URLSession.shared.data(
            from: URL(string: "http://127.0.0.1:54324/api/v1/messages")!
        )
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw DepthError.server("Mailpit unavailable")
        }
        let inbox = try JSONDecoder().decode(Inbox.self, from: data)
        if let message = inbox.messages.first(where: {
            $0.subject == "Your verification code for The Sticks"
                && $0.to.contains(where: { $0.address == email })
        }), let code = sixDigitCode(in: message.snippet) {
            return code
        }
        try await Task.sleep(for: .milliseconds(100))
    }
    throw DepthError.server("OTP email did not arrive")
}

private func sixDigitCode(in text: String) -> String? {
    let expression = try? NSRegularExpression(pattern: #"\b\d{6}\b"#)
    let range = NSRange(text.startIndex..<text.endIndex, in: text)
    guard let match = expression?.firstMatch(in: text, range: range),
        let codeRange = Range(match.range, in: text)
    else { return nil }
    return String(text[codeRange])
}
