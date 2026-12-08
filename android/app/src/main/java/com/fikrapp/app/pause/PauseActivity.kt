package com.fikrapp.app.pause

import android.content.Context
import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.OnBackPressedCallback
import androidx.activity.compose.setContent
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.systemBarsPadding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.fikrapp.app.MainActivity
import com.fikrapp.app.data.FikrStore
import com.fikrapp.app.fikr
import com.fikrapp.app.ui.theme.DawnMark
import com.fikrapp.app.ui.theme.FikrColors
import com.fikrapp.app.ui.theme.FikrType
import com.fikrapp.app.ui.theme.PrimaryButton
import com.fikrapp.app.ui.theme.SecondaryTextButton
import com.fikrapp.app.ui.theme.Surface
import androidx.compose.material3.Text

/** The pause screen shown over a chosen app — "Pause before you scroll" or "It's time for Dhuhr". */
class PauseActivity : ComponentActivity() {
    private var appLabel by mutableStateOf("This app")
    private var state by mutableStateOf<PauseEngine.State>(PauseEngine.State.Paused)
    private val store by lazy { FikrStore(this) }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        readIntent(intent)
        onBackPressedDispatcher.addCallback(this, object : OnBackPressedCallback(true) {
            override fun handleOnBackPressed() = goHome()
        })
        setContent { PauseScreen() }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        readIntent(intent)
    }

    override fun onResume() {
        super.onResume()
        isShowing = true
        state = PauseEngine.state(store)
        fikr.model.refreshStreak()
    }

    override fun onPause() {
        super.onPause()
        isShowing = false
    }

    private fun readIntent(intent: Intent) {
        val pkg = intent.getStringExtra(EXTRA_PACKAGE) ?: return
        appLabel = appLabel(pkg)
    }

    @Suppress("DEPRECATION")
    private fun appLabel(pkg: String): String = runCatching {
        packageManager.getApplicationLabel(packageManager.getApplicationInfo(pkg, 0)).toString()
    }.getOrDefault("This app")

    private fun goHome() {
        startActivity(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        finish()
    }

    private fun openReader() {
        startActivity(Intent(this, MainActivity::class.java).putExtra(MainActivity.EXTRA_OPEN_READER, true)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP))
        finish()
    }

    private fun prayed() {
        store.activePrayerWindow()?.let { store.markPrayed(it) }
        fikr.model.applyPause("I've prayed (pause screen)")
        state = PauseEngine.state(store)
        // Not paused any more (e.g. Firm mode, reading done): return to the app.
        if (!state.isPaused) finish()
    }

    @Composable
    private fun PauseScreen() {
        val prayer = state as? PauseEngine.State.Prayer
        // The moment of temptation: show the streak, and whether today is already done.
        val streak = fikr.model.streak
        val title = when {
            prayer != null -> "It's time for ${prayer.salah.title}."
            streak.current == 0 -> "Pause before you scroll."
            streak.isTodayRead -> "Day ${streak.current} ✓ · Pause before you scroll."
            else -> "Day ${streak.current + 1} is waiting."
        }
        val subtitle = when {
            prayer != null -> "$appLabel will still be there after your salah."
            streak.isTodayRead -> "$appLabel will still be there.\nToday's ayah is done. Read another?"
            else -> "$appLabel will still be there.\nToday: ${store.todayReference}"
        }
        Column(
            modifier = Modifier.fillMaxSize().background(FikrColors.midnight).systemBarsPadding().padding(28.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.SpaceBetween,
        ) {
            Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.padding(top = 100.dp)) {
                DawnMark(size = 84.dp, tile = FikrColors.indigo, sun = FikrColors.gold, lines = FikrColors.cream)
                Spacer(Modifier.height(24.dp))
                Text(
                    title,
                    style = FikrType.ui(28, bold = true), color = FikrColors.cream, textAlign = TextAlign.Center,
                )
                Spacer(Modifier.height(14.dp))
                Text(
                    subtitle,
                    style = FikrType.ui(17), color = FikrColors.creamSecondary, textAlign = TextAlign.Center,
                    lineHeight = 26.sp,
                )
            }
            Column(modifier = Modifier.fillMaxWidth()) {
                if (prayer != null) {
                    PrimaryButton("I've prayed", Surface.NIGHT) { prayed() }
                } else {
                    PrimaryButton(if (streak.isTodayRead) "Read another" else "Read today's ayah", Surface.NIGHT) { openReader() }
                }
                SecondaryTextButton("Not now", Surface.NIGHT) { goHome() }
            }
        }
    }

    companion object {
        private const val EXTRA_PACKAGE = "package"
        @Volatile var isShowing = false

        fun show(context: Context, packageName: String) {
            context.startActivity(
                Intent(context, PauseActivity::class.java)
                    .putExtra(EXTRA_PACKAGE, packageName)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_NO_ANIMATION),
            )
        }
    }
}
