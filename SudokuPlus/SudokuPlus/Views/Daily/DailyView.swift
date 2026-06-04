// DailyView.swift
// Sudoku Plus — Daily Tab

import SwiftUI
import Combine

struct DailyView: View {
    @EnvironmentObject var puzzleManager: PuzzleManager
    @EnvironmentObject var progressStore: ProgressStore
    
    private var variantList: [SudokuVariant] { SudokuVariant.allCases }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {

                    // Header
                    HStack(alignment: .bottom) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Daily")
                                .font(.spDisplay(28))
                                .foregroundColor(.spDark)
                            Text("Resets at midnight")
                                .font(.spBody(12))
                                .foregroundColor(.spDark.opacity(0.5))
                        }
                        Spacer()
                        MidnightCountdown()
                    }
                    .padding(.horizontal, SP.xl)
                    .padding(.top, SP.lg)
                    .padding(.bottom, SP.xl)

                    // One full card per variant
                    VStack(spacing: SP.md) {
                        ForEach(variantList) { variant in
                            if let puzzle = puzzleManager.dailyPuzzle(for: variant) {
                                DailyVariantCard(
                                    variant: variant,
                                    puzzle: puzzle,
                                    streak: progressStore.streak(for: variant),
                                    longestStreak: progressStore.longestStreak(for: variant),
                                    completed: progressStore.isDailyCompleted(for: variant)
                                )
                            }
                        }
                    }
                    .padding(.horizontal, SP.xl)
                    .padding(.bottom, SP.xl)
                }
            }
            .background(Color.spBackground.ignoresSafeArea())
            .navigationDestination(for: Puzzle.self) { puzzle in
                GameView(game: GameState(puzzle: puzzle))
            }
        }
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Daily Variant Card
// ─────────────────────────────────────────────────────────

struct DailyVariantCard: View {
    let variant: SudokuVariant
    let puzzle: Puzzle
    let streak: Int
    let longestStreak: Int
    let completed: Bool

    var body: some View {
        NavigationLink(value: puzzle) {
            VStack(alignment: .leading, spacing: 0) {

                // Top row
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(variant.displayName)
                            .font(.spDisplay(18))
                            .foregroundColor(.spCream)
                        Text(variant.description)
                            .font(.spBody(11))
                            .foregroundColor(.spCream.opacity(0.5))
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    // Completed badge or difficulty pill
                    if completed {
                        HStack(spacing: 5) {
                            Image(systemName: "checkmark")
                                .font(.system(size: 10, weight: .semibold))
                            Text("Done")
                                .font(.spBody(11))
                        }
                        .foregroundColor(.spDark)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.spBackground)
                        .clipShape(Capsule())
                    } else {
                        Text(puzzle.difficulty.displayName)
                            .font(.spBody(11))
                            .foregroundColor(.spCream.opacity(0.6))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.spCream.opacity(0.1))
                            .clipShape(Capsule())
                    }
                }
                .padding(.horizontal, SP.lg)
                .padding(.top, SP.lg)

                Spacer().frame(height: SP.lg)

                // Streak row
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .bottom, spacing: 4) {
                            Text("\(streak)")
                                .font(.spDisplay(32))
                                .foregroundColor(.spBackground)
                            Text("day streak")
                                .font(.spBody(12))
                                .foregroundColor(.spBackground.opacity(0.6))
                                .padding(.bottom, 5)
                        }
                        if longestStreak > 0 {
                            Text("Best: \(longestStreak) days")
                                .font(.spBody(10))
                                .foregroundColor(.spCream.opacity(0.4))
                        }
                    }
                    Spacer()
                    // 7-day dot calendar
                    WeekDots(variant: variant)
                }
                .padding(.horizontal, SP.lg)
                .padding(.bottom, SP.lg)
            }
            .background(Color.spDark)
            .clipShape(RoundedRectangle(cornerRadius: SP.cornerLg, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Week Dots (7-day calendar)
// ─────────────────────────────────────────────────────────

struct WeekDots: View {
    @EnvironmentObject var progressStore: ProgressStore
    let variant: SudokuVariant

    // Build last 7 days label + completion status
    private var days: [(label: String, filled: Bool)] {
        let cal = Calendar.current
        return (0..<7).reversed().map { offset in
            let date = cal.date(byAdding: .day, value: -offset, to: Date()) ?? Date()
            let label = date.formatted(.dateTime.weekday(.narrow))
            // Check if player completed any daily for this variant on that date
            let dayStart = cal.startOfDay(for: date)
            let dayEnd   = cal.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
            let filled = progressStore.records.contains {
                $0.variant == variant && $0.wasDaily
                && $0.completedAt >= dayStart && $0.completedAt < dayEnd
            }
            return (label, filled)
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            ForEach(days, id: \.label) { day in
                VStack(spacing: 4) {
                    Circle()
                        .fill(day.filled ? Color.spBackground : Color.spCream.opacity(0.15))
                        .frame(width: 10, height: 10)
                    Text(day.label)
                        .font(.spBody(8))
                        .foregroundColor(.spCream.opacity(0.4))
                }
            }
        }
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Midnight Countdown
// ─────────────────────────────────────────────────────────

struct MidnightCountdown: View {
    @State private var timeString = ""
    private let timer = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "clock")
                .font(.system(size: 11))
            Text(timeString)
                .font(.spBody(11))
        }
        .foregroundColor(.spDark.opacity(0.5))
        .onAppear { update() }
        .onReceive(timer) { _ in update() }
    }

    private func update() {
        let cal = Calendar.current
        let now = Date()
        guard let midnight = cal.nextDate(
            after: now, matching: DateComponents(hour: 0, minute: 0),
            matchingPolicy: .nextTime
        ) else { return }

        let diff = Int(midnight.timeIntervalSince(now))
        let h = diff / 3600, m = (diff % 3600) / 60
        timeString = h > 0 ? "\(h)h \(m)m" : "\(m)m"
    }
}
