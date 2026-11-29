import Foundation
import StoreKit
import RevenueCat

/// A purchasable Plus plan, independent of the store backend.
struct PlusPlan: Identifiable, Equatable {
    let id: String
    let displayPrice: String
}

/// Fikr Plus purchases through RevenueCat. The Quran itself is never behind this.
///
/// RevenueCat setup (see ios/README.md › Purchases):
/// - Entitlement `plus`, current offering with packages for the three product IDs below.
/// - Public Apple SDK key (starts with `appl_`) in the `REVENUECAT_API_KEY` build setting.
/// Without a key the app falls back to StoreKit 2 directly, so development keeps working.
@MainActor
final class StoreManager: ObservableObject {
    enum ProductID {
        static let yearly = "fikr.plus.yearly"
        static let monthly = "fikr.plus.monthly"
        static let lifetime = "fikr.plus.lifetime"
        static let all = [yearly, monthly, lifetime]
    }

    static let entitlementID = "plus"

    @Published private(set) var plans: [String: PlusPlan] = [:]
    @Published private(set) var hasPlus = false
    @Published var lastError: String?

    let usesRevenueCat: Bool
    private var packages: [String: Package] = [:]
    private var storeKitProducts: [String: Product] = [:]

    init() {
        let key = (Bundle.main.object(forInfoDictionaryKey: "RevenueCatAPIKey") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        usesRevenueCat = key.hasPrefix("appl_")

        if usesRevenueCat {
            Purchases.logLevel = .warn
            Purchases.configure(withAPIKey: key)
            Task { [weak self] in
                for await info in Purchases.shared.customerInfoStream {
                    self?.apply(info)
                }
            }
        } else {
            Task { [weak self] in
                for await update in Transaction.updates {
                    if case .verified(let transaction) = update {
                        await transaction.finish()
                        await self?.refreshStoreKitEntitlements()
                    }
                }
            }
        }
        Task { await load() }
    }

    func plan(_ id: String) -> PlusPlan? { plans[id] }

    // MARK: Loading

    func load() async {
        if usesRevenueCat {
            do {
                let offerings = try await Purchases.shared.offerings()
                let available = offerings.current?.availablePackages ?? []
                var byProduct: [String: Package] = [:]
                for package in available { byProduct[package.storeProduct.productIdentifier] = package }
                packages = byProduct
                plans = byProduct.mapValues { PlusPlan(id: $0.storeProduct.productIdentifier, displayPrice: $0.localizedPriceString) }
                if available.isEmpty { lastError = "Plans aren't available right now." }
                apply(try await Purchases.shared.customerInfo())
            } catch {
                lastError = "Couldn't load plans. Check your connection."
            }
        } else {
            do {
                let loaded = try await Product.products(for: ProductID.all)
                storeKitProducts = Dictionary(uniqueKeysWithValues: loaded.map { ($0.id, $0) })
                plans = storeKitProducts.mapValues { PlusPlan(id: $0.id, displayPrice: $0.displayPrice) }
            } catch {
                lastError = "Couldn't load plans. Check your connection."
            }
            await refreshStoreKitEntitlements()
        }
    }

    // MARK: Purchasing

    /// Returns true when Plus is active afterwards.
    func purchase(_ id: String) async -> Bool {
        lastError = nil
        if usesRevenueCat {
            guard let package = packages[id] else { return false }
            do {
                let result = try await Purchases.shared.purchase(package: package)
                if result.userCancelled { return false }
                apply(result.customerInfo)
                return hasPlus
            } catch {
                lastError = "The purchase didn't go through. You haven't been charged."
                return false
            }
        }

        guard let product = storeKitProducts[id] else { return false }
        do {
            let result = try await product.purchase()
            if case .success(.verified(let transaction)) = result {
                await transaction.finish()
                await refreshStoreKitEntitlements()
            }
            return hasPlus
        } catch {
            lastError = "The purchase didn't go through. You haven't been charged."
            return false
        }
    }

    func restore() async {
        lastError = nil
        if usesRevenueCat {
            do {
                apply(try await Purchases.shared.restorePurchases())
            } catch {
                lastError = "Couldn't restore purchases. Try again in a moment."
            }
        } else {
            try? await AppStore.sync()
            await refreshStoreKitEntitlements()
        }
        if !hasPlus && lastError == nil { lastError = "No previous Plus purchase found on this Apple ID." }
    }

    // MARK: Entitlements

    private func apply(_ info: CustomerInfo) {
        hasPlus = info.entitlements[Self.entitlementID]?.isActive == true
    }

    private func refreshStoreKitEntitlements() async {
        var active = false
        for await entitlement in Transaction.currentEntitlements {
            if case .verified(let transaction) = entitlement,
               ProductID.all.contains(transaction.productID),
               transaction.revocationDate == nil {
                active = true
            }
        }
        hasPlus = active
    }
}
