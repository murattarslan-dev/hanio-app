package com.murattarslan.hanio

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "hanio/document_share")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "email" -> result.success(shareEmail(call))
                        "whatsapp" -> result.success(shareWhatsApp(call))
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("share_failed", e.message, null)
                }
            }
    }

    /// PDF'i uygulama onbellegine yazar ve diger uygulamalarin okuyabilecegi
    /// content:// adresini dondurur (res/xml/share_paths.xml).
    private fun pdfUri(call: MethodCall): Uri {
        val bytes = call.argument<ByteArray>("bytes") ?: throw IllegalArgumentException("bytes")
        val name = (call.argument<String>("fileName") ?: "belge.pdf").replace(Regex("[^A-Za-z0-9._-]"), "_")
        val dir = File(cacheDir, "shared").apply { mkdirs() }
        val file = File(dir, name).apply { writeBytes(bytes) }
        return FileProvider.getUriForFile(this, "$packageName.share", file)
    }

    /// E-posta: yalniz e-posta uygulamalari (mailto secicisi); alici, konu,
    /// mesaj ve PDF eki dolu gelir. Kullanici uygulamada "Gonder"e basar.
    private fun shareEmail(call: MethodCall): Boolean {
        val uri = pdfUri(call)
        val send = Intent(Intent.ACTION_SEND).apply {
            type = "application/pdf"
            putExtra(Intent.EXTRA_EMAIL, arrayOf(call.argument<String>("to") ?: ""))
            putExtra(Intent.EXTRA_SUBJECT, call.argument<String>("subject") ?: "")
            putExtra(Intent.EXTRA_TEXT, call.argument<String>("text") ?: "")
            putExtra(Intent.EXTRA_STREAM, uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            selector = Intent(Intent.ACTION_SENDTO, Uri.parse("mailto:"))
        }
        return try {
            startActivity(Intent.createChooser(send, "E-posta ile gönder"))
            true
        } catch (e: ActivityNotFoundException) {
            false
        }
    }

    /// WhatsApp: secilen numaranin sohbeti PDF eki ve mesajla acilir ("jid").
    /// WhatsApp yoksa WhatsApp Business denenir; ikisi de yoksa false.
    private fun shareWhatsApp(call: MethodCall): Boolean {
        val uri = pdfUri(call)
        val phone = (call.argument<String>("phone") ?: "").filter { it.isDigit() }
        for (pkg in listOf("com.whatsapp", "com.whatsapp.w4b")) {
            val send = Intent(Intent.ACTION_SEND).apply {
                type = "application/pdf"
                setPackage(pkg)
                putExtra(Intent.EXTRA_STREAM, uri)
                putExtra(Intent.EXTRA_TEXT, call.argument<String>("text") ?: "")
                if (phone.isNotEmpty()) putExtra("jid", "$phone@s.whatsapp.net")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            try {
                startActivity(send)
                return true
            } catch (e: ActivityNotFoundException) {
                // siradaki paketi dene
            }
        }
        return false
    }
}
