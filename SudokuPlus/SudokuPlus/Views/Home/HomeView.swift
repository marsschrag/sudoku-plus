// HomeView.swift
// Sudoku Plus — Home Tab

import SwiftUI
import StoreKit

struct HomeView: View {
    @EnvironmentObject var puzzleManager: PuzzleManager
    @EnvironmentObject var progressStore: ProgressStore
    @State private var selectedPack: PuzzlePack?

    private var premiumPacks: [PuzzlePack] {
        SudokuVariant.allCases.flatMap { variant in
            puzzleManager.packs(for: variant).filter { $0.packNumber > 1 }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    // ── Header ───────────────────────────
                    HStack(alignment: .bottom) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Sudoku")
                                .font(.spDisplay(28))
                                .foregroundColor(.spDark)
                            + Text("+")
                                .font(.spDisplay(28))
                                .foregroundColor(.spCream)
                            Text(Date().formatted(.dateTime.weekday(.wide).month().day()))
                                .font(.spBody(12))
                                .foregroundColor(.spDark.opacity(0.55))
                        }
                        Spacer()
                    }
                    .padding(.horizontal, SP.xl)
                    .padding(.top, SP.lg)
                    .padding(.bottom, SP.lg)

                    // ── Daily puzzles ─────────────────────
                    Text("Daily Puzzles")
                        .spSectionLabel()
                        .padding(.horizontal, SP.xl)
                        .padding(.bottom, SP.sm)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: SP.sm) {
                            ForEach(SudokuVariant.allCases, id: \.id) { variant in
                                if let puzzle = puzzleManager.dailyPuzzle(for: variant) {
                                    NavigationLink(value: puzzle) {
                                        DailyCard(
                                            variant: variant,
                                            puzzle: puzzle,
                                            streak: progressStore.streak(for: variant),
                                            completed: puzzleManager.isDailyCompleted(for: variant)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(.horizontal, SP.xl)
                        .padding(.bottom, SP.xs)
                    }
                    .padding(.bottom, SP.xl)

                    // ── Free Packs ────────────────────────────
                    Text("Free Packs")
                        .spSectionLabel()
                        .padding(.horizontal, SP.xl)
                        .padding(.bottom, SP.sm)

                    VStack(spacing: SP.sm) {
                        ForEach(SudokuVariant.allCases, id: \.id) { variant in
                            if let pack = puzzleManager.pack(variant: variant, number: 1) {
                                NavigationLink(value: pack) {
                                    PackCard(pack: pack)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.horizontal, SP.xl)
                    .padding(.bottom, SP.xl)

                    // ── Premium Packs ─────────────────────────
                    if !premiumPacks.isEmpty {
                        Text("Premium Packs")
                            .spSectionLabel()
                            .padding(.horizontal, SP.xl)
                            .padding(.bottom, SP.sm)

                        VStack(spacing: SP.sm) {
                            ForEach(premiumPacks) { pack in
                                NavigationLink(value: pack) {
                                    PackCard(pack: pack)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, SP.xl)
                        .padding(.bottom, SP.xl)
                    }
                }
            }
            .background(Color(hex: "#9AA99D").ignoresSafeArea())
            .navigationDestination(for: Puzzle.self) { puzzle in
                GameView(game: GameState(puzzle: puzzle))
            }
            .navigationDestination(for: PuzzlePack.self) { pack in
                PackDetailView(pack: pack)
            }
        }
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Daily Card
// ─────────────────────────────────────────────────────────

struct DailyCard: View {
    let variant: SudokuVariant
    let puzzle: Puzzle
    let streak: Int
    let completed: Bool

    var body: some View {
        ZStack(alignment: .topTrailing) {
            VStack(alignment: .leading, spacing: SP.sm) {
                Text("Today")
                    .font(.spBody(9))
                    .tracking(1.5)
                    .textCase(.uppercase)
                    .foregroundColor(completed ? .spDark.opacity(0.45) : .spCream.opacity(0.5))

                Text(variant.displayName)
                    .font(.spDisplay(14))
                    .foregroundColor(completed ? .spDark : .spCream)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer()

                StreakBadge(count: streak)
                    .environment(\.colorScheme, completed ? .light : .dark)
            }
            .padding(SP.lg)
            .frame(width: 132, height: 148, alignment: .leading)
            .background(completed ? Color.spCream : Color.spDark)
            .clipShape(RoundedRectangle(cornerRadius: SP.cornerLg, style: .continuous))
            .overlay(
                // Decorative circle
                Circle()
                    .fill(completed ? Color.spDark.opacity(0.05) : Color.spCream.opacity(0.05))
                    .frame(width: 70, height: 70)
                    .offset(x: 20, y: 24),
                alignment: .bottomTrailing
            )

            // Checkmark if completed
            if completed {
                Circle()
                    .fill(Color.spBackground)
                    .frame(width: 22, height: 22)
                    .overlay(
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.spDark)
                    )
                    .padding(10)
            }
        }
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Pack Card
// ─────────────────────────────────────────────────────────

struct PackCard: View {
    @EnvironmentObject var iapManager: IAPManager
    @EnvironmentObject var progressStore: ProgressStore
    let pack: PuzzlePack

    private var completed: Int {
        pack.puzzles.filter { progressStore.isCompleted(puzzleID: $0.id) }.count
    }
    private var progress: Double {
        pack.puzzles.isEmpty ? 0 : Double(completed) / Double(pack.puzzles.count)
    }
    private var isLocked: Bool {
        !iapManager.isPurchased(variant: pack.variant, packNumber: pack.packNumber)
    }

    var body: some View {
        HStack(spacing: SP.md) {
            // Icon
            ZStack {
                RoundedRectangle(cornerRadius: SP.cornerSm, style: .continuous)
                    .fill(Color.spSand)
                    .frame(width: 46, height: 46)
                VariantIcon(variant: pack.variant)
                    .foregroundColor(.spDark)
                    .frame(width: 22, height: 22)
            }

            // Info
            VStack(alignment: .leading, spacing: 3) {
                Text(pack.variant.displayName)
                    .font(.spDisplay(15))
                    .foregroundColor(.spDark)
                Text("\(pack.displayName) · \(completed) of \(pack.puzzles.count) done")
                    .font(.spBody(11))
                    .foregroundColor(.spTextMuted)
            }

            Spacer()

            // Right side: progress ring OR lock badge
            if isLocked {
                LockBadge(variant: pack.variant, packNumber: pack.packNumber)
            } else {
                ProgressRing(
                    progress: progress,
                    size: 34,
                    lineWidth: 3,
                    label: "\(completed)"
                )
            }
        }
        .padding(.horizontal, SP.cardPadH)
        .padding(.vertical, SP.cardPadV)
        .spCard()
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Lock Badge
// ─────────────────────────────────────────────────────────

struct LockBadge: View {
    @EnvironmentObject var iapManager: IAPManager
    let variant: SudokuVariant
    let packNumber: Int

    private var priceString: String {
        guard let pp = iapManager.packProduct(variant: variant, packNumber: packNumber),
              let product = iapManager.product(for: pp) else { return "$0.99" }
        return product.displayPrice
    }

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "lock.fill")
                .font(.system(size: 10))
            Text(priceString)
                .font(.spBody(10))
        }
        .foregroundColor(.spTextMuted)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(Color.spSand)
        .clipShape(RoundedRectangle(cornerRadius: SP.cornerSm, style: .continuous))
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Variant Icon
// ─────────────────────────────────────────────────────────

/// Simple SwiftUI icon representing each variant.
struct VariantIcon: View {
    let variant: SudokuVariant
    var body: some View {
        switch variant {
        case .standard:
            Image(systemName: "grid")
        case .killer:
            Image(systemName: "grid.circle")
        case .butterfly:
            ButterflyShape()
        case .mini:
            Image(systemName: "rectangle.grid.2x2")
        }
    }
}

/// Flat butterfly silhouette drawn with bezier curves.
/// Upper wings are wide and shallow; lower wings are narrow and small.
struct ButterflyShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width, h = rect.height
        let mx = rect.midX
        let my = rect.midY - h * 0.06

        // Upper-left wing — wide, sweeping outward
        p.move(to: CGPoint(x: mx, y: my))
        p.addCurve(to: CGPoint(x: mx - w * 0.44, y: my - h * 0.24),
                   control1: CGPoint(x: mx - w * 0.10, y: my - h * 0.46),
                   control2: CGPoint(x: mx - w * 0.38, y: my - h * 0.42))
        p.addCurve(to: CGPoint(x: mx, y: my),
                   control1: CGPoint(x: mx - w * 0.44, y: my - h * 0.04),
                   control2: CGPoint(x: mx - w * 0.06, y: my))

        // Upper-right wing (mirror)
        p.move(to: CGPoint(x: mx, y: my))
        p.addCurve(to: CGPoint(x: mx + w * 0.44, y: my - h * 0.24),
                   control1: CGPoint(x: mx + w * 0.10, y: my - h * 0.46),
                   control2: CGPoint(x: mx + w * 0.38, y: my - h * 0.42))
        p.addCurve(to: CGPoint(x: mx, y: my),
                   control1: CGPoint(x: mx + w * 0.44, y: my - h * 0.04),
                   control2: CGPoint(x: mx + w * 0.06, y: my))

        // Lower-left wing — narrow, compact
        p.move(to: CGPoint(x: mx, y: my + h * 0.02))
        p.addCurve(to: CGPoint(x: mx - w * 0.22, y: my + h * 0.36),
                   control1: CGPoint(x: mx - w * 0.02, y: my + h * 0.34),
                   control2: CGPoint(x: mx - w * 0.20, y: my + h * 0.40))
        p.addCurve(to: CGPoint(x: mx, y: my + h * 0.02),
                   control1: CGPoint(x: mx - w * 0.22, y: my + h * 0.12),
                   control2: CGPoint(x: mx - w * 0.05, y: my + h * 0.02))

        // Lower-right wing (mirror)
        p.move(to: CGPoint(x: mx, y: my + h * 0.02))
        p.addCurve(to: CGPoint(x: mx + w * 0.22, y: my + h * 0.36),
                   control1: CGPoint(x: mx + w * 0.02, y: my + h * 0.34),
                   control2: CGPoint(x: mx + w * 0.20, y: my + h * 0.40))
        p.addCurve(to: CGPoint(x: mx, y: my + h * 0.02),
                   control1: CGPoint(x: mx + w * 0.22, y: my + h * 0.12),
                   control2: CGPoint(x: mx + w * 0.05, y: my + h * 0.02))

        return p
    }
}
