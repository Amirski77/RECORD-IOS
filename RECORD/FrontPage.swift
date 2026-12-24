//
//  FrontPage.swift
//  RECORD
//
//  The pieces today's edition is printed from. ContentView decides what goes on
//  the page; everything here only draws what it is handed.
//
//  The look in one line: plain black, one song at a time, a big cover.
//

import Combine
import SwiftUI

// MARK: - Covers

/// iTunes gives a 100-pixel thumbnail URL, but the size is just part of the
/// address, so asking for a bigger one is a text swap.
func coverURL(_ raw: String?, pixels: Int) -> URL? {
    guard let raw, !raw.isEmpty else { return nil }
    return URL(string: raw.replacingOccurrences(of: "100x100", with: "\(pixels)x\(pixels)"))
}

/// A square cover. The clear square sets the size and the image fills it, so
/// the page doesn't jump when the picture arrives.
struct Cover: View {
    let url: URL?
    let label: String
    var radius: CGFloat = 14

    var body: some View {
        Color.recordSeparator
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Color.clear
                }
            }
            .clipShape(.rect(cornerRadius: radius))
            .accessibilityElement()
            .accessibilityLabel(label)
    }
}

/// Round play button that sits on a cover. Draws nothing without a preview.
/// The circle is a solid dark colour, not glass: glass turns white on a light
/// cover and the triangle disappears.
struct PlayButton: View {
    let preview: String?
    let track: String
    var size: CGFloat = 44
    @EnvironmentObject private var audio: AudioPlayer

    var body: some View {
        if let preview {
            let isPlaying = audio.currentlyPlayingURL == preview
            Button {
                audio.toggle(urlString: preview)
            } label: {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: size * 0.36))
                    .foregroundStyle(Color.recordText)
                    .frame(width: size, height: size)
                    .contentTransition(.symbolEffect(.replace))
                    .background(isPlaying ? Color.recordAvatarFill : Color.recordVinyl, in: .circle)
                    .contentShape(.circle)     // the whole circle is tappable, not just the triangle
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isPlaying ? "Pause \(track)" : "Play \(track)")
        }
    }
}

/// Spotify and Apple Music marks, printed in ink.
struct ServiceLinks: View {
    let spotify: String?
    let apple: String?

    var body: some View {
        HStack(spacing: 0) {
            link(spotify, logo: "spotify-logo-white", name: "Spotify")
            link(apple, logo: "apple-music-logo-white", name: "Apple Music")
        }
    }

    @ViewBuilder
    private func link(_ raw: String?, logo: String, name: String) -> some View {
        if let raw, let url = URL(string: raw) {
            Link(destination: url) {
                Image(logo)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 20, height: 20)
                    .foregroundStyle(Color.recordText)
                    .frame(width: 40, height: 44)
            }
            .accessibilityLabel("Open in \(name)")
        }
    }
}

// MARK: - Reactions

/// Remembers which song has its emoji row open. It lives above the pages (see
/// MainTabView), because a tap anywhere else has to close it.
final class ReactionPicker: ObservableObject {
    @Published private(set) var openPost: Int?     // nil = closed
    @Published var isChoosing = false              // the emoji keyboard is up

    // Where the row and the React button are, so a tap on them isn't "outside".
    var rowFrame = CGRect.zero
    var buttonFrame = CGRect.zero

    func toggle(_ postID: Int) {
        isChoosing = false
        openPost = openPost == postID ? nil : postID
    }

    func close() {
        isChoosing = false
        openPost = nil
    }

    func chooseEmoji() {
        if EmojiKeyboard.isAvailable {
            isChoosing.toggle()
        } else {
            AppLog.tell("Turn on the Emoji keyboard first: Settings, General, Keyboard, Keyboards.")
        }
    }

    func closeIfOutside(_ point: CGPoint) {
        if !rowFrame.contains(point) && !buttonFrame.contains(point) { close() }
    }
}

/// Shows the reactions so far. Tapping it opens or closes the emoji row.
struct ReactionButton: View {
    let counts: [String: Int]
    let mine: String?
    let isOpen: Bool
    let onTap: () -> Void

    private var summary: String { reactionSummary(counts) }

