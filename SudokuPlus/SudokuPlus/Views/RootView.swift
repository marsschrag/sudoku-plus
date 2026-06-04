// RootView.swift
// Sudoku Plus
//
// Root tab bar and navigation container.

import SwiftUI

struct RootView: View {
    @EnvironmentObject var puzzleManager: PuzzleManager
    @State private var selectedTab: Tab = .home

    enum Tab { case home, daily, stats, profile }

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.spBackground.ignoresSafeArea()

            // Page content
            Group {
                switch selectedTab {
                case .home:    HomeView()
                case .daily:   DailyView()
                case .stats:   StatsView()
                case .profile: ProfileView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.bottom, 72) // clearance for nav bar

            // Custom tab bar
            SPTabBar(selectedTab: $selectedTab)
        }
        .overlay {
            if !puzzleManager.isLoaded {
                LoadingView(error: puzzleManager.loadError)
            }
        }
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Tab Bar
// ─────────────────────────────────────────────────────────

struct SPTabBar: View {
    @Binding var selectedTab: RootView.Tab

    var body: some View {
        HStack(spacing: 0) {
            TabBarItem(icon: "house",        label: "Home",    tab: .home,    selected: $selectedTab)
            TabBarItem(icon: "calendar",     label: "Daily",   tab: .daily,   selected: $selectedTab)
            TabBarItem(icon: "trophy",       label: "Stats",   tab: .stats,   selected: $selectedTab)
            TabBarItem(icon: "person",       label: "Profile", tab: .profile, selected: $selectedTab)
        }
        .padding(.horizontal, SP.xl)
        .padding(.top, 14)
        .padding(.bottom, 28)
        .background(
            Color.spDark
                .clipShape(RoundedRectangle(cornerRadius: SP.cornerXl, style: .continuous))
                .ignoresSafeArea(edges: .bottom)
        )
    }
}

struct TabBarItem: View {
    let icon: String
    let label: String
    let tab: RootView.Tab
    @Binding var selected: RootView.Tab

    private var isActive: Bool { selected == tab }

    var body: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.15)) { selected = tab }
        } label: {
            VStack(spacing: 4) {
                Image(systemName: isActive ? icon + ".fill" : icon)
                    .font(.system(size: 20, weight: .regular))
                    .foregroundColor(.spCream.opacity(isActive ? 1 : 0.35))

                Text(label)
                    .font(.spBody(9))
                    .foregroundColor(.spCream.opacity(isActive ? 1 : 0.35))

                if isActive {
                    Circle()
                        .fill(Color.spBackground)
                        .frame(width: 4, height: 4)
                        .transition(.scale)
                }
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Loading / Error
// ─────────────────────────────────────────────────────────

struct LoadingView: View {
    let error: String?
    var body: some View {
        ZStack {
            Color.spBackground.ignoresSafeArea()
            VStack(spacing: SP.lg) {
                Text("Sudoku+")
                    .font(.spDisplay(36))
                    .foregroundColor(.spDark)
                if let error {
                    Text(error)
                        .font(.spBody(13))
                        .foregroundColor(.spErrorText)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, SP.xxl)
                } else {
                    ProgressView()
                        .tint(.spDark)
                }
            }
        }
    }
}
