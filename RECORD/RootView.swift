//
//  RootView.swift
//  RECORD
//
//  Created by Amir Rashidov on 29.06.2026.
//

import SwiftUI
import Supabase

/// The login page stays on top a moment longer than you are logged out,
/// so it can fade into the app.
private enum LoginPage { case hidden, shown, leaving }

struct RootView: View {
    @StateObject private var session = Session()
    @StateObject private var audio = AudioPlayer()
    @StateObject private var opening = Opening()
    @State private var invite = PendingInvite()
    @State private var redeemMessage: String?
    @State private var login = LoginPage.hidden
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            switch session.account {
            case .checking:
                CheckingView()
            case .signedOut:
                Color.recordLoginBG.ignoresSafeArea()     // the login page is on top
            case .needsUsername:
                ChooseUsernameView()
            case .unreachable:
                UnreachableView()
            case .ready:
                MainTabView()
                    .overlay {
                        if opening.isPlaying { OpeningView(opening: opening) }
                    }
                    .environmentObject(opening)
                    .environmentObject(audio)
            }
        }
        .overlay {
            if login != .hidden { AuthView(isLeaving: login == .leaving) }
        }
        .environmentObject(session)
        .recordErrorBanner()
        .onChange(of: session.account) { _, account in
            switch account {
            case .signedOut: login = .shown
            case .checking: break                         // stay until we know
            case .needsUsername, .ready: if login == .shown { leaveLogin() }
            case .unreachable: login = .hidden
            }
        }
        .onOpenURL { url in
            invite.save(from: url)
            Task { await useInvite() }
        }
        // The link can arrive before the person has an account, or a username.
        // It waits until they have both.
        .onChange(of: session.account) { _, account in
            if account == .ready { Task { await useInvite() } }
        }
        // An invite that failed without a connection gets another chance here.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await useInvite(quietly: true) } }
        }
        .alert("Invite",
               isPresented: Binding(get: { redeemMessage != nil },
                                     set: { if !$0 { redeemMessage = nil } })) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(redeemMessage ?? "")
        }
        .task {
            session.onReady = {
                if login == .hidden { opening.playIfNewDay() } else { opening.countAsPlayed() }
            }

            // Starts with whoever is already logged in, then every change.
            // The server call runs on its own, so logging out never waits for it.
            for await state in supabase.auth.authStateChanges {
                if let user = state.session?.user {
                    Task { await session.signedIn(as: user.id) }
                } else {
                    audio.stop()   // covers every way out: log out, delete, expiry
                    opening.finish()
                    session.signedOut()
                }
            }
        }
    }

    private func leaveLogin() {
        Task {
            // Building the app takes a moment. Do that first, under the login
            // page, so the turn is smooth.
            try? await Task.sleep(for: .milliseconds(80))
            guard login == .shown else { return }
            login = .leaving
            try? await Task.sleep(for: .seconds(LoginMotion.leaveTime + 0.05))
            if login == .leaving { login = .hidden }
        }
    }

    /// Quietly means: don't mention it if there is still no connection.
    private func useInvite(quietly: Bool = false) async {
        guard session.account == .ready, let result = await invite.use() else { return }
        if quietly && result.reason == "offline" { return }
        if result.ok { session.friendsVersion += 1 }
        // The opening or the login page is still moving. Don't cover it.
        while opening.isPlaying || login != .hidden { try? await Task.sleep(for: .milliseconds(100)) }
        redeemMessage = result.message
    }
}

#if DEBUG
#Preview {
    RootView()
}
#endif
