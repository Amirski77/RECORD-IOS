//
//  AccountTests.swift
//  RECORDTests
//
//  Which page someone sees after logging in. The rule that matters most:
//  "Choose a username" appears only when the server says there is no profile,
//  never because the connection was bad.
//

import AuthenticationServices
import Foundation
import Supabase
import Testing
@testable import RECORD

private func emptyDefaults() -> UserDefaults {
    UserDefaults(suiteName: "test-\(UUID().uuidString)")!
}

/// A pretend server. Change `find` between steps to change its answer.
@MainActor
private final class FakeServer {
    var find: () async throws -> ProfileRow? = { nil }
    var available = true
    var createError: Error?
    var created: [String] = []

    var calls: AccountServer {
        AccountServer(
            findProfile: { _ in try await self.find() },
            isAvailable: { _ in self.available },
            createProfile: { _, name in
                if let error = self.createError { throw error }
                self.created.append(name)
            })
    }
}

private let offline = URLError(.notConnectedToInternet)
private let duplicate = PostgrestError(code: "23505", message: "duplicate key")
private let amir = ProfileRow(username: "amir", avatar_url: nil)

@MainActor
@Suite("Which page after logging in")
struct AccountStateTests {
    private let server = FakeServer()
    private let defaults = emptyDefaults()
    private let id = UUID()

    private func session(patience: Duration = .seconds(10)) -> RECORD.Session {
        RECORD.Session(server: server.calls, defaults: defaults, patience: patience)
    }

    @Test("a profile opens the app, and the opening starts once")
    func ready() async {
        server.find = { amir }
        let session = session()
        var openings = 0
        session.onReady = { openings += 1 }
        await session.signedIn(as: id)
        await session.signedIn(as: id)
        #expect(session.account == .ready)
        #expect(session.username == "amir")
        #expect(openings == 1)
    }

    @Test("no profile shows Choose a username, and again next time")
    func needsUsername() async {
        for _ in 1...2 {          // a new Session is a new launch
            let session = session()
            await session.signedIn(as: id)
            #expect(session.account == .needsUsername)
        }
    }

    @Test("no connection shows retry, never Choose a username")
    func unreachable() async {
        server.find = { throw offline }
        let session = session()
        await session.signedIn(as: id)
        #expect(session.account == .unreachable)

        server.find = { throw PostgrestError(code: "PGRST303", message: "JWT expired") }
        await session.refresh()
        #expect(session.account == .unreachable)

        server.find = { nil }
        await session.refresh()
        #expect(session.account == .needsUsername)
    }

    @Test("a connection that hangs offers retry, and a late answer still counts")
    func hanging() async throws {
        server.find = { try await Task.sleep(for: .milliseconds(600)); return amir }
        let session = session(patience: .milliseconds(50))
        let login = Task { await session.signedIn(as: id) }
        try await Task.sleep(for: .milliseconds(250))
        #expect(session.account == .unreachable)
        await login.value
        #expect(session.account == .ready)
    }

    @Test("someone who used the app before gets in without a connection")
    func knownPersonOffline() async {
        server.find = { amir }
        await session().signedIn(as: id)

        server.find = { throw offline }
        let nextLaunch = session()
        await nextLaunch.signedIn(as: id)
        #expect(nextLaunch.account == .ready)

        let someoneElse = session()
        await someoneElse.signedIn(as: UUID())
        #expect(someoneElse.account == .unreachable)
    }

    @Test("logging out while waiting ignores the late answer")
    func logOutWhileWaiting() async throws {
        server.find = { try await Task.sleep(for: .milliseconds(200)); return amir }
        let session = session()
        let login = Task { await session.signedIn(as: id) }
        try await Task.sleep(for: .milliseconds(50))
        session.signedOut()
        await login.value
        #expect(session.account == .signedOut)
        #expect(session.username.isEmpty)
    }
}

@MainActor
@Suite("Choose a username")
struct ChooseUsernameTests {
    private let server = FakeServer()

    private func newcomer() async -> RECORD.Session {
        let session = RECORD.Session(server: server.calls, defaults: emptyDefaults())
        await session.signedIn(as: UUID())
        return session
    }

