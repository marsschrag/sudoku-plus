// SudokuPlusApp.swift
// Sudoku Plus
//
// App entry point. Loads puzzle data and injects shared managers
// into the SwiftUI environment.

import SwiftUI

@main
struct SudokuPlusApp: App {

    @StateObject private var puzzleManager  = PuzzleManager.shared
    @StateObject private var progressStore  = ProgressStore.shared
    @StateObject private var iapManager     = IAPManager.shared

    var body: some Scene {
        WindowGroup {
            // Replace with your real root view when you build the UI.
            // ContentView()
            Text("Sudoku Plus — data layer ready ✓")
                .task {
                    // Load puzzles once on launch
                    puzzleManager.load()
                    // Fetch IAP products in background
                    await iapManager.fetchProducts()
                }
                .environmentObject(puzzleManager)
                .environmentObject(progressStore)
                .environmentObject(iapManager)
        }
    }
}
