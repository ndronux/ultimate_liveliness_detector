package com.liveness_detection

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.util.Size
import android.view.View
import androidx.annotation.NonNull
import androidx.camera.core.*
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.lifecycle.LifecycleOwner
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.face.FaceDetection
import com.google.mlkit.vision.face.FaceDetectorOptions
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

class LivenessDetectionPlugin : FlutterPlugin, MethodCallHandler, ActivityAware {
    private lateinit var methodChannel: MethodChannel
    private lateinit var eventChannel: EventChannel
    private lateinit var context: Context
    private var activity: Activity? = null
    private var eventSink: EventChannel.EventSink? = null
    private lateinit var cameraExecutor: ExecutorService
    private var cameraProvider: ProcessCameraProvider? = null
    private var camera: Camera? = null
    private var imageCapture: ImageCapture? = null

    private val faceDetector by lazy {
        val options = FaceDetectorOptions.Builder()
            .setPerformanceMode(FaceDetectorOptions.PERFORMANCE_MODE_FAST)
            .setLandmarkMode(FaceDetectorOptions.LANDMARK_MODE_ALL)
            .setClassificationMode(FaceDetectorOptions.CLASSIFICATION_MODE_ALL)
            .setMinFaceSize(0.15f)
            .enableTracking()
            .build()
        FaceDetection.getClient(options)
    }

