//
//  LockedEditionView.swift
//  RECORD
//
//  Created by Amir Rashidov on 12.08.2026.
//  Today before you've posted: an empty record waiting for your song.
//
//  The server sends names but no songs while the day is locked, so names are
//  all this shows.
//

import SwiftUI

struct LockedEditionView: View {
    let names: [String]                         // friends who already posted
    var onFrame: (CGRect) -> Void = { _ in }    // tells the opening where to land

    private var waiting: String? {
        switch names.count {
        case 0:  nil
        case 1:  "\(names[0]) is waiting for yours."
        case 2:  "\(names[0]) and \(names[1]) are waiting for yours."
        case 3:  "\(names[0]), \(names[1]) and \(names[2]) are waiting for yours."
        default: "\(names[0]), \(names[1]) and \(names.count - 2) more are waiting for yours."
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            NavigationLink(value: "search") {
                RecordFace()
                    .contentShape(.circle)
            }
            .buttonStyle(PressDown())
            .accessibilityLabel("Choose your song for today")
            .onGeometryChange(for: CGRect.self) { proxy in
                proxy.frame(in: .global)
            } action: { frame in
                onFrame(frame)
            }

            Text("What are you\nplaying today?")
                .font(.display(32))
                .tracking(-0.5)
                .multilineTextAlignment(.center)
                .foregroundStyle(Color.recordText)
                .padding(.top, 46)

            if let waiting {
                Text(waiting)
                    .font(.sans(16))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Color.recordSecondary)
                    .padding(.top, 12)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24)
        .padding(.top, 58)
    }
}
