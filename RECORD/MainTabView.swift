//
//  MainTabView.swift
//  RECORD
//
//  Root shell for the app. Spec §3.
//
//  The three NavigationPaths live HERE rather than inside each screen, because
//  the tab bar needs to clear them: tapping the tab you're already on pops that
//  tab back to its root. State that gets reset from outside has to live outside.
//

import SwiftUI

// MARK: - Tabs

enum RecordTab: Hashable, CaseIterable {
    case diary, today, friends     // left to right in the bar

    var label: String {
        switch self {
        case .today:   "Today"
        case .diary:   "Diary"
        case .friends: "Friends"
        }
    }
}

// MARK: - Shell

struct MainTabView: View {
    @State private var selection: RecordTab = .today
    @EnvironmentObject private var session: Session
    @EnvironmentObject private var opening: Opening
    @Environment(\.scenePhase) private var scenePhase

    @State private var todayPath = NavigationPath()
    @State private var diaryPath = NavigationPath()
    @State private var friendsPath = NavigationPath()
    @State private var isTyping = false     // the keyboard is on screen
    @StateObject private var picker = ReactionPicker()

    var body: some View {
        TabView(selection: $selection) {
            // Each tab hides Apple's own bar, or it shows behind ours.
            ContentView(path: $todayPath)
                .toolbarVisibility(.hidden, for: .tabBar)
                .tag(RecordTab.today)

            DiaryTabView(path: $diaryPath)
                .toolbarVisibility(.hidden, for: .tabBar)
                .tag(RecordTab.diary)

            FriendsView(path: $friendsPath)
                .toolbarVisibility(.hidden, for: .tabBar)
                .tag(RecordTab.friends)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // The keyboard would push the bar up over the page, so it steps aside.
            if !isTyping {
                RecordTabBar(selection: $selection,
                             cover: session.todayCover,
                             onReselect: popToRoot,
                             onRecordFrame: { opening.tabFrame = $0 })
                    .transition(.opacity)
            }
        }
        .environmentObject(picker)
        // Tapping anywhere outside the emoji row closes it, the tab bar included.
        .simultaneousGesture(
            SpatialTapGesture(coordinateSpace: .global)
                .onEnded { picker.closeIfOutside($0.location) },
            isEnabled: picker.openPost != nil
        )
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            withAnimation(.easeOut(duration: 0.2)) { isTyping = true }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            withAnimation(.easeOut(duration: 0.2)) { isTyping = false }
        }
        .onChange(of: scenePhase) { _, phase in
            // iPhones keep apps asleep for days, so a new day can start without
            // a fresh launch. Never interrupt someone who is choosing a song.
            guard phase == .active, todayPath.isEmpty else { return }
            if opening.playIfNewDay() { selection = .today }
        }
        .background(Color.recordBG.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    private func popToRoot(_ tab: RecordTab) {
        switch tab {
        case .today:   todayPath = NavigationPath()
        case .diary:   diaryPath = NavigationPath()
        case .friends: friendsPath = NavigationPath()
        }
    }
}

// MARK: - Shared navigation destinations
//
// A destination is only visible to the NavigationStack it's registered on.
// Three tabs means three stacks, so this goes on all of them.

struct RecordDestinations: ViewModifier {
    @Binding var path: NavigationPath

    func body(content: Content) -> some View {
        content
            .navigationDestination(for: String.self) { value in
                switch value {
                case "search":   SearchView(path: $path)
                case "settings": SettingsView()
                default:         EmptyView()
                }
            }
            .navigationDestination(for: Song.self) { song in
                PostConfirmView(song: song, path: $path)
            }
            .navigationDestination(for: ProfileRoute.self) { route in
                ProfileView(userID: route.userID,
                            username: route.username,
                            isMe: route.isMe)
            }
    }
}

extension View {
    func recordDestinations(path: Binding<NavigationPath>) -> some View {
        modifier(RecordDestinations(path: path))
    }
}

// MARK: - Diary tab
//
// ProfileView needs userID / username / isMe, and a tab root has no parent to
// pass them. This wrapper reads them from the shared Session instead.

struct DiaryTabView: View {
    @Binding var path: NavigationPath
    @EnvironmentObject private var session: Session

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if session.userID.isEmpty {
                    Color.recordBG.ignoresSafeArea()
                } else {
                    ProfileView(userID: session.userID,
                                username: session.username,
                                isMe: true)
                        .id(session.userID)   // rebuild once identity resolves
                }
            }
            .recordDestinations(path: $path)
        }
    }
}