    override fun onAttachedToEngine(@NonNull flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        context = flutterPluginBinding.applicationContext
        cameraExecutor = Executors.newSingleThreadExecutor()

        methodChannel = MethodChannel(flutterPluginBinding.binaryMessenger, "emotion_detection")
        methodChannel.setMethodCallHandler(this)

        eventChannel = EventChannel(flutterPluginBinding.binaryMessenger, "emotion_detection/stream")
        eventChannel.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                eventSink = events
            }
            override fun onCancel(arguments: Any?) {
                eventSink = null
            }
        })

        // Register platform view factory
        flutterPluginBinding.platformViewRegistry.registerViewFactory(
            "camera_preview",
            CameraPreviewFactory(this)
        )
    }

    override fun onMethodCall(@NonNull call: MethodCall, @NonNull result: Result) {
        when (call.method) {
            "startDetection" -> {
                if (checkPermissions()) {
                    result.success(true)
                } else {
                    requestPermissions()
                    result.error("PERMISSION_DENIED", "Camera permission required", null)
                }
            }
            "stopDetection" -> {
                stopCamera()
                result.success(true)
            }
            "captureImage" -> {
                captureImage(result)
            }
            else -> result.notImplemented()
        }
    }

    private fun checkPermissions(): Boolean {
        return ContextCompat.checkSelfPermission(
            context, Manifest.permission.CAMERA
        ) == PackageManager.PERMISSION_GRANTED
    }

    private fun requestPermissions() {
        activity?.let {
            ActivityCompat.requestPermissions(
                it, arrayOf(Manifest.permission.CAMERA), 101
            )
        }
    }

    fun startCamera(previewView: PreviewView) {
        val currentActivity = activity ?: return
        val cameraProviderFuture = ProcessCameraProvider.getInstance(context)

        cameraProviderFuture.addListener({
            cameraProvider = cameraProviderFuture.get()

            val preview = Preview.Builder()
                .build()
                .also {
                    it.setSurfaceProvider(previewView.surfaceProvider)
                }

            val imageAnalyzer = ImageAnalysis.Builder()
                .setTargetResolution(Size(640, 480))
                .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                .build()
                .also {
                    it.setAnalyzer(cameraExecutor) { imageProxy ->
                        processImageProxy(imageProxy)
                    }
                }
            
            imageCapture = ImageCapture.Builder()
                .build()

            val cameraSelector = CameraSelector.DEFAULT_FRONT_CAMERA

            try {
                cameraProvider?.unbindAll()
                camera = cameraProvider?.bindToLifecycle(
                    currentActivity as LifecycleOwner,
                    cameraSelector,
                    preview,
                    imageAnalyzer,
                    imageCapture
                )
            } catch (exc: Exception) {
                currentActivity.runOnUiThread {
                    eventSink?.error("CAMERA_ERROR", exc.message, null)
                }
            }
        }, ContextCompat.getMainExecutor(context))
    }

    private fun processImageProxy(imageProxy: ImageProxy) {
        val mediaImage = imageProxy.image
        if (mediaImage != null) {
            val image = InputImage.fromMediaImage(
                mediaImage,
                imageProxy.imageInfo.rotationDegrees
            )

            faceDetector.process(image)
                .addOnSuccessListener { faces ->
                    if (faces.isNotEmpty()) {
                        val face = faces[0]

                        val smilingProb = face.smilingProbability ?: 0f
                        val leftEyeOpen = face.leftEyeOpenProbability ?: 1f
                        val rightEyeOpen = face.rightEyeOpenProbability ?: 1f
                        val headEulerAngleX = face.headEulerAngleX
                        val headEulerAngleY = face.headEulerAngleY
                        val headEulerAngleZ = face.headEulerAngleZ

                        val data = mapOf(
                            "isSmiling" to (smilingProb > 0.8),
                            "smileProbability" to smilingProb,
                            "isBlinking" to (leftEyeOpen < 0.2 || rightEyeOpen < 0.2),
                            "leftEyeOpen" to leftEyeOpen,
                            "rightEyeOpen" to rightEyeOpen,
                            "headRotationX" to headEulerAngleX,
                            "headRotationY" to headEulerAngleY,
                            "headRotationZ" to headEulerAngleZ,
                            "faceDetected" to true
                        )

                        activity?.runOnUiThread {
                            eventSink?.success(data)
                        }
                    } else {
                        activity?.runOnUiThread {
                            eventSink?.success(mapOf("faceDetected" to false))
                        }
                    }
                }
                .addOnFailureListener { e ->
                    activity?.runOnUiThread {
                        eventSink?.error("DETECTION_ERROR", e.message, null)
                    }
                }
                .addOnCompleteListener {
                    imageProxy.close()
                }
        } else {
            imageProxy.close()
        }
    }
    
    private fun captureImage(result: Result) {
        val imageCapture = imageCapture
        if (imageCapture == null) {
            result.error("CAMERA_ERROR", "ImageCapture not initialized", null)
            return
        }

        val file = File(context.cacheDir, "liveness_capture_${System.currentTimeMillis()}.jpg")
        val outputOptions = ImageCapture.OutputFileOptions.Builder(file).build()

        imageCapture.takePicture(
            outputOptions,
            ContextCompat.getMainExecutor(context),
            object : ImageCapture.OnImageSavedCallback {
                override fun onError(exc: ImageCaptureException) {
                    result.error("CAPTURE_ERROR", "Photo capture failed: ${exc.message}", null)
                }

                override fun onImageSaved(output: ImageCapture.OutputFileResults) {
                   // Fix rotation if needed (front camera usually mirrors/rotates)
                   // For now simply return path
                   // You might need to handle rotation based on device orientation
                    result.success(file.absolutePath)
                }
            }
        )
    }

    fun stopCamera() {
        cameraProvider?.unbindAll()
        camera = null
    }

    override fun onDetachedFromEngine(@NonNull binding: FlutterPlugin.FlutterPluginBinding) {
        methodChannel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
        faceDetector.close()
        cameraExecutor.shutdown()
    }

    // ActivityAware implementation
    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
    }

    override fun onDetachedFromActivityForConfigChanges() {
        activity = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        activity = binding.activity
    }

    override fun onDetachedFromActivity() {
        activity = null
    }

    // Platform View Factory
    class CameraPreviewFactory(private val plugin: LivenessDetectionPlugin) : 
        PlatformViewFactory(StandardMessageCodec.INSTANCE) {
        
        override fun create(context: Context?, viewId: Int, args: Any?): PlatformView {
            return NativeCameraPreview(context!!, plugin)
        }
    }

    // Platform View Implementation
    class NativeCameraPreview(context: Context, private val plugin: LivenessDetectionPlugin) : PlatformView {
        private val previewView: PreviewView = PreviewView(context)

        init {
            previewView.implementationMode = PreviewView.ImplementationMode.COMPATIBLE
            plugin.startCamera(previewView)
        }

        override fun getView(): View {
            return previewView
        }

        override fun dispose() {
            plugin.stopCamera()
        }
    }
}
