package com.example.control_pos_mobile

import android.content.ContentUris
import android.content.ContentValues
import android.content.Context
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.media.MediaPlayer
import android.os.Build
import android.os.Environment
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.MediaStore
import android.view.HapticFeedbackConstants
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.sin
import kotlin.math.sqrt

class MainActivity : FlutterActivity() {
    private val channelName = "control_pos/feedback"
    private val sensorChannelName = "control_pos/wake_sensor"
    private var cobroPlayer: MediaPlayer? = null

    private var sensorManager: SensorManager? = null
    private var wakeSensorListener: SensorEventListener? = null
    private var sensoresRegistrados = false

    @Volatile
    private var wakeEvents: EventChannel.EventSink? = null

    @Volatile
    private var escuchaActiva = false

    @Volatile
    private var inicioEscuchaMs = 0L

    @Volatile
    private var ultimaActivacionMs = 0L

    private var ultimaMagnitudAccel: Float? = null
    private var ultimoLuxConocido: Float? = null
    private var luxReferencia: Float? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "beep" -> result.success(reproducirBip())
                    "cobro" -> result.success(reproducirCobro())
                    "vibrate" -> result.success(vibrar())
                    "guardarBackupJson" -> {
                        val json = call.argument<String>("json") ?: ""
                        result.success(guardarBackupEnDescargas(json))
                    }
                    "leerBackupJson" -> result.success(leerBackupDeDescargas())
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, sensorChannelName)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    wakeEvents = events
                    ultimaMagnitudAccel = null
                    luxReferencia = ultimoLuxConocido
                    val ahora = System.currentTimeMillis()
                    inicioEscuchaMs = ahora
                    ultimaActivacionMs = ahora
                    escuchaActiva = true
                    registrarSensoresPersistentes()
                }

                override fun onCancel(arguments: Any?) {
                    escuchaActiva = false
                    wakeEvents = null
                    liberarSensoresPersistentes()
                }
            })
    }

    private fun guardarBackupEnDescargas(json: String): Boolean {
        if (json.isBlank()) return false
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val collection = MediaStore.Downloads.EXTERNAL_CONTENT_URI
                val projection = arrayOf(MediaStore.MediaColumns._ID)
                val selection = "${MediaStore.MediaColumns.DISPLAY_NAME} LIKE ?"
                val selectionArgs = arrayOf("control_pos_backup%.json")
                val sortOrder = "${MediaStore.MediaColumns.DATE_MODIFIED} DESC"

                contentResolver.query(collection, projection, selection, selectionArgs, sortOrder)?.use { cursor ->
                    if (cursor.moveToFirst()) {
                        val id = cursor.getLong(0)
                        val existingUri = ContentUris.withAppendedId(collection, id)
                        try {
                            contentResolver.openOutputStream(existingUri, "wt")?.use { out ->
                                out.write(json.toByteArray(Charsets.UTF_8))
                                out.flush()
                            }
                            return true
                        } catch (_: Exception) {
                        }
                    }
                }

                val values = ContentValues().apply {
                    put(MediaStore.MediaColumns.DISPLAY_NAME, "control_pos_backup.json")
                    put(MediaStore.MediaColumns.MIME_TYPE, "application/json")
                    put(
                        MediaStore.MediaColumns.RELATIVE_PATH,
                        Environment.DIRECTORY_DOWNLOADS + "/ControlPOS"
                    )
                    put(MediaStore.MediaColumns.IS_PENDING, 1)
                }

                val nuevoUri = contentResolver.insert(collection, values) ?: return false
                contentResolver.openOutputStream(nuevoUri)?.use { out ->
                    out.write(json.toByteArray(Charsets.UTF_8))
                    out.flush()
                }
                values.clear()
                values.put(MediaStore.MediaColumns.IS_PENDING, 0)
                contentResolver.update(nuevoUri, values, null, null)
                true
            } else {
                false
            }
        } catch (_: Exception) {
            false
        }
    }

    private fun leerBackupDeDescargas(): String? {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val collection = MediaStore.Downloads.EXTERNAL_CONTENT_URI
                val projection = arrayOf(MediaStore.MediaColumns._ID)
                val selection = "${MediaStore.MediaColumns.DISPLAY_NAME} LIKE ?"
                val selectionArgs = arrayOf("control_pos_backup%.json")
                val sortOrder = "${MediaStore.MediaColumns.DATE_MODIFIED} DESC"

                contentResolver.query(collection, projection, selection, selectionArgs, sortOrder)?.use { cursor ->
                    while (cursor.moveToNext()) {
                        val id = cursor.getLong(0)
                        val uri = ContentUris.withAppendedId(collection, id)
                        try {
                            val contenido = contentResolver.openInputStream(uri)
                                ?.bufferedReader(Charsets.UTF_8)
                                ?.use { it.readText() }
                            if (!contenido.isNullOrBlank()) {
                                return contenido
                            }
                        } catch (_: Exception) {
                        }
                    }
                }
            }
            null
        } catch (_: Exception) {
            null
        }
    }

    private fun registrarSensoresPersistentes() {
        if (sensoresRegistrados) return
        val sm = getSystemService(Context.SENSOR_SERVICE) as? SensorManager ?: return
        sensorManager = sm

        val proximitySensor = sm.getDefaultSensor(Sensor.TYPE_PROXIMITY)
        val accelSensor = sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
        val lightSensor = sm.getDefaultSensor(Sensor.TYPE_LIGHT)

        val listener = object : SensorEventListener {
            override fun onSensorChanged(event: SensorEvent?) {
                if (event == null) return
                val ahora = System.currentTimeMillis()

                if (event.sensor.type == Sensor.TYPE_LIGHT) {
                    val luxActual = event.values.firstOrNull() ?: return
                    ultimoLuxConocido = luxActual
                    if (!escuchaActiva || ahora - inicioEscuchaMs < 250L) return

                    val ref = luxReferencia
                    if (ref == null) {
                        luxReferencia = luxActual
                        return
                    }

                    if (luxActual > ref) {
                        luxReferencia = luxActual
                        return
                    }

                    val caidaRelativa = ref >= 1.0f && luxActual <= ref * 0.85f
                    val caidaAbsoluta = ref >= 8.0f && (ref - luxActual) >= 2.5f

                    if (caidaRelativa || caidaAbsoluta) {
                        luxReferencia = luxActual
                        dispararDespertar("sombra", ahora)
                    }
                    return
                }

                if (!escuchaActiva || ahora - inicioEscuchaMs < 500L) return

                when (event.sensor.type) {
                    Sensor.TYPE_PROXIMITY -> {
                        val distancia = event.values.firstOrNull() ?: return
                        val maxRange = event.sensor.maximumRange
                        val umbralEstricto = if (maxRange > 0f) minOf(1.0f, maxRange * 0.35f) else 1.0f
                        val cercaAhora = distancia <= umbralEstricto
                        if (cercaAhora) {
                            dispararDespertar("proximidad", ahora)
                        }
                    }

                    Sensor.TYPE_ACCELEROMETER -> {
                        if (event.values.size < 3) return
                        val x = event.values[0]
                        val y = event.values[1]
                        val z = event.values[2]
                        val magnitud = sqrt(x * x + y * y + z * z)
                        val previa = ultimaMagnitudAccel
                        ultimaMagnitudAccel = magnitud

                        if (previa != null && abs(magnitud - previa) > 0.45f) {
                            dispararDespertar("movimiento", ahora)
                        }
                    }
                }
            }

            override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
        }

        wakeSensorListener = listener
        registrarConFallback(sm, listener, proximitySensor)
        registrarConFallback(sm, listener, lightSensor)
        registrarConFallback(sm, listener, accelSensor)
        sensoresRegistrados = true
    }

    private fun registrarConFallback(
        sm: SensorManager,
        listener: SensorEventListener,
        sensor: Sensor?
    ) {
        if (sensor == null) return
        sm.registerListener(listener, sensor, SensorManager.SENSOR_DELAY_GAME)
    }

    private fun dispararDespertar(origen: String, ahora: Long) {
        if (!escuchaActiva) return
        if (ahora - ultimaActivacionMs < 400L) return
        val sink = wakeEvents ?: return
        ultimaActivacionMs = ahora
        escuchaActiva = false
        liberarSensoresPersistentes()
        runOnUiThread {
            try {
                sink.success(origen)
            } catch (_: Exception) {
            }
        }
    }

    private fun liberarSensoresPersistentes() {
        val listener = wakeSensorListener
        if (listener != null) {
            sensorManager?.unregisterListener(listener)
        }
        wakeSensorListener = null
        sensoresRegistrados = false
    }

    override fun onResume() {
        super.onResume()
        if (escuchaActiva) {
            registrarSensoresPersistentes()
        }
    }

    override fun onPause() {
        liberarSensoresPersistentes()
        super.onPause()
    }

    override fun onDestroy() {
        escuchaActiva = false
        wakeEvents = null
        liberarSensoresPersistentes()
        try { cobroPlayer?.release() } catch (_: Exception) {}
        cobroPlayer = null
        super.onDestroy()
    }

    private fun reproducirBip(): String {
        return try {
            val am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            val vol = am?.getStreamVolume(AudioManager.STREAM_MUSIC) ?: -1
            if (vol == 0) {
                return "VOLUMEN_MULTIMEDIA_EN_0"
            }

            Thread {
                try {
                    val sampleRate = 44100
                    val durationMs = 140
                    val numSamples = (sampleRate * durationMs) / 1000
                    val samples = ShortArray(numSamples)
                    val freqHz = 2200.0
                    val fadeSamples = (sampleRate * 8) / 1000

                    for (i in 0 until numSamples) {
                        val angle = 2.0 * PI * i * freqHz / sampleRate
                        var env = 1.0
                        if (i < fadeSamples) {
                            env = i.toDouble() / fadeSamples
                        } else if (i > numSamples - fadeSamples) {
                            env = (numSamples - i).toDouble() / fadeSamples
                        }
                        samples[i] = (sin(angle) * Short.MAX_VALUE * 0.95 * env).toInt().toShort()
                    }

                    val bufferSize = samples.size * 2
                    val attrs = AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                    val format = AudioFormat.Builder()
                        .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                        .setSampleRate(sampleRate)
                        .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                        .build()

                    val audioTrack = AudioTrack(
                        attrs,
                        format,
                        bufferSize,
                        AudioTrack.MODE_STATIC,
                        AudioManager.AUDIO_SESSION_ID_GENERATE
                    )

                    audioTrack.setVolume(AudioTrack.getMaxVolume())
                    audioTrack.write(samples, 0, samples.size)
                    audioTrack.play()
                    Thread.sleep((durationMs + 50).toLong())
                    audioTrack.stop()
                    audioTrack.release()
                } catch (_: Exception) {
                }
            }.start()
            "OK"
        } catch (e: Exception) {
            "ERR: ${e.message}"
        }
    }

    private fun reproducirCobro(): String {
        return try {
            val am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            val vol = am?.getStreamVolume(AudioManager.STREAM_MUSIC) ?: -1
            if (vol == 0) {
                return "VOLUMEN_MULTIMEDIA_EN_0"
            }

            runOnUiThread {
                try {
                    cobroPlayer?.let { prev ->
                        try {
                            if (prev.isPlaying) prev.stop()
                        } catch (_: Exception) {
                        }
                        try {
                            prev.release()
                        } catch (_: Exception) {
                        }
                    }
                    cobroPlayer = null

                    val player = MediaPlayer.create(this, R.raw.sonido_cobro) ?: return@runOnUiThread
                    player.setVolume(1.0f, 1.0f)
                    player.setOnCompletionListener { mp ->
                        try {
                            mp.release()
                        } catch (_: Exception) {
                        }
                        if (cobroPlayer === mp) {
                            cobroPlayer = null
                        }
                    }
                    cobroPlayer = player
                    player.start()
                } catch (_: Exception) {
                }
            }
            "OK"
        } catch (e: Exception) {
            "ERR: ${e.message}"
        }
    }
    @Suppress("DEPRECATION")
    private fun vibrar(): String {
        return try {
            val tienePermiso = packageManager.checkPermission(
                android.Manifest.permission.VIBRATE,
                packageName
            ) == PackageManager.PERMISSION_GRANTED

            if (!tienePermiso) {
                return "SIN_PERMISO_VIBRATE"
            }

            val vibrator: Vibrator? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vm = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
                vm?.defaultVibrator
            } else {
                getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
            }

            val tieneMotor = vibrator?.hasVibrator() == true
            val tieneAmp = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                vibrator?.hasAmplitudeControl() == true
            } else {
                false
            }

            if (vibrator != null && tieneMotor) {
                val amplitud = if (tieneAmp) 255 else VibrationEffect.DEFAULT_AMPLITUDE
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    val effect = VibrationEffect.createOneShot(240L, amplitud)
                    val attrs = VibrationAttributes.Builder()
                        .setUsage(VibrationAttributes.USAGE_MEDIA)
                        .build()
                    vibrator.vibrate(effect, attrs)
                } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    vibrator.vibrate(VibrationEffect.createOneShot(240L, amplitud))
                } else {
                    vibrator.vibrate(240L)
                }
            }

            runOnUiThread {
                window?.decorView?.performHapticFeedback(
                    HapticFeedbackConstants.LONG_PRESS,
                    HapticFeedbackConstants.FLAG_IGNORE_GLOBAL_SETTING
                )
            }

            if (!tieneMotor) {
                "SIN_MOTOR_VIBRACION"
            } else {
                "OK"
            }
        } catch (e: Exception) {
            "ERR: ${e.message}"
        }
    }
}
