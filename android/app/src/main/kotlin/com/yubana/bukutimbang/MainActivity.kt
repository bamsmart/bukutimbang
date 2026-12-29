package com.yubana.bukutimbang

import android.app.Activity
import android.content.Intent
import android.provider.ContactsContract
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CONTACT_PICKER_CHANNEL = "com.yubana.bukutimbang/contact_picker"
        private const val REQUEST_PICK_SINGLE_CONTACT = 5002
    }

    private var pendingContactResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CONTACT_PICKER_CHANNEL,
        ).setMethodCallHandler { call, result ->
            if (call.method == "pickSingleContact") {
                if (pendingContactResult != null) {
                    result.error("ALREADY_ACTIVE", "Contact picker is already open", null)
                    return@setMethodCallHandler
                }
                pendingContactResult = result
                val intent = Intent(
                    Intent.ACTION_PICK,
                    ContactsContract.CommonDataKinds.Phone.CONTENT_URI,
                )
                @Suppress("DEPRECATION")
                startActivityForResult(intent, REQUEST_PICK_SINGLE_CONTACT)
            } else {
                result.notImplemented()
            }
        }
    }

    @Deprecated("Uses Activity result for zero-permission single contact URI pick")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST_PICK_SINGLE_CONTACT) return

        val callback = pendingContactResult
        pendingContactResult = null
        if (callback == null) return

        if (resultCode != Activity.RESULT_OK || data?.data == null) {
            callback.success(null)
            return
        }

        val contactUri = data.data!!
        val projection = arrayOf(
            ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME,
            ContactsContract.CommonDataKinds.Phone.NUMBER,
        )
        try {
            contentResolver.query(contactUri, projection, null, null, null)?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val nameIndex = cursor.getColumnIndex(
                        ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME,
                    )
                    val numberIndex = cursor.getColumnIndex(
                        ContactsContract.CommonDataKinds.Phone.NUMBER,
                    )
                    val name = if (nameIndex >= 0) cursor.getString(nameIndex) else ""
                    val number = if (numberIndex >= 0) cursor.getString(numberIndex) else null
                    callback.success(
                        mapOf(
                            "name" to (name ?: ""),
                            "phoneNumber" to number,
                        ),
                    )
                } else {
                    callback.success(null)
                }
            } ?: callback.success(null)
        } catch (e: SecurityException) {
            callback.error("SECURITY_ERROR", e.message, null)
        }
    }
}
