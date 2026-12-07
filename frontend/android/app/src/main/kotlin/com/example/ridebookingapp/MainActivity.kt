package com.example.ridebookingapp

import android.Manifest
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val locationChannel = "ridebooking/location"
    private val locationPermissionRequest = 1703
    private val handler = Handler(Looper.getMainLooper())
    private var pendingLocationResult: MethodChannel.Result? = null
    private var locationManager: LocationManager? = null
    private var locationListener: LocationListener? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, locationChannel)
            .setMethodCallHandler { call, result ->
                if (call.method == "currentLocation") {
                    requestCurrentLocation(result)
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun requestCurrentLocation(result: MethodChannel.Result) {
        if (pendingLocationResult != null) {
            result.error("LOCATION_BUSY", "A location request is already in progress.", null)
            return
        }
        pendingLocationResult = result
        val hasLocationPermission =
            ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION) ==
                PackageManager.PERMISSION_GRANTED ||
                ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_COARSE_LOCATION) ==
                PackageManager.PERMISSION_GRANTED
        if (hasLocationPermission) {
            findCurrentLocation()
        } else {
            ActivityCompat.requestPermissions(
                this,
                arrayOf(
                    Manifest.permission.ACCESS_FINE_LOCATION,
                    Manifest.permission.ACCESS_COARSE_LOCATION,
                ),
                locationPermissionRequest,
            )
        }
    }

    @Suppress("MissingPermission")
    private fun findCurrentLocation() {
        val manager = getSystemService(LOCATION_SERVICE) as LocationManager
        locationManager = manager
        val hasFinePermission =
            ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION) ==
                PackageManager.PERMISSION_GRANTED
        val enabledProviders = manager.getProviders(true).let { providers ->
            if (hasFinePermission) providers else providers.filter { it == LocationManager.NETWORK_PROVIDER }
        }
        val lastKnown = try {
            enabledProviders
                .mapNotNull { provider -> manager.getLastKnownLocation(provider) }
                .maxByOrNull { location -> location.time }
        } catch (error: SecurityException) {
            pendingLocationResult?.error("LOCATION_PERMISSION", error.message, null)
            clearLocationRequest()
            return
        }
        if (lastKnown != null && System.currentTimeMillis() - lastKnown.time < 10_000) {
            completeLocation(lastKnown)
            return
        }

        val listener = object : LocationListener {
            override fun onLocationChanged(location: Location) {
                completeLocation(location)
            }
        }
        locationListener = listener
        try {
            enabledProviders.forEach { provider ->
                manager.requestLocationUpdates(provider, 1000L, 0f, listener, Looper.getMainLooper())
            }
            handler.postDelayed({
                pendingLocationResult?.error(
                    "LOCATION_TIMEOUT",
                    "Could not determine location. Check that location services are enabled.",
                    null,
                )
                clearLocationRequest()
            }, 15000L)
        } catch (error: SecurityException) {
            pendingLocationResult?.error("LOCATION_PERMISSION", error.message, null)
            clearLocationRequest()
        }
    }

    private fun completeLocation(location: Location) {
        pendingLocationResult?.success(
            mapOf("latitude" to location.latitude, "longitude" to location.longitude),
        )
        clearLocationRequest()
    }

    private fun clearLocationRequest() {
        handler.removeCallbacksAndMessages(null)
        val manager = locationManager
        val listener = locationListener
        if (manager != null && listener != null) {
            manager.removeUpdates(listener)
        }
        locationListener = null
        locationManager = null
        pendingLocationResult = null
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != locationPermissionRequest) return
        if (grantResults.any { it == PackageManager.PERMISSION_GRANTED }) {
            findCurrentLocation()
        } else {
            pendingLocationResult?.error(
                "LOCATION_PERMISSION",
                "Location permission was denied.",
                null,
            )
            clearLocationRequest()
        }
    }
}
