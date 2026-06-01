// GameView.swift
// Sudoku Plus — Game Screen

import SwiftUI

struct GameView: View {
    @StateObject var game: GameState
    @AppStorage("sp_showTimer")   var showTimer: Bool = true
    @AppStorage("sp_maxMistakes") var maxMistakes: Int = 3
    @Environment(\.dismiss) var dismiss

    var body: some View {
        ZStack {
            Color.spBackground.ignoresSafeArea()

            VStack(spacing: 0) {
                // ── Top bar ──────────────────────────────
                GameTopBar(game: game, showTimer: showTimer)
                    .padding(.horizontal, SP.xl)
                    .padding(.top, SP.sm)
                    .padding(.bottom, SP.lg)

                // ── Constraint label (Loco only) ─────────
                if game.puzzle.variant == .loco,
                   let constraint = game.puzzle.constraint {
                    Text(constraint.ruleDescription)
                        .font(.spBody(11))
                        .foregroundColor(.spDark.opacity(0.55))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, SP.xl)
                        .padding(.bottom, SP.sm)
                }

                // ── Board ────────────────────────────────
                SudokuBoardView(game: game)
                    .padding(.horizontal, SP.lg)

                Spacer()

                // ── Action row (undo, erase, notes) ──────
                GameActionRow(game: game)
                    .padding(.horizontal, SP.xl)
                    .padding(.vertical, SP.md)

                // ── Number pad ───────────────────────────
                NumberPad(game: game)
                    .padding(.horizontal, SP.xl)
                    .padding(.bottom, SP.lg)
            }

            // ── Completion overlay ───────────────────────
            if game.isComplete {
                CompletionOverlay(game: game) { dismiss() }
            }

            // ── Failure overlay ──────────────────────────
            if game.isFailed {
                FailureOverlay { dismiss() }
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button {
                    game.pauseTimer()
                    dismiss()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 14, weight: .medium))
                        Text("Back")
                            .font(.spBody(15))
                    }
                    .foregroundColor(.spDark)
                }
            }
        }
        .onAppear  { game.resumeTimer() }
        .onDisappear { game.pauseTimer() }
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Top Bar
// ─────────────────────────────────────────────────────────

struct GameTopBar: View {
    @ObservedObject var game: GameState
    let showTimer: Bool

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(game.puzzle.variant.displayName)
                    .font(.spDisplay(17))
                    .foregroundColor(.spDark)
                Text(game.puzzle.difficulty.displayName)
                    .font(.spBody(12))
                    .foregroundColor(.spTextMuted)
            }
            Spacer()
            HStack(spacing: SP.lg) {
                // Mistake indicators
                if game.puzzle.variant != .killer { // killer has no given digits
                    MistakeIndicator(mistakes: game.mistakeCount, max: 3)
                }
                // Timer
                if showTimer {
                    Text(game.timerString)
                        .font(.spBody(14, weight: .medium))
                        .foregroundColor(.spDark)
                        .monospacedDigit()
                }
            }
        }
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Mistake Indicator
// ─────────────────────────────────────────────────────────

struct MistakeIndicator: View {
    let mistakes: Int
    let max: Int
    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<max, id: \.self) { i in
                Circle()
                    .fill(i < mistakes ? Color.spErrorText : Color.spSand)
                    .frame(width: 7, height: 7)
            }
        }
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Sudoku Board
// ─────────────────────────────────────────────────────────

struct SudokuBoardView: View {
    @ObservedObject var game: GameState

    private var size: Int { game.puzzle.gridSize }

