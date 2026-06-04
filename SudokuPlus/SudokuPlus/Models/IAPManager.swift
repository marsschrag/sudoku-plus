// IAPManager.swift
// Sudoku Plus
//
// Handles in-app purchases for additional puzzle packs.
// Uses StoreKit 2 (iOS 15+).
//
// Setup checklist:
//   1. In App Store Connect, create a non-consumable IAP for each pack.
//      Suggested product ID format: "com.yourname.sudokuplus.pack.standard.02"
//   2. Replace the product ID strings in PackProduct below with your real ones.
//   3. StoreKit works on device; for Simulator use a StoreKit Configuration file
//      (File > New > StoreKit Configuration File in Xcode).

import StoreKit
import Foundation
import Combine

// ─────────────────────────────────────────────────────────
// MARK: - PackProduct
// ─────────────────────────────────────────────────────────

/// Maps a puzzle pack to its App Store Connect product ID.
struct PackProduct {
    let variant: SudokuVariant
    let packNumber: Int
    /// Must match exactly what you created in App Store Connect.
    let productID: String

    var purchaseKey: String { "purchased_\(productID)" }
}

// ── Register your packs here ─────────────────────────────
// Add one entry per purchasable pack. Pack 1 of each variant
// is free (bundled), so start at packNumber: 2.
private let registeredPacks: [PackProduct] = [
    PackProduct(variant: .standard,  packNumber: 2, productID: "com.yourname.sudokuplus.pack.standard.02"),
    PackProduct(variant: .killer,    packNumber: 2, productID: "com.yourname.sudokuplus.pack.killer.02"),
    PackProduct(variant: .butterfly,  packNumber: 2, productID: "com.yourname.sudokuplus.pack.butterfly.02"),
    PackProduct(variant: .mini,      packNumber: 2, productID: "com.yourname.sudokuplus.pack.mini.02"),
    PackProduct(variant: .irregular, packNumber: 2, productID: "com.yourname.sudokuplus.pack.irregular.02"),
    // Add pack 3, 4 etc. as you generate them
]

// ─────────────────────────────────────────────────────────
// MARK: - IAPManager
// ─────────────────────────────────────────────────────────

@MainActor
final class IAPManager: ObservableObject {

    static let shared = IAPManager()

    @Published private(set) var products:  [Product]  = []
    @Published private(set) var purchased: Set<String> = []   // product IDs
    @Published private(set) var isLoading  = false
    @Published private(set) var errorMessage: String?

    private let defaults = UserDefaults.standard
    private var transactionListener: Task<Void, Error>?

    private init() {
        loadLocalPurchases()
        transactionListener = listenForTransactions()
    }

    deinit {
        transactionListener?.cancel()
    }

    // ── Pack product lookup ──────────────────────────────

    func packProduct(variant: SudokuVariant, packNumber: Int) -> PackProduct? {
        registeredPacks.first { $0.variant == variant && $0.packNumber == packNumber }
    }

    func isPurchased(variant: SudokuVariant, packNumber: Int) -> Bool {
        // Pack 1 is always free
        if packNumber == 1 { return true }
        guard let pp = packProduct(variant: variant, packNumber: packNumber) else { return false }
        return purchased.contains(pp.productID)
    }

    // ── Fetch products from App Store ────────────────────

    func fetchProducts() async {
        isLoading = true
        errorMessage = nil

        let ids = Set(registeredPacks.map { $0.productID })
        do {
            products = try await Product.products(for: ids)
        } catch {
            errorMessage = "Couldn't load store: \(error.localizedDescription)"
        }
        isLoading = false
    }

    func product(for packProduct: PackProduct) -> Product? {
        products.first { $0.id == packProduct.productID }
    }

    // ── Purchase ─────────────────────────────────────────

    func purchase(_ packProduct: PackProduct) async -> Bool {
        guard let storeProduct = product(for: packProduct) else {
            errorMessage = "Product not found. Check your App Store Connect setup."
            return false
        }

        isLoading = true
        defer { isLoading = false }

        do {
            let result = try await storeProduct.purchase()
            switch result {
            case .success(let verification):
                let transaction = try checkVerified(verification)
                await unlock(productID: transaction.productID)
                await transaction.finish()
                return true
            case .userCancelled:
                return false
            case .pending:
                // Family sharing / Ask to Buy — handle in transaction listener
                return false
            @unknown default:
                return false
            }
        } catch {
            errorMessage = "Purchase failed: \(error.localizedDescription)"
            return false
        }
    }

    // ── Restore ──────────────────────────────────────────

    func restorePurchases() async {
        isLoading = true
        do {
            try await AppStore.sync()
        } catch {
            errorMessage = "Restore failed: \(error.localizedDescription)"
        }
        isLoading = false
    }

    // ── Transaction listener (runs for lifetime of app) ──

    private func listenForTransactions() -> Task<Void, Error> {
        Task.detached { [weak self] in
            for await result in Transaction.updates {
                guard let self else { return }
                do {
                    let transaction = try await self.checkVerified(result)
                    await self.unlock(productID: transaction.productID)
                    await transaction.finish()
                } catch {
                    // Invalid transaction — ignore
                }
            }
        }
    }

    // ── Helpers ──────────────────────────────────────────

    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified:
            throw StoreError.failedVerification
        case .verified(let payload):
            return payload
        }
    }

    private func unlock(productID: String) async {
        purchased.insert(productID)
        defaults.set(true, forKey: "iap_\(productID)")
    }

    private func loadLocalPurchases() {
        // Re-load any previously unlocked products from UserDefaults.
        // This is a fast local check; StoreKit reconciles on launch.
        for pack in registeredPacks {
            if defaults.bool(forKey: "iap_\(pack.productID)") {
                purchased.insert(pack.productID)
            }
        }
    }

    enum StoreError: Error {
        case failedVerification
    }
}
