// PuzzleModels.swift
// Sudoku Plus
//
// Codable structs that map 1:1 to puzzles.json.
// Drop puzzles.json into your Xcode project (check "Add to target"),
// then use PuzzleManager to load everything.

import Foundation

// ─────────────────────────────────────────────────────────
// MARK: - Variant
// ─────────────────────────────────────────────────────────

/// The five sudoku variants in Sudoku Plus.
enum SudokuVariant: String, Codable, CaseIterable, Hashable, Identifiable {
    case standard
    case killer
    case loco
    case mini
    case irregular

    var id: String { rawValue }

    /// Human-readable display name shown in the UI.
    var displayName: String {
        switch self {
        case .standard:  return "Sudoku"
        case .killer:    return "Killer Sudoku"
        case .loco:      return "Loco Sudoku"
        case .mini:      return "Mini Sudoku"
        case .irregular: return "Jigsaw Sudoku"
        }
    }

    /// Short description shown on pack/mode selection screens.
    var description: String {
        switch self {
        case .standard:
            return "Classic 9×9 — fill every row, column and box with 1–9."
        case .killer:
            return "No given digits — cages show the sum of their cells."
        case .loco:
            return "Standard rules plus one wild extra constraint."
        case .mini:
            return "A quicker 6×6 version — perfect for a short break."
        case .irregular:
            return "Jigsaw-shaped regions replace the usual 3×3 boxes."
        }
    }

    /// Grid size for this variant.
    var gridSize: Int {
        self == .mini ? 6 : 9
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Difficulty
// ─────────────────────────────────────────────────────────

enum Difficulty: String, Codable, CaseIterable, Identifiable {
    case easy, medium, hard

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .easy:   return "Easy"
        case .medium: return "Medium"
        case .hard:   return "Hard"
        }
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Loco Constraint
// ─────────────────────────────────────────────────────────

/// The extra rule applied in a Loco Sudoku puzzle.
enum LocoConstraint: String, Codable {
    /// Both main diagonals must also contain 1–9.
    case xSudoku      = "x_sudoku"
    /// No two equal digits may be a chess-knight's move apart.
    case antiKnight   = "anti_knight"
    /// No two equal digits may be a king's move apart (incl. diagonal).
    case antiKing     = "anti_king"

    var displayName: String {
        switch self {
        case .xSudoku:    return "X-Sudoku"
        case .antiKnight: return "Anti-Knight"
        case .antiKing:   return "Anti-King"
        }
    }

    var ruleDescription: String {
        switch self {
        case .xSudoku:
            return "Both main diagonals must also contain every digit 1–9."
        case .antiKnight:
            return "No two cells a knight's move apart may share a digit."
        case .antiKing:
            return "No two cells a king's move apart (including diagonal) may share a digit."
        }
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Killer Cage
// ─────────────────────────────────────────────────────────

/// One cage in a Killer Sudoku puzzle.
struct KillerCage: Codable, Equatable, Hashable {
    /// Cell coordinates [[row, col], ...] that belong to this cage.
    let cells: [[Int]]
    /// The sum all digits in this cage must add up to.
    let sum: Int

    /// Convenience: typed coordinate pairs.
    var coordinates: [(row: Int, col: Int)] {
        cells.map { (row: $0[0], col: $0[1]) }
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Puzzle
// ─────────────────────────────────────────────────────────

/// A single puzzle of any variant.
struct Puzzle: Codable, Identifiable, Equatable, Hashable {

    // Common fields
    let id: String
    let variant: SudokuVariant
    let difficulty: Difficulty

    /// The starting grid. 0 = empty cell. Size: gridSize × gridSize.
    let puzzle: [[Int]]
    /// The complete solved grid.
    let solution: [[Int]]

    // Mini only
    /// Grid dimension — 6 for mini, 9 for all others.
    let size: Int?

    // Killer only
    let cages: [KillerCage]?

    // Loco only
    let constraint: LocoConstraint?

    // Irregular only
    /// Flat array of 81 region IDs (0–8), index = row*9+col.
    let regions: [Int]?

    // ── Convenience ─────────────────────────────────────

    /// The effective grid dimension.
    var gridSize: Int { size ?? variant.gridSize }

    /// Whether this is a "daily" puzzle (id starts with "daily_").
    var isDaily: Bool { id.hasPrefix("daily_") }

    /// Return the region ID for a cell (irregular only).
    func region(row: Int, col: Int) -> Int? {
        regions?[row * gridSize + col]
    }

    /// Return the cage containing a given cell (killer only).
    func cage(row: Int, col: Int) -> KillerCage? {
        cages?.first { cage in
            cage.cells.contains { $0[0] == row && $0[1] == col }
        }
    }

    /// Return the cage that shows its sum label — the top-left cell of the cage.
    func cageLabelCell(for cage: KillerCage) -> (row: Int, col: Int)? {
        cage.coordinates.min { a, b in
            a.row != b.row ? a.row < b.row : a.col < b.col
        }.map { (row: $0.row, col: $0.col) }
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Pack
// ─────────────────────────────────────────────────────────

/// A named collection of puzzles of one variant (e.g. "Pack 1").
struct PuzzlePack: Identifiable, Hashable {
    let id: String          // e.g. "standard_pack_01"
    let variant: SudokuVariant
    let packNumber: Int
    let puzzles: [Puzzle]

    var displayName: String { "Pack \(packNumber)" }
    var count: Int { puzzles.count }
}

// ─────────────────────────────────────────────────────────
// MARK: - JSON root (internal decoding use)
// ─────────────────────────────────────────────────────────

/// Internal struct matching the top-level puzzles.json layout.
/// Use PuzzleManager rather than decoding this directly.
struct PuzzleBank: Codable {
    struct Meta: Codable {
        let generatedAt: String
        let version: String
        let variants: [String]
        let packSize: Int
        let dailySize: Int

        enum CodingKeys: String, CodingKey {
            case generatedAt = "generated_at"
            case version, variants
            case packSize    = "pack_size"
            case dailySize   = "daily_size"
        }
    }

    let meta: Meta
    /// packs[variantName][packKey] = [Puzzle]
    let packs: [String: [String: [Puzzle]]]
    /// daily[variantName] = [Puzzle]
    let daily: [String: [Puzzle]]
}
