// ProgressStore.swift
// Sudoku Plus
//
// Persists the player's completed puzzles, daily streaks, and best times
// using UserDefaults. No account or network required.

import Foundation
import Combine

// ─────────────────────────────────────────────────────────
// MARK: - SavedGameProgress
// ─────────────────────────────────────────────────────────

struct SavedGameProgress: Codable {
    let puzzleID: String
    let grid: [[Int]]
    let notes: [[Set<Int>]]
    let elapsedSeconds: Int
    let mistakeCount: Int
    let savedAt: Date
}

// ─────────────────────────────────────────────────────────
// MARK: - CompletionRecord
// ─────────────────────────────────────────────────────────

/// Everything recorded when a player finishes a puzzle.
struct CompletionRecord: Codable {
    let puzzleID: String
    let variant: SudokuVariant
    let difficulty: Difficulty
    let completedAt: Date
    /// Elapsed seconds from first cell fill to final correct digit.
    let elapsedSeconds: Int
    /// How many mistakes were made (filled wrong digit).
    let mistakeCount: Int
    /// True if this was the daily puzzle for its day.
    let wasDaily: Bool
}

// ─────────────────────────────────────────────────────────
// MARK: - ProgressStore
// ─────────────────────────────────────────────────────────

@MainActor
final class ProgressStore: ObservableObject {

    static let shared = ProgressStore()

    // ── Published state ──────────────────────────────────

    @Published private(set) var completedIDs: Set<String> = []
    @Published private(set) var records: [CompletionRecord] = []

    // ── UserDefaults keys ────────────────────────────────

    private enum Key {
        static let completedIDs  = "sp_completedIDs"
        static let records       = "sp_records"
        static let streaks       = "sp_streaks"
        static let lastDailyDate = "sp_lastDailyDate"
        static let savedProgress = "sp_savedProgress"
    }

    private let defaults = UserDefaults.standard

    // ── Init ─────────────────────────────────────────────

    private init() {
        loadFromDisk()
    }

    // ── Public API ───────────────────────────────────────

    /// True if the puzzle with this ID has been completed.
    func isCompleted(puzzleID: String) -> Bool {
        completedIDs.contains(puzzleID)
    }

    func completionRecord(for puzzleID: String) -> CompletionRecord? {
        records.first { $0.puzzleID == puzzleID }
    }

    func removeCompletion(for puzzleID: String) {
        completedIDs.remove(puzzleID)
        records.removeAll { $0.puzzleID == puzzleID }
        saveToDisk()
    }

    /// Record a puzzle completion.
    func recordCompletion(
        puzzleID: String,
        variant: SudokuVariant,
        difficulty: Difficulty,
        elapsedSeconds: Int,
        mistakeCount: Int,
        wasDaily: Bool
    ) {
        guard !completedIDs.contains(puzzleID) else { return }

        let record = CompletionRecord(
            puzzleID: puzzleID,
            variant: variant,
            difficulty: difficulty,
            completedAt: Date(),
            elapsedSeconds: elapsedSeconds,
            mistakeCount: mistakeCount,
            wasDaily: wasDaily
        )

        completedIDs.insert(puzzleID)
        records.append(record)

        if wasDaily {
            updateStreak(for: variant)
        }

        saveToDisk()
    }

    /// How many puzzles of a variant have been completed.
    func completedCount(for variant: SudokuVariant) -> Int {
        records.filter { $0.variant == variant }.count
    }

    /// Best time (seconds) for a variant/difficulty combination.
    func bestTime(variant: SudokuVariant, difficulty: Difficulty) -> Int? {
        records
            .filter { $0.variant == variant && $0.difficulty == difficulty }
            .map { $0.elapsedSeconds }
            .min()
    }

    /// Current daily streak for a variant (consecutive days completed).
    func streak(for variant: SudokuVariant) -> Int {
        streaks[variant.rawValue] ?? 0
    }

    /// The longest daily streak ever recorded for a variant.
    func longestStreak(for variant: SudokuVariant) -> Int {
        longestStreaks[variant.rawValue] ?? 0
    }

    // ── In-progress saves ────────────────────────────────

    func saveProgress(_ progress: SavedGameProgress) {
        var all = allSavedProgress()
        all[progress.puzzleID] = progress
        if let data = try? JSONEncoder().encode(all) {
            defaults.set(data, forKey: Key.savedProgress)
        }
    }

    func loadProgress(for puzzleID: String) -> SavedGameProgress? {
        allSavedProgress()[puzzleID]
    }

    func clearProgress(for puzzleID: String) {
        var all = allSavedProgress()
        all.removeValue(forKey: puzzleID)
        if let data = try? JSONEncoder().encode(all) {
            defaults.set(data, forKey: Key.savedProgress)
        }
    }

    private func allSavedProgress() -> [String: SavedGameProgress] {
        guard let data = defaults.data(forKey: Key.savedProgress),
              let all = try? JSONDecoder().decode([String: SavedGameProgress].self, from: data)
        else { return [:] }
        return all
    }

    // ── Streak tracking ──────────────────────────────────

    private var streaks:        [String: Int]  = [:]
    private var longestStreaks: [String: Int]  = [:]
    private var lastDailyDates: [String: Date] = [:]

    private func updateStreak(for variant: SudokuVariant) {
        let key  = variant.rawValue
        let now  = Date()
        let cal  = Calendar.current

        if let last = lastDailyDates[key] {
            if cal.isDateInYesterday(last) {
                // Consecutive day — extend streak
                streaks[key] = (streaks[key] ?? 0) + 1
            } else if !cal.isDateInToday(last) {
                // Gap — reset streak
                streaks[key] = 1
            }
            // Same day: no change
        } else {
            streaks[key] = 1
        }

        lastDailyDates[key] = now

        let current = streaks[key] ?? 1
        if current > (longestStreaks[key] ?? 0) {
            longestStreaks[key] = current
        }

        saveStreaksToDisk()
    }

    // ── Persistence ──────────────────────────────────────

    private func loadFromDisk() {
        // Completed IDs
        if let ids = defaults.array(forKey: Key.completedIDs) as? [String] {
            completedIDs = Set(ids)
        }

        // Records
        if let data = defaults.data(forKey: Key.records),
           let decoded = try? JSONDecoder().decode([CompletionRecord].self, from: data) {
            records = decoded
        }

        // Streaks
        if let data = defaults.data(forKey: Key.streaks),
           let decoded = try? JSONDecoder().decode(StreakData.self, from: data) {
            streaks        = decoded.streaks
            longestStreaks = decoded.longestStreaks
            lastDailyDates = decoded.lastDailyDates
        }
    }

    private func saveToDisk() {
        defaults.set(Array(completedIDs), forKey: Key.completedIDs)

        if let data = try? JSONEncoder().encode(records) {
            defaults.set(data, forKey: Key.records)
        }
    }

    private func saveStreaksToDisk() {
        let streakData = StreakData(
            streaks: streaks,
            longestStreaks: longestStreaks,
            lastDailyDates: lastDailyDates
        )
        if let data = try? JSONEncoder().encode(streakData) {
            defaults.set(data, forKey: Key.streaks)
        }
    }

    // Helper codable for streak data
    private struct StreakData: Codable {
        var streaks:        [String: Int]
        var longestStreaks: [String: Int]
        var lastDailyDates: [String: Date]
    }
}
