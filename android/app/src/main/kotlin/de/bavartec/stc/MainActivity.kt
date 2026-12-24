package de.bavartec.stc

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var setupNetwork: SetupNetwork? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val network = SetupNetwork(applicationContext)
        setupNetwork = network

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "bavartec").setMethodCallHandler { call, result ->
            when (call.method) {
                "joinSetup" -> network.join { error ->
                    if (error == null) result.success(null) else result.error(error, null, null)
                }

                "useWifi" -> {
                    network.useWifi()
                    result.success(null)
                }

                "leaveSetup" -> {
                    network.leave()
                    result.success(null)
                }

                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        setupNetwork?.leave()
        super.onDestroy()
    }
}
