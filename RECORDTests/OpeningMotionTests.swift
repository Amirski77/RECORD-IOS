//
//  OpeningMotionTests.swift
//  RECORDTests
//
//  The opening has to end exactly as the record on the Today page, or people
//  would see it jump.
//

import Testing
@testable import RECORD

@Suite("Opening animation")
struct OpeningMotionTests {

    @Test("Starts with the eye closed on a black screen")
    func start() {
        let m = OpeningMotion.at(0.5)
        #expect(m.labelHeight < 10)
        #expect(m.reveal == 0)
        #expect(m.vinylRadius == 59)
    }

    @Test("The eye is centred where the looking-around part loops")
    func loop() {
        let m = OpeningMotion.at(OpeningMotion.glanceEnd)
        #expect(m.eyeX == 0)
        #expect(m.eyeY == 0)
        #expect(m.travel == 0)
    }

    @Test("Closed, it is a clean line. Open, the eye and print are back")
    func thinLine() {
        #expect(OpeningMotion.at(0.3).isThinLine)
        #expect(OpeningMotion.at(2.11).isThinLine)      // the blink
        #expect(!OpeningMotion.at(1.2).isThinLine)
        #expect(!OpeningMotion.rest.isThinLine)
    }

    @Test("Asleep, it breathes between 1 and 1.03 every 4 seconds")
    func breathing() {
        #expect(abs(RecordEye.breath(at: 0) - 1) < 0.0001)
        #expect(abs(RecordEye.breath(at: 2) - 1.03) < 0.0001)
        #expect(abs(RecordEye.breath(at: 4) - 1) < 0.0001)
    }

    @Test("Ends as the record at rest")
    func end() {
        let m = OpeningMotion.at(OpeningMotion.end)
        #expect(m.travel == 1)
        #expect(m.reveal == 1)
        #expect(m.eyeRadius == 0)
        #expect(abs(m.spin) < 0.01)
        #expect(abs(m.plusScale - 1) < 0.01)
    }
}
