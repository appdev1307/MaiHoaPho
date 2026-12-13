//
//  StoreManager.swift
//  MaiHoaPho
//
//  In-app purchase manager (StoreKit 2, iOS 15+).
//  One non-consumable product: "MaiHoaPho Pro".
//
//  - Transactions are verified on device by StoreKit 2 (no server needed).
//  - Pro status is cached in UserDefaults so it is available synchronously
//    at launch (GameTitleList.getFileName() runs before any async work).
//    The cache is refreshed from Transaction.currentEntitlements on every launch
//    and whenever a transaction update arrives (purchase on another device,
//    refund, Ask to Buy approval...).
//

import Foundation
import StoreKit

extension Notification.Name {
    // Posted on the main thread whenever StoreManager.isPro changes
    static let proStatusDidChange = Notification.Name("MaiHoaPho.proStatusDidChange")
}

enum StoreError: LocalizedError {
    case productUnavailable
    case failedVerification

    var errorDescription: String? {
        switch self {
        case .productUnavailable:
            return "Không tải được thông tin gói Pro. Kiểm tra kết nối mạng rồi thử lại."
        case .failedVerification:
            return "Giao dịch không xác minh được. Vui lòng thử lại hoặc liên hệ hỗ trợ."
        }
    }
}

enum PurchaseOutcome {
    case success
    case pending        // Ask to Buy / payment needs approval
    case cancelled
}

final class StoreManager {

    static let shared = StoreManager()

    // Must match the Product ID created in App Store Connect
    // and in the local StoreKit Configuration file (Products.storekit)
    static let proProductID = "com.appdev.MaiHoaPhoBook.pro"

    private static let proCacheKey = "MaiHoaPho.isPro"

    // MARK: - Pro status (safe to read from anywhere, synchronously)
    static var isPro: Bool {
        return UserDefaults.standard.bool(forKey: proCacheKey)
    }

    // MARK: - Product (only touched on the main actor)
    @MainActor private(set) var proProduct: Product?

    private var updatesTask: Task<Void, Never>?

    private init() { }

    // Call once at app launch (AppDelegate)
    func start() {
        guard updatesTask == nil else { return }

        // Listen for transactions that happen outside a purchase() call
        updatesTask = Task.detached(priority: .background) {
            for await result in Transaction.updates {
                if case .verified(let transaction) = result {
                    await transaction.finish()
                }
                await StoreManager.shared.refreshEntitlements()
            }
        }

        Task { @MainActor in
            await self.refreshEntitlements()
            await self.loadProducts()
        }
    }

    // MARK: - Products
    @MainActor
    func loadProducts() async {
        do {
            let products = try await Product.products(for: [StoreManager.proProductID])
            proProduct = products.first
        } catch {
            print("MaiHoaPho - loadProducts failed: \(error.localizedDescription)")
        }
    }

    // MARK: - Entitlements
    @MainActor
    func refreshEntitlements() async {
        var owned = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               transaction.productID == StoreManager.proProductID,
               transaction.revocationDate == nil {
                owned = true
            }
        }
        setPro(owned)
    }

    @MainActor
    private func setPro(_ value: Bool) {
        guard value != StoreManager.isPro else { return }
        UserDefaults.standard.set(value, forKey: StoreManager.proCacheKey)
        NotificationCenter.default.post(name: .proStatusDidChange, object: nil)
    }

    // MARK: - Purchase / Restore
    @MainActor
    func purchasePro() async throws -> PurchaseOutcome {
        if proProduct == nil {
            await loadProducts()
        }
        guard let product = proProduct else {
            throw StoreError.productUnavailable
        }

        let result = try await product.purchase()
        switch result {
        case .success(let verification):
            switch verification {
            case .verified(let transaction):
                await transaction.finish()
                await refreshEntitlements()
                return .success
            case .unverified:
                throw StoreError.failedVerification
            }
        case .pending:
            return .pending
        case .userCancelled:
            return .cancelled
        @unknown default:
            return .cancelled
        }
    }

    // "Khôi phục giao dịch" - required by App Review for non-consumables
    @MainActor
    func restore() async throws {
        try await AppStore.sync()
        await refreshEntitlements()
    }
}
