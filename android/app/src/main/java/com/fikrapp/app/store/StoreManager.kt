package com.fikrapp.app.store

import android.app.Activity
import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.fikrapp.app.BuildConfig
import com.revenuecat.purchases.CustomerInfo
import com.revenuecat.purchases.Package
import com.revenuecat.purchases.PackageType
import com.revenuecat.purchases.PurchaseParams
import com.revenuecat.purchases.Purchases
import com.revenuecat.purchases.PurchasesConfiguration
import com.revenuecat.purchases.PurchasesTransactionException
import com.revenuecat.purchases.awaitCustomerInfo
import com.revenuecat.purchases.awaitOfferings
import com.revenuecat.purchases.awaitPurchase
import com.revenuecat.purchases.awaitRestore
import com.revenuecat.purchases.interfaces.UpdatedCustomerInfoListener
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.launch

/**
 * Fikr Plus through RevenueCat — same entitlement ("plus") and offering as iOS.
 * Debug builds use the RevenueCat Test Store key; release builds the Google Play key (goog_…).
 * The Quran itself is never behind this.
 */
class StoreManager(context: Context, private val scope: CoroutineScope, private val onPlusChanged: (Boolean) -> Unit) {
    object ProductId {
        const val YEARLY = "fikr.plus.yearly"
        const val MONTHLY = "fikr.plus.monthly"
        const val LIFETIME = "fikr.plus.lifetime"
    }

    /** Plan id → localized price. */
    var prices by mutableStateOf<Map<String, String>>(emptyMap())
        private set
    var hasPlus by mutableStateOf(false)
        private set
    var lastError by mutableStateOf<String?>(null)
    var isPurchasing by mutableStateOf(false)
        private set

    val isConfigured: Boolean = BuildConfig.REVENUECAT_API_KEY.let { it.startsWith("goog_") || it.startsWith("test_") }
    private var packages: Map<String, Package> = emptyMap()

    init {
        if (isConfigured) {
            Purchases.configure(PurchasesConfiguration.Builder(context, BuildConfig.REVENUECAT_API_KEY).build())
            Purchases.sharedInstance.updatedCustomerInfoListener = UpdatedCustomerInfoListener { apply(it) }
            scope.launch { load() }
        }
    }

    suspend fun load() {
        if (!isConfigured) return
        try {
            val available = Purchases.sharedInstance.awaitOfferings().current?.availablePackages.orEmpty()
            packages = available.mapNotNull { pkg -> planId(pkg)?.let { it to pkg } }.toMap()
            prices = packages.mapValues { it.value.product.price.formatted }
            if (available.isEmpty()) lastError = "Plans aren't available right now."
            apply(Purchases.sharedInstance.awaitCustomerInfo())
        } catch (e: Exception) {
            lastError = "Couldn't load plans. Check your connection."
        }
    }

    suspend fun purchase(activity: Activity, planId: String): Boolean {
        val pkg = packages[planId] ?: return false
        lastError = null
        isPurchasing = true
        return try {
            val result = Purchases.sharedInstance.awaitPurchase(PurchaseParams.Builder(activity, pkg).build())
            apply(result.customerInfo)
            hasPlus
        } catch (e: PurchasesTransactionException) {
            if (!e.userCancelled) lastError = "The purchase didn't go through. You haven't been charged."
            false
        } catch (e: Exception) {
            lastError = "The purchase didn't go through. You haven't been charged."
            false
        } finally {
            isPurchasing = false
        }
    }

    suspend fun restore() {
        if (!isConfigured) return
        lastError = null
        try {
            apply(Purchases.sharedInstance.awaitRestore())
            if (!hasPlus) lastError = "No previous Plus purchase found on this account."
        } catch (e: Exception) {
            lastError = "Couldn't restore purchases. Try again in a moment."
        }
    }

    private fun apply(info: CustomerInfo) {
        hasPlus = info.entitlements[ENTITLEMENT]?.isActive == true
        onPlusChanged(hasPlus)
    }

    /** Match by package type, so Test Store products with other ids still map to our plans. */
    private fun planId(pkg: Package): String? = when (pkg.packageType) {
        PackageType.ANNUAL -> ProductId.YEARLY
        PackageType.MONTHLY -> ProductId.MONTHLY
        PackageType.LIFETIME -> ProductId.LIFETIME
        else -> pkg.product.id.takeIf { it in setOf(ProductId.YEARLY, ProductId.MONTHLY, ProductId.LIFETIME) }
    }

    companion object { const val ENTITLEMENT = "plus" }
}
