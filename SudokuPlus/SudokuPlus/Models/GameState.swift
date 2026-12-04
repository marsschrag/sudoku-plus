// GameState.swift
// Sudoku Plus
//
// Observable model for a single active puzzle session.
// Create one instance when the player taps "Play" and pass it to
// the game view. It handles all game logic — no logic in views.

import Foundation
import Combine

// ─────────────────────────────────────────────────────────
// MARK: - CellState
// ─────────────────────────────────────────────────────────

/// The current display state of a single grid cell.
enum CellState: Equatable {
    case given          // Pre-filled clue — cannot be edited
    case empty          // Player hasn't filled this cell yet
    case filled(Int)    // Player entered this digit
    case notes(Set<Int>)// Player placed pencil-mark candidates
    case correct(Int)   // Filled and matches solution (shown briefly)
    case incorrect(Int) // Filled but does not match solution
}

// ─────────────────────────────────────────────────────────
// MARK: - InputMode
// ─────────────────────────────────────────────────────────

enum InputMode {
    case digit  // Tapping a number fills the selected cell
    case notes  // Tapping a number toggles a pencil mark
}

// ─────────────────────────────────────────────────────────
// MARK: - GameState
// ─────────────────────────────────────────────────────────

@MainActor
final class GameState: ObservableObject {

    // ── Puzzle being played ──────────────────────────────

    let puzzle: Puzzle

    // ── Grid ─────────────────────────────────────────────

    /// Player's current grid — mirrors puzzle.puzzle but with player fills.
    @Published private(set) var grid: [[Int]]

    /// Pencil marks — notes[row][col] is a set of candidate digits.
    @Published private(set) var notes: [[Set<Int>]]

    /// The rich state of every cell for the UI to read.
    @Published private(set) var cellStates: [[CellState]]

    // ── Selection ────────────────────────────────────────

    /// Currently selected cell, or nil if none is selected.
    @Published var selectedCell: (row: Int, col: Int)?

    // ── Mode ─────────────────────────────────────────────

    @Published var inputMode: InputMode = .digit

    // ── Progress tracking ────────────────────────────────

    @Published private(set) var mistakeCount = 0
    @Published private(set) var isComplete   = false
    @Published private(set) var isFailed     = false   // 3 mistakes = fail (optional)

    /// Maximum mistakes before failing. Set to 0 to disable.
    let maxMistakes: Int

    // ── Timer ────────────────────────────────────────────

    @Published private(set) var elapsedSeconds = 0
    @Published private(set) var isTimerRunning = false

    private var timerTask: Task<Void, Never>?
    private var startDate: Date?

    // ── Undo stack ───────────────────────────────────────

    private struct UndoEntry {
        let row: Int
        let col: Int
        let previousValue: Int
        let previousNotes: Set<Int>
    }
    private var undoStack: [UndoEntry] = []

    // ── Init ─────────────────────────────────────────────

    init(puzzle: Puzzle, maxMistakes: Int? = nil) {
        self.puzzle      = puzzle
        let stored = UserDefaults.standard.object(forKey: "sp_maxMistakes") as? Int
        self.maxMistakes = maxMistakes ?? stored ?? 3

        let size = puzzle.gridSize
        self.cellStates = Array(
            repeating: Array(repeating: CellState.empty, count: size),
            count: size
        )

        // Already completed — show solved board with stats from the record
        if ProgressStore.shared.isCompleted(puzzleID: puzzle.id) {
            self.grid  = puzzle.solution.map { $0 }
            self.notes = Array(repeating: Array(repeating: Set<Int>(), count: size), count: size)
            self.isComplete = true
            if let record = ProgressStore.shared.completionRecord(for: puzzle.id) {
                self.elapsedSeconds = record.elapsedSeconds
                self.mistakeCount   = record.mistakeCount
            }
        }
        // Restore in-progress save if one exists for this puzzle
        else if let saved = ProgressStore.shared.loadProgress(for: puzzle.id),
                saved.grid.count == size,
                saved.notes.count == size,
                saved.grid.allSatisfy({ $0.count == size }),
                saved.notes.allSatisfy({ $0.count == size }) {
            self.grid           = saved.grid
            self.notes          = saved.notes
            self.elapsedSeconds = saved.elapsedSeconds
            self.mistakeCount   = saved.mistakeCount
        } else {
            self.grid  = puzzle.puzzle.map { $0 }
            self.notes = Array(repeating: Array(repeating: Set<Int>(), count: size), count: size)
        }
        rebuildCellStates()
    }

