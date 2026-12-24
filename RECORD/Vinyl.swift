//
//  Vinyl.swift
//  RECORD
//
//  The record itself: grooves, a printed pink label, and the eye in the middle.
//  Everything is drawn in code, so it stays sharp at any size.
//

import SwiftUI
import UIKit

// MARK: - Grooves and light

/// The lines and the shine on a record. The light doesn't turn with the record,
/// because in a room it is the lamp that stays still.
struct VinylShine: View {
    var strength = 1.0

    var body: some View {
        AngularGradient(
            stops: [
                .init(color: .white.opacity(0), location: 0),
                .init(color: .white.opacity(0), location: 0.06),
                .init(color: .white.opacity(0.20 * strength), location: 0.11),
                .init(color: .white.opacity(0), location: 0.17),
                .init(color: .white.opacity(0), location: 0.56),
                .init(color: .white.opacity(0.16 * strength), location: 0.61),
                .init(color: .white.opacity(0), location: 0.67),
                .init(color: .white.opacity(0), location: 1)
            ],
            center: .center,
            angle: .degrees(-65)
        )
    }
}

struct Grooves: View {
    let color: Color
    let spacing: CGFloat

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            var radius = spacing
            while radius < size.width / 2 {
                let ring = Path(ellipseIn: CGRect(x: center.x - radius,
                                                  y: center.y - radius,
                                                  width: radius * 2,
                                                  height: radius * 2))
                context.stroke(ring, with: .color(color), lineWidth: spacing / 2)
                radius += spacing
            }
        }
    }
}

/// Plain black vinyl, no label.
struct BlankVinyl: View {
    let size: CGFloat

    var body: some View {
        Circle()
            .fill(Color.recordVinyl)
            .overlay { Grooves(color: .recordGroove, spacing: max(2, size / 85)) }
            .overlay { VinylShine() }
            .clipShape(.circle)
            .overlay { Circle().strokeBorder(.white.opacity(0.10), lineWidth: 1) }
            .frame(width: size, height: size)
    }
}

// MARK: - The big record

/// The record on the Today page, 310 points wide. The opening animation draws
/// this same view, which is why one can turn into the other without a jump.
struct RecordFace: View {
    static let size: CGFloat = 310
    static let labelSize: CGFloat = 118

    var motion: OpeningMotion = .rest

    var body: some View {
        ZStack {
            BlankVinyl(size: Self.size)
                .mask {
                    Circle().frame(width: motion.vinylRadius * 2,
                                   height: motion.vinylRadius * 2)
                }
                .opacity(motion.vinylRadius > Self.labelSize / 2 ? 1 : 0)

            // Almost closed, squashed letters look like dirt, so show a clean line.
            RecordLabel(motion: motion, isBare: motion.isThinLine)
        }
        .frame(width: Self.size, height: Self.size)
    }
}

/// The pink middle of the record: the print, the eye and the plus.
struct RecordLabel: View {
    var motion: OpeningMotion
    var isBare = false     // only pink, no print and no eye

    var body: some View {
        ZStack {
            Circle().fill(Color.recordAccent)
            LabelPrint()
                .rotationEffect(.degrees(motion.spin))
                .opacity(isBare ? 0 : 1)
            eye
                .opacity(isBare ? 0 : 1)
            plus
        }
        .frame(width: RecordFace.labelSize, height: RecordFace.labelSize)
        // Closing the eye is just squashing this oval until it's a line.
        .mask {
            Ellipse().frame(width: motion.labelWidth, height: motion.labelHeight)
        }
    }

    private var eye: some View {
        Circle()
            .fill(Color.recordBG)
            .overlay(alignment: .topTrailing) {
                Circle()
                    .fill(Color.recordText)
                    .frame(width: motion.eyeRadius * 0.48, height: motion.eyeRadius * 0.48)
                    .padding(motion.eyeRadius * 0.38)
                    .opacity(motion.glint)
            }
            .frame(width: motion.eyeRadius * 2, height: motion.eyeRadius * 2)
            .scaleEffect(x: 1, y: motion.eyeSquash)
            .offset(x: motion.eyeX, y: motion.eyeY)
    }

