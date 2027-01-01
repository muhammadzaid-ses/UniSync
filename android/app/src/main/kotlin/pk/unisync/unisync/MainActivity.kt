package pk.unisync.unisync

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

class MainActivity : FlutterActivity() {
    private val pickImage = 4304
    private var pending: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pk.unisync/photo")
            .setMethodCallHandler { call, result ->
                when {
                    call.method != "pick" -> result.notImplemented()
                    pending != null -> result.error("busy", "Picker already open", null)
                    else -> {
                        pending = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            type = "image/*"
                            addCategory(Intent.CATEGORY_OPENABLE)
                            putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("image/png", "image/jpeg"))
                        }
                        try {
                            startActivityForResult(intent, pickImage)
                        } catch (_: Exception) {
                            pending = null
                            result.error("picker", "Image picker unavailable", null)
                        }
                    }
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != pickImage) return
        val result = pending ?: return
        pending = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(null)
            return
        }
        Thread {
            try {
                val out = ByteArrayOutputStream()
                requireNotNull(contentResolver.openInputStream(uri)).use { stream ->
                    val buffer = ByteArray(8192)
                    while (true) {
                        val n = stream.read(buffer)
                        if (n == -1) break
                        require(out.size() + n <= 5 * 1024 * 1024)
                        out.write(buffer, 0, n)
                    }
                }
                runOnUiThread { result.success(out.toByteArray()) }
            } catch (_: Exception) {
                runOnUiThread { result.error("image", "Cannot read image", null) }
            }
        }.start()
    }
}
