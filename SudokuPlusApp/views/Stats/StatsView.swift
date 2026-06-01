// StatsView.swift
// Sudoku Plus — Stats Tab

import SwiftUI

struct StatsView: View {
    @EnvironmentObject var progressStore: ProgressStore

    private var totalSolved: Int { progressStore.records.count }
    private var totalSeconds: Int { progressStore.records.map { $0.elapsedSeconds }.reduce(0, +) }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {

                    // Header
                    Text("Stats")
                        .font(.spDisplay(28))
                        .foregroundColor(.spDark)
                        .padding(.horizontal, SP.xl)
                        .padding(.top, SP.lg)
                        .padding(.bottom, SP.xl)

                    // Overall summary cards
                    Text("Overall")
                        .spSectionLabel()
                        .padding(.horizontal, SP.xl)
                        .padding(.bottom, SP.sm)

                    HStack(spacing: SP.sm) {
                        StatCard(value: "\(totalSolved)", label: "Puzzles\nSolved")
                        StatCard(value: formatTime(totalSeconds), label: "Total\nTime")
                        StatCard(
                            value: "\(SudokuVariant.allCases.map { progressStore.streak(for: $0) }.max() ?? 0)",
                            label: "Best\nStreak"
                        )
                    }
                    .padding(.horizontal, SP.xl)
                    .padding(.bottom, SP.xl)

                    // Per-variant breakdown
                    Text("By Variant")
                        .spSectionLabel()
                        .padding(.horizontal, SP.xl)
                        .padding(.bottom, SP.sm)

                    VStack(spacing: SP.sm) {
                        ForEach(SudokuVariant.allCases) { variant in
                            VariantStatRow(variant: variant)
                        }
                    }
                    .padding(.horizontal, SP.xl)
                    .padding(.bottom, SP.xl)
                }
            }
            .background(Color.spBackground.ignoresSafeArea())
        }
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Stat Card (summary number)
// ─────────────────────────────────────────────────────────

struct StatCard: View {
    let value: String
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(.spDisplay(22))
                .foregroundColor(.spDark)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.spBody(11))
                .foregroundColor(.spTextMuted)
                .lineSpacing(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(SP.md)
        .spCard(background: Color.spCream)
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Variant Stat Row
// ─────────────────────────────────────────────────────────

struct VariantStatRow: View {
    @EnvironmentObject var progressStore: ProgressStore
    let variant: SudokuVariant

    private var records: [CompletionRecord] {
        progressStore.records.filter { $0.variant == variant }
    }
    private var solved: Int { records.count }
    private var currentStreak: Int { progressStore.streak(for: variant) }
    private var longestStreak: Int { progressStore.longestStreak(for: variant) }

    private func best(_ diff: Difficulty) -> String? {
        guard let t = progressStore.bestTime(variant: variant, difficulty: diff) else { return nil }
        return formatTime(t)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SP.md) {

            // Variant name + solved count
            HStack {
                Text(variant.displayName)
                    .font(.spDisplay(15))
                    .foregroundColor(.spDark)
                Spacer()
                Text("\(solved) solved")
                    .font(.spBody(12))
                    .foregroundColor(.spTextMuted)
            }

            // Streak row
            HStack(spacing: SP.xl) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(currentStreak)")
                        .font(.spDisplay(20))
                        .foregroundColor(.spDark)
                    Text("current streak")
                        .font(.spBody(10))
                        .foregroundColor(.spTextMuted)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(longestStreak)")
                        .font(.spDisplay(20))
                        .foregroundColor(.spDark)
                    Text("longest streak")
                        .font(.spBody(10))
                        .foregroundColor(.spTextMuted)
                }
                Spacer()
            }

            // Best times per difficulty
            Divider().background(Color.spSand)

            HStack(spacing: 0) {
                ForEach(Difficulty.allCases, id: \.self) { diff in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(diff.displayName)
                            .font(.spBody(10))
                            .foregroundColor(.spTextMuted)
                        Text(best(diff) ?? "—")
                            .font(.spDisplay(13))
                            .foregroundColor(best(diff) != nil ? .spDark : .spTextMuted.opacity(0.5))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(SP.cardPadH)
        .spCard()
    }
}
