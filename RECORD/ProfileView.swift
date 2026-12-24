//
//  ProfileView.swift
//  RECORD
//
//  Created by Amir Rashidov on 18.07.2026.
//

import Foundation
import SwiftUI
import Supabase
import PhotosUI
import UIKit

struct ProfileRoute: Hashable {
    let userID: String
    let username: String
    let isMe: Bool
}

struct ProfileView: View {
    let userID: String
    let username: String
    let isMe: Bool          // my profile vs someone else's
    

    @State private var posts: [FeedPost] = []
    @State private var streak: Streak = Streak(count: 0, lastPostDate: nil)
    @State private var totalRecords = 0
    @State private var bestStreak = 0
    @State private var loading = true
    @State private var selectedItem: PhotosPickerItem? // what the user picked
    @State private var avatarURL: String? // their current photo URL
    @State private var uploading = false // upload in progress
    @State private var showAvatarOptions = false
    @State private var showPhotoPicker = false
    @State private var pickPhotoAfterDismiss = false   // open the picker once the options sheet is gone
    @State private var joinedDate: String = ""
    @State private var appleMusicProfile: String?
    @State private var spotifyProfile: String?
    @State private var spotifyConnected = false
    @State private var monthPlaylists: [String: String] = [:]   // "YYYY-MM": playlist URL
    @State private var syncingMonths: Set<String> = []
    @State private var showsCalendar = true
    @State private var selectedPostID: Int?      // the open day in the calendar
    @EnvironmentObject private var audio: AudioPlayer
    @EnvironmentObject private var session: Session

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {

                    // WHOSE DIARY
                    HStack(alignment: .center, spacing: 14) {
                        Group {
                            if isMe {
                                Button { showAvatarOptions = true } label: {
                                    avatarImage
                                        .opacity(uploading ? 0.4 : 1)
                                        .overlay { if uploading { ProgressView() } }
                                }
                                    .buttonStyle(.plain)
                                    .disabled(uploading)
                                    .accessibilityLabel("Change your photo")
                            } else {
                                avatarImage
                            }
                        }

                        Text(username)
                            .font(.display(34))
                            .tracking(-1)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)

                        Spacer(minLength: 0)

                        if isMe {
                            Menu {
                                NavigationLink(value: "settings") {
                                    Label("Settings", systemImage: "gearshape")
                                }
                                Button {
                                    showsCalendar.toggle()
                                } label: {
                                    Label(showsCalendar ? "Show as list" : "Show as calendar",
                                          systemImage: showsCalendar ? "list.bullet" : "calendar")
                                }
                                Button(role: .destructive) {
                                    Task { await logOut() }
                                } label: {
                                    Label("Log out", systemImage: "arrow.right.square")
                                }
                            } label: {
                                Image(systemName: "ellipsis")
                                    .font(.system(size: 20, weight: .semibold))
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .accessibilityLabel("More")
                        }
                    }
                    .foregroundStyle(Color.recordText)

                    HStack(alignment: .center) {
                        Text(summary)
                            .font(.sans(14))
                            .foregroundStyle(Color.recordSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .opacity(loading ? 0 : 1)
                        Spacer(minLength: 8)
                        ServiceLinks(spotify: spotifyProfile, apple: appleMusicProfile)
                    }
                    .padding(.top, 10)

                    // DIARY LIST
                    if loading {
                        Color.clear.frame(height: 200)
                    } else if posts.isEmpty {
                        emptyState
                    } else {
                        diaryList
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)
                .clearsTabBar()
            }
            .refreshable { await load() }
        }
        .background(Color.recordBG.ignoresSafeArea())
        .navigationBarBackButtonHidden(false)
        .task {
            await load()
        }
        
