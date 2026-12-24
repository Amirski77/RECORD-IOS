//
//  ReactionTests.swift
//  RECORDTests
//
//  Which emojis count as exactly one, and what the React button says.
//

import Testing
@testable import RECORD

@Suite("Reactions")
struct ReactionTests {

    @Test("One emoji of any kind is allowed", arguments: [
        "🔥", "❤️", "😴", "💩", "🦋",
        "👍🏽", "🤝🏿", "🫱🏻‍🫲🏿",               // skin tones
        "🇳🇱", "🇺🇿", "🏴󠁧󠁢󠁳󠁣󠁴󠁿", "🏳️‍🌈", "🏴‍☠️",        // flags
        "👨‍👩‍👧", "👩‍👩‍👧‍👦", "🧑‍🧑‍🧒", "👩🏻‍❤️‍💋‍👨🏿",      // families and couples
        "👩🏽‍🚀", "🏃🏾‍♀️‍➡️", "❤️‍🔥", "🐈‍⬛", "1️⃣", "™️"
    ])
    func allowed(_ text: String) {
        #expect(isOneEmoji(text))
    }

    @Test("Anything else is refused", arguments: [
        "", " ", "a", "Z", "1", "#", "é", "™", "ok", "fire", "🔥🔥", "🔥a", "a🔥", "🔥 ",
        "👍🏽👍🏽", "🇳🇱🇺🇿", "🔥\u{301}", "1\u{FE0F}", ":)", "привет", "你"
    ])
    func refused(_ text: String) {
        #expect(!isOneEmoji(text))
    }

    @Test("A quick one chosen on the keyboard is saved as the quick one")
    func quickOnesMatch() {
        #expect(reactionType(for: "🔥") == "fire")
        #expect(reactionType(for: "❤️") == "heart")
        #expect(reactionType(for: "🦋") == "🦋")
    }

    @Test("Old reactions, saved as words, still show their emoji")
    func oldReactions() {
        #expect(quickReactions.map(emoji(for:)) == ["🔥", "❤️", "😴", "💩"])
        #expect(emoji(for: "🦋") == "🦋")
        #expect(emoji(for: "nonsense") == "❓")
    }

    @Test("The button shows the three most used, then the total")
    func summary() {
        #expect(reactionSummary([:]) == "")
        #expect(reactionSummary(["fire": 1]) == "🔥 1")
        #expect(reactionSummary(["fire": 1, "🦋": 4, "poop": 2, "heart": 3]) == "🦋❤️💩 10")
        // all equal: quick ones first, in their own order
        #expect(reactionSummary(["🦋": 1, "poop": 1, "heart": 1, "fire": 1]) == "🔥❤️💩 4")
    }
}
