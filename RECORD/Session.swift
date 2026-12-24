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

@MainActor
final class Session: ObservableObject {
    @Published var userID: String = ""
    @Published var username: String = ""
    @Published var avatarURL: String?
    @Published var todayCover: String?     // cover of the song you posted today

    /// Goes up by one when an invite link connects two people. Screens watch it
    /// to reload, since the new friendship happened outside any of them.
    @Published var friendsVersion = 0

    private nonisolated struct Row: Decodable {
        let username: String
        let avatar_url: String?
    }

    // Reads the signed-in user's id from the local auth session, then their
    // profile row. Safe to call more than once.
    func refresh() async {
        do {
            let uid = try await supabase.auth.session.user.id
            userID = uid.uuidString.lowercased()

            let row: Row = try await supabase
                .from("profiles")
                .select("username, avatar_url")
                .eq("id", value: uid)
                .single()
                .execute()
                .value

            username = row.username
            avatarURL = row.avatar_url
        } catch {
            // Only opening the app or logging in runs this, so pulling down can't retry it.
            AppLog.loud("session refresh", error, say: "Couldn't load your account. Close the app and open it again.")
        }
    }

    func clear() {
        userID = ""
        username = ""
        avatarURL = nil
        todayCover = nil
    }
}