        .onChange(of: selectedItem) { _, newItem in
            Task { await uploadAvatar(newItem) }
        }
        // Presenting the picker while the sheet is still animating out can be
        // silently dropped, so wait for the sheet's dismissal to finish.
        .sheet(isPresented: $showAvatarOptions, onDismiss: {
            if pickPhotoAfterDismiss {
                pickPhotoAfterDismiss = false
                showPhotoPicker = true
            }
        }) {
            avatarOptionsSheet
                .presentationDetents([.height(360)])
                .presentationBackground(Color.recordBG)
        }
        .photosPicker(isPresented: $showPhotoPicker, selection: $selectedItem, matching: .images)
    }

    // EMPTY STATE
    var emptyState: some View {
        VStack(spacing: 8) {
            RecordEye(mood: .asleep)
            Text(isMe ? "Nothing here yet" : "\(username) hasn’t posted yet")
                .font(.display(24))
                .foregroundStyle(Color.recordText)
                .multilineTextAlignment(.center)
            if isMe {
                Text("Your diary wakes up with your first song.")
                    .font(.sans(16))
                    .foregroundStyle(Color.recordSecondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }
    
    // avatarImage
    var avatarImage: some View {
        Group {
            if let avatarURL, let url = URL(string: avatarURL) {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    AvatarView(username: username, size: 56)
                }
                .frame(width: 56, height: 56)
                .clipShape(Circle())
            } else {
                AvatarView(username: username, size: 56)
            }
        }
    }
    
    var avatarOptionsSheet: some View {
        VStack(spacing: 24) {
            // enlarged photo (or letter-circle) at top
            Group {
                if let avatarURL, let url = URL(string: avatarURL) {
                    AsyncImage(url: url) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        AvatarView(username: username, size: 120)
                    }
                    .frame(width: 120, height: 120)
                    .clipShape(Circle())
                } else {
                    AvatarView(username: username, size: 120)
                }
            }
            .padding(.top, 32)

            // buttons
            VStack(spacing: 12) {
                Button {
                    pickPhotoAfterDismiss = true
                    showAvatarOptions = false
                } label: {
                    InkButtonLabel(title: "Change photo")
                }
                .buttonStyle(.plain)

                if avatarURL != nil {
                    Button {
                        showAvatarOptions = false
                        Task { await removeAvatar() }
                    } label: {
                        Text("Delete photo")
                            .font(.sans(15, .medium))
                            .foregroundStyle(Color.recordDestructive)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 24)

            Spacer()
        }
    }

    // DIARY, newest month first
    var diaryList: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(months, id: \.key) { group in
                HStack(alignment: .firstTextBaseline) {
                    Text(group.month.name)
                        .font(.display(24))
                        .foregroundStyle(Color.recordText)
                    Spacer(minLength: 8)
                    if isMe, spotifyConnected {
                        monthPlaylistButton(monthKey: group.key)
                    }
                }
                .padding(.top, 24)
                .padding(.bottom, 10)

                if showsCalendar {
                    DiaryMonthGrid(month: group.month,
                                   postsByDay: group.postsByDay,
                                   selectedID: selectedPostID) { post in
                        // tap the open day again to close it
                        selectedPostID = selectedPostID == post.id ? nil : post.id
                    }
                    if let open = group.posts.first(where: { $0.id == selectedPostID }) {
                        openDay(open)
                    }
                } else {
                    ForEach(group.posts) { post in
                        diaryRow(post)
                    }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: selectedPostID)
    }

    // The day you tapped, printed under its month
    private func openDay(_ post: FeedPost) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Cover(url: coverURL(post.album_art_url, pixels: 600),
                  label: "Cover of \(post.track_name)")
                .frame(width: 118)
                .overlay(alignment: .bottomTrailing) {
                    PlayButton(preview: post.preview_url, track: post.track_name)
                        .padding(8)
                }

            VStack(alignment: .leading, spacing: 2) {
                Text(post.track_name)
                    .font(.display(22))
                    .lineLimit(3)
                Text(post.artist_name)
                    .font(.sans(14))
                    .lineLimit(2)
                if let note = post.note, !note.isEmpty {
                    Text(note)
                        .font(.displayItalic(17))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 6)
                }
                ServiceLinks(spotify: post.spotify_url, apple: post.apple_music_url)
                    .padding(.leading, -10)
            }
            .foregroundStyle(Color.recordText)
            Spacer(minLength: 0)
        }
        .padding(.top, 16)
    }

    // one diary row
    func diaryRow(_ post: FeedPost) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 14) {
                Text(dayNumber(post.created_at))
                    .font(.display(24, .extraBold))
                    .foregroundStyle(Color.recordText)
                    .frame(width: 34, alignment: .leading)

                Cover(url: coverURL(post.album_art_url, pixels: 300),
                      label: "Cover of \(post.track_name)")
                    .frame(width: 72)
                    .overlay {
                        PlayButton(preview: post.preview_url, track: post.track_name)
                    }

                RecordDetails(track: post.track_name,
                              artist: post.artist_name,
                              note: post.note)
                Spacer(minLength: 0)
            }
            .padding(.vertical, 12)

            Rectangle()
                .fill(Color.recordSeparator)
                .frame(height: 1)
        }
    }

    // month playlist button — "Create" if not synced yet, "Open ↗" + resync once it is
    private func monthPlaylistButton(monthKey: String) -> some View {
        let syncing = syncingMonths.contains(monthKey)

        return HStack(spacing: 6) {
            if let urlString = monthPlaylists[monthKey], let url = URL(string: urlString) {
                Link(destination: url) {
                    playlistCapsuleLabel(syncing ? "Updating" : "Open playlist")
                }
                Button {
                    Task { await syncMonth(monthKey) }
                } label: {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Color.recordText)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .disabled(syncing)
                .accessibilityLabel("Update playlist")
            } else {
                Button {
                    Task { await syncMonth(monthKey) }
                } label: {
                    playlistCapsuleLabel(syncing ? "Creating" : "Create playlist")
                }
                .buttonStyle(.plain)
                .disabled(syncing)
            }
        }
    }

    private func playlistCapsuleLabel(_ text: String) -> some View {
        HStack(spacing: 5) {
            Image("spotify-logo-white")
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: 16, height: 16)
            Text(text)
                .font(.sans(14, .medium))
        }
        .foregroundStyle(Color.recordText)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }

    private func syncMonth(_ key: String) async {
        guard !syncingMonths.contains(key) else { return }
        syncingMonths.insert(key)
        defer { syncingMonths.remove(key) }
        if let url = await syncMonthPlaylist(month: key) {
            monthPlaylists[key] = url
        }
    }

    //  DATA LOADING
    func load() async {
        posts = await fetchUserPosts(userID: userID)
        totalRecords = posts.count
        if selectedPostID == nil { selectedPostID = posts.first?.id }   // open on the newest

        // streak + best from the profile row
        do {
            let row: ProfileFullRow = try await supabase
                .from("profiles")
                .select("current_streak, last_post_date, longest_streak, avatar_url, created_at, apple_music_profile, spotify_profile, spotify_connected")
                .eq("id", value: userID)
                .single()
                .execute()
                .value

            var lastDate: Date? = nil
            if let lastStr = row.last_post_date {
                let fmt = DateFormatter()
                fmt.dateFormat = "yyyy-MM-dd"
                fmt.timeZone = TimeZone(identifier: "UTC")!
                lastDate = fmt.date(from: lastStr)
            }
            streak = Streak(count: row.current_streak, lastPostDate: lastDate)
            bestStreak = row.longest_streak
            
            avatarURL = row.avatar_url
            
            // joined date -> "Jul 2026"
            if let created = row.created_at {
                let inFmt = ISO8601DateFormatter()
                inFmt.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
                let date = inFmt.date(from: created) ?? ISO8601DateFormatter().date(from: created)
                if let date {
                    let outFmt = DateFormatter()
                    outFmt.dateFormat = "MMM yyyy"
                    joinedDate = outFmt.string(from: date)
                }
            }
            appleMusicProfile = row.apple_music_profile
            spotifyProfile = row.spotify_profile
            spotifyConnected = row.spotify_connected
        } catch {
            AppLog.loud("profile load", error, say: "Couldn't load this diary. Pull to retry.")
        }

        if isMe && spotifyConnected {
            monthPlaylists = await fetchMonthPlaylists()
        }

        loading = false
    }
    
    func uploadAvatar(_ item: PhotosPickerItem?) async {
        guard let item else { return }
        uploading = true
        defer {
            uploading = false
            selectedItem = nil    // so picking the same photo again works
        }
        
        do {
            guard let picked = try await item.loadTransferable(type: Data.self) else {
                AppLog.tell("Couldn't read that photo. Try another.")
                return
            }

            // The picker hands back the original file — usually HEIC off an
            // iPhone camera, and often several megabytes. The bucket now
            // accepts image/jpeg under 2 MiB only, and a 512px square is all
            // the UI ever draws, so normalise before uploading instead of
            // shipping whatever the camera produced under a .jpg name.
            guard let data = Self.jpegSquare(from: picked) else {
                AppLog.tell("That photo couldn't be used. Try another.")
                return
            }

            let path = "\(userID).jpg"
            try await supabase.storage
                .from("avatars")
                .upload(path, data: data,
                        options: FileOptions(contentType: "image/jpeg", upsert: true))
            
            let publicURL = try supabase.storage
                .from("avatars")
                .getPublicURL(path: path)

            let urlString = publicURL.absoluteString + "?v=\(Int(Date().timeIntervalSince1970))"

            let updateData: [String: String] = ["avatar_url": urlString]
            try await supabase
                .from("profiles")
                .update(updateData)
                .eq("id", value: userID)
                .execute()

            avatarURL = urlString
            session.avatarURL = urlString

        } catch {
            AppLog.loud("avatar upload", error, say: "Couldn't save your photo.")
        }
    }
    
    /// Centre-crops to a square, scales down to `maxSide` points at 1x, and
    /// encodes as JPEG. Returns nil if the data isn't a decodable image.
    nonisolated static func jpegSquare(from data: Data, maxSide: CGFloat = 512) -> Data? {
        guard let image = UIImage(data: data) else { return nil }

        let side  = min(image.size.width, image.size.height)
        guard side > 0 else { return nil }

        let scale  = min(1, maxSide / side)
        let target = CGSize(width: side * scale, height: side * scale)

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1                      // target is already in pixels
        format.opaque = true

        let square = UIGraphicsImageRenderer(size: target, format: format).image { _ in
            // Draw the whole image scaled, offset so the centre square lands
            // in the canvas; the overflow is the crop.
            let drawn = CGSize(width: image.size.width * scale,
                               height: image.size.height * scale)
            image.draw(in: CGRect(x: (target.width  - drawn.width)  / 2,
                                  y: (target.height - drawn.height) / 2,
                                  width: drawn.width,
                                  height: drawn.height))
        }

        return square.jpegData(compressionQuality: 0.85)
    }

    func removeAvatar() async {
        do {
            // clear the URL in the profile
            try await supabase
                .from("profiles")
                .update(["avatar_url": nil as String?])
                .eq("id", value: userID)
                .execute()

            // delete the file from storage
            let _ = try? await supabase.storage
                .from("avatars")
                .remove(paths: ["\(userID).jpg"])

            avatarURL = nil   // back to letter-circle
            session.avatarURL = nil
        } catch {
            AppLog.loud("avatar remove", error, say: "Couldn't remove your photo.")
        }
    }

    func logOut() async {
        audio.stop()
        do { try await supabase.auth.signOut() }
        catch { AppLog.loud("sign out", error, say: "Couldn't sign out. Try again.") }
    }

    // HELPERS: date parsing + month grouping
    // created_at looks like "2026-07-14T13:00:00+00:00"
    func parseDate(_ s: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: s) { return d }
        let f2 = ISO8601DateFormatter()
        return f2.date(from: s)
    }

    func dayNumber(_ createdAt: String) -> String {
        guard let d = parseDate(createdAt) else { return "" }
        let f = DateFormatter()
        f.dateFormat = "d"
        f.timeZone = TimeZone(identifier: "UTC")!
        return f.string(from: d)
    }

    struct MonthGroup {
        let key: String                 // "2026-12"
        let month: CalendarMonth
        let posts: [FeedPost]           // newest first
        let postsByDay: [Int: FeedPost]
    }

    // group posts by month, keeping their newest-first order
    var months: [MonthGroup] {
        var order: [String] = []
        var map: [String: [FeedPost]] = [:]
        for post in posts {
            guard let key = monthKey(fromCreatedAt: post.created_at) else { continue }
            if map[key] == nil { order.append(key) }
            map[key, default: []].append(post)
        }
        return order.compactMap { key in
            guard let month = CalendarMonth(key: key), let posts = map[key] else { return nil }
            var byDay: [Int: FeedPost] = [:]
            for post in posts {
                if let day = Int(dayNumber(post.created_at)) { byDay[day] = post }
            }
            return MonthGroup(key: key, month: month, posts: posts, postsByDay: byDay)
        }
    }

    // "86 songs since Jul 2026. 14 days in a row, best 31."
    var summary: String {
        var text = totalRecords == 1 ? "1 song" : "\(totalRecords) songs"
        if !joinedDate.isEmpty { text += " since \(joinedDate)" }
        text += "."

        let now = streak.effectiveCount
        if now > 0 {
            text += now == 1 ? " 1 day in a row" : " \(now) days in a row"
            text += bestStreak > now ? ", best \(bestStreak)." : "."
        } else if bestStreak > 1 {
            text += " Best run \(bestStreak) days."
        }
        return text
    }
}

nonisolated struct ProfileFullRow: Decodable {
    let current_streak: Int
    let last_post_date: String?
    let longest_streak: Int
    let avatar_url: String?
    let created_at: String?
    let apple_music_profile: String?
    let spotify_profile: String?
    let spotify_connected: Bool
}