    var body: some View {
        GeometryReader { geo in
            let boardSize = min(geo.size.width, geo.size.height)
            let cellSize  = boardSize / CGFloat(size)

            ZStack {
                // Cell grid
                VStack(spacing: 0) {
                    ForEach(0..<size, id: \.self) { row in
                        HStack(spacing: 0) {
                            ForEach(0..<size, id: \.self) { col in
                                CellView(
                                    game: game,
                                    row: row, col: col,
                                    cellSize: cellSize
                                )
                            }
                        }
                    }
                }

                // Grid lines overlay
                BoardGridLines(size: size, cellSize: cellSize,
                               variant: game.puzzle.variant,
                               regions: game.puzzle.regions)
            }
            .frame(width: boardSize, height: boardSize)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Cell View
// ─────────────────────────────────────────────────────────

struct CellView: View {
    @ObservedObject var game: GameState
    let row: Int
    let col: Int
    let cellSize: CGFloat

    private var state: CellState { game.cellStates[row][col] }
    private var isSelected: Bool {
        game.selectedCell.map { $0.row == row && $0.col == col } ?? false
    }
    private var isPeer: Bool {
        guard let sel = game.selectedCell, !isSelected else { return false }
        return game.arePeers((row, col), (sel.row, sel.col))
    }
    private var isConflict: Bool { game.hasConflict(row: row, col: col) }

    private var bgColor: Color {
        if isSelected    { return .spCellSelected }
        if isConflict    { return .spCellError }
        if isPeer        { return .spCellPeer }
        switch state {
        case .given:         return .spCellGiven
        case .correct:       return .spCellCorrect
        default:             return .spCellEmpty
        }
    }

    var body: some View {
        Button {
            game.selectCell(row: row, col: col)
        } label: {
            ZStack {
                Rectangle().fill(bgColor)

                switch state {
                case .given:
                    Text("\(game.puzzle.puzzle[row][col])")
                        .font(.spDisplay(cellSize * 0.45))
                        .foregroundColor(.spDark)

                case .filled(let n), .correct(let n):
                    Text("\(n)")
                        .font(.spDisplayRegular(cellSize * 0.45))
                        .foregroundColor(.spDark.opacity(0.85))

                case .incorrect(let n):
                    Text("\(n)")
                        .font(.spDisplayRegular(cellSize * 0.45))
                        .foregroundColor(.spErrorText)

                case .notes(let candidates):
                    NoteGrid(candidates: candidates, cellSize: cellSize, gridSize: game.puzzle.gridSize)

                case .empty:
                    // Killer cage sum label
                    if game.puzzle.variant == .killer,
                       let cage = game.puzzle.cage(row: row, col: col),
                       let labelCell = game.puzzle.cageLabelCell(for: cage),
                       labelCell.row == row && labelCell.col == col {
                        VStack {
                            HStack {
                                Text("\(cage.sum)")
                                    .font(.spBody(cellSize * 0.22))
                                    .foregroundColor(.spDark.opacity(0.55))
                                    .padding(2)
                                Spacer()
                            }
                            Spacer()
                        }
                    }
                }
            }
            .frame(width: cellSize, height: cellSize)
        }
        .buttonStyle(.plain)
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Note Grid (pencil marks)
// ─────────────────────────────────────────────────────────

struct NoteGrid: View {
    let candidates: Set<Int>
    let cellSize: CGFloat
    let gridSize: Int

    private var cols: Int { gridSize == 6 ? 3 : 3 }
    private var rows: Int { gridSize == 6 ? 2 : 3 }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<rows, id: \.self) { r in
                HStack(spacing: 0) {
                    ForEach(0..<cols, id: \.self) { c in
                        let num = r * cols + c + 1
                        if num <= gridSize {
                            Text(candidates.contains(num) ? "\(num)" : "")
                                .font(.system(size: cellSize * 0.2))
                                .foregroundColor(.spDark.opacity(0.5))
                                .frame(width: cellSize / CGFloat(cols),
                                       height: cellSize / CGFloat(rows))
                        }
                    }
                }
            }
        }
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Board Grid Lines
// ─────────────────────────────────────────────────────────

struct BoardGridLines: View {
    let size: Int
    let cellSize: CGFloat
    let variant: SudokuVariant
    let regions: [Int]?

    var body: some View {
        Canvas { ctx, _ in
            let thin: CGFloat  = 0.5
            let thick: CGFloat = 2.0
            let color = Color.spDark

            for i in 0...size {
                let pos = CGFloat(i) * cellSize
                let isBold: Bool
                switch variant {
                case .mini:    isBold = i % 2 == 0
                case .standard, .killer, .loco: isBold = i % 3 == 0
                case .irregular: isBold = (i == 0 || i == size)
                }
                let lw = isBold ? thick : thin
                let alpha = isBold ? 0.6 : 0.15

                var hPath = Path()
                hPath.move(to:    CGPoint(x: 0,              y: pos))
                hPath.addLine(to: CGPoint(x: CGFloat(size) * cellSize, y: pos))
                ctx.stroke(hPath, with: .color(color.opacity(alpha)), lineWidth: lw)

                var vPath = Path()
                vPath.move(to:    CGPoint(x: pos, y: 0))
                vPath.addLine(to: CGPoint(x: pos, y: CGFloat(size) * cellSize))
                ctx.stroke(vPath, with: .color(color.opacity(alpha)), lineWidth: lw)
            }

            // Irregular: draw thick borders between different regions
            if variant == .irregular, let regs = regions {
                for r in 0..<size {
                    for c in 0..<size {
                        let myReg = regs[r * size + c]
                        // Right border
                        if c + 1 < size && regs[r * size + c + 1] != myReg {
                            var p = Path()
                            p.move(to:    CGPoint(x: CGFloat(c+1)*cellSize, y: CGFloat(r)*cellSize))
                            p.addLine(to: CGPoint(x: CGFloat(c+1)*cellSize, y: CGFloat(r+1)*cellSize))
                            ctx.stroke(p, with: .color(color.opacity(0.7)), lineWidth: thick)
                        }
                        // Bottom border
                        if r + 1 < size && regs[(r+1) * size + c] != myReg {
                            var p = Path()
                            p.move(to:    CGPoint(x: CGFloat(c)*cellSize,   y: CGFloat(r+1)*cellSize))
                            p.addLine(to: CGPoint(x: CGFloat(c+1)*cellSize, y: CGFloat(r+1)*cellSize))
                            ctx.stroke(p, with: .color(color.opacity(0.7)), lineWidth: thick)
                        }
                    }
                }
            }
        }
        .allowsHitTesting(false)
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Action Row
// ─────────────────────────────────────────────────────────

struct GameActionRow: View {
    @ObservedObject var game: GameState

    var body: some View {
        HStack(spacing: 0) {
            ActionButton(icon: "arrow.uturn.backward", label: "Undo", enabled: game.canUndo) {
                game.undo()
            }
            ActionButton(icon: "eraser", label: "Erase", enabled: game.selectedCell != nil) {
                game.erase()
            }
            ActionButton(
                icon: game.inputMode == .notes ? "pencil.circle.fill" : "pencil.circle",
                label: "Notes",
                enabled: true,
                active: game.inputMode == .notes
            ) {
                game.inputMode = game.inputMode == .notes ? .digit : .notes
            }
        }
    }
}

struct ActionButton: View {
    let icon: String
    let label: String
    let enabled: Bool
    var active: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 20))
                Text(label)
                    .font(.spBody(11))
            }
            .foregroundColor(active ? .spDark : (enabled ? .spDark.opacity(0.7) : .spDark.opacity(0.3)))
            .frame(maxWidth: .infinity)
        }
        .disabled(!enabled)
        .buttonStyle(.plain)
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Number Pad
// ─────────────────────────────────────────────────────────

struct NumberPad: View {
    @ObservedObject var game: GameState

    private var numbers: [Int] { Array(1...game.puzzle.gridSize) }

    var body: some View {
        // 5-across for 9-grid (1-5 top, 6-9+erase bottom)
        // 3-across for 6-grid
        let cols = game.puzzle.gridSize == 6 ? 3 : 5

        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: SP.sm), count: cols),
            spacing: SP.sm
        ) {
            ForEach(numbers, id: \.self) { n in
                NumberKey(digit: n, game: game)
            }
        }
    }
}

