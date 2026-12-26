//
//  Session.swift
//  RECORD
//
//  Who is logged in. Created once in RootView, shared by every tab.
//
//  Deliberately small: identity only. Streaks live in ContentView, posts live
//  in ProfileView. This holds the things more than one tab needs.
//

import Foundation
import SwiftUI
import Supabase
import Combine

/// How far someone has got. RootView shows one page for each.
enum AccountState: Equatable {
    case checking        // asking the server
    case signedOut
    case needsUsername   // the server answered: this person has no profile
    case unreachable     // the server didn't answer, so we don't know
    case ready
}

nonisolated struct ProfileRow: Decodable, Equatable {
    let username: String
    let avatar_url: String?
}

/// The server calls Session makes. Tests swap in fake ones.
struct AccountServer {
    /// The person's profile, or nil when the server says there is none.
    /// Throws when the server gave no real answer. Those two must never mix.
    var findProfile: (UUID) async throws -> ProfileRow?
    var isAvailable: (String) async -> Bool
    var createProfile: (UUID, String) async throws -> Void

    static let live = AccountServer(
        findProfile: { id in
            let token = try await supabase.auth.session.accessToken
            // The token goes on by hand. Without it, a login that can't be
            // renewed is sent as "nobody", and nobody sees an empty list,
            // which looks exactly like "no profile". With it, that's an error.
            let rows: [ProfileRow] = try await supabase
                .from("profiles")
                .select("username, avatar_url")
                .eq("id", value: id)
                .setHeader(name: "Authorization", value: "Bearer \(token)")
                .execute()
                .value
            return rows.first
        },
        isAvailable: { await Username.isAvailable($0) },
        createProfile: { id, name in
            try await supabase
                .from("profiles")
                .insert(["id": id.uuidString.lowercased(), "username": name])
                .execute()
        }
    )
}

@MainActor
final class Session: ObservableObject {
    @Published private(set) var account: AccountState = .checking
    @Published var userID: String = ""
    @Published var username: String = ""
    @Published var avatarURL: String?
    @Published var todayCover: String?     // cover of the song you posted today

    /// Goes up by one when an invite link connects two people. Screens watch it
    /// to reload, since the new friendship happened outside any of them.
    @Published var friendsVersion = 0

    /// Runs just before the app itself appears. RootView starts the opening here.
    var onReady: () -> Void = {}

    private let server: AccountServer
    private let defaults: UserDefaults
    private let patience: Duration         // how long a blank page may last

    /// The last person we know has a profile. They go straight into the app,
    /// even with no connection. Anyone else waits for the server's answer.
    private static let knownKey = "accountWithProfile"

    init(server: AccountServer? = nil,
         defaults: UserDefaults = .standard,
         patience: Duration = .seconds(10)) {
        self.server = server ?? .live
        self.defaults = defaults
        self.patience = patience
    }

    /// Someone is logged in. Safe to call more than once for the same person.
    func signedIn(as id: UUID) async {
        let newID = id.uuidString.lowercased()
        if newID != userID || account == .signedOut {
            clear()
            userID = newID
            if defaults.string(forKey: Self.knownKey) == newID {
                becomeReady()
            } else {
                account = .checking
            }
        }
        await refresh()
    }

    func signedOut() {
        clear()
        account = .signedOut
    }

    /// Asks the server for this person's profile and moves to the right page.
    func refresh() async {
        guard let id = UUID(uuidString: userID) else { return }
        let asked = userID

        // A slow connection can hang for a minute. Offer the retry page sooner.
        // If the answer still comes, it is used.
        let timer = Task {
            try await Task.sleep(for: patience)
            if account == .checking, userID == asked { account = .unreachable }
        }
        defer { timer.cancel() }

        do {
            let row = try await server.findProfile(id)
            guard userID == asked else { return }   // logged out while waiting
            if let row {
                username = row.username
                avatarURL = row.avatar_url
                defaults.set(asked, forKey: Self.knownKey)
                becomeReady()
            } else {
                defaults.removeObject(forKey: Self.knownKey)
                account = .needsUsername
            }
        } catch {
            guard userID == asked else { return }
            switch account {
            case .ready:
                // Only opening the app or logging in runs this, so pulling down can't retry it.
                AppLog.loud("session refresh", error, say: "Couldn't load your account. Close the app and open it again.")
            case .checking:
                AppLog.quiet("session refresh", error)
                account = .unreachable
            default:
                AppLog.quiet("session refresh", error)
            }
        }
    }

    /// Creates the profile. Returns what to tell the person, or nil if it worked.
    func chooseUsername(_ typed: String) async -> String? {
        let name = typed.trimmingCharacters(in: .whitespaces)
        if let problem = Username.shapeProblem(name) { return problem }
        guard let id = UUID(uuidString: userID) else { return "Log out and try again." }
        let asked = userID

        guard await server.isAvailable(name) else {
            return await alreadyHasProfile() ? nil : Username.takenMessage(name)
        }

        do {
            try await server.createProfile(id, name)
        } catch {
            AppLog.quiet("create profile", error)
            if (error as? PostgrestError)?.code == "23505" {     // already exists
                return await alreadyHasProfile() ? nil : Username.justTakenMessage
            }
            if error is URLError {
                return "No connection. Check your internet and try again."
            }
            return "Couldn't save your username. Try again."
        }

        guard userID == asked else { return nil }
        username = name
        defaults.set(asked, forKey: Self.knownKey)
        becomeReady()
        return nil
    }

    /// If the connection drops after the server saved the name but before we
    /// hear back, the second try finds the name taken by this same person.
    private func alreadyHasProfile() async -> Bool {
        await refresh()
        return account == .ready
    }

    private func becomeReady() {
        guard account != .ready else { return }
        onReady()
        account = .ready
    }

    private func clear() {
        userID = ""
        username = ""
        avatarURL = nil
        todayCover = nil
    }
}
