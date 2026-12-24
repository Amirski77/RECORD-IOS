//
//  DiaryMonth.swift
//  RECORD
//
//  One month of the diary as a calendar of covers. Days you missed stay as
//  plain numbers, so the gaps are part of the picture too.
//

import SwiftUI

/// A month worked out from "YYYY-MM". Everything is UTC, the same day boundary
/// the streak and the database use, so a song always sits on the right date.
nonisolated struct CalendarMonth {
    let name: String            // "December 2026"
    let days: Int               // 28...31
    let leadingBlanks: Int      // empty cells before the 1st, with weeks from Monday

    init?(key: String) {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 2, (1...12).contains(parts[1]) else { return nil }

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        guard let first = cal.date(from: DateComponents(year: parts[0], month: parts[1], day: 1)),
              let range = cal.range(of: .day, in: .month, for: first) else { return nil }

        days = range.count
        // weekday is 1 for Sunday ... 7 for Saturday; shift it so Monday is 0
        leadingBlanks = (cal.component(.weekday, from: first) + 5) % 7

        let f = DateFormatter()
        f.locale = Locale(identifier: "en_GB")
        f.timeZone = cal.timeZone
        f.dateFormat = "MMMM yyyy"
        name = f.string(from: first)
    }
}

struct DiaryMonthGrid: View {
    let month: CalendarMonth
    let postsByDay: [Int: FeedPost]
    let selectedID: Int?
    let onSelect: (FeedPost) -> Void

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)

    var body: some View {
        LazyVGrid(columns: columns, spacing: 6) {
            // Negative ids for the blanks, so they never clash with a day.
            ForEach(-month.leadingBlanks..<0, id: \.self) { _ in
                Color.clear.aspectRatio(1, contentMode: .fit)
            }
            ForEach(1..<(month.days + 1), id: \.self) { day in
                if let post = postsByDay[day] {
                    Button {
                        onSelect(post)
                    } label: {
                        Cover(url: coverURL(post.album_art_url, pixels: 200),
                              label: "\(day), \(post.track_name) by \(post.artist_name)",
                              radius: 8)
                            .overlay {
                                if post.id == selectedID {
                                    RoundedRectangle(cornerRadius: 8).strokeBorder(Color.recordAccent, lineWidth: 3)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(post.id == selectedID ? .isSelected : [])
                } else {
                    Color.clear
                        .aspectRatio(1, contentMode: .fit)
                        .overlay {
                            Text("\(day)")
                                .font(.custom("Geist-Regular", fixedSize: 14))
                                .foregroundStyle(Color.recordTertiary)
                        }
                        .accessibilityHidden(true)
                }
            }
        }
    }
}
