//
//  Opening.swift
//  RECORD
//
//  The first few seconds of the day. The record wakes up, looks around for your
//  friends, sees you, and spins into its place on the Today page.
//
//  It is also the loading screen: while songs are still on their way, it keeps
//  looking left and right. Plays once a day. Tap to skip.
//

import SwiftUI
import Combine

// MARK: - When it plays

@MainActor
final class Opening: ObservableObject {
    @Published private(set) var isPlaying = false

    // Read by the animation on every frame, so they don't need to announce
    // changes. ContentView and the tab bar fill them in.
    var isReady = false               // today's songs have arrived
    var landsOnToday = true           // false once you've posted: goes to the tab bar
    var todayFrame: CGRect = .zero    // where the big record sits on screen
    var tabFrame: CGRect = .zero      // where the small one sits

    private static let key = "openingLastPlayed"

    /// Starts the animation if it hasn't played yet today (UTC, like posting).
    @discardableResult
    func playIfNewDay() -> Bool {
        guard !isPlaying, UserDefaults.standard.string(forKey: Self.key) != Self.today else {
            return false
        }
        countAsPlayed()
        isReady = false
        isPlaying = true
        return true
    }

    /// Logging in has its own animation, which takes the opening's place that day.
    func countAsPlayed() {
        UserDefaults.standard.set(Self.today, forKey: Self.key)
    }

    func finish() {
        isPlaying = false
    }

    private static var today: String {
        ISO8601DateFormatter.string(from: Date(),
                                    timeZone: TimeZone(identifier: "UTC")!,
                                    formatOptions: [.withFullDate])
    }
}

// MARK: - How it moves

/// Where every part of the record is at one moment. Give it a time in seconds
/// and it gives back the pose, so there is no hidden state to go wrong.
nonisolated struct OpeningMotion {
    var labelWidth: CGFloat
    var labelHeight: CGFloat
    var eyeX: CGFloat
    var eyeY: CGFloat
    var eyeRadius: CGFloat
    var eyeSquash: CGFloat
    var glint: Double
    var spin: Double
    var vinylRadius: CGFloat
    var plusScale: CGFloat
    var plusSpin: Double
    var travel: CGFloat      // 0 = middle of the screen, 1 = in its place
    var reveal: Double       // 0 = black, 1 = the app is showing

    // The looking-around part repeats between these two until songs arrive.
    static let glanceStart = 0.95
    static let glanceEnd = 2.0
    static let end = 3.9

    /// Too closed for the eye and the print to be readable.
    var isThinLine: Bool { labelHeight < 20 }

    /// Finished: a plain record with a plus on it.
    static let rest = OpeningMotion.at(60)

    static func at(_ t: Double) -> OpeningMotion {
        // The eye: opens, looks left, looks right, sees you, blinks.
        let blink = path(t, [(0, 0, 1), (2.02, 2.10, 0.03), (2.12, 2.24, 1)])
        let opened = t > 0.6 ? 5 + 113 * pop((t - 0.6) / 0.3) : 5
        let height = max(4, opened * blink)
        let radius = path(t, [(0, 0, 16), (1.86, 1.98, 21), (2.30, 2.50, 13), (3.42, 3.60, 0)])

        var x = path(t, [(0, 0, 0), (1.02, 1.14, -21), (1.45, 1.60, 21), (1.86, 1.96, 0)])
        var y = path(t, [(0, 0, 0), (1.02, 1.14, 5), (1.45, 1.60, -7), (1.86, 1.96, 0)])

        // Then the record spins, and the eye is dragged around with it.
        let turn = slow((t - 2.3) / 1.5)
        if t > 2.3 {
            let away = 21 * clamp((t - 2.3) / 0.2) * (1 - smooth((t - 2.95) / 0.45))
            let angle = (-90 + 900 * turn) * Double.pi / 180
            x = away * cos(angle)
            y = away * sin(angle)
        }

        return OpeningMotion(
            labelWidth: 118 * slow((t - 0.15) / 0.3),
            labelHeight: height,
            eyeX: x,
            eyeY: y,
            eyeRadius: radius,
            eyeSquash: clamp(height / (radius * 2.8 + 0.01)),
            glint: 1 - clamp((t - 2.95) / 0.3),
            spin: t > 2.3 ? -900 * (1 - turn) : 0,
            vinylRadius: t > 2.3 ? 59 + 97 * slow((t - 2.3) / 0.6) : 59,
            plusScale: t > 3.5 ? pop((t - 3.5) / 0.3) : 0,
            plusSpin: -90 * (1 - slow((t - 3.5) / 0.35)),
            travel: smooth((t - 2.95) / 0.6),
            reveal: slow((t - 3.3) / 0.5)
        )
    }

    // MARK: Speed curves, all from 0 to 1

    private static func clamp(_ x: Double) -> Double { min(1, max(0, x)) }

    /// Fast, then slows down.
    private static func slow(_ x: Double) -> Double { 1 - pow(1 - clamp(x), 3) }

    /// Slow, fast, slow.
    private static func smooth(_ x: Double) -> Double {
        let x = clamp(x)
        return x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2
    }

    /// Goes slightly too far, then settles.
    private static func pop(_ x: Double) -> Double {
        let x = clamp(x) - 1
        return 1 + 2.2 * x * x * x + 1.2 * x * x
    }

    /// Follows a list of moves: (starts at, arrives at, value).
    private static func path(_ t: Double, _ moves: [(Double, Double, Double)]) -> Double {
        var value = moves[0].2
        for (from, to, next) in moves {
            if t >= to {
                value = next
            } else if t > from {
                return value + (next - value) * smooth((t - from) / (to - from))
            } else {
                break
            }
        }
        return value
    }
}

