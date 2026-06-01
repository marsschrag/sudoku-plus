// LaunchAuthView.swift
// Sudoku Plus
//
// Shown at app launch. Player can sign in, create an account,
// or skip and continue as a guest.

import SwiftUI
import AuthenticationServices

struct LaunchAuthView: View {
    @EnvironmentObject var authService: AuthService
    @State private var mode: Mode = .landing

    enum Mode { case landing, signIn, signUp, forgotPassword }

    var body: some View {
        ZStack {
            Color.spBackground.ignoresSafeArea()

            // Decorative background circles
            Circle()
                .fill(Color.spDark.opacity(0.08))
                .frame(width: 300, height: 300)
                .offset(x: 140, y: -180)
            Circle()
                .fill(Color.spDark.opacity(0.05))
                .frame(width: 200, height: 200)
                .offset(x: -100, y: 260)

            switch mode {
            case .landing:       LandingPanel(mode: $mode)
            case .signIn:        SignInPanel(mode: $mode)
            case .signUp:        SignUpPanel(mode: $mode)
            case .forgotPassword:ForgotPasswordPanel(mode: $mode)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: mode)
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Landing Panel
// ─────────────────────────────────────────────────────────

private struct LandingPanel: View {
    @Binding var mode: LaunchAuthView.Mode
    @EnvironmentObject var authService: AuthService

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            // Logo
            VStack(spacing: SP.sm) {
                Text("Sudoku")
                    .font(.spDisplay(48))
                    .foregroundColor(.spDark)
                + Text("+")
                    .font(.spDisplay(48))
                    .foregroundColor(.spCream)

                Text("Five variants. One daily habit.")
                    .font(.spBody(15))
                    .foregroundColor(.spDark.opacity(0.55))
            }

            Spacer()

            // Auth buttons
            VStack(spacing: SP.sm) {
                // Sign in with Apple
                SignInWithAppleButton(.signIn) { request in
                    request.requestedScopes = [.fullName, .email]
                } onCompletion: { result in
                    Task {
                        switch result {
                        case .success(let auth):
                            guard let cred = auth.credential as? ASAuthorizationAppleIDCredential
                            else { return }
                            try? await authService.signInWithApple(credential: cred)
                        case .failure:
                            break
                        }
                    }
                }
                .signInWithAppleButtonStyle(.black)
                .frame(height: 50)
                .clipShape(RoundedRectangle(cornerRadius: SP.cornerMd, style: .continuous))

                // Sign in with Google
                AuthProviderButton(
                    icon: "g.circle.fill",
                    label: "Continue with Google",
                    background: Color.spCream,
                    foreground: Color.spDark
                ) {
                    // Google Sign-In needs a UIViewController reference.
                    // Wire this up in your app once GoogleSignIn package is added:
                    // guard let vc = UIApplication.shared.keyWindow?.rootViewController
                    // else { return }
                    // try? await authService.signInWithGoogle(presenting: vc)
                }

                // Email options
                AuthProviderButton(
                    icon: "envelope",
                    label: "Continue with Email",
                    background: Color.spDark,
                    foreground: Color.spCream
                ) {
                    mode = .signIn
                }

                // Divider
                HStack {
                    Rectangle().fill(Color.spDark.opacity(0.12)).frame(height: 0.5)
                    Text("or").font(.spBody(12)).foregroundColor(.spDark.opacity(0.4))
                    Rectangle().fill(Color.spDark.opacity(0.12)).frame(height: 0.5)
                }
                .padding(.vertical, SP.xs)

                // Skip / guest
                Button {
                    // Dismiss LaunchAuthView — handled in SudokuPlusApp
                    NotificationCenter.default.post(name: .skipAuth, object: nil)
                } label: {
                    Text("Continue as Guest")
                        .font(.spBody(14))
                        .foregroundColor(.spDark.opacity(0.55))
                        .underline()
                }
                .padding(.top, SP.xs)
            }
            .padding(.horizontal, SP.xl)
            .padding(.bottom, 48)
        }
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Sign In Panel
// ─────────────────────────────────────────────────────────

private struct SignInPanel: View {
    @Binding var mode: LaunchAuthView.Mode
    @EnvironmentObject var authService: AuthService

    @State private var email    = ""
    @State private var password = ""
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                AuthNavBar(title: "Sign In") { mode = .landing }

                VStack(alignment: .leading, spacing: SP.xl) {
                    // Fields
                    VStack(spacing: SP.sm) {
                        AuthTextField(placeholder: "Email", text: $email,
                                      keyboard: .emailAddress, contentType: .emailAddress)
                        AuthTextField(placeholder: "Password", text: $password,
                                      isSecure: true, contentType: .password)
                    }

                    // Error
                    if let error {
                        Text(error)
                            .font(.spBody(13))
                            .foregroundColor(.spErrorText)
                    }

                    // Sign in button
                    AuthPrimaryButton(label: "Sign In", isLoading: authService.isLoading) {
                        Task {
                            do {
                                try await authService.signIn(email: email, password: password)
                            } catch let e as AuthError {
                                error = e.errorDescription
                            }
                        }
                    }

                    // Forgot password
                    Button { mode = .forgotPassword } label: {
                        Text("Forgot password?")
                            .font(.spBody(13))
                            .foregroundColor(.spDark.opacity(0.5))
                            .underline()
                    }
                    .frame(maxWidth: .infinity, alignment: .center)

                    // Switch to sign up
                    HStack {
                        Text("Don't have an account?")
                            .font(.spBody(13))
                            .foregroundColor(.spDark.opacity(0.55))
                        Button { mode = .signUp } label: {
                            Text("Sign Up")
                                .font(.spBody(13, weight: .medium))
                                .foregroundColor(.spDark)
                                .underline()
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                }
                .padding(.horizontal, SP.xl)
                .padding(.top, SP.xl)
            }
        }
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Sign Up Panel
// ─────────────────────────────────────────────────────────

private struct SignUpPanel: View {
    @Binding var mode: LaunchAuthView.Mode
    @EnvironmentObject var authService: AuthService

    @State private var name     = ""
    @State private var email    = ""
    @State private var password = ""
    @State private var confirm  = ""
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                AuthNavBar(title: "Create Account") { mode = .landing }

                VStack(alignment: .leading, spacing: SP.xl) {
                    VStack(spacing: SP.sm) {
                        AuthTextField(placeholder: "Display Name", text: $name,
                                      contentType: .name)
                        AuthTextField(placeholder: "Email", text: $email,
                                      keyboard: .emailAddress, contentType: .emailAddress)
                        AuthTextField(placeholder: "Password (8+ characters)", text: $password,
                                      isSecure: true, contentType: .newPassword)
                        AuthTextField(placeholder: "Confirm Password", text: $confirm,
                                      isSecure: true, contentType: .newPassword)
                    }

                    if let error {
                        Text(error)
                            .font(.spBody(13))
                            .foregroundColor(.spErrorText)
                    }

                    AuthPrimaryButton(label: "Create Account", isLoading: authService.isLoading) {
                        guard password == confirm else {
                            error = "Passwords don't match."; return
                        }
                        Task {
                            do {
                                try await authService.signUp(
                                    email: email, password: password, displayName: name)
                            } catch let e as AuthError {
                                error = e.errorDescription
                            }
                        }
                    }

                    HStack {
                        Text("Already have an account?")
                            .font(.spBody(13))
                            .foregroundColor(.spDark.opacity(0.55))
                        Button { mode = .signIn } label: {
                            Text("Sign In")
                                .font(.spBody(13, weight: .medium))
                                .foregroundColor(.spDark)
                                .underline()
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                }
                .padding(.horizontal, SP.xl)
                .padding(.top, SP.xl)
            }
        }
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Forgot Password Panel
// ─────────────────────────────────────────────────────────

private struct ForgotPasswordPanel: View {
    @Binding var mode: LaunchAuthView.Mode
    @EnvironmentObject var authService: AuthService

    @State private var email   = ""
    @State private var sent    = false
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            AuthNavBar(title: "Reset Password") { mode = .signIn }

            VStack(alignment: .leading, spacing: SP.xl) {
                Text("Enter your email and we'll send you a reset link.")
                    .font(.spBody(14))
                    .foregroundColor(.spDark.opacity(0.6))

                if sent {
                    HStack(spacing: SP.sm) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.spBackground)
                        Text("Check your inbox for a reset link.")
                            .font(.spBody(14))
                            .foregroundColor(.spDark)
                    }
                    .padding(SP.md)
                    .spCard(background: Color.spSand)
                } else {
                    AuthTextField(placeholder: "Email", text: $email,
                                  keyboard: .emailAddress, contentType: .emailAddress)

                    if let error {
                        Text(error).font(.spBody(13)).foregroundColor(.spErrorText)
                    }

                    AuthPrimaryButton(label: "Send Reset Link", isLoading: authService.isLoading) {
                        Task {
                            do {
                                try await authService.resetPassword(email: email)
                                sent = true
                            } catch let e as AuthError {
                                error = e.errorDescription
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, SP.xl)
            .padding(.top, SP.xl)

            Spacer()
        }
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Shared auth UI components
// ─────────────────────────────────────────────────────────

private struct AuthNavBar: View {
    let title: String
    let onBack: () -> Void
    var body: some View {
        HStack {
            Button(action: onBack) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.spDark)
                    .padding(10)
                    .background(Color.spSand)
                    .clipShape(Circle())
            }
            Text(title)
                .font(.spDisplay(20))
                .foregroundColor(.spDark)
                .padding(.leading, SP.sm)
            Spacer()
        }
        .padding(.horizontal, SP.xl)
        .padding(.top, SP.lg)
        .padding(.bottom, SP.sm)
    }
}

struct AuthTextField: View {
    let placeholder: String
    @Binding var text: String
    var isSecure: Bool = false
    var keyboard: UIKeyboardType = .default
    var contentType: UITextContentType? = nil

    var body: some View {
        Group {
            if isSecure {
                SecureField(placeholder, text: $text)
            } else {
                TextField(placeholder, text: $text)
                    .keyboardType(keyboard)
            }
        }
        .textContentType(contentType)
        .autocapitalization(.none)
        .disableAutocorrection(true)
        .font(.spBody(15))
        .foregroundColor(.spDark)
        .padding(.horizontal, SP.cardPadH)
        .padding(.vertical, 14)
        .background(Color.spCream)
        .clipShape(RoundedRectangle(cornerRadius: SP.cornerMd, style: .continuous))
    }
}

struct AuthPrimaryButton: View {
    let label: String
    let isLoading: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                if isLoading {
                    ProgressView().tint(.spCream)
                } else {
                    Text(label)
                        .font(.spBody(15, weight: .medium))
                        .foregroundColor(.spCream)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(Color.spDark)
            .clipShape(RoundedRectangle(cornerRadius: SP.cornerMd, style: .continuous))
        }
        .disabled(isLoading)
        .buttonStyle(.plain)
    }
}

private struct AuthProviderButton: View {
    let icon: String
    let label: String
    let background: Color
    let foreground: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: SP.sm) {
                Image(systemName: icon)
                    .font(.system(size: 18))
                Text(label)
                    .font(.spBody(15))
            }
            .foregroundColor(foreground)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(background)
            .clipShape(RoundedRectangle(cornerRadius: SP.cornerMd, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: SP.cornerMd, style: .continuous)
                    .stroke(Color.spDark.opacity(0.1), lineWidth: 0.5)
            )
        }
        .buttonStyle(.plain)
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Notification for guest skip
// ─────────────────────────────────────────────────────────

extension Notification.Name {
    static let skipAuth = Notification.Name("sp_skipAuth")
}