// ProfileView.swift  (updated)
// Sudoku Plus — Profile Tab

import SwiftUI
import StoreKit

struct ProfileView: View {
    @EnvironmentObject var progressStore: ProgressStore
    @EnvironmentObject var iapManager:    IAPManager
    @EnvironmentObject var authService:   AuthService
    @EnvironmentObject var syncService:   SyncService

    @Environment(\.requestReview) var requestReview

    @AppStorage("sp_maxMistakes")  var maxMistakes: Int   = 5
    @AppStorage("sp_showTimer")    var showTimer: Bool    = true
    @AppStorage("sp_soundEnabled") var soundEnabled: Bool = true

    @State private var showingSignOut      = false
    @State private var showingRestoreAlert = false
    @State private var isRestoring         = false
    @State private var showingAuth         = false

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {

                    Text("Profile")
                        .font(.spDisplay(28))
                        .foregroundColor(.spDark)
                        .padding(.horizontal, SP.xl)
                        .padding(.top, SP.lg)
                        .padding(.bottom, SP.xl)

                    // Account
                    Text("Account")
                        .spSectionLabel()
                        .padding(.horizontal, SP.xl)
                        .padding(.bottom, SP.sm)

                    if let user = authService.currentUser {
                        SignedInCard(user: user, showingSignOut: $showingSignOut)
                            .padding(.horizontal, SP.xl)
                        SyncStatusRow()
                            .padding(.horizontal, SP.xl)
                            .padding(.top, SP.sm)
                    } else {
                        GuestCard { showingAuth = true }
                            .padding(.horizontal, SP.xl)
                    }

                    // Game settings
                    Text("Game")
                        .spSectionLabel()
                        .padding(.horizontal, SP.xl)
                        .padding(.top, SP.xl)
                        .padding(.bottom, SP.sm)

                    VStack(spacing: 1) {
                        SettingsRow {
                            Text("Mistake Limit").font(.spBody(15)).foregroundColor(.spDark)
                            Spacer()
                            Picker("", selection: $maxMistakes) {
                                Text("3 strikes").tag(3)
                                Text("5 strikes").tag(5)
                                Text("10 strikes").tag(10)
                                Text("Unlimited").tag(0)
                            }
                            .pickerStyle(.menu).tint(.spTan)
                        }
                        SettingsRow {
                            Text("Show Timer").font(.spBody(15)).foregroundColor(.spDark)
                            Spacer()
                            Toggle("", isOn: $showTimer).tint(.spDark).labelsHidden()
                        }
                        SettingsRow(isLast: true) {
                            Text("Sound Effects").font(.spBody(15)).foregroundColor(.spDark)
                            Spacer()
                            Toggle("", isOn: $soundEnabled).tint(.spDark).labelsHidden()
                        }
                    }
                    .spCard()
                    .padding(.horizontal, SP.xl)
                    .padding(.bottom, SP.xl)

                    // Purchases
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
                                    Text("Restore Purchases").font(.spBody(15)).foregroundColor(.spDark)
                                    Spacer()
                                    if isRestoring { ProgressView().tint(.spTan) }
                                    else { Image(systemName: "arrow.clockwise").font(.system(size: 14)).foregroundColor(.spTan) }
                                }
                            }.buttonStyle(.plain)
                        }
                    }
                    .spCard()
                    .padding(.horizontal, SP.xl)
                    .padding(.bottom, SP.xl)

                    // About
                    Text("About")
                        .spSectionLabel()
                        .padding(.horizontal, SP.xl)
                        .padding(.bottom, SP.sm)

                    VStack(spacing: 1) {
                        SettingsRow {
                            Button {
                                requestReview()
                            } label: {
                                HStack {
                                    Text("Rate Sudoku+").font(.spBody(15)).foregroundColor(.spDark)
                                    Spacer()
                                    Image(systemName: "star").font(.system(size: 14)).foregroundColor(.spTan)
                                }
                            }.buttonStyle(.plain)
                        }
                        SettingsRow {
                            Button {
                                if let url = URL(string: "https://marsschrag.github.io/sudoku-plus/support.html") {
                                    UIApplication.shared.open(url)
                                }
                            } label: {
                                HStack {
                                    Text("Contact Us").font(.spBody(15)).foregroundColor(.spDark)
                                    Spacer()
                                    Image(systemName: "envelope").font(.system(size: 14)).foregroundColor(.spTan)
                                }
                            }.buttonStyle(.plain)
                        }
                        SettingsRow(isLast: true) {
                            Text("Version").font(.spBody(15)).foregroundColor(.spDark)
                            Spacer()
                            Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
                                .font(.spBody(14)).foregroundColor(.spTextMuted)
                        }
                    }
                    .spCard()
                    .padding(.horizontal, SP.xl)
                    .padding(.bottom, SP.xl)

                    // Legal links
                    HStack(spacing: SP.lg) {
                        Button {
                            if let url = URL(string: "https://marsschrag.github.io/sudoku-plus/privacy-policy.html") {
                                UIApplication.shared.open(url)
                            }
                        } label: {
                            Text("Privacy Policy")
                                .font(.spBody(12))
                                .foregroundColor(.spTextMuted)
                                .underline()
                        }.buttonStyle(.plain)

                        Button {
                            if let url = URL(string: "https://marsschrag.github.io/sudoku-plus/terms-of-use.html") {
                                UIApplication.shared.open(url)
                            }
                        } label: {
                            Text("Terms of Use")
                                .font(.spBody(12))
                                .foregroundColor(.spTextMuted)
                                .underline()
                        }.buttonStyle(.plain)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, SP.xl)
                }
            }
            .background(Color.spBackground.ignoresSafeArea())
            .sheet(isPresented: $showingAuth) {
                LaunchAuthView().environmentObject(authService)
            }
            .confirmationDialog("Sign Out", isPresented: $showingSignOut, titleVisibility: .visible) {
                Button("Sign Out", role: .destructive) { Task { await authService.signOut() } }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Your progress is saved locally and will re-sync when you sign back in.")
            }
            .alert("Purchases Restored", isPresented: $showingRestoreAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Any previously purchased packs have been restored.")
            }
        }
    }
}

