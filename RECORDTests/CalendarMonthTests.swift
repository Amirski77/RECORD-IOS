//
//  CalendarMonthTests.swift
//  RECORDTests
//
//  The diary calendar is only right if the 1st sits under the right weekday,
//  so pin a few months whose shape is known.
//

import Testing
@testable import RECORD

@Suite("Diary calendar")
struct CalendarMonthTests {

    @Test("December 2026 starts on a Tuesday and has 31 days")
    func december() throws {
        let m = try #require(CalendarMonth(key: "2026-12"))
        #expect(m.leadingBlanks == 1)
        #expect(m.days == 31)
        #expect(m.name == "December 2026")
    }

    @Test("a month starting on Monday has no blanks, one starting on Sunday has six")
    func edges() throws {
        let june = try #require(CalendarMonth(key: "2026-06"))
        let november = try #require(CalendarMonth(key: "2026-11"))
        #expect(june.leadingBlanks == 0)
        #expect(november.leadingBlanks == 6)
    }

    @Test("knows leap years")
    func leapYear() throws {
        let normal = try #require(CalendarMonth(key: "2027-02"))
        let leap = try #require(CalendarMonth(key: "2028-02"))
        #expect(normal.days == 28)
        #expect(leap.days == 29)
    }

    @Test("rejects junk", arguments: ["", "2026", "2026-13", "abc"])
    func junk(key: String) {
        #expect(CalendarMonth(key: key) == nil)
    }
}
