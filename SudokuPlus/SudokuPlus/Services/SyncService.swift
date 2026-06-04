// SyncService.swift
// Sudoku Plus
//
// Syncs completed puzzles and streaks between the local ProgressStore
// and the user's Supabase account.
//
// Strategy:
//   - Local data is always the source of truth while offline.
//   - On sign-in, we push all local records that aren't on the server,
//     then pull any server records that aren't local (merge).
//   - After each puzzle completion, we push that single record immediately.
//   - Streaks are pushed after each daily completion.

import Foundation
import Combine

@MainActor
final class SyncService: ObservableObject {

    static let shared = SyncService()

    @Published private(set) var isSyncing = false
    @Published private(set) var lastSyncDate: Date?
    @Published private(set) var syncError: String?

    private let progress = ProgressStore.shared
    private let auth     = AuthService.shared

    private init() {}

    // ── Full sync (call on sign-in and app foreground) ───

    func syncAll() async {
        guard auth.currentUser != nil else { return }
        isSyncing = true
        syncError = nil
        defer { isSyncing = false }

        do {
            try await pushCompletions()
            try await pullCompletions()
            try await pushStreaks()
            lastSyncDate = Date()
        } catch {
            syncError = "Sync failed: \(error.localizedDescription)"
        }
    }

    // ── Push a single completion immediately after solve ─

    func pushCompletion(_ record: CompletionRecord) async {
        guard auth.currentUser != nil else { return }

        // ── Supabase implementation ──────────────────────
        // let client = makeClient()
        // let row = CompletionRow(
        //     userID:       auth.currentUser!.id,
        //     puzzleID:     record.puzzleID,
        //     variant:      record.variant.rawValue,
        //     difficulty:   record.difficulty.rawValue,
        //     completedAt:  record.completedAt.iso8601,
        //     elapsedSecs:  record.elapsedSeconds,
        //     mistakeCount: record.mistakeCount,
        //     wasDaily:     record.wasDaily
        // )
        // try? await client
        //     .from("completed_puzzles")
        //     .upsert(row, onConflict: "user_id,puzzle_id")
        //     .execute()

        // Stub — no-op until Supabase is wired up
        print("[SyncService] Would push completion: \(record.puzzleID)")
    }

    // ── Private helpers ──────────────────────────────────

    private func pushCompletions() async throws {
        guard let userID = auth.currentUser?.id else { return }

        // ── Supabase implementation ──────────────────────
        // let client = makeClient()
        //
        // // Fetch puzzle IDs already on server
        // let existing: [CompletionRow] = try await client
        //     .from("completed_puzzles")
        //     .select("puzzle_id")
        //     .eq("user_id", value: userID)
        //     .execute()
        //     .value
        // let existingIDs = Set(existing.map { $0.puzzleID })
        //
        // // Push local records the server doesn't have
        // let toUpload = progress.records.filter { !existingIDs.contains($0.puzzleID) }
        // if !toUpload.isEmpty {
        //     let rows = toUpload.map { r in CompletionRow(userID: userID, ...) }
        //     try await client.from("completed_puzzles").insert(rows).execute()
        // }

        print("[SyncService] pushCompletions for \(userID) — stub")
    }

    private func pullCompletions() async throws {
        guard let userID = auth.currentUser?.id else { return }

        // ── Supabase implementation ──────────────────────
        // let client = makeClient()
        // let rows: [CompletionRow] = try await client
        //     .from("completed_puzzles")
        //     .select()
        //     .eq("user_id", value: userID)
        //     .execute()
        //     .value
        //
        // For each row not already in local store, add it:
        // for row in rows where !progress.isCompleted(puzzleID: row.puzzleID) {
        //     progress.recordCompletion(
        //         puzzleID:       row.puzzleID,
        //         variant:        SudokuVariant(rawValue: row.variant) ?? .standard,
        //         difficulty:     Difficulty(rawValue: row.difficulty) ?? .medium,
        //         elapsedSeconds: row.elapsedSecs,
        //         mistakeCount:   row.mistakeCount,
        //         wasDaily:       row.wasDaily
        //     )
        // }

        print("[SyncService] pullCompletions for \(userID) — stub")
    }

    private func pushStreaks() async throws {
        guard let userID = auth.currentUser?.id else { return }

        // Build a JSON blob of all streak data
        var streakBlob: [String: Any] = [:]
        for variant in SudokuVariant.allCases {
            streakBlob[variant.rawValue] = [
                "current": progress.streak(for: variant),
                "longest": progress.longestStreak(for: variant)
            ]
        }

        // ── Supabase implementation ──────────────────────
        // let client = makeClient()
        // try await client
        //     .from("streaks")
        //     .upsert(["user_id": userID, "streak_data": streakBlob, "updated_at": Date().iso8601])
        //     .execute()

        print("[SyncService] pushStreaks for \(userID) — stub")
    }

    // Supabase client factory (uncomment when package added)
    // private func makeClient() -> SupabaseClient {
    //     SupabaseClient(
    //         supabaseURL: URL(string: SupabaseConfig.projectURL)!,
    //         supabaseKey: SupabaseConfig.anonKey
    //     )
    // }
}

// ─────────────────────────────────────────────────────────
// MARK: - Codable row types for Supabase
// ─────────────────────────────────────────────────────────

// Uncomment when Supabase package is added:
//
// private struct CompletionRow: Codable {
//     let userID:       String
//     let puzzleID:     String
//     let variant:      String
//     let difficulty:   String
//     let completedAt:  String
//     let elapsedSecs:  Int
//     let mistakeCount: Int
//     let wasDaily:     Bool
//
//     enum CodingKeys: String, CodingKey {
//         case userID       = "user_id"
//         case puzzleID     = "puzzle_id"
//         case variant, difficulty
//         case completedAt  = "completed_at"
//         case elapsedSecs  = "elapsed_secs"
//         case mistakeCount = "mistake_count"
//         case wasDaily     = "was_daily"
//     }
// }

// private extension Date {
//     var iso8601: String {
//         ISO8601DateFormatter().string(from: self)
//     }
// }
