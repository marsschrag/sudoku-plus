// AuthService.swift
// Sudoku Plus
//
// Wraps all Supabase authentication operations:
//   - Email/password sign up and sign in
//   - Google Sign-In (via OAuth)
//   - Sign in with Apple
//   - Session persistence and restoration
//   - Sign out
//
// Dependencies (add via Xcode → File → Add Package Dependencies):
//   https://github.com/supabase/supabase-swift  (package: Supabase)
//   https://github.com/google/GoogleSignIn-iOS   (package: GoogleSignIn)
//
// After adding packages, uncomment the import lines below.

import Foundation
import AuthenticationServices  // Sign in with Apple (built into iOS)
import SwiftUI
import Combine

// import Supabase          // ← uncomment after adding Swift package
// import GoogleSignIn      // ← uncomment after adding Swift package

// ─────────────────────────────────────────────────────────
// MARK: - User model
// ─────────────────────────────────────────────────────────

struct SPUser: Equatable {
    let id: String
    let email: String?
    let displayName: String?
    let avatarURL: URL?
    let provider: AuthProvider

    enum AuthProvider: String {
        case email, google, apple
    }

    /// Initials for the avatar circle (e.g. "JD" from "Jane Doe")
    var initials: String {
        guard let name = displayName, !name.isEmpty else {
            return email?.prefix(1).uppercased() ?? "?"
        }
        let parts = name.split(separator: " ")
        return parts.prefix(2).compactMap { $0.first.map(String.init) }.joined().uppercased()
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Auth errors
// ─────────────────────────────────────────────────────────

enum AuthError: LocalizedError {
    case invalidEmail
    case weakPassword
    case emailAlreadyInUse
    case wrongPassword
    case userNotFound
    case networkError
    case cancelled
    case unknown(String)

    var errorDescription: String? {
        switch self {
        case .invalidEmail:      return "Please enter a valid email address."
        case .weakPassword:      return "Password must be at least 8 characters."
        case .emailAlreadyInUse: return "An account with this email already exists."
        case .wrongPassword:     return "Incorrect password. Please try again."
        case .userNotFound:      return "No account found with this email."
        case .networkError:      return "Network error. Please check your connection."
        case .cancelled:         return "Sign in was cancelled."
        case .unknown(let msg):  return msg
        }
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - AuthService
// ─────────────────────────────────────────────────────────

@MainActor
final class AuthService: ObservableObject {

    static let shared = AuthService()

    @Published private(set) var currentUser: SPUser?
    @Published private(set) var isLoading = false
    @Published private(set) var isSessionRestored = false  // true once startup check done

    private init() {}

    // ── Session restoration ──────────────────────────────

    /// Call once at app launch to restore an existing session.
    func restoreSession() async {
        isLoading = true
        defer { isLoading = false; isSessionRestored = true }

        // ── Supabase implementation ──────────────────────
        // Uncomment when Supabase package is added:
        //
        // let client = SupabaseClient(
        //     supabaseURL: URL(string: SupabaseConfig.projectURL)!,
        //     supabaseKey: SupabaseConfig.anonKey
        // )
        // if let session = try? await client.auth.session {
        //     currentUser = spUser(from: session.user)
        // }

        // Stub: check UserDefaults for a cached user ID
        if let cached = UserDefaults.standard.data(forKey: "sp_cached_user"),
           let user = try? JSONDecoder().decode(CachedUser.self, from: cached) {
            currentUser = SPUser(
                id: user.id, email: user.email,
                displayName: user.displayName, avatarURL: nil,
                provider: AuthProvider(rawValue: user.provider) ?? .email
            )
        }
    }

    // ── Email / Password ─────────────────────────────────

    func signUp(email: String, password: String, displayName: String) async throws {
        try validate(email: email, password: password)
        isLoading = true
        defer { isLoading = false }

        // ── Supabase implementation ──────────────────────
        // let client = makeClient()
        // let response = try await client.auth.signUp(
        //     email: email, password: password,
        //     data: ["full_name": AnyJSON.string(displayName)]
        // )
        // currentUser = spUser(from: response.user)
        // cacheUser(currentUser)

        // Stub for development (remove when Supabase is wired up)
        try await Task.sleep(nanoseconds: 800_000_000)
        let user = SPUser(id: UUID().uuidString, email: email,
                          displayName: displayName, avatarURL: nil, provider: .email)
        currentUser = user
        cacheUser(user)
    }

    func signIn(email: String, password: String) async throws {
        try validate(email: email, password: password)
        isLoading = true
        defer { isLoading = false }

        // ── Supabase implementation ──────────────────────
        // let client = makeClient()
        // let session = try await client.auth.signIn(email: email, password: password)
        // currentUser = spUser(from: session.user)
        // cacheUser(currentUser)

        // Stub
        try await Task.sleep(nanoseconds: 800_000_000)
        let user = SPUser(id: UUID().uuidString, email: email,
                          displayName: nil, avatarURL: nil, provider: .email)
        currentUser = user
        cacheUser(user)
    }

    func resetPassword(email: String) async throws {
        guard isValidEmail(email) else { throw AuthError.invalidEmail }
        isLoading = true
        defer { isLoading = false }

        // ── Supabase implementation ──────────────────────
        // try await makeClient().auth.resetPasswordForEmail(email)

        try await Task.sleep(nanoseconds: 600_000_000)
        // On success Supabase sends a reset email — no return value needed
    }

    // ── Google Sign-In ───────────────────────────────────

    func signInWithGoogle(presenting viewController: UIViewController) async throws {
        isLoading = true
        defer { isLoading = false }

        // ── Full implementation ──────────────────────────
        // 1. Add GoogleSignIn Swift package
        // 2. Add your Google client ID to Info.plist:
        //    Key: GIDClientID  Value: <your-client-id>.apps.googleusercontent.com
        // 3. Add URL scheme: <your-client-id reversed>
        // 4. In AppDelegate/Scene, call GIDSignIn.sharedInstance.handle(url)
        //
        // let config = GIDConfiguration(clientID: "YOUR_GOOGLE_CLIENT_ID")
        // GIDSignIn.sharedInstance.configuration = config
        // let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: viewController)
        // let idToken = result.user.idToken!.tokenString
        // let accessToken = result.user.accessToken.tokenString
        //
        // Supabase OAuth exchange:
        // let session = try await makeClient().auth.signInWithIdToken(
        //     credentials: .init(provider: .google, idToken: idToken, accessToken: accessToken)
        // )
        // currentUser = spUser(from: session.user)
        // cacheUser(currentUser)

        // Stub
        try await Task.sleep(nanoseconds: 1_000_000_000)
        let user = SPUser(id: UUID().uuidString, email: "google@example.com",
                          displayName: "Google User", avatarURL: nil, provider: .google)
        currentUser = user
        cacheUser(user)
    }

    // ── Sign in with Apple ───────────────────────────────

    /// Call this from the ASAuthorizationControllerDelegate.
    func signInWithApple(credential: ASAuthorizationAppleIDCredential) async throws {
        isLoading = true
        defer { isLoading = false }

        guard let identityToken = credential.identityToken,
              let _ = String(data: identityToken, encoding: .utf8) else {
            throw AuthError.unknown("Apple identity token missing.")
        }

        // ── Supabase implementation ──────────────────────
        // let session = try await makeClient().auth.signInWithIdToken(
        //     credentials: .init(provider: .apple, idToken: tokenString)
        // )
        // currentUser = spUser(from: session.user)
        // cacheUser(currentUser)

        // Stub
        let name = [credential.fullName?.givenName, credential.fullName?.familyName]
            .compactMap { $0 }.joined(separator: " ")
        let user = SPUser(
            id: credential.user,
            email: credential.email,
            displayName: name.isEmpty ? nil : name,
            avatarURL: nil,
            provider: .apple
        )
        currentUser = user
        cacheUser(user)
    }

    // ── Sign out ─────────────────────────────────────────

    func signOut() async {
        isLoading = true
        defer { isLoading = false }

        // ── Supabase implementation ──────────────────────
        // try? await makeClient().auth.signOut()

        currentUser = nil
        UserDefaults.standard.removeObject(forKey: "sp_cached_user")
    }

    // ── Helpers ──────────────────────────────────────────

    private func validate(email: String, password: String) throws {
        guard isValidEmail(email)    else { throw AuthError.invalidEmail }
        guard password.count >= 8    else { throw AuthError.weakPassword }
    }

    private func isValidEmail(_ email: String) -> Bool {
        let regex = #"^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$"#
        return email.range(of: regex, options: .regularExpression) != nil
    }

    // Supabase client factory (uncomment when package is added)
    // private func makeClient() -> SupabaseClient {
    //     SupabaseClient(
    //         supabaseURL: URL(string: SupabaseConfig.projectURL)!,
    //         supabaseKey: SupabaseConfig.anonKey
    //     )
    // }

    // Map Supabase User → SPUser (uncomment when package is added)
    // private func spUser(from user: Supabase.User) -> SPUser {
    //     SPUser(
    //         id: user.id.uuidString,
    //         email: user.email,
    //         displayName: user.userMetadata["full_name"]?.stringValue,
    //         avatarURL: user.userMetadata["avatar_url"].flatMap { URL(string: $0.stringValue ?? "") },
    //         provider: AuthProvider(rawValue: user.appMetadata["provider"]?.stringValue ?? "") ?? .email
    //     )
    // }

    private func cacheUser(_ user: SPUser?) {
        guard let user else { return }
        let cached = CachedUser(id: user.id, email: user.email,
                                displayName: user.displayName,
                                provider: user.provider.rawValue)
        UserDefaults.standard.set(try? JSONEncoder().encode(cached), forKey: "sp_cached_user")
    }

    private struct CachedUser: Codable {
        let id: String
        let email: String?
        let displayName: String?
        let provider: String
    }

    // Expose AuthProvider publicly
    typealias AuthProvider = SPUser.AuthProvider
}