    func restart() {
        let size = puzzle.gridSize
        stopTimer()
        grid        = puzzle.puzzle.map { $0 }
        notes       = Array(repeating: Array(repeating: Set<Int>(), count: size), count: size)
        elapsedSeconds = 0
        mistakeCount   = 0
        isComplete     = false
        isFailed       = false
        selectedCell   = nil
        undoStack      = []
        rebuildCellStates()
        ProgressStore.shared.removeCompletion(for: puzzle.id)
        ProgressStore.shared.clearProgress(for: puzzle.id)
    }

    func saveProgress() {
        let progress = SavedGameProgress(
            puzzleID: puzzle.id,
            grid: grid,
            notes: notes,
            elapsedSeconds: elapsedSeconds,
            mistakeCount: mistakeCount,
            savedAt: Date()
        )
        ProgressStore.shared.saveProgress(progress)
    }

    // ─────────────────────────────────────────────────────
    // MARK: - Selection
    // ─────────────────────────────────────────────────────

    func selectCell(row: Int, col: Int) {
        let size = puzzle.gridSize
        guard row >= 0, row < size, col >= 0, col < size else { return }
        selectedCell = (row, col)
    }

    func deselectCell() {
        selectedCell = nil
    }

    // ─────────────────────────────────────────────────────
    // MARK: - Input
    // ─────────────────────────────────────────────────────

    /// Called when the player taps a digit button (1–9 or 1–6 for mini).
    func input(digit: Int) {
        guard let sel = selectedCell else { return }
        let (row, col) = (sel.row, sel.col)

        // Can't edit given cells
        guard puzzle.puzzle[row][col] == 0 else { return }

        if inputMode == .notes {
            toggleNote(digit: digit, row: row, col: col)
        } else {
            fillDigit(digit, row: row, col: col)
        }
    }

    /// Called when the player taps the erase button.
    func erase() {
        guard let sel = selectedCell else { return }
        let (row, col) = (sel.row, sel.col)
        guard puzzle.puzzle[row][col] == 0 else { return }

        pushUndo(row: row, col: col)
        grid[row][col]  = 0
        notes[row][col] = []
        rebuildCellStates()
    }

    /// Undo the last player action.
    func undo() {
        guard let entry = undoStack.popLast() else { return }
        grid[entry.row][entry.col]  = entry.previousValue
        notes[entry.row][entry.col] = entry.previousNotes
        rebuildCellStates()
    }

    var canUndo: Bool { !undoStack.isEmpty }

    // ─────────────────────────────────────────────────────
    // MARK: - Private input helpers
    // ─────────────────────────────────────────────────────

    private func fillDigit(_ digit: Int, row: Int, col: Int) {
        // Start timer on first fill
        if !isTimerRunning { startTimer() }

        pushUndo(row: row, col: col)

        // If the same digit is tapped again, treat it as erase
        if grid[row][col] == digit {
            grid[row][col] = 0
            rebuildCellStates()
            return
        }

        grid[row][col]  = digit
        notes[row][col] = []  // clear pencil marks when digit placed

        let correct = puzzle.solution[row][col] == digit

        if !correct && maxMistakes > 0 {
            mistakeCount += 1
            if mistakeCount >= maxMistakes {
                isFailed = true
                stopTimer()
            }
        }

        rebuildCellStates()
        checkCompletion()
    }

    private func toggleNote(digit: Int, row: Int, col: Int) {
        if !isTimerRunning { startTimer() }

        pushUndo(row: row, col: col)

        // Clear any filled digit first
        grid[row][col] = 0

        if notes[row][col].contains(digit) {
            notes[row][col].remove(digit)
        } else {
            notes[row][col].insert(digit)
        }
        rebuildCellStates()
    }

    private func pushUndo(row: Int, col: Int) {
        undoStack.append(UndoEntry(
            row: row, col: col,
            previousValue: grid[row][col],
            previousNotes: notes[row][col]
        ))
        // Cap undo history at 100 entries
        if undoStack.count > 100 { undoStack.removeFirst() }
    }

    // ─────────────────────────────────────────────────────
    // MARK: - Cell state rebuild
    // ─────────────────────────────────────────────────────

    private func rebuildCellStates() {
        let size = puzzle.gridSize
        for r in 0..<size {
            for c in 0..<size {
                cellStates[r][c] = computeState(row: r, col: c)
            }
        }
    }

    private func computeState(row: Int, col: Int) -> CellState {
        // Given clue
        if puzzle.puzzle[row][col] != 0 {
            return .given
        }
        let filled = grid[row][col]
        let noteSet = notes[row][col]

        if !noteSet.isEmpty {
            return .notes(noteSet)
        }
        if filled == 0 {
            return .empty
        }
        return filled == puzzle.solution[row][col]
            ? .correct(filled)
            : .incorrect(filled)
    }

    // ─────────────────────────────────────────────────────
    // MARK: - Completion check
    // ─────────────────────────────────────────────────────

