package com.example.quran_app

import android.content.Context
import android.hardware.GeomagneticField
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.view.Surface
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel

class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "quran_app/true_heading")
            .setStreamHandler(HeadingStream())
    }

    private inner class HeadingStream : EventChannel.StreamHandler, SensorEventListener {
        private val sensors = getSystemService(Context.SENSOR_SERVICE) as SensorManager
        private val rotationMatrix = FloatArray(9)
        private val screenMatrix = FloatArray(9)
        private val orientation = FloatArray(3)
        private var sink: EventChannel.EventSink? = null
        private var declination = 0.0

        override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
            val coordinates = arguments as? Map<*, *>
            val latitude = coordinates?.get("latitude") as? Double
            val longitude = coordinates?.get("longitude") as? Double
            val sensor = sensors.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
            if (latitude == null || longitude == null || sensor == null) {
                events.success(null)
                return
            }
            declination = GeomagneticField(
                latitude.toFloat(), longitude.toFloat(), 0f, System.currentTimeMillis()
            ).declination.toDouble()
            sink = events
            if (!sensors.registerListener(this, sensor, SensorManager.SENSOR_DELAY_UI)) {
                events.success(null)
                sink = null
            }
        }

        override fun onCancel(arguments: Any?) {
            sensors.unregisterListener(this)
            sink = null
        }

        @Suppress("DEPRECATION")
        override fun onSensorChanged(event: SensorEvent) {
            if (event.accuracy == SensorManager.SENSOR_STATUS_UNRELIABLE) {
                sink?.success(null)
                return
            }
            SensorManager.getRotationMatrixFromVector(rotationMatrix, event.values)
            val (x, y) = when (windowManager.defaultDisplay.rotation) {
                Surface.ROTATION_90 -> SensorManager.AXIS_Y to SensorManager.AXIS_MINUS_X
                Surface.ROTATION_180 -> SensorManager.AXIS_MINUS_X to SensorManager.AXIS_MINUS_Y
                Surface.ROTATION_270 -> SensorManager.AXIS_MINUS_Y to SensorManager.AXIS_X
                else -> SensorManager.AXIS_X to SensorManager.AXIS_Y
            }
            SensorManager.remapCoordinateSystem(rotationMatrix, x, y, screenMatrix)
            SensorManager.getOrientation(screenMatrix, orientation)
            val trueHeading = (Math.toDegrees(orientation[0].toDouble()) + declination + 360) % 360
            sink?.success(trueHeading)
        }

        override fun onAccuracyChanged(sensor: Sensor, accuracy: Int) {}
    }
}
