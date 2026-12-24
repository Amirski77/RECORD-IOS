//
//  ContentView.swift
//  RECORD
//
//  Created by Amir Rashidov on 20.06.2026.
//

import SwiftUI
internal import Auth
import Supabase

nonisolated struct ProfileWithStreak: Decodable {
    let current_streak: Int
    let last_post_date: String?
}

struct ContentView: View {
    @Binding var path: NavigationPath

    @State private var items: [TodayFeedItem] = []
    @State private var reactionCounts: [Int: [String: Int]] = [:] //[postID: [type: count]]
    @State private var myReactionsByPost: [Int: String] = [:] //[postID: myType]
    @State private var myUserID: String = ""
    @State private var streak: Streak = Streak(count: 0, lastPostDate: nil)
    @State private var loaded = false

    @State private var currentID: Int?     // the page you're on

    @EnvironmentObject private var session: Session
    @EnvironmentObject private var opening: Opening
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: What's on the page

    /// True when friends have posted but you haven't. The server decides this — we just read the flag it sent rather than inferring it from nil fields.
    private var isLocked: Bool { items.contains { $0.locked } }

    /// Nothing to show yet: either locked, or nobody has posted at all.
    private var needsSong: Bool { isLocked || pages.isEmpty }

    private var myRecord: TodayFeedItem? { items.first { $0.isMine } }
    private var friendRecords: [TodayFeedItem] { items.filter { !$0.isMine } }

    /// Friends in the order they posted, then you.
    private var pages: [TodayFeedItem] {
        friendRecords.sorted { $0.id < $1.id } + (myRecord.map { [$0] } ?? [])
    }

    // MARK: The page

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 0) {
                    TodayHeader(streak: loaded ? streak.effectiveCount : 0)

                    if !loaded {
                        Color.clear.frame(height: 400)
                    } else if needsSong {
                        LockedEditionView(names: friendRecords.map(\.username)) {
                            opening.todayFrame = $0
                        }
                    } else {
                        EditionPager(posts: pages,
                                     counts: reactionCounts,
                                     mine: myReactionsByPost,
                                     currentID: $currentID,
                                     onReact: react)
                            .padding(.top, 6)
                        if friendRecords.isEmpty {
                            InviteRow()
                                .padding(.horizontal, 24)
                                .padding(.top, 24)
                        }
                    }
                }
                .padding(.top, 12)
                // The tab bar floats over the page, so leave room to scroll clear of it.
                .padding(.bottom, RecordTabBar.height + 12)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.45), value: needsSong)
            }
            .scrollIndicators(.hidden)
            .refreshable {
                await loadProfile()
                await loadFeedAndReactions()
            }
            .background(Color.recordBG.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .recordDestinations(path: $path)
        }
        .task {
            await loadProfile()
            await loadFeedAndReactions()
        }
        .onChange(of: scenePhase) { _, phase in
            // Back from the background: it may be a new day, or friends posted.
            guard phase == .active, loaded else { return }
            Task {
                await loadProfile()
                await loadFeedAndReactions()
            }
        }
        .onChange(of: session.friendsVersion) {
            Task { await loadFeedAndReactions() }
        }
        .onChange(of: path) { _, newPath in
            // When the path goes back to empty, we've landed home - reload the feed.
            if newPath.isEmpty {
                Task {
                    await loadProfile()
                    await loadFeedAndReactions()
                }
            }
        }
    }

    private func react(_ postID: Int, _ type: String) {
        Task { await tapReaction(postID: postID, type: type) }
    }

    // MARK: Data

    func loadProfile() async {
        do {
            let userID = try await supabase.auth.session.user.id
            
            myUserID = userID.uuidString.lowercased()
            
            let profile: ProfileWithStreak = try await supabase
                .from("profiles")
                .select("current_streak, last_post_date")
                .eq("id", value: userID)
                .single()
                .execute()
                .value
            var lastDate: Date? = nil
            if let lastStr = profile.last_post_date {
                let fmt = DateFormatter()
                fmt.dateFormat = "yyyy-MM-dd"
                fmt.timeZone = TimeZone(identifier: "UTC")!
                lastDate = fmt.date(from: lastStr)
            }
            streak = Streak(count: profile.current_streak, lastPostDate: lastDate)
            
        } catch {
            AppLog.loud("today profile load", error, say: "Couldn't load your streak. Pull to retry.")
        }
    }
    
    func loadFeedAndReactions() async {
        //1. get my user id
        if myUserID.isEmpty {
            if let uid = try? await supabase.auth.session.user.id {
                myUserID = uid.uuidString.lowercased()
            }
        }
        //2. load today's posts
        items = await fetchTodayFeed()
        guard !Task.isCancelled else { return }
        //3. load reactions for those posts, then shape them
        let postIDs = items.map { $0.id }
        let reactions = await fetchReactions(postIDs: postIDs)
        guard !Task.isCancelled else { return }
        reactionCounts = countReactions(reactions)
        myReactionsByPost = myReactions(reactions, myUserID: myUserID)
        if currentID == nil || !pages.contains(where: { $0.id == currentID }) {
            currentID = pages.first?.id
        }

        loaded = true
        session.todayCover = myRecord?.album_art_url
        opening.landsOnToday = needsSong
        opening.isReady = true
    }
    
    func tapReaction(postID: Int, type: String) async {
        guard !myUserID.isEmpty else { return }
        
        do {
            let existing = myReactionsByPost[postID]
            
            if existing == type {
                // tapped the same one → remove it
                try await supabase
                    .from("reactions")
                    .delete()
                    .eq("post_id", value: postID)
                    .eq("user_id", value: myUserID)
                    .execute()
            } else if existing != nil {
                // tapped a different one → switch it
                try await supabase
                    .from("reactions")
                    .update(["type": type])
                    .eq("post_id", value: postID)
                    .eq("user_id", value: myUserID)
                    .execute()
            } else {
                // no reaction yet → add it
                let newReaction = NewReaction(post_id: postID, user_id: myUserID, type: type)
                try await supabase
                    .from("reactions")
                    .insert(newReaction)
                    .execute()
            }
            
            //reload reactions so counts + my-pick refresh
            let postIDs = items.map { $0.id }
            let reactions = await fetchReactions(postIDs: postIDs)
            reactionCounts = countReactions(reactions)
            myReactionsByPost = myReactions(reactions, myUserID: myUserID)
            
        } catch {
            AppLog.loud("save reaction", error, say: "Couldn't save that reaction.")
        }
    }
}
