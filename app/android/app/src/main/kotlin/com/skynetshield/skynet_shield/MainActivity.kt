package com.skynetshield.skynet_shield

import android.app.Activity
import android.content.Intent
import android.net.VpnService
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val VPN_CHANNEL = "com.skynetshield/vpn"
        private const val LOG_CHANNEL = "com.skynetshield/vpn_logs"
        private const val REQ_VPN_CONSENT = 44302
    }

    private var pendingConfigJson: String? = null
    private var pendingStartResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, LOG_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    SkynetLogBus.listener = { line -> events?.success(line) }
                }

                override fun onCancel(arguments: Any?) {
                    SkynetLogBus.listener = null
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, VPN_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "startVpn" -> {
                        val configJson = call.argument<String>("configJson")
                        if (configJson.isNullOrBlank()) {
                            result.error("CONFIG_INVALID", "Missing sing-box configJson", null)
                            return@setMethodCallHandler
                        }
                        val prepareIntent = VpnService.prepare(this)
                        if (prepareIntent != null) {
                            pendingConfigJson = configJson
                            pendingStartResult = result
                            @Suppress("DEPRECATION")
                            startActivityForResult(prepareIntent, REQ_VPN_CONSENT)
                        } else {
                            launchVpnService(configJson)
                            result.success(true)
                        }
                    }
                    "stopVpn" -> {
                        val stopIntent = Intent(this, SkynetVpnService::class.java).apply {
                            action = SkynetVpnService.ACTION_STOP
                        }
                        startService(stopIntent)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun launchVpnService(configJson: String) {
        val intent = Intent(this, SkynetVpnService::class.java).apply {
            action = SkynetVpnService.ACTION_START
            putExtra(SkynetVpnService.EXTRA_CONFIG_JSON, configJson)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startForegroundService(intent)
        } else {
            startService(intent)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_VPN_CONSENT) {
            val res = pendingStartResult
            val cfg = pendingConfigJson
            pendingStartResult = null
            pendingConfigJson = null
            if (resultCode == Activity.RESULT_OK && cfg != null) {
                launchVpnService(cfg)
                res?.success(true)
            } else {
                res?.success(false)
            }
        }
    }
}
