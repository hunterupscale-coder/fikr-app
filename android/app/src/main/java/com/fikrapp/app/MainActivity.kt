package com.fikrapp.app

import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import com.fikrapp.app.ui.FikrRoot
import com.fikrapp.app.ui.Routes
import com.fikrapp.app.ui.theme.FikrTheme

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        handle(intent)
        setContent { FikrTheme { FikrRoot(fikr.model, fikr.storeManager) } }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handle(intent)
    }

    override fun onResume() {
        super.onResume()
        fikr.model.onResume()
    }

    /**
     * From the pause screen, the widget, a reminder, or an app shortcut:
     * fikr://reader, fikr://surah/18, fikr://journal, fikr://challenges.
     */
    private fun handle(intent: Intent?) {
        intent ?: return
        val model = fikr.model
        if (!model.isOnboarded) return
        val surah = intent.getIntExtra(EXTRA_OPEN_SURAH, 0).takeIf { it in 1..114 }
            ?: intent.data?.takeIf { it.host == "surah" }?.lastPathSegment?.toIntOrNull()?.takeIf { it in 1..114 }
        when {
            intent.getBooleanExtra(EXTRA_OPEN_READER, false) || intent.data?.host == "reader" -> model.isShowingReader = true
            surah != null -> { model.isShowingReader = false; model.requestedSurah = surah }
            intent.data?.host == "journal" -> { model.isShowingReader = false; model.requestedRoute = Routes.JOURNAL }
            intent.data?.host == "challenges" -> { model.isShowingReader = false; model.requestedRoute = Routes.CHALLENGES }
        }
    }

    companion object {
        const val EXTRA_OPEN_READER = "openReader"
        const val EXTRA_OPEN_SURAH = "openSurah"
    }
}