    @Test("a good name is trimmed, saved, and opens the app")
    func works() async {
        let session = await newcomer()
        #expect(await session.chooseUsername(" amir ") == nil)
        #expect(server.created == ["amir"])
        #expect(session.username == "amir")
        #expect(session.account == .ready)
    }

    @Test("a badly written name never reaches the server", arguments: ["", "  ", "a", "has space", "no-dash"])
    func badShape(name: String) async {
        let session = await newcomer()
        #expect(await session.chooseUsername(name) != nil)
        #expect(server.created.isEmpty)
        #expect(session.account == .needsUsername)
    }

    @Test("taken before, and taken at the same moment")
    func taken() async {
        let session = await newcomer()
        server.available = false
        #expect(await session.chooseUsername("amir") == Username.takenMessage("amir"))

        server.available = true
        server.createError = duplicate
        #expect(await session.chooseUsername("amir") == Username.justTakenMessage)
        #expect(session.account == .needsUsername)
    }

    @Test("no connection says so and stays on the page")
    func offlineSave() async {
        let session = await newcomer()
        server.createError = offline
        #expect(await session.chooseUsername("amir")?.contains("No connection") == true)
        #expect(session.account == .needsUsername)
    }

    @Test("if the first try did save, the second one lets them in")
    func savedButNeverHeard() async {
        let session = await newcomer()
        server.createError = URLError(.networkConnectionLost)
        _ = await session.chooseUsername("amir")

        server.available = false       // taken, by this same person
        server.find = { amir }
        #expect(await session.chooseUsername("amir") == nil)
        #expect(session.account == .ready)
    }
}

@MainActor
@Suite("Invite links wait for a username")
struct PendingInviteTests {
    private let defaults = emptyDefaults()
    private let link = URL(string: "https://recordapp.live/i/abc23456")!

    @Test("survives closing the app, and is used once")
    func survivesAndIsUsedOnce() async {
        var used: [String] = []
        let redeem: (String) async -> RedeemResult = {
            used.append($0)
            return RedeemResult(ok: true, username: "leo", reason: nil)
        }
        PendingInvite(defaults: defaults, redeem: redeem).save(from: link)

        let nextLaunch = PendingInvite(defaults: defaults, redeem: redeem)
        #expect(await nextLaunch.use()?.ok == true)
        #expect(await nextLaunch.use() == nil)
        #expect(used == ["abc23456"])
    }

    @Test("is kept when there is no connection, dropped when it is not valid")
    func keptOffline() async {
        var reason = "offline"
        let invite = PendingInvite(defaults: defaults) { _ in
            RedeemResult(ok: false, username: nil, reason: reason)
        }
        invite.save(from: link)
        _ = await invite.use()
        #expect(invite.code == "abc23456")

        reason = "not_found"
        _ = await invite.use()
        #expect(invite.code == nil)
    }

    @Test("other links are ignored", arguments: ["https://recordapp.live/", "https://recordapp.live/privacy", "record://spotify-callback?code=1"])
    func otherLinks(url: String) {
        let invite = PendingInvite(defaults: defaults)
        invite.save(from: URL(string: url)!)
        #expect(invite.code == nil)
    }
}

@Suite("Sign in with Apple")
struct AppleSignInTests {

    @Test("the hash is the SHA-256 of the secret, in small hex letters")
    func nonceHash() {
        let nonce = AppleNonce()
        #expect(nonce.raw.count == 64)
        #expect(nonce.hashed.count == 64)
        #expect(nonce.hashed != nonce.raw)
        #expect(nonce.hashed.allSatisfy { "0123456789abcdef".contains($0) })
        #expect(AppleNonce().raw != nonce.raw, "every sign-in gets its own")
    }

    @Test("closing Apple's sheet is not an error, other failures are")
    func cancel() {
        #expect(AppleSignIn.isCancel(ASAuthorizationError(.canceled)))
        #expect(!AppleSignIn.isCancel(ASAuthorizationError(.failed)))
        #expect(!AppleSignIn.isCancel(offline))
    }
}
