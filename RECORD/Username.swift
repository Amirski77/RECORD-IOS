//
//  Username.swift
//  RECORD
//
//  The rules for a username, shared by sign-up and "Choose a username".
//

import Foundation
import Supabase

enum Username {
    static let shapeMessage = "Usernames are 2–20 characters, using letters, numbers, dots or underscores."
    static let justTakenMessage = "That username was just taken. Try another."

    static func takenMessage(_ name: String) -> String {
        "“\(name)” is taken. Try another."
    }

    /// Mirrors the profiles_username_shape constraint, so the message comes
    /// from here rather than from Postgres.
    static func isWellFormed(_ name: String) -> Bool {
        (2...20).contains(name.count)
            && name.allSatisfy { c in
                c.isASCII && (c.isLetter || c.isNumber || c == "." || c == "_")
            }
    }

    /// What is wrong with how the name is written, or nil if it is fine.
    static func shapeProblem(_ name: String) -> String? {
        if name.isEmpty { return "Pick a username." }
        return isWellFormed(name) ? nil : shapeMessage
    }

    /// Case-insensitive, and callable before an account exists.
    ///
    /// A courtesy check so the common case gets a clear message. It is not the
    /// guard: profiles_username_lower_key is, and it settles the race between
    /// two people claiming one name at the same moment.
    static func isAvailable(_ name: String) async -> Bool {
        do {
            return try await supabase
                .rpc("username_available", params: ["u": name])
                .execute()
                .value
        } catch {
            // Couldn't ask. Let the attempt and the unique index decide
            // rather than blocking someone on a network blip.
            AppLog.quiet("username availability check", error)
            return true
        }
    }
}
