package com.abhilash.manikutti

import android.content.ClipData
import android.content.Intent
import android.content.pm.PackageManager
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        private const val SHARE_CHANNEL = "com.abhilash.manikutti/share"
        private const val WHATSAPP_PACKAGE = "com.whatsapp"
        private const val WHATSAPP_BUSINESS_PACKAGE = "com.whatsapp.w4b"
    }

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
