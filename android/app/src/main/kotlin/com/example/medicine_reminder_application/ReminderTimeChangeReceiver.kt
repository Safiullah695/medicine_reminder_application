package com.example.medicine_reminder_application

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver

class ReminderTimeChangeReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_TIME_CHANGED &&
            intent.action != Intent.ACTION_TIMEZONE_CHANGED
        ) {
            return
        }

        // Reuse the notification plugin's persisted-alarm restoration logic.
        val rescheduleIntent = Intent().apply {
            action = Intent.ACTION_BOOT_COMPLETED
        }
        ScheduledNotificationBootReceiver().onReceive(context, rescheduleIntent)
    }
}
