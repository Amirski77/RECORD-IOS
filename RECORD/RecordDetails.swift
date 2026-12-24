//
//  RecordDetails.swift
//  RECORD
//
//  Track / artist / note — the three lines that describe a record.
//  Used by the diary's list view.
//

import SwiftUI

struct RecordDetails: View {
    let track: String
    let artist: String
    let note: String?
    var trackSize: CGFloat = 19

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(track)
                .font(.display(trackSize, .bold))
                .foregroundStyle(Color.recordText)
                .lineLimit(1)
                .minimumScaleFactor(0.9)

            Text(artist)
                .font(.sans(14))
                .foregroundStyle(Color.recordArtist)
                .lineLimit(1)
                .padding(.top, -2)

            if let note, !note.isEmpty {
                Text(note)
                    .font(.displayItalic(16))
                    .foregroundStyle(Color.recordNote)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
            }
        }
    }
}
