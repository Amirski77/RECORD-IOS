//
//  Reaction.swift
//  RECORD
//
//  Created by Amir Rashidov on 08.07.2026.
//

import Foundation
import Supabase

struct Reaction: Decodable {
    let post_id: Int
    let user_id: String
    let type: String
}

// Payload for inserting a new reaction (Encodable for Supabase insert).
struct NewReaction: Encodable {
    let post_id: Int
    let user_id: String
    let type: String
}

func fetchReactions(postIDs: [Int]) async -> [Reaction] {
    // No posts> No reaction to fetch
    guard !postIDs.isEmpty else { return [] }
    
    do {
        let reactions: [Reaction] = try await supabase
            .from("reactions")
            .select("post_id, user_id, type")
            .in("post_id", values: postIDs)
            .execute()
            .value
        return reactions
    } catch is CancellationError {
        return []
    } catch {
        AppLog.quiet("reactions load", error)
        return []
    }
}

// MARK: - The kinds of reaction
//
// The database keeps the four quick ones as words ("fire"). Any other reaction
// is kept as the emoji itself ("🦋"). Old reactions are words, so they still work.

// The four quick ones, in the order they are shown.
let quickReactions = ["fire", "heart", "sleepy", "poop"]

// What to show for a reaction.
func emoji(for type: String) -> String {
    switch type {
    case "fire":   "🔥"
    case "heart":  "❤️"
    case "sleepy": "😴"
    case "poop":   "💩"
    default:       isOneEmoji(type) ? type : "❓"
    }
}

// The other way round: what to save for an emoji. Choosing 🔥 on the keyboard
// is the same as tapping the quick one, so both count together.
func reactionType(for text: String) -> String {
    quickReactions.first { emoji(for: $0) == text } ?? text
}

// What VoiceOver says for each one. Nothing on screen uses words.
func reactionName(for type: String) -> String {
    switch type {
    case "fire":   "Fire"
    case "heart":  "Love it"
    case "sleepy": "Sleepy"
    case "poop":   "Trash"
    default:       type        // VoiceOver knows the name of every emoji
    }
}

// True for exactly one emoji. Swift counts what you see as one character, so 👨‍👩‍👧
// and 👍🏽 count as 1 even though each is stored as several code points.
// The server checks this again, and its answer is the one that counts.
func isOneEmoji(_ text: String) -> Bool {
    guard text.count == 1, let first = text.unicodeScalars.first else { return false }
    let parts = text.unicodeScalars

    // Nothing but emoji pieces: no accents stuck on top.
    let glue: Set<UInt32> = [0xFE0F, 0x200D, 0x20E3]     // "in colour", "joined to", keycap
    guard parts.allSatisfy({ part in
        part.properties.isEmoji || glue.contains(part.value) || (0xE0020...0xE007F).contains(part.value)
    }) else { return false }

    // "1" is part of 1️⃣, so Swift calls a plain 1 an emoji too. It isn't.
    if first.isASCII { return parts.contains { $0.value == 0x20E3 } }

    // Some, like ™, are plain text unless they are followed by "in colour".
    return first.properties.isEmojiPresentation || parts.count > 1
}

// MARK: - Counting

// Turn a flat list of reactions into: counts per post per type.
// Shape: [postID: [type: count]]  e.g. [42: ["fire": 3, "🦋": 1]]
func countReactions(_ reactions: [Reaction]) -> [Int: [String: Int]] {
    var counts: [Int: [String: Int]] = [:]
    for r in reactions {
        counts[r.post_id, default: [:]][r.type, default: 0] += 1
    }
    return counts
}

// What the React button says: the three most used, then how many in total.
// e.g. "🔥❤️🦋 12". Empty when nobody has reacted.
func reactionSummary(_ counts: [String: Int]) -> String {
    let used = counts.filter { $0.value > 0 }
    guard !used.isEmpty else { return "" }

    // When two are used equally, the quick ones go first, in their own order.
    func place(_ type: String) -> Int { quickReactions.firstIndex(of: type) ?? quickReactions.count }
    let sorted = used.keys.sorted { a, b in
        if used[a] != used[b] { return used[a]! > used[b]! }
        if place(a) != place(b) { return place(a) < place(b) }
        return a < b
    }
    let total = used.values.reduce(0, +)
    return sorted.prefix(3).map(emoji(for:)).joined() + " \(total)"
}

// Find MY reaction on each post: [postID: myType]  e.g. [42: "fire"]
func myReactions(_ reactions: [Reaction], myUserID: String) -> [Int: String] {
    var mine: [Int: String] = [:]
    for r in reactions where r.user_id == myUserID {
        mine[r.post_id] = r.type
    }
    return mine
}
