// PackDetailView.swift
// Sudoku Plus — Pack Detail Screen

import SwiftUI
import StoreKit
import AuthenticationServices

struct PackDetailView: View {
    @EnvironmentObject var progressStore: ProgressStore
    @EnvironmentObject var iapManager: IAPManager
    let pack: PuzzlePack

    private var completedPuzzles: [Puzzle] {
        pack.puzzles.filter { progressStore.isCompleted(puzzleID: $0.id) }
    }
    private var remainingPuzzles: [Puzzle] {
        pack.puzzles.filter { !progressStore.isCompleted(puzzleID: $0.id) }
    }
    private var progress: Double {
        pack.puzzles.isEmpty ? 0 : Double(completedPuzzles.count) / Double(pack.puzzles.count)
    }
    private var isLocked: Bool {
        !iapManager.isPurchased(variant: pack.variant, packNumber: pack.packNumber)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {

                // ── Hero banner ──────────────────────────
                HeroBanner(
                    pack: pack,
                    completed: completedPuzzles.count,
                    total: pack.puzzles.count,
                    progress: progress
                )
                .padding(.horizontal, SP.xl)
                .padding(.top, SP.lg)
                .padding(.bottom, SP.xl)

                // ── Locked state ─────────────────────────
                if isLocked {
                    LockedPackBanner(variant: pack.variant, packNumber: pack.packNumber)
                        .padding(.horizontal, SP.xl)
                        .padding(.bottom, SP.xl)
                }

                // ── Up next ──────────────────────────────
                if !remainingPuzzles.isEmpty {
                    Text("Up Next")
                        .spSectionLabel()
                        .padding(.horizontal, SP.xl)
                        .padding(.bottom, SP.sm)

                    VStack(spacing: SP.xs) {
                        ForEach(Array(remainingPuzzles.enumerated()), id: \.element.id) { idx, puzzle in
                            NavigationLink(value: puzzle) {
                                PuzzleRow(
                                    puzzle: puzzle,
                                    number: pack.puzzles.firstIndex(where: { $0.id == puzzle.id }).map { $0 + 1 } ?? (idx + 1),
                                    completed: false,
                                    bestTime: nil
                                )
                            }
                            .buttonStyle(.plain)
                            .disabled(isLocked)
                        }
                    }
                    .padding(.horizontal, SP.xl)
                    .padding(.bottom, SP.xl)
                }

                // ── Completed ────────────────────────────
                if !completedPuzzles.isEmpty {
                    Text("Completed")
                        .spSectionLabel()
                        .padding(.horizontal, SP.xl)
                        .padding(.bottom, SP.sm)

                    VStack(spacing: SP.xs) {
                        ForEach(completedPuzzles) { puzzle in
                            NavigationLink(value: puzzle) {
                                PuzzleRow(
                                    puzzle: puzzle,
                                    number: pack.puzzles.firstIndex(where: { $0.id == puzzle.id }).map { $0 + 1 } ?? 0,
                                    completed: true,
                                    bestTime: progressStore.records
                                        .first(where: { $0.puzzleID == puzzle.id })
                                        .map { $0.elapsedSeconds }
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, SP.xl)
                    .padding(.bottom, SP.xl)
                }
            }
        }
        .navigationTitle("\(pack.variant.displayName) · \(pack.displayName)")
        .navigationBarTitleDisplayMode(.inline)
        .background(Color.spBackground.ignoresSafeArea())
        .navigationDestination(for: Puzzle.self) { puzzle in
            GameView(game: GameState(puzzle: puzzle))
        }
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Hero Banner
// ─────────────────────────────────────────────────────────

struct HeroBanner: View {
    let pack: PuzzlePack
    let completed: Int
    let total: Int
    let progress: Double

    private var easyDone: Int  { pack.puzzles.filter { $0.difficulty == .easy   && false }.count } // placeholder
    private var medDone: Int   { pack.puzzles.filter { $0.difficulty == .medium  && false }.count }

    // Counts by difficulty
    private func count(_ diff: Difficulty, done: Bool) -> Int {
        pack.puzzles.filter { p in
            p.difficulty == diff
        }.filter { p in
            // This would use progressStore but we keep it simple here
            false
        }.count
    }

    var body: some View {
        HStack(spacing: SP.lg) {
            // Large ring
            ProgressRing(
                progress: progress,
                size: 72,
                lineWidth: 6,
                label: "\(completed)",
                trackColor: Color.spCream.opacity(0.12),
                ringColor: Color.spBackground
            )

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .bottom, spacing: 4) {
                    Text("\(Int(progress * 100))%")
                        .font(.spDisplay(30))
                        .foregroundColor(.spCream)
                    Text("complete")
                        .font(.spBody(12))
                        .foregroundColor(.spBackground.opacity(0.7))
                        .padding(.bottom, 4)
                }

                Text("\(completed) of \(total) puzzles")
                    .font(.spBody(12))
                    .foregroundColor(.spCream.opacity(0.55))

                // Difficulty breakdown pills
                HStack(spacing: 6) {
                    ForEach(Difficulty.allCases, id: \.self) { diff in
                        let cnt = pack.puzzles.filter { $0.difficulty == diff }.count
                        Text("\(cnt) \(diff.displayName.lowercased())")
                            .font(.spBody(10))
                            .foregroundColor(.spCream.opacity(0.6))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.spCream.opacity(0.1))
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(SP.lg)
        .background(Color.spDark)
        .clipShape(RoundedRectangle(cornerRadius: SP.cornerLg, style: .continuous))
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Puzzle Row
// ─────────────────────────────────────────────────────────

struct PuzzleRow: View {
    let puzzle: Puzzle
    let number: Int
    let completed: Bool
    let bestTime: Int?

    var body: some View {
        HStack(spacing: SP.md) {
            // Number badge
            ZStack {
                RoundedRectangle(cornerRadius: SP.cornerSm, style: .continuous)
                    .fill(completed ? Color.spBackground : Color.spSand)
                    .frame(width: 32, height: 32)
                Text("\(number)")
                    .font(.spDisplay(13))
                    .foregroundColor(completed ? Color.spCream : Color.spDark)
            }

            // Info
            VStack(alignment: .leading, spacing: 3) {
                Text("Puzzle \(number)")
                    .font(.spDisplay(14))
                    .foregroundColor(completed ? .spTextMuted : .spTextPrimary)
                DifficultyBadge(difficulty: puzzle.difficulty)
            }

            Spacer()

            // Time (if completed)
            if let time = bestTime {
                Text(formatTime(time))
                    .font(.spBody(11))
                    .foregroundColor(.spBackground)
            }

            // Chevron or checkmark
            Image(systemName: completed ? "checkmark" : "chevron.right")
                .font(.system(size: completed ? 12 : 12, weight: .medium))
                .foregroundColor(completed ? .spBackground : .spBackground.opacity(0.6))
        }
        .padding(.horizontal, SP.cardPadH)
        .padding(.vertical, SP.cardPadV)
        .spCard(background: completed ? Color.spSand : Color.spCream)
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Locked Pack Banner
// ─────────────────────────────────────────────────────────

struct LockedPackBanner: View {
    @EnvironmentObject var iapManager: IAPManager
    @EnvironmentObject var authService: AuthService
    @State private var isPurchasing = false
    @State private var showSignInSheet = false
    let variant: SudokuVariant
    let packNumber: Int

    private var packProduct: PackProduct? {
        iapManager.packProduct(variant: variant, packNumber: packNumber)
    }
    private var priceString: String {
        guard let pp = packProduct,
              let product = iapManager.product(for: pp) else { return "$0.99" }
        return product.displayPrice
    }
    private var isSignedIn: Bool { authService.currentUser != nil }

    var body: some View {
        VStack(spacing: SP.md) {
            HStack(spacing: SP.sm) {
                Image(systemName: "lock.fill")
                    .foregroundColor(.spDark)
                VStack(alignment: .leading, spacing: 2) {
                    Text("This pack requires a one-time purchase.")
                        .font(.spBody(13))
                        .foregroundColor(.spDark)
                    if !isSignedIn {
                        Text("An account is required to purchase.")
                            .font(.spBody(11))
                            .foregroundColor(.spTextMuted)
                    }
                }
                Spacer()
            }

            Button {
                if !isSignedIn {
                    showSignInSheet = true
                    return
                }
                guard let pp = packProduct else { return }
                isPurchasing = true
                Task {
                    _ = await iapManager.purchase(pp)
                    isPurchasing = false
                }
            } label: {
                HStack {
                    if isPurchasing {
                        ProgressView().tint(.spCream)
                    } else {
                        Text(isSignedIn ? "Unlock for \(priceString)" : "Sign In to Purchase")
                            .font(.spBody(14, weight: .medium))
                            .foregroundColor(.spCream)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Color.spDark)
                .clipShape(RoundedRectangle(cornerRadius: SP.cornerMd, style: .continuous))
            }
            .disabled(isPurchasing)
        }
        .padding(SP.lg)
        .spCard(background: Color.spSand)
        .sheet(isPresented: $showSignInSheet) {
            PurchaseSignInSheet()
                .environmentObject(authService)
        }
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Purchase Sign-In Sheet
// ─────────────────────────────────────────────────────────

private struct PurchaseSignInSheet: View {
    @EnvironmentObject var authService: AuthService
    @Environment(\.dismiss) var dismiss

    var body: some View {
        LaunchAuthView()
            .environmentObject(authService)
            .onChange(of: authService.currentUser) { _, newUser in
                if newUser != nil { dismiss() }
            }
            .onReceive(NotificationCenter.default.publisher(for: .skipAuth)) { _ in
                dismiss()
            }
    }
}
