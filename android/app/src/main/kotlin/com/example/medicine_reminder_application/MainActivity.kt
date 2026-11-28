package com.example.medicine_reminder_application

import android.content.ActivityNotFoundException
import android.content.Intent
import android.media.RingtoneManager
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val ringtonePickerRequestCode = 4107
    private var ringtonePickerResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "medicine_reminder/notification_sound",
        ).setMethodCallHandler { call, result ->
            if (call.method != "pickNotificationSound") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            if (ringtonePickerResult != null) {
                result.error(
                    "RINGTONE_PICKER_BUSY",
                    "A notification sound selection is already in progress.",
                    null,
                )
                return@setMethodCallHandler
            }

            val intent = Intent(RingtoneManager.ACTION_RINGTONE_PICKER).apply {
                putExtra(
                    RingtoneManager.EXTRA_RINGTONE_TYPE,
                    RingtoneManager.TYPE_NOTIFICATION,
                )
                putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, true)
                putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, false)
                putExtra(
                    RingtoneManager.EXTRA_RINGTONE_DEFAULT_URI,
                    RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION),
                )
                call.argument<String>("existingUri")?.let {
                    putExtra(RingtoneManager.EXTRA_RINGTONE_EXISTING_URI, Uri.parse(it))
                }
            }

            ringtonePickerResult = result
            try {
                startActivityForResult(intent, ringtonePickerRequestCode)
            } catch (error: ActivityNotFoundException) {
                ringtonePickerResult = null
                result.error("RINGTONE_PICKER_UNAVAILABLE", error.message, null)
            }
        }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != ringtonePickerRequestCode) return

        val result = ringtonePickerResult ?: return
        ringtonePickerResult = null
        if (resultCode != RESULT_OK) {
            result.success(null)
            return
        }

        val soundUri = data?.getParcelableExtra<Uri>(
            RingtoneManager.EXTRA_RINGTONE_PICKED_URI,
        ) ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
        if (soundUri == null) {
            result.error(
                "RINGTONE_NOT_SELECTED",
                "Android did not return a notification sound.",
                null,
            )
            return
        }

        val soundTitle = RingtoneManager.getRingtone(this, soundUri)
            ?.getTitle(this) ?: "Default notification sound"
        result.success(mapOf("uri" to soundUri.toString(), "title" to soundTitle))
    }
}
