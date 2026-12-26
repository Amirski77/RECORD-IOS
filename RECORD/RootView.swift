//
//  RootView.swift
//  RECORD
//
//  Created by Amir Rashidov on 29.06.2026.
//

import SwiftUI
import Supabase

struct RootView: View {
    @StateObject private var session = Session()
    @StateObject private var audio = AudioPlayer()
    @StateObject private var opening = Opening()
    @State private var invite = PendingInvite()
    @State private var redeemMessage: String?
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            switch session.account {
            case .checking:
                CheckingView()
            case .signedOut:
                AuthView()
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
        .environmentObject(session)
        .recordErrorBanner()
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
            session.onReady = { opening.playIfNewDay() }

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

    /// Quietly means: don't mention it if there is still no connection.
    private func useInvite(quietly: Bool = false) async {
        guard session.account == .ready, let result = await invite.use() else { return }
        if quietly && result.reason == "offline" { return }
        if result.ok { session.friendsVersion += 1 }
        // Someone new sees their first opening right now. Don't cover it.
        while opening.isPlaying { try? await Task.sleep(for: .milliseconds(100)) }
        redeemMessage = result.message
    }
}

#Preview {
    RootView()
}
