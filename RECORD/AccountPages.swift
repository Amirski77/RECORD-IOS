//
//  AccountPages.swift
//  RECORD
//
//  The pages you can see before the app itself: "Choose a username", and
//  "Can't reach RECORD" when we don't know yet whether you have one.
//  The email login page (AuthView) uses the same layout.
//

import SwiftUI
import Supabase

// MARK: - Choose a username

struct ChooseUsernameView: View {
    @EnvironmentObject private var session: Session
    @State private var name = ""
    @State private var errorMessage: String?
    @State private var isSaving = false

    var body: some View {
        AccountPage {
            VStack(alignment: .leading, spacing: 8) {
                Text("Choose a username")
                    .font(.display(34))
                    .foregroundStyle(Color.recordText)
                    .accessibilityAddTraits(.isHeader)
                Text("This is the name your friends see.")
                    .font(.sans(15))
                    .foregroundStyle(Color.recordSecondary)
            }

            TextField("", text: $name, prompt: Text("Username").foregroundColor(.recordSecondary))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .onSubmit { Task { await save() } }
                .accountField()

            if let errorMessage {
                AccountError(message: errorMessage)
            }

            Button {
                Task { await save() }
            } label: {
                InkButtonLabel(title: isSaving ? "One moment" : "Continue")
            }
            .buttonStyle(.plain)
            .disabled(isSaving)

            LogOutButton()
        }
    }

    private func save() async {
        guard !isSaving else { return }
        errorMessage = nil
        isSaving = true
        defer { isSaving = false }
        errorMessage = await session.chooseUsername(name)
    }
}

// MARK: - No answer from the server

struct UnreachableView: View {
    @EnvironmentObject private var session: Session
    @State private var isTrying = false

    var body: some View {
        AccountPage {
            VStack(alignment: .leading, spacing: 8) {
                Text("Can’t reach RECORD")
                    .font(.display(34))
                    .foregroundStyle(Color.recordText)
                    .accessibilityAddTraits(.isHeader)
                Text("Check your connection and try again.")
                    .font(.sans(15))
                    .foregroundStyle(Color.recordSecondary)
            }

            Button {
                Task {
                    isTrying = true
                    await session.refresh()
                    isTrying = false
                }
            } label: {
                InkButtonLabel(title: isTrying ? "One moment" : "Try again")
            }
            .buttonStyle(.plain)
            .disabled(isTrying)

            LogOutButton()
        }
    }
}

/// Black, like the launch screen. A spinner joins in only if it takes a while.
struct CheckingView: View {
    @State private var isSlow = false

    var body: some View {
        Color.recordBG.ignoresSafeArea()
            .overlay {
                if isSlow { ProgressView().tint(Color.recordSecondary) }
            }
            .task {
                try? await Task.sleep(for: .seconds(1))
                isSlow = true
            }
    }
}

// MARK: - Shared pieces

/// RECORD at the top, everything else in the middle. It scrolls when the
/// keyboard or large text leaves too little room.
struct AccountPage<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        GeometryReader { page in
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // WORDMARK
                    Text("RECORD")
                        .font(.display(24))
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .tracking(3)
                        .padding(.leading, 3)
                        .frame(maxWidth: .infinity)
                        .foregroundStyle(Color.recordText)

                    Spacer(minLength: 0)
                    content
                    Spacer(minLength: 0)
                    Spacer(minLength: 0)
                }
                .padding(24)
                .frame(minHeight: page.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
        }
        .background(Color.recordBG.ignoresSafeArea())
    }
}

struct AccountError: View {
    let message: String

    var body: some View {
        Text(message)
            .font(.sans(15))
            .foregroundStyle(Color.recordDestructive)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// The quiet line of text under the main button.
struct AccountTextButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.sans(15))
                .foregroundStyle(Color.recordText)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct LogOutButton: View {
    var body: some View {
        AccountTextButton(title: "Log out") {
            Task {
                // This phone is logged out even if the server can't be told.
                do { try await supabase.auth.signOut() }
                catch { AppLog.quiet("log out", error) }
            }
        }
    }
}

extension View {
    func accountField() -> some View {
        font(.sans(17))
            .padding(16)
            .background(Color.recordField)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .foregroundStyle(Color.recordText)
    }
}
