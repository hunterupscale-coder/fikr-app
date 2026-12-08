package com.fikrapp.app

import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import com.fikrapp.app.ui.FikrRoot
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

    /** From the pause screen, the widget, or fikr://reader. */
    private fun handle(intent: Intent?) {
        val wantsReader = intent?.getBooleanExtra(EXTRA_OPEN_READER, false) == true || intent?.data?.host == "reader"
        if (wantsReader && fikr.model.isOnboarded) fikr.model.isShowingReader = true
    }

    companion object {
        const val EXTRA_OPEN_READER = "openReader"
    }
}
