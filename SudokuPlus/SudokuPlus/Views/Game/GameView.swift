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
                               regions: game.puzzle.regions,
                               cages: game.puzzle.cages)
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
                    NoteGrid(candidates: candidates, cellSize: cellSize, digitCount: game.puzzle.digitCount)

                case .empty:
                    EmptyView()
                }

                // Killer cage sum label — persists regardless of cell fill state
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
    let digitCount: Int

    private var cols: Int { 3 }
    private var rows: Int { digitCount == 6 ? 2 : 3 }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<rows, id: \.self) { r in
                HStack(spacing: 0) {
                    ForEach(0..<cols, id: \.self) { c in
                        let num = r * cols + c + 1
                        if num <= digitCount {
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
    var cages: [KillerCage]? = nil

    var body: some View {
        Canvas { ctx, _ in
            let thin: CGFloat  = 0.5
            let thick: CGFloat = 2.0
            let color = Color.spDark
            let boardSize = CGFloat(size) * cellSize

            // Horizontal lines — bold rule based on row grouping
            for i in 0...size {
                let pos = CGFloat(i) * cellSize
                let isBold: Bool
                switch variant {
                case .mini:                          isBold = i % 2 == 0  // 2-row boxes
                case .standard, .killer, .butterfly: isBold = i % 3 == 0
                case .irregular:                     isBold = (i == 0 || i == size)
                }
                var p = Path()
                p.move(to:    CGPoint(x: 0,         y: pos))
                p.addLine(to: CGPoint(x: boardSize, y: pos))
                ctx.stroke(p, with: .color(color.opacity(isBold ? 0.6 : 0.15)),
                           lineWidth: isBold ? thick : thin)
            }

            // Vertical lines — bold rule based on col grouping
            for i in 0...size {
                let pos = CGFloat(i) * cellSize
                let isBold: Bool
                switch variant {
                case .mini:                          isBold = i % 3 == 0  // 3-col boxes
                case .standard, .killer, .butterfly: isBold = i % 3 == 0
                case .irregular:                     isBold = (i == 0 || i == size)
                }
                var p = Path()
                p.move(to:    CGPoint(x: pos, y: 0))
                p.addLine(to: CGPoint(x: pos, y: boardSize))
                ctx.stroke(p, with: .color(color.opacity(isBold ? 0.6 : 0.15)),
                           lineWidth: isBold ? thick : thin)
            }

            // Irregular: thick borders between different regions
            if variant == .irregular, let regs = regions {
                for r in 0..<size {
                    for c in 0..<size {
                        let myReg = regs[r * size + c]
                        if c + 1 < size && regs[r * size + c + 1] != myReg {
                            var p = Path()
                            p.move(to:    CGPoint(x: CGFloat(c+1)*cellSize, y: CGFloat(r)*cellSize))
                            p.addLine(to: CGPoint(x: CGFloat(c+1)*cellSize, y: CGFloat(r+1)*cellSize))
                            ctx.stroke(p, with: .color(color.opacity(0.7)), lineWidth: thick)
                        }
                        if r + 1 < size && regs[(r+1) * size + c] != myReg {
                            var p = Path()
                            p.move(to:    CGPoint(x: CGFloat(c)*cellSize,   y: CGFloat(r+1)*cellSize))
                            p.addLine(to: CGPoint(x: CGFloat(c+1)*cellSize, y: CGFloat(r+1)*cellSize))
                            ctx.stroke(p, with: .color(color.opacity(0.7)), lineWidth: thick)
                        }
                    }
                }
            }

            // Killer: dashed outlines around cage boundaries
            if variant == .killer, let killerCages = cages {
                var cageIdx = Array(repeating: Array(repeating: -1, count: size), count: size)
                for (i, cage) in killerCages.enumerated() {
                    for cell in cage.cells where cell[0] < size && cell[1] < size {
                        cageIdx[cell[0]][cell[1]] = i
                    }
                }

                let dashStyle = StrokeStyle(lineWidth: 1.5, dash: [3, 2])
                let cageColor = color.opacity(0.65)

                // Horizontal cage boundaries
                for r in 0...size {
                    for c in 0..<size {
                        let above = r > 0 ? cageIdx[r-1][c] : -1
                        let below = r < size ? cageIdx[r][c] : -1
                        guard above != below else { continue }
                        var p = Path()
                        p.move(to:    CGPoint(x: CGFloat(c)   * cellSize, y: CGFloat(r) * cellSize))
                        p.addLine(to: CGPoint(x: CGFloat(c+1) * cellSize, y: CGFloat(r) * cellSize))
                        ctx.stroke(p, with: .color(cageColor), style: dashStyle)
                    }
                }

                // Vertical cage boundaries
                for c in 0...size {
                    for r in 0..<size {
                        let left  = c > 0 ? cageIdx[r][c-1] : -1
                        let right = c < size ? cageIdx[r][c] : -1
                        guard left != right else { continue }
                        var p = Path()
                        p.move(to:    CGPoint(x: CGFloat(c) * cellSize, y: CGFloat(r)   * cellSize))
                        p.addLine(to: CGPoint(x: CGFloat(c) * cellSize, y: CGFloat(r+1) * cellSize))
                        ctx.stroke(p, with: .color(cageColor), style: dashStyle)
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

    private var numbers: [Int] { Array(1...game.puzzle.digitCount) }

    var body: some View {
        // 5-across for 9-digit (1-5 top, 6-9+erase bottom)
        // 3-across for 6-digit (mini)
        let cols = game.puzzle.digitCount == 6 ? 3 : 5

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
