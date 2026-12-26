//
//  AuthView.swift
//  RECORD
//
//  Created by Amir Rashidov on 28.06.2026.
//

import AuthenticationServices
import SwiftUI
import Supabase

struct AuthView: View {
    // STATE — these remember what the user types and does
    @State private var isSignUp = false
    @State private var email = ""
    @State private var password = ""
    @State private var username = ""
    @State private var errorMessage: String?
    @State private var isLoading = false
    @State private var nonce = AppleNonce()

    var body: some View {
        AccountPage {
            Text(isSignUp ? "Create your account" : "Welcome back")
                .font(.display(34))
                .foregroundStyle(Color.recordText)

            // APPLE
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
            .disabled(isLoading)

            Text("or")
                .font(.sans(15))
                .foregroundStyle(Color.recordSecondary)
                .frame(maxWidth: .infinity)

            // FIELDS
            VStack(spacing: 12) {
                if isSignUp {
                    TextField("", text: $username, prompt: Text("Username").foregroundColor(.recordSecondary))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .accountField()
                }

                TextField("", text: $email, prompt: Text("Email").foregroundColor(.recordSecondary))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.emailAddress)
                    .accountField()

                SecureField("", text: $password, prompt: Text("Password").foregroundColor(.recordSecondary))
                    .submitLabel(.go)
                    .onSubmit { Task { await handleAuth() } }
                    .accountField()
            }

            // ERROR MESSAGE
            if let errorMessage {
                AccountError(message: errorMessage)
            }

            // MAIN BUTTON
            Button {
                Task { await handleAuth() }
            } label: {
                InkButtonLabel(title: isLoading ? "One moment" : (isSignUp ? "Sign up" : "Log in"))
            }
            .buttonStyle(.plain)
            .disabled(isLoading)

            // TOGGLE
            AccountTextButton(title: isSignUp ? "Already have an account? Log in" : "No account? Sign up") {
                isSignUp.toggle()
                errorMessage = nil
            }
        }
    }

    /// Apple's sheet has closed, one way or another.
    func finishApple(_ result: Result<ASAuthorization, Error>) async {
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

    func handleAuth() async {
        guard !isLoading else { return }
        errorMessage = nil //clear old errors
        isLoading = true  // show we're busy
        defer { isLoading = false } // ALWAYS turn off busy when done

        do {
            if isSignUp {
                try await signUp()
            } else {
                try await logIn()
            }
        } catch {
            AppLog.quiet(isSignUp ? "sign up" : "log in", error)
            let text = String(describing: error).lowercased()
            if isSignUp, text.contains("duplicate key") || text.contains("database error") {
                // Almost always profiles_username_lower_key: someone took the
                // name between the check above and the insert.
                errorMessage = Username.justTakenMessage
            } else {
                errorMessage = error.localizedDescription
            }
        }
    }

    func signUp() async throws {
        let name = username.trimmingCharacters(in: .whitespaces)

        if let problem = Username.shapeProblem(name) {
            errorMessage = problem
            return
        }
        guard await Username.isAvailable(name) else {
            errorMessage = Username.takenMessage(name)
            return
        }

        // The profile row is created by the on_auth_user_created trigger, in
        // the same transaction as the account, from this metadata. It is
        // deliberately NOT a second request from here: a separate insert that
        // could fail on its own is what used to leave accounts that can log
        // in but have no profile.
        try await supabase.auth.signUp(
            email: email,
            password: password,
            data: ["username": .string(name)]
        )
    }

    func logIn() async throws {
        try await supabase.auth.signIn(email: email, password: password)
    }
}

#Preview {
    AuthView()
}
