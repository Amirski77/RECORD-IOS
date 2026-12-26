//
//  LoginPageTests.swift
//  RECORDTests
//
//  The login page may not show a square around the drawing, and its turn has
//  to be one clean circle in under a second.
//

import SwiftUI
import Testing
import UIKit
@testable import RECORD

@Suite("Login page")
struct LoginPageTests {

    @Test("Rocks 2 degrees each way, starting level")
    func rock() {
        #expect(LoginMotion.rock(at: 0) == 0)
        let angles = stride(from: 0.0, to: 18, by: 0.05).map(LoginMotion.rock)
        #expect(abs(angles.max()! - 2) < 0.01)
        #expect(abs(angles.min()! + 2) < 0.01)
    }

    @Test("One full turn, forwards only, in under a second")
    func turn() {
        #expect(LoginMotion.leaveTime < 1)
        #expect(LoginMotion.turn(at: 0) == 0)
        #expect(LoginMotion.turn(at: LoginMotion.leaveTime) == 360)
        #expect(LoginMotion.turn(at: 5) == 360)
        let angles = stride(from: 0.0, through: 1, by: 0.01).map(LoginMotion.turn)
        #expect(zip(angles, angles.dropFirst()).allSatisfy { $0 <= $1 })
    }

    @Test("The drawing is in the app, sharp enough for the widest iPhone")
    func drawing() {
        let image = LoginDrawing.image
        #expect(image.size.width == image.size.height)
        #expect(image.size.width * image.scale >= 440 * 1.12 * 3)
    }

    @Test("The edge of the drawing is exactly the black of the page")
    func noSquare() throws {
        let drawing = try #require(LoginDrawing.image.cgImage)
        let page = pixels(of: try #require(UIColor(Color.recordLoginBG).cgColor.converted(
            to: CGColorSpace(name: CGColorSpace.sRGB)!, intent: .defaultIntent, options: nil)))
        let far = drawing.width - 1
        for (x, y) in [(0, 0), (far, 0), (0, far), (far, far), (far / 2, 0), (far / 2, far)] {
            let spot = try #require(drawing.cropping(to: CGRect(x: x, y: y, width: 1, height: 1)))
            #expect(pixels(of: spot) == page)
        }
    }

    private func pixels(of colour: CGColor) -> [UInt8] {
        draw { $0.setFillColor(colour); $0.fill(CGRect(x: 0, y: 0, width: 1, height: 1)) }
    }

    private func pixels(of image: CGImage) -> [UInt8] {
        draw { $0.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1)) }
    }

    /// Draws one pixel and gives back its red, green, blue and alpha.
    private func draw(_ work: (CGContext) -> Void) -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: 4)
        bytes.withUnsafeMutableBytes { raw in
            guard let context = CGContext(data: raw.baseAddress, width: 1, height: 1,
                                          bitsPerComponent: 8, bytesPerRow: 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return }
            work(context)
        }
        return bytes
    }
}
