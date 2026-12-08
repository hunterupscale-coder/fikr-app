package com.fikrapp.app.ui

import android.app.Activity
import android.content.Context
import android.content.ContextWrapper
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.navigation.NavType
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.rememberNavController
import androidx.navigation.navArgument
import com.fikrapp.app.FikrModel
import com.fikrapp.app.store.StoreManager
import com.fikrapp.app.ui.screens.AppPickerScreen
import com.fikrapp.app.ui.screens.DiagnosticsScreen
import com.fikrapp.app.ui.screens.HomeScreen
import com.fikrapp.app.ui.screens.OnboardingFlow
import com.fikrapp.app.ui.screens.PaywallScreen
import com.fikrapp.app.ui.screens.PrayerSettingsScreen
import com.fikrapp.app.ui.screens.RamadanSettingsScreen
import com.fikrapp.app.ui.screens.ReaderContext
import com.fikrapp.app.ui.screens.ReaderScreen
import com.fikrapp.app.ui.screens.SettingsScreen
import com.fikrapp.app.ui.screens.SurahListScreen
import com.fikrapp.app.ui.screens.SurahReaderScreen

object Routes {
    const val HOME = "home"
    const val QURAN = "quran"
    const val SURAH = "surah/{number}"
    const val SETTINGS = "settings"
    const val PRAYER = "prayer"
    const val RAMADAN = "ramadan"
    const val DIAGNOSTICS = "diagnostics"
    const val APPS = "apps"
    const val PAYWALL = "paywall"
    fun surah(number: Int) = "surah/$number"
}

@Composable
fun FikrRoot(model: FikrModel, store: StoreManager) {
    if (!model.isOnboarded) {
        OnboardingFlow(model, store)
        return
    }

    val nav = rememberNavController()
    Box(Modifier.fillMaxSize()) {
        NavHost(nav, startDestination = Routes.HOME) {
            composable(Routes.HOME) { HomeScreen(model, nav) }
            composable(Routes.QURAN) { SurahListScreen(model, nav) }
            composable(Routes.SURAH, arguments = listOf(navArgument("number") { type = NavType.IntType })) { entry ->
                SurahReaderScreen(model, nav, entry.arguments?.getInt("number") ?: 1)
            }
            composable(Routes.SETTINGS) { SettingsScreen(model, store, nav) }
            composable(Routes.PRAYER) { PrayerSettingsScreen(model, nav) }
            composable(Routes.RAMADAN) { RamadanSettingsScreen(model, nav) }
            composable(Routes.DIAGNOSTICS) { DiagnosticsScreen(model, nav) }
            composable(Routes.APPS) { AppPickerScreen(model) { nav.popBackStack() } }
            composable(Routes.PAYWALL) { PaywallScreen(store, onDone = { nav.popBackStack() }) }
        }

        // The pause-time reader covers everything (like the iOS full-screen cover).
        if (model.isShowingReader) {
            BackHandler { model.isShowingReader = false }
            ReaderScreen(
                model = model,
                portion = model.todayPortion,
                context = ReaderContext.GATE,
                onFinish = { model.finishReading(it) },
                onClose = { model.isShowingReader = false },
                onShowPaywall = { model.isShowingReader = false; nav.navigate(Routes.PAYWALL) },
            )
        }
    }
}

fun Context.findActivity(): Activity? {
    var current: Context? = this
    while (current is ContextWrapper) {
        if (current is Activity) return current
        current = current.baseContext
    }
    return null
}
