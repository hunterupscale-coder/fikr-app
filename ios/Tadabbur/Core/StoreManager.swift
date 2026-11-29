import Foundation
import StoreKit

/// Tadabbur Plus purchases via StoreKit 2. The Quran itself is never behind this.
/// Create these product IDs in App Store Connect (or a local .storekit file for testing).
@MainActor
final class StoreManager: ObservableObject {
    enum ProductID {
        static let yearly = "tadabbur.plus.yearly"
        static let monthly = "tadabbur.plus.monthly"
        static let lifetime = "tadabbur.plus.lifetime"
        static let all = [yearly, monthly, lifetime]
    }

    @Published private(set) var products: [Product] = []
    @Published private(set) var hasPlus = false
    @Published var lastError: String?

    private var updatesTask: Task<Void, Never>?

    init() {
        updatesTask = Task { [weak self] in
            for await update in Transaction.updates {
                if case .verified(let transaction) = update {
                    await transaction.finish()
                    await self?.refreshEntitlements()
                }
            }
        }
        Task { await load() }
    }

    func load() async {
        do {
            let loaded = try await Product.products(for: ProductID.all)
            products = ProductID.all.compactMap { id in loaded.first { $0.id == id } }
        } catch {
            lastError = "Couldn't load plans. Check your connection."
        }
        await refreshEntitlements()
    }

    func product(_ id: String) -> Product? { products.first { $0.id == id } }

    func purchase(_ product: Product) async -> Bool {
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                if case .verified(let transaction) = verification {
                    await transaction.finish()
                    await refreshEntitlements()
                    return true
                }
                return false
            case .userCancelled, .pending:
                return false
            @unknown default:
                return false
            }
        } catch {
            lastError = "The purchase didn't go through. You haven't been charged."
            return false
        }
    }

    func restore() async {
        try? await AppStore.sync()
        await refreshEntitlements()
    }

    func refreshEntitlements() async {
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