    var body: some View {
        Button(action: onTap) {
            Text(summary.isEmpty ? "React" : summary)
                .font(.sans(15, .medium))
                .foregroundStyle(Color.recordText)
                .lineLimit(1)
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .contentShape(Capsule())
                // A thin pink ring when you have reacted. It is always there, just
                // invisible, and it takes no space, so nothing moves.
                .overlay {
                    Capsule()
                        .strokeBorder(Color.recordAccent, lineWidth: 1.5)
                        .padding(1)     // the glass tints whatever touches its very edge
                        .opacity(mine == nil ? 0 : 1)
                        .animation(.easeInOut(duration: 0.3), value: mine == nil)
                }
                .glassEffect(.regular.interactive(), in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(summary.isEmpty ? "React" : "Reactions, \(summary)")
        .accessibilityValue(mine.map { "Yours: \(reactionName(for: $0))" } ?? "")
        .accessibilityHint(isOpen ? "Closes the emojis" : "Shows the emojis")
        .sensoryFeedback(.selection, trigger: mine)
    }
}

/// The emojis, side by side, no words. A pink dot marks yours.
/// The four quick ones, then your own if it's a different one, then a plus.
struct ReactionRow: View {
    let mine: String?
    let onPick: (String) -> Void       // tapped in the row: adds, switches or removes
    let onChoose: (String) -> Void     // chosen on the keyboard: adds or switches

    @EnvironmentObject private var picker: ReactionPicker

    private var types: [String] {
        guard let mine, !quickReactions.contains(mine) else { return quickReactions }
        return quickReactions + [mine]
    }

    var body: some View {
        HStack(spacing: 2) {
            ForEach(types, id: \.self) { type in
                Button {
                    onPick(type)
                } label: {
                    Text(emoji(for: type))
                        .font(.system(size: 26))
                        .frame(width: 48, height: 48)
                        .overlay(alignment: .bottom) {
                            Circle()
                                .fill(Color.recordAccent)
                                .frame(width: 5, height: 5)
                                .opacity(mine == type ? 1 : 0)
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressDown())
                .accessibilityLabel(reactionName(for: type))
                .accessibilityAddTraits(mine == type ? .isSelected : [])
                .accessibilityHint(mine == type ? "Removes your reaction" : "")
            }

            Button {
                picker.chooseEmoji()
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(Color.recordText)
                    .frame(width: 48, height: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressDown())
            .accessibilityLabel("Another emoji")
            .background {
                if picker.isChoosing {
                    EmojiKeyboard(onPick: { onChoose(reactionType(for: $0)) },
                                  onClose: { if picker.isChoosing { picker.isChoosing = false } })
                }
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .glassEffect(.regular, in: .capsule)
    }
}

// MARK: - Today, one song at a time

/// Swipe sideways through everyone's songs.
struct EditionPager: View {
    let posts: [TodayFeedItem]
    let counts: [Int: [String: Int]]
    let mine: [Int: String]
    @Binding var currentID: Int?
    let onReact: (Int, String) -> Void

    @EnvironmentObject private var picker: ReactionPicker

    var body: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 48) {   // wide enough that the next cover never peeks in
                ForEach(Array(posts.enumerated()), id: \.element.id) { index, post in
                    RecordPage(post: post,
                               position: posts.count > 1 ? "\(index + 1) of \(posts.count)" : nil,
                               counts: counts[post.id] ?? [:],
                               mine: mine[post.id],
                               onReact: { onReact(post.id, $0) })
                        .containerRelativeFrame(.horizontal)
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, 24, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: $currentID)
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
        .sensoryFeedback(.selection, trigger: currentID)
        .onChange(of: currentID) { picker.close() }     // swiped to another song
        .onDisappear { picker.close() }
    }
}

/// The gaps are tight on purpose: a two-line note still leaves the reactions
/// clear of the tab bar.
struct RecordPage: View {
    let post: TodayFeedItem
    let position: String?     // "1 of 3", or nothing when it's the only song
    let counts: [String: Int]
    let mine: String?
    let onReact: (String) -> Void

    @EnvironmentObject private var audio: AudioPlayer
    @EnvironmentObject private var picker: ReactionPicker
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isReacting: Bool { picker.openPost == post.id }
    private var hasNote: Bool { !(post.note ?? "").isEmpty }

    private var isPlaying: Bool {
        post.preview_url != nil && audio.currentlyPlayingURL == post.preview_url
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 11) {
                NavigationLink(value: ProfileRoute(userID: post.user_id,
                                                   username: post.username,
                                                   isMe: post.isMine)) {
                    HStack(spacing: 11) {
                        FriendAvatar(username: post.username, url: post.avatar_url, size: 36)
                        Text(post.isMine ? "You" : post.username)
                            .font(.sans(16, .medium))
                            .lineLimit(1)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the diary")
                Spacer()
                if let position {
                    Text(position)
                        .font(.sans(15))
                        .foregroundStyle(Color.recordSecondary)
                }
            }

            SpinningCover(url: coverURL(post.album_art_url, pixels: 1000),
                          label: "Cover of \(post.track_name ?? "")",
                          isPlaying: isPlaying)
                .overlay(alignment: .bottomTrailing) {
                    PlayButton(preview: post.preview_url, track: post.track_name ?? "", size: 56)
                        .padding(isPlaying ? 0 : 14)
                }
                .padding(.top, 12)

            Text(post.track_name ?? "")
                .font(.display(34))
                .tracking(-0.5)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .padding(.top, 17)

            Text(post.artist_name ?? "")
                .font(.sans(17))
                .foregroundStyle(Color.recordSecondary)
                .lineLimit(1)

            if let note = post.note, hasNote {
                Text(note)
                    .font(.displayItalic(21))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 11)
            }

            HStack(spacing: 4) {
                ReactionButton(counts: counts, mine: mine, isOpen: isReacting) {
                    picker.toggle(post.id)
                }
                .onGeometryChange(for: CGRect?.self) { isReacting ? $0.frame(in: .global) : nil } action: {
                    if let frame = $0 { picker.buttonFrame = frame }
                }
                Spacer(minLength: 8)
                ServiceLinks(spotify: post.spotify_url, apple: post.apple_music_url)
                    .layoutPriority(1)     // measured first, so the button can never push these away
            }
            // The emojis float just above the React button.
            .overlay(alignment: .topLeading) {
                ZStack {
                    if isReacting {
                        ReactionRow(mine: mine) { type in
                            onReact(type)
                            picker.close()
                        } onChoose: { type in
                            if type != mine { onReact(type) }     // yours already: keep it
                            picker.close()
                        }
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: {
                            picker.rowFrame = $0
                        }
                        .transition(.opacity.combined(with: .scale(scale: 0.9, anchor: .bottomLeading)))
                    }
                }
                .alignmentGuide(.top) { $0[.bottom] + 6 }     // its bottom edge, 6 above the button
            }
            // Without a note the title is close by, so the button steps down a little.
            .padding(.top, isReacting && !hasNote ? 42 : 14)
        }
        .foregroundStyle(Color.recordText)
        .animation(reduceMotion ? nil : .snappy(duration: 0.22), value: isReacting)
    }
}

// MARK: - The top of Today

/// RECORD in the middle, your streak on the right. No streak, no number.
struct TodayHeader: View {
    let streak: Int

    var body: some View {
        Text("RECORD")
            .font(.display(24))
            .tracking(3)
            .padding(.leading, 3)     // tracking adds space after the D, this balances it
            .frame(maxWidth: .infinity)
            .accessibilityAddTraits(.isHeader)
            .overlay(alignment: .trailing) {
                if streak > 0 {
                    Text(streak == 1 ? "1 day" : "\(streak) days")
                        .font(.displayItalic(20))
                        .accessibilityLabel("Streak: \(streak) days")
                }
            }
            .foregroundStyle(Color.recordText)
            .padding(.horizontal, 24)
    }
}

// MARK: - Buttons

/// Shrinks a little under your finger.
struct PressDown: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// The one loud button. Used once per screen at most.
struct InkButtonLabel: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.sans(17, .medium))
            .foregroundStyle(Color.recordInk)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(Color.recordAccent, in: Capsule())
            .contentShape(Capsule())
    }
}

// MARK: - Invite

/// Your personal link, ready to share. Opening it connects both people straight
/// away (see Invites.swift). ShareLink is Apple's own share sheet.
struct InviteRow: View {
    @State private var link: URL?     // nil until the server gives us a code

    var body: some View {
        Group {
            if let link {
                ShareLink(item: link,
                          message: Text("Share one song a day with me on RECORD.")) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Invite a friend")
                                .font(.sans(17))
                            Text("Connects you both instantly")
                                .font(.sans(14))
                                .foregroundStyle(Color.recordSecondary)
                        }
                        Spacer()
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 20, weight: .semibold))
                    }
                    .foregroundStyle(Color.recordText)
                    .padding(.vertical, 14)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .task {
            // The code never changes once created, so one good fetch is enough.
            guard link == nil, let code = await fetchMyInviteCode() else { return }
            link = inviteURL(for: code)
        }
    }
}