    private var plus: some View {
        ZStack {
            Capsule().frame(width: 34.5, height: 4.5)
            Capsule().frame(width: 4.5, height: 34.5)
        }
        .foregroundStyle(Color.recordInk)
        .rotationEffect(.degrees(motion.plusSpin))
        .scaleEffect(motion.plusScale)
    }
}

// MARK: - The eye, everywhere else

/// The same eye for empty pages. It looks around for whatever is missing, or
/// sleeps when there is nothing to do yet.
struct RecordEye: View {
    enum Mood { case looking, asleep }

    var mood: Mood = .looking
    @State private var start = Date.now
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { context in
            switch mood {
            case .looking:
                RecordLabel(motion: motion(at: context.date))
            case .asleep:
                SleepingLabel()
                    .scaleEffect(reduceMotion ? 1 : Self.breath(at: context.date.timeIntervalSince(start)))
            }
        }
        .accessibilityHidden(true)
    }

    /// Breathing in and out: 1.00 to 1.03 and back, every 4 seconds.
    nonisolated static func breath(at t: Double) -> Double {
        1 + 0.015 * (1 - cos(t / 4 * 2 * .pi))
    }

    private func motion(at date: Date) -> OpeningMotion {
        guard !reduceMotion else { return OpeningMotion.at(1.0) }
        // Look left, look right, blink, then rest. Every 3.5 seconds.
        let t = date.timeIntervalSince(start).truncatingRemainder(dividingBy: 3.5)
        var pose = OpeningMotion.at(min(t + 0.95, 2.28))
        // Relax the pupil before the loop starts again, so it doesn't jump.
        if t > 1.5 { pose.eyeRadius = 21 - 5 * min(1, (t - 1.5) / 0.6) }
        return pose
    }
}

/// The whole pink label with its eye shut.
private struct SleepingLabel: View {
    var body: some View {
        ZStack {
            Circle().fill(Color.recordAccent)
            LabelPrint()
            Eyelid()
                .stroke(Color.recordBG, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .frame(width: 38, height: 9)
        }
        .frame(width: RecordFace.labelSize, height: RecordFace.labelSize)
    }
}

/// One line that hangs down in the middle.
private struct Eyelid: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        // A curve only gets halfway to its control point, so aim twice as low.
        p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY),
                       control: CGPoint(x: rect.midX, y: rect.minY + rect.height * 2))
        return p
    }
}

// MARK: - Printing on the label

/// The small print around the label. The date is today's, so every day is a new
/// record. Days turn over at midnight UTC, the same as posting.
struct LabelPrint: View {
    var body: some View {
        ZStack {
            ArcText("RECORD", font: Font.Spectral.bold.rawValue, size: 11, tracking: 2, middle: 0)
            ArcText(Self.today, font: Font.Geist.medium.rawValue, size: 9.5, tracking: 0.9, middle: 115)
            ArcText("ONE A DAY", font: Font.Geist.medium.rawValue, size: 9.5, tracking: 0.9, middle: -115)
        }
        .foregroundStyle(Color.recordInk)
        .accessibilityHidden(true)
    }

    private static var today: String {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.timeZone = TimeZone(identifier: "UTC")
        format.dateFormat = "d MMM yyyy"
        return format.string(from: Date()).uppercased()
    }
}

/// SwiftUI can't bend text, so each letter is placed on the circle by itself,
/// using its real width so the spacing looks right.
struct ArcText: View {
    private struct Letter: Identifiable {
        let id: Int
        let text: String
        let angle: Double
    }

    private static let radius: CGFloat = 48.5
    private let letters: [Letter]
    private let font: String
    private let size: CGFloat

    /// `middle` is where the word is centred, in degrees clockwise from the top.
    init(_ text: String, font: String, size: CGFloat, tracking: CGFloat, middle: Double) {
        self.font = font
        self.size = size

        let uiFont = UIFont(name: font, size: size) ?? .systemFont(ofSize: size)
        let widths = text.map { letter in
            (String(letter) as NSString).size(withAttributes: [.font: uiFont]).width + tracking
        }
        let total = widths.reduce(0, +)

        var x = -total / 2
        var placed: [Letter] = []
        for (index, letter) in text.enumerated() {
            let center = x + widths[index] / 2
            let degrees = Double(center / Self.radius) * 180 / Double.pi
            placed.append(Letter(id: index, text: String(letter), angle: middle + degrees))
            x += widths[index]
        }
        letters = placed
    }

