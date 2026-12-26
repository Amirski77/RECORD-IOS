//
//  Invites.swift
//  RECORD
//
//  Invite links. Sending someone your link is the consent — redeeming it
//  connects both sides immediately, with no pending step.
//

import Foundation
import Supabase

/// Your personal invite code. Created on first call, stable after that.
func fetchMyInviteCode() async -> String? {
    do {
        return try await supabase
            .rpc("my_invite_code")
            .execute()
            .value
    } catch {
        await AppLog.loud("invite code", error, say: "Couldn't create your invite link.")
        return nil
    }
}

struct RedeemResult: nonisolated Decodable {
    let ok: Bool
    let username: String?
    let reason: String?

    /// What to tell the person who tapped the link.
    var message: String {
        if ok, let username {
            return "You and \(username) are now connected."
        }
        switch reason {
        case "self":      return "That's your own invite link."
        case "not_found": return "That invite link isn't valid anymore."
        case "offline":   return "No connection. We'll try your invite again when you come back to the app."
        default:          return "Couldn't open that invite. Try again."
        }
    }
}

func redeemInvite(code: String) async -> RedeemResult {
    do {
        return try await supabase
            .rpc("redeem_invite", params: ["invite_code": code])
            .execute()
            .value
    } catch {
        AppLog.quiet("invite redeem", error)
        return RedeemResult(ok: false, username: nil, reason: error is URLError ? "offline" : nil)
    }
}

/// An invite link that was opened but not used yet. It is saved on the phone,
/// because someone new has to sign up and choose a username first, and they
/// might close the app halfway.
@MainActor
final class PendingInvite {
    private let defaults: UserDefaults
    private let redeem: (String) async -> RedeemResult
    private var isRedeeming = false

    private static let key = "pendingInvite"

    init(defaults: UserDefaults = .standard,
         redeem: @escaping (String) async -> RedeemResult = { await redeemInvite(code: $0) }) {
        self.defaults = defaults
        self.redeem = redeem
    }

    private(set) var code: String? {
        get { defaults.string(forKey: Self.key) }
        set { defaults.set(newValue, forKey: Self.key) }
    }

    /// Keeps the code from a recordapp.live/i/<code> link. Any other link is ignored.
    func save(from url: URL) {
        guard url.pathComponents.count >= 3, url.pathComponents[1] == "i" else { return }
        code = url.pathComponents[2]
    }

    /// Uses the saved invite once. Call it only for someone with a profile:
    /// the server can't connect two people when one of them has none.
    /// Returns nil when there was nothing to do.
    func use() async -> RedeemResult? {
        guard !isRedeeming, let current = code else { return nil }
        isRedeeming = true
        defer { isRedeeming = false }

        let result = await redeem(current)
        // No connection: keep it for later. A newer link may also have arrived.
        if result.reason != "offline", code == current { code = nil }
        return result
    }
}

func inviteURL(for code: String) -> URL? {
    URL(string: "https://recordapp.live/i/\(code)")
}