    private func checkCompletion() {
        let size = puzzle.gridSize
        for r in 0..<size {
            for c in 0..<size {
                if grid[r][c] != puzzle.solution[r][c] { return }
            }
        }
        isComplete = true
        stopTimer()
        ProgressStore.shared.clearProgress(for: puzzle.id)

        // Persist the result
        ProgressStore.shared.recordCompletion(
            puzzleID: puzzle.id,
            variant: puzzle.variant,
            difficulty: puzzle.difficulty,
            elapsedSeconds: elapsedSeconds,
            mistakeCount: mistakeCount,
            wasDaily: puzzle.isDaily
        )
    }

    // ─────────────────────────────────────────────────────
    // MARK: - Timer
    // ─────────────────────────────────────────────────────

    func startTimer() {
        guard !isTimerRunning else { return }
        isTimerRunning = true
        startDate = Date()
        timerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard let self, !Task.isCancelled else { break }
                await MainActor.run {
                    self.elapsedSeconds += 1
                }
            }
        }
    }

    func pauseTimer() {
        timerTask?.cancel()
        timerTask = nil
        isTimerRunning = false
    }

    func resumeTimer() {
        guard !isTimerRunning, !isComplete, !isFailed else { return }
        startTimer()
    }

    private func stopTimer() {
        timerTask?.cancel()
        timerTask = nil
        isTimerRunning = false
    }

    // ─────────────────────────────────────────────────────
    // MARK: - Validation helpers (used by UI for highlighting)
    // ─────────────────────────────────────────────────────

    /// Returns true if two cells are in the same row, column, or box
    /// (used to highlight related cells when one is selected).
    func arePeers(_ a: (Int, Int), _ b: (Int, Int)) -> Bool {
        let (ar, ac) = a
        let (br, bc) = b

        switch puzzle.variant {
        case .butterfly:
            let subGrids: [(Int, Int)] = [(0, 0), (0, 3), (3, 0), (3, 3)]
            // For any center cell (rows 3-8, cols 3-8), constrain to its primary sub-grid
            // so the highlight stays to a 9-cell row/column instead of spanning all 12.
            // We check BOTH cells — if either is in the center we use that cell's primary.
            let aPrimary: (Int, Int)? = (ar >= 3 && ar < 9 && ac >= 3 && ac < 9)
                ? (ar < 6 ? 0 : 3, ac < 6 ? 0 : 3) : nil
            let bPrimary: (Int, Int)? = (br >= 3 && br < 9 && bc >= 3 && bc < 9)
                ? (br < 6 ? 0 : 3, bc < 6 ? 0 : 3) : nil
            if let (ro, co) = aPrimary ?? bPrimary {
                let aIn = ar >= ro && ar < ro+9 && ac >= co && ac < co+9
                let bIn = br >= ro && br < ro+9 && bc >= co && bc < co+9
                guard aIn && bIn else { return false }
                let (alr, alc) = (ar-ro, ac-co)
                let (blr, blc) = (br-ro, bc-co)
                return alr == blr || alc == blc || (alr/3 == blr/3 && alc/3 == blc/3)
            }
            // Both cells in outer regions: check all shared sub-grids.
            for (ro, co) in subGrids {
                let aIn = ar >= ro && ar < ro+9 && ac >= co && ac < co+9
                let bIn = br >= ro && br < ro+9 && bc >= co && bc < co+9
                guard aIn && bIn else { continue }
                let (alr, alc) = (ar-ro, ac-co)
                let (blr, blc) = (br-ro, bc-co)
                if alr == blr || alc == blc { return true }
                if alr/3 == blr/3 && alc/3 == blc/3 { return true }
            }
            return false
        default:
            if ar == br || ac == bc { return true }
            switch puzzle.variant {
            case .standard:
                return (ar/3 == br/3) && (ac/3 == bc/3)
            case .killer:
                guard let cageA = puzzle.cage(row: ar, col: ac),
                      let cageB = puzzle.cage(row: br, col: bc) else { return false }
                return cageA == cageB
            case .mini:
                return (ar/2 == br/2) && (ac/3 == bc/3)
            case .butterfly:
                return false
            }
        }
    }

    /// Returns true if the given cell shares a digit conflict with the
    /// currently selected cell's filled value (for error highlighting).
    func hasConflict(row: Int, col: Int) -> Bool {
        guard let sel = selectedCell else { return false }
        let digit = grid[sel.row][sel.col]
        guard digit != 0 else { return false }
        return grid[row][col] == digit && arePeers((row, col), (sel.row, sel.col))
    }

    // ─────────────────────────────────────────────────────
    // MARK: - Formatted timer string
    // ─────────────────────────────────────────────────────

    /// "MM:SS" formatted elapsed time for display.
    var timerString: String {
        let m = elapsedSeconds / 60
        let s = elapsedSeconds % 60
        return String(format: "%02d:%02d", m, s)
    }
}
