//
//  AuthView.swift
//  RECORD
//
//  Created by Amir Rashidov on 28.06.2026.
//
//  The login page: two friends on a big record, and Continue with Apple.
//  "Log in with email" is only for people who already have an account.
//

import AuthenticationServices
import SwiftUI
import Supabase

struct AuthView: View {
    /// Sign-in worked. The drawing turns once while the page fades away.
    let isLeaving: Bool

    @EnvironmentObject private var session: Session
    @State private var errorMessage: String?
    @State private var isLoading = false
    @State private var showsEmail = false
    @State private var nonce = AppleNonce()

    /// Also busy after Apple says yes, while the server looks up the profile.
    private var isBusy: Bool { isLoading || session.account != .signedOut }

    var body: some View {
        ZStack {
            Color.recordLoginBG.ignoresSafeArea()

            page
                .ignoresSafeArea(.keyboard)
                .opacity(showsEmail ? 0 : 1)

            if showsEmail {
                EmailLoginView(goBack: { showsEmail = false })
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.2), value: showsEmail)
        .compositingGroup()      // fades as one picture, so no square shows
        .opacity(isLeaving ? 0 : 1)
        .animation(isLeaving ? LoginMotion.fade : nil, value: isLeaving)
        .allowsHitTesting(!isLeaving)
        .accessibilityHidden(isLeaving)
        .onChange(of: isLeaving) { _, leaving in
            if leaving { showsEmail = false }
        }
    }

    // MARK: The page