// MARK: - What you see

struct OpeningView: View {
    let opening: Opening

    @State private var start = Date.now
    @State private var foundThem: Date?    // the moment the songs arrived
    @State private var isBlack = true      // Reduce Motion only
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            if reduceMotion {
                Color.recordBG.opacity(isBlack ? 1 : 0)
            } else {
                TimelineView(.animation) { context in
                    scene(OpeningMotion.at(time(at: context.date)), in: geo.size)
                }
            }
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture { opening.finish() }
        .accessibilityElement()
        .accessibilityLabel("Loading today's songs")
        .task { await play() }
    }

    private func scene(_ motion: OpeningMotion, in size: CGSize) -> some View {
        let middle = CGPoint(x: size.width / 2, y: size.height / 2)
        let measured = opening.landsOnToday ? opening.todayFrame : opening.tabFrame
        let isMeasured = measured.width > 0
        let place = isMeasured ? CGPoint(x: measured.midX, y: measured.midY) : middle
        let width = isMeasured ? measured.width : RecordFace.size
        let scale = 1 + (width / RecordFace.size - 1) * motion.travel

        return ZStack {
            Color.recordBG.opacity(1 - motion.reveal)
            RecordFace(motion: motion)
                .scaleEffect(scale)
                .position(x: middle.x + (place.x - middle.x) * motion.travel,
                          y: middle.y + (place.y - middle.y) * motion.travel)
                // In the tab bar it hands over to your cover, so it fades.
                .opacity(opening.landsOnToday ? 1 : 1 - motion.reveal)
        }
    }

    private func time(at date: Date) -> Double {
        if let foundThem {
            return OpeningMotion.glanceEnd + date.timeIntervalSince(foundThem)
        }
        let t = date.timeIntervalSince(start)
        let loop = OpeningMotion.glanceEnd - OpeningMotion.glanceStart
        guard t > OpeningMotion.glanceStart else { return t }
        return OpeningMotion.glanceStart
            + (t - OpeningMotion.glanceStart).truncatingRemainder(dividingBy: loop)
    }

    private func play() async {
        do {
            if reduceMotion {
                for _ in 0..<80 where !opening.isReady {      // 8 seconds at most
                    try await Task.sleep(for: .milliseconds(100))
                }
                withAnimation(.easeOut(duration: 0.35)) { isBlack = false }
                try await Task.sleep(for: .milliseconds(350))
            } else {
                try await Task.sleep(for: .seconds(OpeningMotion.glanceEnd))
                // No songs yet: look around again, six times at most.
                let loop = OpeningMotion.glanceEnd - OpeningMotion.glanceStart
                for _ in 0..<6 where !opening.isReady {
                    try await Task.sleep(for: .seconds(loop))
                }
                foundThem = .now
                try await Task.sleep(for: .seconds(OpeningMotion.end - OpeningMotion.glanceEnd + 0.05))
            }
            opening.finish()
        } catch {
            // Cancelled because it was skipped. Nothing to do.
        }
    }
}
