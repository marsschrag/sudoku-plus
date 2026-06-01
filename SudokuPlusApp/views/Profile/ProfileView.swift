// ProfileView.swift
// Sudoku Plus — Profile Tab

import SwiftUI

struct ProfileView: View {
    @EnvironmentObject var progressStore: ProgressStore
    @EnvironmentObject var iapManager: IAPManager
    @AppStorage("sp_maxMistakes")  var maxMistakes: Int    = 3
    @AppStorage("sp_showTimer")    var showTimer: Bool     = true
    @AppStorage("sp_soundEnabled") var soundEnabled: Bool  = true

    @State private var showingRestoreAlert = false
    @State private var isRestoring = false

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {

                    // Header
                    Text("Profile")
                        .font(.spDisplay(28))
                        .foregroundColor(.spDark)
                        .padding(.horizontal, SP.xl)
                        .padding(.top, SP.lg)
                        .padding(.bottom, SP.xl)

                    // ── Account placeholder ───────────────
                    Text("Account")
                        .spSectionLabel()
                        .padding(.horizontal, SP.xl)
                        .padding(.bottom, SP.sm)

                    LoginPlaceholder()
                        .padding(.horizontal, SP.xl)
                        .padding(.bottom, SP.xl)

                    // ── Game settings ─────────────────────
                    Text("Game")
                        .spSectionLabel()
                        .padding(.horizontal, SP.xl)
                        .padding(.bottom, SP.sm)

                    VStack(spacing: 1) {
                        // Mistake limit
                        SettingsRow {
                            Text("Mistake Limit")
                                .font(.spBody(15))
                                .foregroundColor(.spDark)
                            Spacer()
                            Picker("", selection: $maxMistakes) {
                                Text("3 strikes").tag(3)
                                Text("Unlimited").tag(0)
                            }
                            .pickerStyle(.menu)
                            .tint(.spTan)
                        }
                        SettingsRow {
                            Text("Show Timer")
                                .font(.spBody(15))
                                .foregroundColor(.spDark)
                            Spacer()
                            Toggle("", isOn: $showTimer)
                                .tint(.spDark)
                                .labelsHidden()
                        }
                        SettingsRow(isLast: true) {
                            Text("Sound Effects")
                                .font(.spBody(15))
                                .foregroundColor(.spDark)
                            Spacer()
                            Toggle("", isOn: $soundEnabled)
                                .tint(.spDark)
                                .labelsHidden()
                        }
                    }
                    .spCard()
                    .padding(.horizontal, SP.xl)
                    .padding(.bottom, SP.xl)

                    // ── Purchases ─────────────────────────
                    Text("Purchases")
                        .spSectionLabel()
                        .padding(.horizontal, SP.xl)
                        .padding(.bottom, SP.sm)

                    VStack(spacing: 1) {
                        SettingsRow(isLast: true) {
                            Button {
                                isRestoring = true
                                Task {
                                    await iapManager.restorePurchases()
                                    isRestoring = false
                                    showingRestoreAlert = true
                                }
                            } label: {
                                HStack {
                                    Text("Restore Purchases")
                                        .font(.spBody(15))
                                        .foregroundColor(.spDark)
                                    Spacer()
                                    if isRestoring {
                                        ProgressView().tint(.spTan)
                                    } else {
                                        Image(systemName: "arrow.clockwise")
                                            .font(.system(size: 14))
                                            .foregroundColor(.spTan)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .spCard()
                    .padding(.horizontal, SP.xl)
                    .padding(.bottom, SP.xl)

                    // ── About ─────────────────────────────
                    Text("About")
                        .spSectionLabel()
                        .padding(.horizontal, SP.xl)
                        .padding(.bottom, SP.sm)

                    VStack(spacing: 1) {
                        SettingsRow {
                            Text("Rate Sudoku+")
                                .font(.spBody(15))
                                .foregroundColor(.spDark)
                            Spacer()
                            Image(systemName: "star")
                                .font(.system(size: 14))
                                .foregroundColor(.spTan)
                        }
                        SettingsRow {
                            Text("Contact Us")
                                .font(.spBody(15))
                                .foregroundColor(.spDark)
                            Spacer()
                            Image(systemName: "envelope")
                                .font(.system(size: 14))
                                .foregroundColor(.spTan)
                        }
                        SettingsRow(isLast: true) {
                            Text("Version")
                                .font(.spBody(15))
                                .foregroundColor(.spDark)
                            Spacer()
                            Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
                                .font(.spBody(14))
                                .foregroundColor(.spTextMuted)
                        }
                    }
                    .spCard()
                    .padding(.horizontal, SP.xl)
                    .padding(.bottom, SP.xl)
                }
            }
            .background(Color.spBackground.ignoresSafeArea())
            .alert("Purchases Restored", isPresented: $showingRestoreAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Any previously purchased packs have been restored.")
            }
        }
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Login Placeholder
// ─────────────────────────────────────────────────────────

struct LoginPlaceholder: View {
    var body: some View {
        HStack(spacing: SP.md) {
            // Avatar circle
            ZStack {
                Circle()
                    .fill(Color.spSand)
                    .frame(width: 48, height: 48)
                Image(systemName: "person")
                    .font(.system(size: 20))
                    .foregroundColor(.spTan)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("Playing as Guest")
                    .font(.spDisplay(15))
                    .foregroundColor(.spDark)
                Text("Sign in to sync progress across devices")
                    .font(.spBody(11))
                    .foregroundColor(.spTextMuted)
            }

            Spacer()

            Text("Sign In")
                .font(.spBody(12, weight: .medium))
                .foregroundColor(.spCream)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.spDark)
                .clipShape(Capsule())
        }
        .padding(SP.cardPadH)
        .spCard()
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Settings Row helper
// ─────────────────────────────────────────────────────────

struct SettingsRow<Content: View>: View {
    var isLast: Bool = false
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack {
            content()
        }
        .padding(.horizontal, SP.cardPadH)
        .padding(.vertical, 13)
        .background(Color.spCream)
        .overlay(alignment: .bottom) {
            if !isLast {
                Rectangle()
                    .fill(Color.spSand)
                    .frame(height: 0.5)
                    .padding(.leading, SP.cardPadH)
            }
        }
    }
}
