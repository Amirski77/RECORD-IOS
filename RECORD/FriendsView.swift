//
//  FriendsView.swift
//  RECORD
//
//  The Friends tab. Spec §2.
//
//  Three states share one screen: searching (results replace everything),
//  requests pending (section above the circle), and settled (circle only).
//

import SwiftUI
import Supabase

struct FriendsView: View {
    @Binding var path: NavigationPath

    @State private var friends: [Friend] = []
    @State private var requests: [FriendRequest] = []
    @State private var query = ""
    @State private var results: [UserSearchResult] = []
    @State private var searching = false
    @State private var openRow: String?
    @State private var pendingRemoval: Friend?
    @State private var inviteLink: URL?     // nil until the server gives us a code
    @EnvironmentObject private var session: Session

    // Rows we've just acted on, so the button flips before the server
    // round-trip finishes. Cleared whenever we reload.
    @State private var sentTo: Set<String> = []

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                Color.recordBG.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {

                        Text("Friends")
                            .font(.display(34))
                            .foregroundStyle(Color.recordDisplay)
                            .padding(.bottom, 16)

                        searchField

                        if !query.trimmingCharacters(in: .whitespaces).isEmpty {
                            searchResults
                        } else {
                            inviteRow

                            if !requests.isEmpty {
                                sectionHeader("Requests")
                                ForEach(requests) { request in
                                    requestRow(request)
                                    if request.id != requests.last?.id { divider }
                                }
                            }

                            sectionHeader("Your circle")

                            if friends.isEmpty {
                                emptyCircle
                            } else {
                                ForEach(friends) { friend in
                                    friendRow(friend)
                                    if friend.id != friends.last?.id { divider }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 20)
                    // The tab bar floats over the page, so leave room to scroll clear of it.
                    .padding(.bottom, RecordTabBar.height + 12)
                }
                .refreshable { await load() }
            }
            .toolbar(.hidden, for: .tabBar)
            .recordDestinations(path: $path)
        }
        .task { await load() }
        .task(id: query) { await runSearch() }
        .onChange(of: session.friendsVersion) { Task { await load() } }
        .confirmationDialog(
            "Remove \(pendingRemoval?.username ?? "friend")?",
            isPresented: Binding(
                get: { pendingRemoval != nil },
                set: { if !$0 { pendingRemoval = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Remove", role: .destructive) {
                guard let friend = pendingRemoval else { return }
                pendingRemoval = nil
                Task {
                    _ = await removeFriendship(with: friend.id)
                    await load()
                }
            }
            Button("Cancel", role: .cancel) { pendingRemoval = nil }
        }
    }

    // MARK: - Invite
    //
    // Opening the link connects both people straight away (see Invites.swift).
    // ShareLink is Apple's own share sheet: Messages, WhatsApp, Copy, and so on.

    @ViewBuilder
    private var inviteRow: some View {
        if let inviteLink {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Invite a friend")
                        .font(.sans(17))
                        .foregroundStyle(Color.recordText)
                    Text("Connects you both instantly")
                        .font(.sans(14))
                        .foregroundStyle(Color.recordSecondary)
                }

                Spacer()

                ShareLink(item: inviteLink,
                          message: Text("Share one song a day with me on RECORD.")) {
                    pill("Share link", filled: true)
                        .frame(minHeight: 44)          // comfortable tap target
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Share your invite link")
            }
            .padding(.top, 18)
        }
    }