    var body: some View {
        ZStack {
            ForEach(letters) { letter in
                Text(letter.text)
                    .font(.custom(font, fixedSize: size))
                    .fixedSize()
                    .offset(y: -Self.radius)
                    .rotationEffect(.degrees(letter.angle))
            }
        }
    }
}

// MARK: - The small record in the tab bar

/// Blank pink label until you post. After that it is your song's cover.
struct MiniRecord: View {
    let cover: String?
    static let size: CGFloat = 56

    var body: some View {
        Group {
            if let url = coverURL(cover, pixels: 200) {
                PictureDisc(url: url, dot: 5)
            } else {
                ZStack {
                    BlankVinyl(size: Self.size)
                    Circle().fill(Color.recordAccent).frame(width: 30, height: 30)
                    Circle().fill(Color.recordBG).frame(width: 2.5, height: 2.5)
                }
            }
        }
        .frame(width: Self.size, height: Self.size)
    }
}

/// A cover printed on a whole record, with a small pink centre. Doesn't move.
private struct PictureDisc: View {
    let url: URL
    let dot: CGFloat

    var body: some View {
        Color.recordSeparator
            .overlay {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Color.clear
                }
            }
            .overlay { VinylShine() }
            .clipShape(.circle)
            .overlay { Circle().fill(Color.recordAccent).frame(width: dot, height: dot) }
    }
}

// MARK: - A cover that becomes a record

/// Square cover when silent. While its preview plays, it rounds into a record
/// and spins. With Reduce Motion on it becomes a record but stays still.
struct SpinningCover: View {
    let url: URL?
    let label: String
    let isPlaying: Bool

    @State private var isDisc = false
    @State private var spinStart: Date?     // nil when it isn't turning
    @State private var rest = 0.0           // the angle it sits at when still
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let degreesPerSecond = 45.0

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                GeometryReader { geo in
                    let side = geo.size.width
                    let shape = RoundedRectangle(cornerRadius: isDisc ? side / 2 : 14)

                    TimelineView(.animation(paused: spinStart == nil)) { context in
                        artwork.rotationEffect(.degrees(angle(at: context.date)))
                    }
                    .overlay {
                        ZStack {
                            Grooves(color: .black.opacity(0.15), spacing: 3.6)
                            VinylShine(strength: 1.2)
                        }
                        .opacity(isDisc ? 1 : 0)
                    }
                    .clipShape(shape)
                    .overlay {
                        ZStack {
                            Circle().fill(Color.recordAccent).frame(width: 30, height: 30)
                            Circle().fill(Color.recordBG).frame(width: 9, height: 9)
                        }
                        .scaleEffect(isDisc ? 1 : 0.01)
                        .opacity(isDisc ? 1 : 0)
                    }
                }
            }
            .accessibilityElement()
            .accessibilityLabel(label)
            .onChange(of: isPlaying, initial: true) { _, playing in
                playing ? start() : stop()
            }
    }

    private var artwork: some View {
        Color.recordSeparator
            .overlay {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Color.clear
                }
            }
            .clipped()
    }

    private func angle(at date: Date) -> Double {
        guard let spinStart else { return rest }
        return rest + max(0, date.timeIntervalSince(spinStart)) * Self.degreesPerSecond
    }

    private func start() {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.35)) { isDisc = true }
        guard !reduceMotion else { return }
        // Turn only once it is round, or the corners would show.
        spinStart = Date.now.addingTimeInterval(0.35)
    }

    private func stop() {
        guard isDisc else { return }
        guard !reduceMotion else { isDisc = false; return }
        // Turn back upright first, then become square again.
        let upright = (angle(at: .now) / 360).rounded() * 360
        withAnimation(.easeOut(duration: 0.4)) {
            rest = upright
            spinStart = nil
        }
        withAnimation(.easeInOut(duration: 0.3).delay(0.4)) { isDisc = false }
    }
}
