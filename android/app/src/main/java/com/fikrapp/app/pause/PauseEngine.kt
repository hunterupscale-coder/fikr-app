package com.fikrapp.app.pause

import com.fikrapp.app.data.FikrStore
import com.fikrapp.app.data.GateMode
import com.fikrapp.app.data.Salah
import java.text.DateFormat
import java.util.Date

/**
 * The single rule that decides whether the chosen apps are paused right now — the same rule as iOS.
 * On Android the monitor service asks it every time a chosen app comes to the front, so the state
 * is always computed from facts and can't get stuck.
 */
object PauseEngine {
    sealed class State {
        data class Prayer(val salah: Salah) : State()
        data class Unlocked(val until: Long) : State()
        data object ReadingDone : State()
        data object Paused : State()

        val isPaused: Boolean get() = this is Prayer || this is Paused

        val summary: String
            get() = when (this) {
                is Prayer -> "Paused for ${salah.title}"
                is Unlocked -> "Open until ${DateFormat.getTimeInstance(DateFormat.SHORT).format(Date(until))}"
                ReadingDone -> "Open — today's reading is done (Firm mode)"
                Paused -> "Paused until you read"
            }
    }

    fun state(store: FikrStore, now: Long = System.currentTimeMillis()): State {
        // 1. Prayer time beats everything, including an unlock window.
        store.activePrayerWindow(now)?.let { return State.Prayer(it.salah) }
        // 2. A Gentle-mode unlock or a break.
        if (now < store.unlockUntil) return State.Unlocked(store.unlockUntil)
        // 3. Firm mode: open once today's reading is done.
        if (store.mode == GateMode.FIRM && store.isTodayCompleted) return State.ReadingDone
        // 4. Otherwise, paused.
        return State.Paused
    }
}
