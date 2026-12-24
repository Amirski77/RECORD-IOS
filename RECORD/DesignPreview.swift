//
//  DesignPreview.swift
//  RECORD
//
//  See the real screens with real covers, without logging in or posting.
//  Open this file in Xcode and press Option + Command + Return.
//  Debug builds only: none of this ships.
//

#if DEBUG
import SwiftUI

private struct TodayWithRealCovers: View {
    // Change these to songs you actually love.
    private let picks = [("leo",   "Frank Ocean Pink + White", "walked home the long way so I could hear it twice"),
                         ("mia",   "Pharrell Williams Frontin", ""),
                         ("tomas", "Clipse Grindin", "that beat is still from the future")]

    @StateObject private var audio = AudioPlayer()
    @StateObject private var picker = ReactionPicker()
    @State private var posts: [TodayFeedItem] = []
    @State private var currentID: Int?
    @State private var mine: [Int: String] = [:]

    var body: some View {
        NavigationStack {
            ScrollView {
                TodayHeader(streak: 12)
                EditionPager(posts: posts,
                             counts: [1: ["fire": 2, "heart": 1], 3: ["fire": 3]],
                             mine: mine,
                             currentID: $currentID,
                             onReact: { mine[$0] = $1 })
                    .padding(.top, 12)
            }
            .background(Color.recordBG.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
        }
        .safeAreaInset(edge: .bottom) {
            RecordTabBar(selection: .constant(.today),
                         cover: posts.last?.album_art_url,
                         onReselect: { _ in })
        }
        .environmentObject(audio)
        .environmentObject(picker)
        .preferredColorScheme(.dark)
        .task {
            for (index, pick) in picks.enumerated() {
                guard case .found(let songs) = await searchSongs(query: pick.1),
                      let song = songs.first else { continue }
                posts.append(TodayFeedItem(
                    id: index + 1, user_id: "preview", username: pick.0, avatar_url: nil,
                    track_name: song.trackName, artist_name: song.artistName,
                    album_art_url: song.artworkUrl100, preview_url: song.previewUrl,
                    apple_music_url: song.trackViewUrl, spotify_url: nil,
                    note: pick.2, created_at: "", locked: false))
            }
            currentID = posts.first?.id
        }
    }
}

#Preview("Today") { TodayWithRealCovers() }

#Preview("Before you post") {
    NavigationStack {
        VStack(spacing: 0) {
            TodayHeader(streak: 11)
            LockedEditionView(names: ["leo", "mia", "tomas"])
            Spacer()
        }
        .background(Color.recordBG.ignoresSafeArea())
    }
    .preferredColorScheme(.dark)
}

/// The opening, landing on the page above. Press the refresh arrow to replay.
private struct OpeningDemo: View {
    @StateObject private var opening = Opening()
    @State private var isPlaying = true

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                TodayHeader(streak: 11)
                LockedEditionView(names: ["leo", "mia", "tomas"]) { opening.todayFrame = $0 }
                Spacer()
            }
            .background(Color.recordBG.ignoresSafeArea())
        }
        .overlay {
            if isPlaying { OpeningView(opening: opening) }
        }
        .task {
            opening.isReady = true
            try? await Task.sleep(for: .seconds(OpeningMotion.end + 0.1))
            isPlaying = false
        }
        .preferredColorScheme(.dark)
    }
}

#Preview("Opening") { OpeningDemo() }

#Preview("Eye") {
    VStack(spacing: 60) {
        RecordEye()
        RecordEye(mood: .asleep)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color.recordBG)
}
#endif
