//
//  AppleSignIn.swift
//  RECORD
//
//  Sign in with Apple. Apple shows its own sheet and hands back a signed
//  token that says who the person is. Supabase checks it and logs them in.
//

import AuthenticationServices
import CryptoKit
import Foundation
import Supabase

/// A random secret used for one sign-in. Apple gets only the hash and puts it
/// in the token. Supabase gets the secret, hashes it, and compares the two.
/// A stolen token is useless without the secret.
struct AppleNonce {
    let raw: String

    init() {
        raw = SymmetricKey(size: .bits256).withUnsafeBytes { Self.hex($0) }
    }

    var hashed: String {
        Self.hex(SHA256.hash(data: Data(raw.utf8)))
    }

    private static func hex(_ bytes: some Sequence<UInt8>) -> String {
        bytes.map { String(format: "%02x", $0) }.joined()
    }
}

enum AppleSignIn {
    struct MissingToken: Error {}

    /// Swaps Apple's token for a Supabase login.
    static func finish(_ authorization: ASAuthorization, nonce: AppleNonce) async throws {
        guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
              let data = credential.identityToken,
              let token = String(data: data, encoding: .utf8) else {
            throw MissingToken()
        }
        try await supabase.auth.signInWithIdToken(
            credentials: OpenIDConnectCredentials(provider: .apple, idToken: token, nonce: nonce.raw)
        )
    }

    /// The person closed Apple's sheet. Nothing went wrong.
    static func isCancel(_ error: Error) -> Bool {
        (error as? ASAuthorizationError)?.code == .canceled
    }
}