struct NumberKey: View {
    let digit: Int
    @ObservedObject var game: GameState

    private var isHighlighted: Bool {
        guard let sel = game.selectedCell else { return false }
        return game.grid[sel.row][sel.col] == digit
    }

    var body: some View {
        Button {
            game.input(digit: digit)
        } label: {
            Text("\(digit)")
                .font(.spDisplay(24))
                .foregroundColor(isHighlighted ? .spCream : .spDark)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(isHighlighted ? Color.spDark : Color.spCream)
                .clipShape(RoundedRectangle(cornerRadius: SP.cornerMd, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Completion Overlay
// ─────────────────────────────────────────────────────────

struct CompletionOverlay: View {
    @ObservedObject var game: GameState
    let onDismiss: () -> Void
    @State private var appeared = false

    var body: some View {
        ZStack {
            Color.spDark.opacity(0.5).ignoresSafeArea()

            VStack(spacing: SP.xl) {
                VStack(spacing: SP.sm) {
                    Text("Solved!")
                        .font(.spDisplay(32))
                        .foregroundColor(.spDark)
                    Text(game.puzzle.variant.displayName)
                        .font(.spBody(14))
                        .foregroundColor(.spTextMuted)
                }

                // Stats
                HStack(spacing: SP.xl) {
                    VStack(spacing: 4) {
                        Text(game.timerString)
                            .font(.spDisplay(24))
                            .foregroundColor(.spDark)
                        Text("Time")
                            .font(.spBody(11))
                            .foregroundColor(.spTextMuted)
                    }
                    Rectangle()
                        .fill(Color.spSand)
                        .frame(width: 1, height: 40)
                    VStack(spacing: 4) {
                        Text("\(game.mistakeCount)")
                            .font(.spDisplay(24))
                            .foregroundColor(.spDark)
                        Text("Mistakes")
                            .font(.spBody(11))
                            .foregroundColor(.spTextMuted)
                    }
                }

                // Daily streak (if daily)
                if game.puzzle.isDaily {
                    StreakBadge(count: 0) // Updated from ProgressStore in parent
                }

                // Actions
                VStack(spacing: SP.sm) {
                    Button {
                        // TODO: Share sheet
                    } label: {
                        HStack {
                            Image(systemName: "square.and.arrow.up")
                            Text("Share Result")
                        }
                        .font(.spBody(15))
                        .foregroundColor(.spCream)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.spDark)
                        .clipShape(RoundedRectangle(cornerRadius: SP.cornerMd, style: .continuous))
                    }

                    Button {
                        onDismiss()
                    } label: {
                        Text("Back to Puzzles")
                            .font(.spBody(15))
                            .foregroundColor(.spDark)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Color.spSand)
                            .clipShape(RoundedRectangle(cornerRadius: SP.cornerMd, style: .continuous))
                    }
                }
            }
            .padding(SP.xl)
            .spCard()
            .padding(.horizontal, SP.xl)
            .scaleEffect(appeared ? 1 : 0.9)
            .opacity(appeared ? 1 : 0)
            .onAppear {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                    appeared = true
                }
            }
        }
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Failure Overlay
// ─────────────────────────────────────────────────────────

struct FailureOverlay: View {
    let onDismiss: () -> Void
    @State private var appeared = false

    var body: some View {
        ZStack {
            Color.spDark.opacity(0.5).ignoresSafeArea()

            VStack(spacing: SP.xl) {
                VStack(spacing: SP.sm) {
                    Text("3 Mistakes")
                        .font(.spDisplay(28))
                        .foregroundColor(.spDark)
                    Text("Better luck next time.")
                        .font(.spBody(14))
                        .foregroundColor(.spTextMuted)
                }

                Button { onDismiss() } label: {
                    Text("Back to Puzzles")
                        .font(.spBody(15))
                        .foregroundColor(.spCream)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.spDark)
                        .clipShape(RoundedRectangle(cornerRadius: SP.cornerMd, style: .continuous))
                }
            }
            .padding(SP.xl)
            .spCard()
            .padding(.horizontal, SP.xl)
            .scaleEffect(appeared ? 1 : 0.9)
            .opacity(appeared ? 1 : 0)
            .onAppear {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                    appeared = true
                }
            }
        }
    }
}