    private var page: some View {
        GeometryReader { screen in
            VStack(spacing: 0) {
                // The buttons stay at the bottom. With large text, the rest scrolls.
                GeometryReader { space in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            Spacer(minLength: 0)
                            LoginDrawing(side: screen.size.width * 1.12, isLeaving: isLeaving)
                                .frame(width: screen.size.width)
                            Spacer(minLength: 0)
                            words(titleSize: min(48, screen.size.height / 16))
                                .padding(.top, -12)      // the drawing ends in empty black
                        }
                        .frame(minHeight: space.size.height)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .scrollIndicatorsFlash(onAppear: true)
                    .scrollClipDisabled()      // shoes may swing past the edge
                }
                buttons
                    .background(Color.recordLoginBG.ignoresSafeArea())
                    .opacity(isLeaving ? 0 : 1)
                    .animation(.easeOut(duration: 0.2), value: isLeaving)
            }
        }
    }

    private func words(titleSize: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            // Two texts, because Spectral leaves a lot of air between lines.
            VStack(alignment: .leading, spacing: 0) {
                Text("One song").fixedSize().frame(height: titleSize)
                Text("a day.").fixedSize().frame(height: titleSize)
            }
            .font(.display(titleSize))
            .dynamicTypeSize(.large)       // already huge
            .foregroundStyle(Color.recordText)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("One song a day.")
            .accessibilityAddTraits(.isHeader)

            if let errorMessage {
                AccountError(message: errorMessage)
            } else {
                Text("Shared with close friends.")
                    .font(.sans(15))
                    .foregroundStyle(Color.recordSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 24)
        .opacity(isLeaving ? 0 : 1)
        .animation(.easeOut(duration: 0.2), value: isLeaving)
    }

    private var buttons: some View {
        VStack(spacing: 4) {
            // White is Apple's own style for dark backgrounds.
            SignInWithAppleButton(.continue) { request in
                nonce = AppleNonce()
                request.requestedScopes = [.email]
                request.nonce = nonce.hashed
            } onCompletion: { result in
                Task { await finishApple(result) }
            }
            .signInWithAppleButtonStyle(.white)
            .frame(height: 56)
            .clipShape(Capsule())

            Button {
                errorMessage = nil
                showsEmail = true
            } label: {
                Text(isBusy ? "One moment" : "Log in with email")
                    .font(.sans(15))
                    .foregroundStyle(Color.recordSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .disabled(isBusy)
        .padding(.horizontal, 24)
        .padding(.top, 16)
        .padding(.bottom, 4)
    }

    /// Apple's sheet has closed, one way or another.
    private func finishApple(_ result: Result<ASAuthorization, Error>) async {
        errorMessage = nil
        isLoading = true
        defer { isLoading = false }

        do {
            try await AppleSignIn.finish(result.get(), nonce: nonce)
        } catch {
            guard !AppleSignIn.isCancel(error) else { return }
            AppLog.quiet("sign in with Apple", error)
            errorMessage = error is URLError
                ? "No connection. Check your internet and try again."
                : "Couldn't sign in with Apple. Try again."
        }
    }
}

// MARK: - The drawing

/// Rocks slowly, and makes one full turn when you're in.
/// With Reduce Motion it does neither.
struct LoginDrawing: View {
    let side: CGFloat
    let isLeaving: Bool

    @State private var start = Date.now
    @State private var leftAt: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The drawing is stored ready-made in three sizes. The middle one
    /// (2048 pixels) is more than the widest iPhone needs, and opens faster
    /// than the biggest.
    static let image = UIImage(named: "login-drawing", in: nil,
                               compatibleWith: UITraitCollection(displayScale: 2)) ?? UIImage()

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { context in
            Image(uiImage: Self.image)
                .resizable()
                .interpolation(.high)
                .frame(width: side, height: side)
                .rotationEffect(.degrees(reduceMotion ? 0 : angle(at: context.date)))
        }
        .accessibilityElement()
        .accessibilityAddTraits(.isImage)
        .accessibilityLabel("Two friends lying on a big record. Their shared earphone wire makes a heart.")
        .onChange(of: isLeaving) { _, leaving in
            leftAt = leaving ? .now : nil
        }
    }

    private func angle(at date: Date) -> Double {
        LoginMotion.rock(at: date.timeIntervalSince(start))
            + LoginMotion.turn(at: leftAt.map { date.timeIntervalSince($0) } ?? 0)
    }
}

/// How the login page moves. Times are in seconds, angles in degrees.
nonisolated enum LoginMotion {
    static let leaveTime = 0.85
    static let fade = Animation.easeInOut(duration: 0.5).delay(0.35)

    /// 2 degrees each way. There and back takes 9 seconds.
    static func rock(at time: Double) -> Double {
        2 * sin(time / 9 * 2 * .pi)
    }

    /// One full turn: starts gently, ends gently.
    static func turn(at time: Double) -> Double {
        let x = min(1, max(0, time / leaveTime))
        return 360 * (x < 0.5 ? 4 * x * x * x : 1 - pow(2 - 2 * x, 3) / 2)
    }
}

// MARK: - Email

struct EmailLoginView: View {
    let goBack: () -> Void

    @EnvironmentObject private var session: Session
    @State private var email = ""
    @State private var password = ""
    @State private var errorMessage: String?
    @State private var isLoading = false
    @FocusState private var isTyping: Bool

    private var isBusy: Bool { isLoading || session.account != .signedOut }

    var body: some View {
        AccountPage {
            Text("Welcome back")
                .font(.display(34))
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .foregroundStyle(Color.recordText)
                .accessibilityAddTraits(.isHeader)

            VStack(spacing: 12) {
                TextField("", text: $email, prompt: Text("Email").foregroundColor(.recordSecondary))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.emailAddress)
                    .textContentType(.username)
                    .accountField()

                SecureField("", text: $password, prompt: Text("Password").foregroundColor(.recordSecondary))
                    .textContentType(.password)
                    .submitLabel(.go)
                    .onSubmit { Task { await logIn() } }
                    .accountField()
            }
            .focused($isTyping)
            .onChange(of: email + password) { errorMessage = nil }

            if let errorMessage {
                AccountError(message: errorMessage)
            }

            Button {
                Task { await logIn() }
            } label: {
                InkButtonLabel(title: isBusy ? "One moment" : "Log in")
            }
            .buttonStyle(.plain)
            .disabled(isBusy)
        }
        .overlay(alignment: .topLeading) {
            Button(action: goBack) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(Color.recordText)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isBusy)
            .accessibilityLabel("Back")
            .padding(.leading, 12)
            .padding(.top, 20)
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)      // VoiceOver stays on this page
        .accessibilityAction(.escape, goBack)
    }

    private func logIn() async {
        guard !isBusy else { return }
        isTyping = false      // so a message and the button have room
        errorMessage = nil
        isLoading = true
        defer { isLoading = false }

        do {
            try await supabase.auth.signIn(email: email, password: password)
        } catch {
            AppLog.quiet("log in", error)
            errorMessage = error.localizedDescription
        }
    }
}

#if DEBUG
#Preview("Login") {
    AuthView(isLeaving: false)
        .environmentObject(Session())
        .preferredColorScheme(.dark)
}

#Preview("Email") {
    EmailLoginView(goBack: {})
        .environmentObject(Session())
        .preferredColorScheme(.dark)
}
#endif
