package de.bavartec.stc

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.net.wifi.WifiNetworkSpecifier
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PatternMatcher

/** The open network "STC-Setup-XXYY" that the controller offers during setup. */
class SetupNetwork(context: Context) {
    private companion object {
        const val PREFIX = "STC-Setup-"
        const val TIMEOUT_MS = 60_000
    }

    private val manager = context.getSystemService(ConnectivityManager::class.java)
    private var callback: ConnectivityManager.NetworkCallback? = null

    /** Shows the system's dialog. [done] gets null, "unavailable" or "failed", once. */
    fun join(done: (String?) -> Unit) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            done("unavailable")
            return
        }

        val specifier = WifiNetworkSpecifier.Builder()
            .setSsidPattern(PatternMatcher(PREFIX, PatternMatcher.PATTERN_PREFIX))
            .build()

        request(wifi().setNetworkSpecifier(specifier).build(), done)
    }

    /**
     * Uses whatever Wi-Fi the phone is connected to, also if it has no internet:
     * Android would send everything over mobile data then.
     */
    fun useWifi() = request(wifi().build()) {}

    /** The phone returns to the user's own network. */
    fun leave() {
        callback?.let(manager::unregisterNetworkCallback)
        callback = null
        manager.bindProcessToNetwork(null)
    }

    private fun wifi() = NetworkRequest.Builder()
        .addTransportType(NetworkCapabilities.TRANSPORT_WIFI)
        .removeCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)

    private fun request(request: NetworkRequest, done: (String?) -> Unit) {
        leave()

        val callback = object : ConnectivityManager.NetworkCallback() {
            private var answered = false

            private fun answer(error: String?) {
                if (!answered) {
                    answered = true
                    done(error)
                }
            }

            override fun onAvailable(network: Network) {
                manager.bindProcessToNetwork(network)
                answer(null)
            }

            override fun onLost(network: Network) {
                manager.bindProcessToNetwork(null)
            }

            // timeout, or the user cancelled; Android has ended the request by itself
            override fun onUnavailable() {
                if (this@SetupNetwork.callback === this) {
                    this@SetupNetwork.callback = null
                }

                answer("failed")
            }
        }

        this.callback = callback
        manager.requestNetwork(request, callback, Handler(Looper.getMainLooper()), TIMEOUT_MS)
    }
}
