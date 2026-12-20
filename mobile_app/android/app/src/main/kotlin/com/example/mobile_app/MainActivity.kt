package com.example.mobile_app

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var wifiCallback: ConnectivityManager.NetworkCallback? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "icas/wifi")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "bindWifi" -> bindWifi(result)
                    "unbindWifi" -> unbindWifi(result)
                    else -> result.notImplemented()
                }
            }
    }

    private fun connectivityManager(): ConnectivityManager {
        return getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
    }

    private fun bindWifi(result: MethodChannel.Result) {
        val manager = connectivityManager()
        clearWifiRequest(manager)
        var completed = false
        val callback = object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) {
                if (completed) return
                completed = true
                val bound = manager.bindProcessToNetwork(network)
                runOnUiThread { result.success(bound) }
            }

            override fun onUnavailable() {
                if (completed) return
                completed = true
                runOnUiThread { result.success(false) }
            }
        }
        wifiCallback = callback
        val request = NetworkRequest.Builder()
            .addTransportType(NetworkCapabilities.TRANSPORT_WIFI)
            .build()
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                manager.requestNetwork(request, callback, 4000)
            } else {
                manager.requestNetwork(request, callback)
            }
        } catch (_: SecurityException) {
            completed = true
            result.success(false)
        }
    }

    private fun unbindWifi(result: MethodChannel.Result) {
        val manager = connectivityManager()
        clearWifiRequest(manager)
        manager.bindProcessToNetwork(null)
        result.success(true)
    }

    private fun clearWifiRequest(manager: ConnectivityManager) {
        wifiCallback?.let { callback ->
            try {
                manager.unregisterNetworkCallback(callback)
            } catch (_: IllegalArgumentException) {
            }
        }
        wifiCallback = null
    }
}
