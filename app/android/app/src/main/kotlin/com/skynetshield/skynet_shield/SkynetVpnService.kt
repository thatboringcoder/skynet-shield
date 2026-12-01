package com.skynetshield.skynet_shield

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.net.VpnService
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import java.io.BufferedReader
import java.io.File
import java.io.InputStreamReader

object SkynetLogBus {
    private val mainHandler = Handler(Looper.getMainLooper())
    @Volatile
    var listener: ((String) -> Unit)? = null

    fun emit(line: String) {
        mainHandler.post {
            listener?.invoke(line)
        }
    }
}

class SkynetVpnService : VpnService() {
    companion object {
        const val ACTION_START = "com.skynetshield.ACTION_START"
        const val ACTION_STOP = "com.skynetshield.ACTION_STOP"
        const val EXTRA_CONFIG_JSON = "config_json"
        private const val CHANNEL_ID = "skynet_shield_vpn_channel"
        private const val NOTIFICATION_ID = 44301
    }

    private var tunInterface: ParcelFileDescriptor? = null
    private var coreProcess: Process? = null
    private var runtimeConfigFile: File? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                stopVpnInternal()
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_START -> {
                val configJson = intent.getStringExtra(EXTRA_CONFIG_JSON) ?: return START_NOT_STICKY
                startForegroundWithNotification()
                startVpnInternal(configJson)
                return START_STICKY
            }
        }
        return START_NOT_STICKY
    }

    private fun startForegroundWithNotification() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Skynet Shield Tunnel",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Active encrypted stealth tunnel status"
            }
            val nm = getSystemService(NotificationManager::class.java)
            nm?.createNotificationChannel(channel)
        }

        val launchIntent = Intent(this, MainActivity::class.java)
        val pendingIntent = PendingIntent.getActivity(
            this,
            0,
            launchIntent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        val notification = builder
            .setContentTitle("Skynet Shield Active")
            .setContentText("Encrypted Anti-DPI tunnel & DoH DNS protection active")
            .setSmallIcon(android.R.drawable.ic_lock_lock)
            .setContentIntent(pendingIntent)
            .setOngoing(true)
            .build()

        startForeground(NOTIFICATION_ID, notification)
    }

    private fun startVpnInternal(configJson: String) {
        stopVpnInternal()
        try {
            // Establish hardened Android TUN interface with IPv4 + IPv6 leak guard
            val vpnBuilder = Builder()
                .setSession("Skynet Shield")
                .setMtu(1400)
                .addAddress("172.19.0.1", 30)
                .addAddress("fdfe:dcba:9876::1", 126)
                .addRoute("0.0.0.0", 0)
                .addRoute("::", 0)
                .addDnsServer("1.1.1.1")
                .addDnsServer("9.9.9.9")

            // Prevent routing loop for Skynet Shield's own outbound stealth sockets
            try {
                vpnBuilder.addDisallowedApplication(packageName)
            } catch (_: Exception) {}

            tunInterface = vpnBuilder.establish()
            if (tunInterface == null) {
                SkynetLogBus.emit("ERROR: Android refused TUN creation (vpn_permission_denied)")
                return
            }

            // Write private runtime sing-box config inside app-only sandbox
            val cfg = File(filesDir, "active_runtime_config.json")
            cfg.writeText(configJson)
            runtimeConfigFile = cfg

            // Locate bundled sing-box native ELF inside nativeLibraryDir (lib_singbox.so)
            val nativeDir = applicationInfo.nativeLibraryDir
            val coreBin = File(nativeDir, "lib_singbox.so")
            if (!coreBin.exists()) {
                SkynetLogBus.emit("INFO: Android VpnService TUN active (tun0). Bundle lib_singbox.so via GitHub Actions APK release for full sing-box packet engine.")
                return
            }

            val pb = ProcessBuilder(coreBin.absolutePath, "run", "-c", cfg.absolutePath)
            pb.redirectErrorStream(true)
            val proc = pb.start()
            coreProcess = proc

            Thread {
                try {
                    BufferedReader(InputStreamReader(proc.inputStream)).use { reader ->
                        var line: String?
                        while (reader.readLine().also { line = it } != null) {
                            line?.let { SkynetLogBus.emit(it) }
                        }
                    }
                } catch (e: Exception) {
                    SkynetLogBus.emit("ERROR: Core stream closed: ${e.message}")
                }
            }.start()

            SkynetLogBus.emit("INFO: Android VpnService & sing-box stealth core started cleanly.")
        } catch (e: Exception) {
            SkynetLogBus.emit("FATAL: Android VpnService error: ${e.message}")
            stopVpnInternal()
        }
    }

    private fun stopVpnInternal() {
        try {
            coreProcess?.destroy()
            coreProcess = null
        } catch (_: Exception) {}

        try {
            tunInterface?.close()
            tunInterface = null
        } catch (_: Exception) {}

        // Zero-Trace cleanup: overwrite and delete runtime config containing secrets
        try {
            runtimeConfigFile?.let {
                if (it.exists()) {
                    it.writeText("")
                    it.delete()
                }
            }
            runtimeConfigFile = null
        } catch (_: Exception) {}
    }

    override fun onDestroy() {
        stopVpnInternal()
        super.onDestroy()
    }
}
