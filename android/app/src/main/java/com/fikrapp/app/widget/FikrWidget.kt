package com.fikrapp.app.widget

import android.content.Context
import android.content.Intent
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.action.clickable
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.GlanceAppWidgetReceiver
import androidx.glance.appwidget.action.actionStartActivity
import androidx.glance.appwidget.provideContent
import androidx.glance.appwidget.updateAll
import androidx.glance.background
import androidx.glance.layout.Column
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.fillMaxWidth
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextAlign
import androidx.glance.text.TextStyle
import androidx.glance.unit.ColorProvider
import com.fikrapp.app.BuildConfig
import com.fikrapp.app.MainActivity
import com.fikrapp.app.data.FikrStore
import com.fikrapp.app.data.WidgetSnapshot

/** Home-screen widget: today's ayah. A Plus feature; without Plus it invites to unlock. */
class FikrWidget : GlanceAppWidget() {
    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val store = FikrStore(context)
        val snapshot = store.widgetSnapshot ?: PLACEHOLDER
        val plus = store.hasPlus || (BuildConfig.DEBUG && store.debugPretendPlus)
        val open = Intent(context, MainActivity::class.java)
            .putExtra(MainActivity.EXTRA_OPEN_READER, true)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        provideContent { Content(snapshot, plus, open) }
    }

    @Composable
    private fun Content(snapshot: WidgetSnapshot, plus: Boolean, open: Intent) {
        val cream = ColorProvider(Color(0xFFEEE7D9))
        val gold = ColorProvider(Color(0xFFC9A85C))
        Column(
            modifier = GlanceModifier.fillMaxSize().background(Color(0xFF0D1424)).padding(14.dp).clickable(actionStartActivity(open)),
        ) {
            if (!plus) {
                Text("Fikr", style = TextStyle(color = gold, fontSize = 13.sp, fontWeight = FontWeight.Bold))
                Spacer(GlanceModifier.height(4.dp))
                Text("Today's ayah on your Home Screen is part of Fikr Plus.", style = TextStyle(color = cream, fontSize = 13.sp))
                return@Column
            }
            Text("TODAY'S AYAH · ${snapshot.reference}", style = TextStyle(color = gold, fontSize = 11.sp, fontWeight = FontWeight.Bold))
            Spacer(GlanceModifier.height(6.dp))
            Text(
                snapshot.arabic, maxLines = 2,
                style = TextStyle(color = cream, fontSize = 17.sp, textAlign = TextAlign.End),
                modifier = GlanceModifier.fillMaxWidth(),
            )
            Spacer(GlanceModifier.height(6.dp))
            Text(snapshot.translation, maxLines = 3, style = TextStyle(color = cream, fontSize = 13.sp))
        }
    }

    companion object {
        private val PLACEHOLDER = WidgetSnapshot(
            "Ar-Ra'd 13:28", "أَلَا بِذِكْرِ ٱللَّهِ تَطْمَئِنُّ ٱلْقُلُوبُ",
            "Verily in the remembrance of Allah do hearts find rest.",
        )

        suspend fun refresh(context: Context) {
            FikrWidget().updateAll(context)
            StreakWidget().updateAll(context)
        }
    }
}

class FikrWidgetReceiver : GlanceAppWidgetReceiver() {
    override val glanceAppWidget: GlanceAppWidget = FikrWidget()
}
