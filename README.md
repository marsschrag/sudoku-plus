# Sudoku Plus — Data Layer

## Files

| File | Purpose |
|------|---------|
| `PuzzleModels.swift` | All `Codable` structs — `Puzzle`, `PuzzlePack`, `KillerCage`, `LocoConstraint`, etc. |
| `PuzzleManager.swift` | Loads `puzzles.json`, vends packs and daily puzzles |
| `ProgressStore.swift` | Persists completions, best times, and daily streaks to `UserDefaults` |
| `GameState.swift` | Live session model — grid, selection, notes, timer, undo, validation |
| `IAPManager.swift` | StoreKit 2 wrapper for purchasing additional puzzle packs |
| `SudokuPlusApp.swift` | App entry point — injects managers into SwiftUI environment |

---

## Setup in Xcode

1. Create a new **iOS App** project in Xcode (SwiftUI, Swift).
2. Drop all `.swift` files into the project navigator.
3. Drag `puzzles.json` (output from the generator) into the project.
   - Check **"Add to target"** in the dialog that appears.
4. Build — the app loads the JSON and all managers are ready.

---

## How the pieces connect

```
puzzles.json  ──▶  PuzzleManager   ──▶  Your SwiftUI views
                        │
                        ▼
                   GameState  ──▶  ProgressStore (saves on completion)
                        │
                        ▼
                   IAPManager  (unlocks additional packs)
```

---

## Usage examples

### Load today's daily puzzle
```swift
@EnvironmentObject var puzzleManager: PuzzleManager

let daily = puzzleManager.dailyPuzzle(for: .killer)
```

### Start a game session
```swift
let game = GameState(puzzle: daily)
// Pass to your game view:
GameView(game: game)
```

### Player taps a cell then a digit
```swift
game.selectCell(row: 2, col: 4)
game.input(digit: 7)
```

### Toggle pencil-mark mode
```swift
game.inputMode = .notes
game.input(digit: 3)   // adds/removes 3 as a candidate in the selected cell
```

### Check if a pack is purchased
```swift
@EnvironmentObject var iap: IAPManager

let unlocked = iap.isPurchased(variant: .standard, packNumber: 2)
```

### Get the player's streak
```swift
@EnvironmentObject var progress: ProgressStore

let streak = progress.streak(for: .killer)  // e.g. 14
```

---

## Daily puzzle system

The daily puzzle index is computed from day-of-year with no server needed:

```swift
// In PuzzleManager:
let dayOfYear = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 1
let index = (dayOfYear - 1) % pool.count
```

Every player on every device gets the same puzzle on the same day.
Once you have 365 puzzles per variant in the JSON the cycle never repeats
within a year.

---

## Adding more packs

1. Run the generator: `python3 generate_puzzles.py --full`
2. The script outputs a new `puzzles.json` with `pack_02`, `pack_03`, etc.
3. Add product IDs to `IAPManager.swift` → `registeredPacks`.
4. Create matching products in **App Store Connect**.
5. Ship an app update — new pack data is bundled, IAP unlocks access.

---

## Next step: UI

When you're ready to build the game UI, you'll need:
- A **home screen** showing variant cards + daily puzzle status
- A **pack selection screen** with locked/unlocked states
- A **game board view** that reads from `GameState`
- A **number pad** that calls `game.input(digit:)`
- A **completion overlay** shown when `game.isComplete == true`

The `GameState` and `PuzzleManager` are fully ready to drive all of those.