// MARK: - The bar

struct RecordTabBar: View {
    static let height: CGFloat = 78     // the capsule and the gap under it

    @Binding var selection: RecordTab
    let cover: String?                              // your song today, if you posted
    var onReselect: (RecordTab) -> Void
    var onRecordFrame: (CGRect) -> Void = { _ in }  // tells the opening where to land

    var body: some View {
        HStack(spacing: 10) {
            ForEach(RecordTab.allCases, id: \.self) { tab in
                item(tab)
            }
        }
        .padding(6)
        .glassEffect(.regular, in: .capsule)
        .frame(maxWidth: .infinity)
        .padding(.bottom, 4)
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func item(_ tab: RecordTab) -> some View {
        let isActive = selection == tab

        return Button {
            if isActive {
                onReselect(tab)      // already here → pop to root
            } else {
                selection = tab
            }
        } label: {
            if tab == .today {
                MiniRecord(cover: cover)
                    .onGeometryChange(for: CGRect.self) { proxy in
                        proxy.frame(in: .global)
                    } action: { frame in
                        onRecordFrame(frame)
                    }
                    .padding(3)
                    .overlay {
                        Circle().strokeBorder(Color.recordAccent.opacity(isActive ? 1 : 0),
                                              lineWidth: 2.5)
                            .padding(-2)
                    }
                    .contentShape(.circle)
            } else {
                TabIcon(tab: tab)
                    .frame(width: 24, height: 24)
                    .foregroundStyle(isActive ? Color.recordAccent : Color.recordText)
                    .frame(width: 58, height: 48)
                    .background(Color.white.opacity(isActive ? 0.12 : 0), in: Capsule())
                    .contentShape(Capsule())
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.label)
        .accessibilityAddTraits(isActive ? [.isSelected, .isButton] : .isButton)
    }
}

extension View {
    /// The tab bar floats over every page. Put this on whatever is inside a
    /// ScrollView, so the last thing on the page can scroll clear of the bar.
    func clearsTabBar() -> some View {
        padding(.bottom, RecordTabBar.height + 12)
    }
}

// MARK: - Icons
//
// Drawn, not SF Symbols. 24pt box, 1.8pt stroke, inherits foregroundStyle.
// Today has no icon: it is the record itself.

struct TabIcon: View {
    let tab: RecordTab

    var body: some View {
        let line = StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round)
        switch tab {
        case .diary:   CalendarIcon().stroke(style: line)
        case .friends: FriendsIcon().stroke(style: line)
        case .today:   EmptyView()
        }
    }
}

private struct CalendarIcon: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.addRoundedRect(in: CGRect(x: 3.5, y: 4.5, width: 17, height: 16),
                         cornerSize: CGSize(width: 4, height: 4))
        p.move(to: CGPoint(x: 3.5, y: 10));  p.addLine(to: CGPoint(x: 20.5, y: 10))
        p.move(to: CGPoint(x: 8.5, y: 2.5)); p.addLine(to: CGPoint(x: 8.5, y: 6.5))
        p.move(to: CGPoint(x: 15.5, y: 2.5)); p.addLine(to: CGPoint(x: 15.5, y: 6.5))
        return p
    }
}

private struct FriendsIcon: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        // the one in front
        p.addEllipse(in: CGRect(x: 5.3, y: 4.8, width: 7.4, height: 7.4))
        p.move(to: CGPoint(x: 2.5, y: 20))
        p.addCurve(to: CGPoint(x: 9, y: 14),
                   control1: CGPoint(x: 2.9, y: 16), control2: CGPoint(x: 5.5, y: 14))
        p.addCurve(to: CGPoint(x: 15.5, y: 20),
                   control1: CGPoint(x: 12.5, y: 14), control2: CGPoint(x: 15.1, y: 16))
        // the one behind
        p.move(to: CGPoint(x: 16, y: 5.2))
        p.addArc(center: CGPoint(x: 14.83, y: 8.5), radius: 3.5,
                 startAngle: .degrees(-70.5), endAngle: .degrees(70.5), clockwise: false)
        p.move(to: CGPoint(x: 18.3, y: 14.7))
        p.addCurve(to: CGPoint(x: 21.5, y: 20),
                   control1: CGPoint(x: 20.2, y: 15.6), control2: CGPoint(x: 21.3, y: 17.4))
        return p
    }
}
