// PuzzleManager.swift
// Sudoku Plus
//
// Singleton that loads puzzles.json once at launch and vends puzzles
// to the rest of the app. Thread-safe reads via @MainActor.

import Foundation
import Combine

// ─────────────────────────────────────────────────────────
// MARK: - PuzzleManager
// ─────────────────────────────────────────────────────────

@MainActor
final class PuzzleManager: ObservableObject {

    // Shared singleton — use PuzzleManager.shared throughout the app.
    static let shared = PuzzleManager()

    // ── Published state ──────────────────────────────────

    /// All packs keyed by variant, then pack number.
    @Published private(set) var packs: [SudokuVariant: [PuzzlePack]] = [:]

    /// Daily puzzle pool keyed by variant.
    @Published private(set) var dailyPool: [SudokuVariant: [Puzzle]] = [:]

    /// True once puzzles.json has been decoded successfully.
    @Published private(set) var isLoaded = false

    /// Non-nil if loading failed — show an error screen.
    @Published private(set) var loadError: String?

    // ── Init ─────────────────────────────────────────────

    private init() {}

    // ── Loading ──────────────────────────────────────────

    /// Call once from your App's init or the root view's .task { }.
    func load() {
        guard !isLoaded else { return }

        guard let url = Bundle.main.url(forResource: "puzzles", withExtension: "json") else {
            loadError = "puzzles.json not found in app bundle. Did you add it to the target?"
            return
        }

        do {
            let data = try Data(contentsOf: url)
            var bank = try JSONDecoder().decode(PuzzleBank.self, from: data)

            if let paidURL = Bundle.main.url(forResource: "paid_puzzles1", withExtension: "json"),
               let paidData = try? Data(contentsOf: paidURL),
               let paidBank = try? JSONDecoder().decode(PuzzleBank.self, from: paidData) {
                bank = merging(bank, with: paidBank)
            }

            ingest(bank)
            isLoaded = true
        } catch {
            loadError = "Failed to load puzzles: \(error.localizedDescription)"
        }
    }

    private func merging(_ base: PuzzleBank, with paid: PuzzleBank) -> PuzzleBank {
        var merged = base.packs
        for (variant, packDict) in paid.packs {
            for (key, puzzles) in packDict {
                merged[variant, default: [:]][key] = puzzles
            }
        }
        return PuzzleBank(meta: base.meta, packs: merged, daily: base.daily)
    }

    // Converts PuzzleBank into the typed structures the app uses.
    private func ingest(_ bank: PuzzleBank) {
        var packsResult: [SudokuVariant: [PuzzlePack]] = [:]
        var dailyResult: [SudokuVariant: [Puzzle]] = [:]

        for variant in SudokuVariant.allCases {
            let key = variant.rawValue

            // ── Packs ────────────────────────────────────
            if let packDict = bank.packs[key] {
                // Sort packs by their key ("pack_01", "pack_02", ...)
                let sorted = packDict.sorted { $0.key < $1.key }
                let packs: [PuzzlePack] = sorted.enumerated().map { idx, pair in
                    PuzzlePack(
                        id: "\(key)_\(pair.key)",
                        variant: variant,
                        packNumber: idx + 1,
                        puzzles: pair.value
                    )
                }
                packsResult[variant] = packs
            } else {
                packsResult[variant] = []
            }

            // ── Daily pool ───────────────────────────────
            dailyResult[variant] = bank.daily[key] ?? []
        }

        packs     = packsResult
        dailyPool = dailyResult
    }

    // ── Pack access ──────────────────────────────────────

    /// All packs for a given variant, in order.
    func packs(for variant: SudokuVariant) -> [PuzzlePack] {
        packs[variant] ?? []
    }

    /// A specific pack by variant + pack number (1-indexed).
    func pack(variant: SudokuVariant, number: Int) -> PuzzlePack? {
        packs(for: variant).first { $0.packNumber == number }
    }

    /// A single puzzle by ID.
    func puzzle(id: String) -> Puzzle? {
        for variant in SudokuVariant.allCases {
            for pack in packs(for: variant) {
                if let p = pack.puzzles.first(where: { $0.id == id }) { return p }
            }
            if let p = dailyPool[variant]?.first(where: { $0.id == id }) { return p }
        }
        return nil
    }

    // ── Daily puzzle ─────────────────────────────────────

    /// Today's daily puzzle for a variant.
    /// Uses day-of-year so every player gets the same puzzle on the same day.
    /// Cycles through the pool once it exceeds a year.
    func dailyPuzzle(for variant: SudokuVariant) -> Puzzle? {
        guard let pool = dailyPool[variant], !pool.isEmpty else { return nil }
        let index = dailyIndex(poolSize: pool.count)
        return pool[index]
    }

    /// Returns true if the player has already completed today's daily puzzle
    /// for the given variant.
    func isDailyCompleted(for variant: SudokuVariant) -> Bool {
        guard let puzzle = dailyPuzzle(for: variant) else { return false }
        return ProgressStore.shared.isCompleted(puzzleID: puzzle.id)
    }

    // ── Helpers ──────────────────────────────────────────

    private func dailyIndex(poolSize: Int) -> Int {
        let cal = Calendar.current
        let dayOfYear = cal.ordinality(of: .day, in: .year, for: Date()) ?? 1
        return (dayOfYear - 1) % poolSize
    }
}
