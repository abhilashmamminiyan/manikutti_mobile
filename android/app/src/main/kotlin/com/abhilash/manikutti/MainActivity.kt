package com.abhilash.manikutti

import android.Manifest
import android.content.ClipData
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        private const val SHARE_CHANNEL = "com.abhilash.manikutti/share"
        private const val REMINDER_CHANNEL = "com.abhilash.manikutti/saving365_reminder"
        private const val REQ_POST_NOTIFICATIONS = 36502
        private const val WHATSAPP_PACKAGE = "com.whatsapp"
        private const val WHATSAPP_BUSINESS_PACKAGE = "com.whatsapp.w4b"
    }

    private var pendingPermissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            SHARE_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "shareImage" -> {
                    val path = call.argument<String>("path")
                    val text = call.argument<String>("text")
                    val preferWhatsApp = call.argument<Boolean>("preferWhatsApp") ?: false

                    if (path.isNullOrBlank()) {
                        result.error("INVALID_PATH", "Image path is required.", null)
                        return@setMethodCallHandler
                    }

                    try {
                        val targetUsed = shareImageFile(path, text, preferWhatsApp)
                        result.success(targetUsed)
                    } catch (e: Exception) {
                        result.error("SHARE_FAILED", e.message ?: "Failed to share image.", null)
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            REMINDER_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "requestPermission" -> {
                    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
                        result.success(true)
                        return@setMethodCallHandler
                    }
                    val granted = ContextCompat.checkSelfPermission(
                        this,
                        Manifest.permission.POST_NOTIFICATIONS,
                    ) == PackageManager.PERMISSION_GRANTED
                    if (granted) {
                        result.success(true)
                    } else {
                        pendingPermissionResult = result
                        ActivityCompat.requestPermissions(
                            this,
                            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                            REQ_POST_NOTIFICATIONS,
                        )
                    }
                }
                "scheduleDaily" -> {
                    val hour = call.argument<Int>("hour") ?: 20
                    val minute = call.argument<Int>("minute") ?: 0
                    try {
                        Saving365ReminderReceiver.scheduleDaily(this, hour, minute)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("SCHEDULE_FAILED", e.message, null)
                    }
                }
                "cancel" -> {
                    try {
                        Saving365ReminderReceiver.cancel(this)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("CANCEL_FAILED", e.message, null)
                    }
                }
                "sendTest" -> {
                    val title = call.argument<String>("title") ?: "Saving 365 — Test Reminder"
                    val body = call.argument<String>("body") ?: "Notifications are working! Tap to tick today's box."
                    try {
                        Saving365ReminderReceiver.showReminderNotification(this, title, body)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("TEST_FAILED", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_POST_NOTIFICATIONS) {
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPermissionResult?.success(granted)
            pendingPermissionResult = null
        }
    }

    private fun shareImageFile(
        path: String,
        text: String?,
        preferWhatsApp: Boolean,
    ): String {
        val file = File(path)
        require(file.exists()) { "Receipt image file not found." }

        val uri = FileProvider.getUriForFile(
            this,
            "${applicationContext.packageName}.fileprovider",
            file,
        )

        val baseIntent = Intent(Intent.ACTION_SEND).apply {
            type = "image/png"
            putExtra(Intent.EXTRA_STREAM, uri)
            if (!text.isNullOrBlank()) {
                putExtra(Intent.EXTRA_TEXT, text)
            }
            clipData = ClipData.newRawUri("Manikutti Receipt", uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }

        if (preferWhatsApp) {
            val whatsappPkg = when {
                isPackageInstalled(WHATSAPP_PACKAGE) -> WHATSAPP_PACKAGE
                isPackageInstalled(WHATSAPP_BUSINESS_PACKAGE) -> WHATSAPP_BUSINESS_PACKAGE
                else -> null
            }

            if (whatsappPkg != null) {
                val waIntent = Intent(baseIntent).apply {
                    setPackage(whatsappPkg)
                }
                grantUriPermission(
                    whatsappPkg,
                    uri,
                    Intent.FLAG_GRANT_READ_URI_PERMISSION,
                )
                startActivity(waIntent)
                return whatsappPkg
            }
        }

        val chooser = Intent.createChooser(baseIntent, "Share Manikutti Receipt")
        startActivity(chooser)
        return "chooser"
    }

    private fun isPackageInstalled(packageName: String): Boolean {
        return try {
            packageManager.getPackageInfo(packageName, 0)
            true
        } catch (_: PackageManager.NameNotFoundException) {
            false
        }
    }
}