    // MARK: - Search

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 16))
                .foregroundStyle(Color.recordSecondary)

            TextField("", text: $query, prompt:
                Text("Find someone by username")
                    .foregroundStyle(Color.recordSecondary)
            )
            .font(.sans(17))
            .foregroundStyle(Color.recordText)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(.search)

            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(Color.recordTertiary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .background(Color.recordField, in: RoundedRectangle(cornerRadius: 12))
    }

    @ViewBuilder
    private var searchResults: some View {
        if searching && results.isEmpty {
            Text("Searching…")
                .font(.sans(15))
                .foregroundStyle(Color.recordTertiary)
                .padding(.top, 24)
        } else if results.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("No one by that name.")
                    .font(.display(19, .bold))
                    .foregroundStyle(Color.recordText)
                Text("Check the first letters, or try fewer.")
                    .font(.sans(15))
                    .foregroundStyle(Color.recordSecondary)
            }
            .padding(.top, 28)
        } else {
            sectionHeader("Results")
            ForEach(results) { result in
                resultRow(result)
                if result.id != results.last?.id { divider }
            }
        }
    }

    private func runSearch() async {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else {
            results = []
            searching = false
            return
        }
        searching = true
        // Wait out fast typing. .task(id:) cancels this when query changes
        // again, so only the last keystroke reaches the network.
        try? await Task.sleep(for: .milliseconds(300))
        guard !Task.isCancelled else { return }
        results = await searchUsers(q)
        searching = false
    }

    // MARK: - Rows

    private func resultRow(_ result: UserSearchResult) -> some View {
        HStack(spacing: 14) {
            FriendAvatar(username: result.username, url: result.avatar_url)

            Text(result.username)
                .font(.sans(17))
                .foregroundStyle(Color.recordText)

            Spacer()

            let relation = sentTo.contains(result.id) ? .sentByMe : result.relation

            switch relation {
            case .none:
                Button {
                    sentTo.insert(result.id)
                    Task { _ = await sendFriendRequest(to: result.id) }
                } label: {
                    pill("Add", filled: true)
                }
                .buttonStyle(.plain)

            case .sentByMe:
                pill("Requested", filled: false)
                    .opacity(0.6)

            case .sentToMe:
                Button {
                    Task {
                        _ = await acceptFriendRequest(from: result.id)
                        await load()
                    }
                } label: {
                    pill("Accept", filled: true)
                }
                .buttonStyle(.plain)

            case .friends:
                Text("In your circle")
                    .font(.sans(12))
                    .foregroundStyle(Color.recordTertiary)
            }
        }
        .padding(.vertical, 13)
    }

    private func requestRow(_ request: FriendRequest) -> some View {
        HStack(spacing: 14) {
            FriendAvatar(username: request.username, url: request.avatar_url)

            VStack(alignment: .leading, spacing: 2) {
                Text(request.username)
                    .font(.sans(17))
                    .foregroundStyle(Color.recordText)
                Text("\(request.record_count) song\(request.record_count == 1 ? "" : "s")")
                    .font(.sans(14))
                    .foregroundStyle(Color.recordSecondary)
            }

            Spacer()

            HStack(spacing: 6) {
                Button {
                    Task {
                        _ = await removeFriendship(with: request.id)
                        await load()
                    }
                } label: {
                    pill("Decline", filled: false)
                }
                .buttonStyle(.plain)

                Button {
                    Task {
                        _ = await acceptFriendRequest(from: request.id)
                        await load()
                    }
                } label: {
                    pill("Accept", filled: true)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 14)
    }

    private func friendRow(_ friend: Friend) -> some View {
        SwipeToRemove(
            isOpen: openRow == friend.id,
            onOpenChange: { openRow = $0 ? friend.id : nil },
            onRemove: { pendingRemoval = friend },
            onTap: {
                path.append(ProfileRoute(userID: friend.id,
                                         username: friend.username,
                                         isMe: false))
            }
        ) {
            HStack(spacing: 14) {
                FriendAvatar(username: friend.username, url: friend.avatar_url)

                VStack(alignment: .leading, spacing: 2) {
                    Text(friend.username)
                        .font(.sans(17))
                        .foregroundStyle(Color.recordText)
                    Text(friendSubtitle(friend))
                        .font(.sans(14))
                        .foregroundStyle(Color.recordSecondary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color.recordDot)
            }
            .padding(.vertical, 13)
            .contextMenu {
                Button("Remove friend", role: .destructive) {
                    pendingRemoval = friend
                }
            }
        }
    }

    private func friendSubtitle(_ friend: Friend) -> String {
        guard friend.posted_today else { return "Nothing yet today" }
        if friend.current_streak > 1 {
            return "Posted today, \(friend.current_streak) days"
        }
        return "Posted today"
    }

    // MARK: - Pieces

    private func sectionHeader(_ text: String) -> some View {
        Text(text)
            .font(.sans(19, .medium))
            .foregroundStyle(Color.recordText)
            .accessibilityAddTraits(.isHeader)
            .padding(.top, 28)
    }

    private var divider: some View {
        Rectangle()
            .fill(Color.recordSeparator)
            .frame(height: 1)
            .padding(.leading, 60)      // starts under the name, not the photo
    }

    /// White for the thing you probably want, grey for the other one.
    private func pill(_ text: String, filled: Bool) -> some View {
        Text(text)
            .font(.sans(14, .medium))
            .foregroundStyle(filled ? Color.recordBG : Color.recordText)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(filled ? Color.recordText : Color.recordQuiet, in: Capsule())
            .fixedSize()
    }

    private var emptyCircle: some View {
        VStack(spacing: 8) {
            RecordEye()
                .padding(.bottom, 14)
            Text("No one here yet")
                .font(.display(24))
                .foregroundStyle(Color.recordText)
            Text("RECORD is better with one good friend.\nSend them your link.")
                .font(.sans(16))
                .foregroundStyle(Color.recordSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 32)
    }

    // MARK: - Loading

    private func load() async {
        sentTo.removeAll()
        async let f = fetchFriends()
        async let r = fetchFriendRequests()
        friends = await f
        requests = await r

        // The code never changes once created, so one successful fetch is enough.
        if inviteLink == nil, let code = await fetchMyInviteCode() {
            inviteLink = inviteURL(for: code)
        }
    }
}

// MARK: - Avatar

struct FriendAvatar: View {
    let username: String
    let url: String?
    var size: CGFloat = 46

    var body: some View {
        Group {
            if let url, let parsed = URL(string: url) {
                AsyncImage(url: parsed) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    AvatarView(username: username, size: size)
                }
                .frame(width: size, height: size)
                .clipShape(Circle())
            } else {
                AvatarView(username: username, size: size)
            }
        }
    }
}

// MARK: - Swipe to remove
//
// Native .swipeActions needs a List, and this screen isn't one. The row sits
// in a ZStack above the button and slides left to reveal it.

struct SwipeToRemove<Content: View>: View {
    let isOpen: Bool
    let onOpenChange: (Bool) -> Void
    let onRemove: () -> Void
    let onTap: () -> Void
    @ViewBuilder var content: Content

    @State private var drag: CGFloat = 0
    @State private var didDrag = false
    private let width: CGFloat = 84

    private var offset: CGFloat {
        min(0, max(-width, (isOpen ? -width : 0) + drag))
    }

    var body: some View {
        ZStack(alignment: .trailing) {
            Button {
                onRemove()
                onOpenChange(false)
            } label: {
                VStack(spacing: 4) {
                    Image(systemName: "trash")
                        .font(.system(size: 15))
                    Text("Remove")
                        .font(.sans(10, .medium))
                }
                .foregroundStyle(Color.recordText)
                .frame(width: width)
                .frame(maxHeight: .infinity)
                .background(Color.recordDanger)
            }
            .buttonStyle(.plain)
            .opacity(offset < -2 ? 1 : 0)

            content
                .background(Color.recordBG)
                .offset(x: offset)
                // .offset only moves the picture, not the tappable area. Move
                // that too, or the row keeps covering the Remove button.
                .contentShape(Rectangle().offset(x: offset))
                .onTapGesture {
                    // A drag that releases over this view still fires the tap
                    // gesture underneath it — without this guard, ending a
                    // swipe can also navigate into the row you were swiping.
                    guard !didDrag else { return }
                    // An open row closes on tap instead of navigating.
                    if isOpen {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                            onOpenChange(false)
                        }
                    } else {
                        onTap()
                    }
                }
                // Simultaneous, so a finger that starts on a row can still
                // scroll the page. Only sideways drags move the row.
                .simultaneousGesture(
                    DragGesture(minimumDistance: 12)
                        .onChanged { value in
                            guard abs(value.translation.width) > abs(value.translation.height)
                            else { return }
                            didDrag = true
                            drag = value.translation.width
                        }
                        .onEnded { value in
                            guard didDrag else { return }
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                                onOpenChange(value.translation.width < -width / 2)
                                drag = 0
                            }
                            // Reset on the next run loop, after the tap that
                            // fires on release has seen didDrag == true.
                            DispatchQueue.main.async { didDrag = false }
                        }
                )
        }
        .clipped()
    }
}
