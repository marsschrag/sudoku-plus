// SudokuPlusApp.swift
// Sudoku Plus

import SwiftUI

@main
struct SudokuPlusApp: App {
    @StateObject private var puzzleManager = PuzzleManager.shared
    @StateObject private var progressStore = ProgressStore.shared
    @StateObject private var iapManager    = IAPManager.shared
    @StateObject private var authService   = AuthService.shared
    @StateObject private var syncService   = SyncService.shared

    // Controls whether the launch auth screen is showing
    @State private var showLaunchAuth = true

    var body: some Scene {
        WindowGroup {
            ZStack {
                RootView()
                    .environmentObject(puzzleManager)
                    .environmentObject(progressStore)
                    .environmentObject(iapManager)
                    .environmentObject(authService)
                    .environmentObject(syncService)

                if showLaunchAuth && !authService.isSessionRestored {
                    // Blank screen while session check runs
                    Color.spBackground.ignoresSafeArea()
                }

                if showLaunchAuth && authService.isSessionRestored && authService.currentUser == nil {
                    LaunchAuthView()
                        .environmentObject(authService)
                        .transition(.opacity)
                }
            }
            .preferredColorScheme(.light)
            .animation(.easeInOut(duration: 0.3), value: showLaunchAuth)
            .task {
                // 1. Check for existing session
                await authService.restoreSession()

                // 2. If already signed in, skip auth screen and sync
                if authService.currentUser != nil {
                    showLaunchAuth = false
                    await syncService.syncAll()
                }

                // 3. Load puzzle data
                puzzleManager.load()

                // 4. Fetch IAP products
                await iapManager.fetchProducts()
            }
            .onReceive(NotificationCenter.default.publisher(for: .skipAuth)) { _ in
                withAnimation { showLaunchAuth = false }
            }
            .onChange(of: authService.currentUser) { _, newUser in
                if newUser != nil {
                    // User just signed in — dismiss auth screen and sync
                    withAnimation { showLaunchAuth = false }
                    Task { await syncService.syncAll() }
                }
            }
        }
    }
}