struct SignedInCard: View {
    let user: SPUser
    @Binding var showingSignOut: Bool
    var body: some View {
        HStack(spacing: SP.md) {
            ZStack {
                Circle().fill(Color.spDark).frame(width: 48, height: 48)
                Text(user.initials).font(.spDisplay(16)).foregroundColor(.spCream)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(user.displayName ?? "Sudoku+ Player").font(.spDisplay(15)).foregroundColor(.spDark)
                Text(user.email ?? user.provider.rawValue.capitalized)
                    .font(.spBody(12)).foregroundColor(.spTextMuted).lineLimit(1)
            }
            Spacer()
            Button { showingSignOut = true } label: {
                Text("Sign Out").font(.spBody(12)).foregroundColor(.spTextMuted)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(Color.spSand).clipShape(Capsule())
            }.buttonStyle(.plain)
        }
        .padding(SP.cardPadH).spCard()
    }
}

struct GuestCard: View {
    let onSignIn: () -> Void
    var body: some View {
        HStack(spacing: SP.md) {
            ZStack {
                Circle().fill(Color.spSand).frame(width: 48, height: 48)
                Image(systemName: "person").font(.system(size: 20)).foregroundColor(.spTan)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("Playing as Guest").font(.spDisplay(15)).foregroundColor(.spDark)
                Text("Sign in to sync across devices").font(.spBody(11)).foregroundColor(.spTextMuted)
            }
            Spacer()
            Button(action: onSignIn) {
                Text("Sign In").font(.spBody(12, weight: .medium)).foregroundColor(.spCream)
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background(Color.spDark).clipShape(Capsule())
            }.buttonStyle(.plain)
        }
        .padding(SP.cardPadH).spCard()
    }
}

struct SyncStatusRow: View {
    @EnvironmentObject var syncService: SyncService
    var body: some View {
        HStack(spacing: SP.sm) {
            if syncService.isSyncing {
                ProgressView().scaleEffect(0.7).tint(.spTan)
                Text("Syncing…").font(.spBody(12)).foregroundColor(.spTextMuted)
            } else if let date = syncService.lastSyncDate {
                Image(systemName: "checkmark.circle").font(.system(size: 13)).foregroundColor(.spBackground)
                Text("Synced \(date.formatted(.relative(presentation: .named)))")
                    .font(.spBody(12)).foregroundColor(.spTextMuted)
            } else if let err = syncService.syncError {
                Image(systemName: "exclamationmark.circle").font(.system(size: 13)).foregroundColor(.spErrorText)
                Text(err).font(.spBody(12)).foregroundColor(.spErrorText).lineLimit(1)
            }
            Spacer()
            Button { Task { await syncService.syncAll() } } label: {
                Image(systemName: "arrow.clockwise").font(.system(size: 13)).foregroundColor(.spTan)
            }.buttonStyle(.plain)
        }
        .padding(.horizontal, SP.cardPadH).padding(.vertical, 10)
        .spCard(background: Color.spSand)
    }
}