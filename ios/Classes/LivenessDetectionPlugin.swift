import Flutter
import UIKit
import AVFoundation
import MLKitFaceDetection
import MLKitVision

public class LivenessDetectionPlugin: NSObject, FlutterPlugin {
    
    public static func register(with registrar: FlutterPluginRegistrar) {
        let methodChannel = FlutterMethodChannel(name: "emotion_detection", binaryMessenger: registrar.messenger())
        let eventChannel = FlutterEventChannel(name: "emotion_detection/stream", binaryMessenger: registrar.messenger())
        
        // We need to pass the registrar to the factory so it can look up the messenger if needed,
        // or we can pass a reference to the plugin instance if we want to share logic.
        let instance = LivenessDetectionPlugin()
        registrar.addMethodCallDelegate(instance, channel: methodChannel)
        
        // Create the stream handler
        let streamHandler = LivenessStreamHandler()
        eventChannel.setStreamHandler(streamHandler)
        
        // Register the platform view factory
        // Pass the streamHandler to the factory so the camera preview can emit events to it
        let factory = CameraPreviewFactory(streamHandler: streamHandler)
        registrar.register(factory, withId: "camera_preview")
        
        // Store reference to streamHandler for method calls if needed?
        // Actually, the camera logic will likely reside in the PlatformView or be controlled by it.
        // However, the MethodChannel "captureImage" might need access to the camera.
        // To simplify, we can let the PlatformView (which holds the camera) handle the logic,
        // but MethodChannels are decoupled from PlatformViews.
        //
        // OPTION: We can make the plugin instance hold a reference to the active 'NativeCameraPreview'.
        instance.cameraPreviewFactory = factory
    }
    
    // Weak reference to the factory to get the current view
    weak var cameraPreviewFactory: CameraPreviewFactory?

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "startDetection":
            // This is largely handled by the PlatformView being created,
            // but we can check permissions here or return success.
            if AVCaptureDevice.authorizationStatus(for: .video) == .authorized {
                result(true)
            } else {
                AVCaptureDevice.requestAccess(for: .video) { granted in
                    result(granted)
                }
            }
        case "stopDetection":
            // The platform view disposal handles stopping the camera usually.
            // But we can trigger it manually if needed.
            result(true)
        case "captureImage":
            guard let view = cameraPreviewFactory?.currentView else {
                result(FlutterError(code: "NO_CAMERA", message: "Camera not active", details: nil))
                return
            }
            view.captureImage(result: result)
        default:
            result(FlutterMethodNotImplemented)
        }
    }
}

// MARK: - Stream Handler
class LivenessStreamHandler: NSObject, FlutterStreamHandler {
    var eventSink: FlutterEventSink?
    
    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        self.eventSink = events
        return nil
    }
    
    func onCancel(withArguments arguments: Any?) -> FlutterError? {
        self.eventSink = nil
        return nil
    }
    
    func sendEvent(data: [String: Any]) {
        DispatchQueue.main.async {
            self.eventSink?(data)
        }
    }
    
    func sendError(code: String, message: String?, details: Any?) {
        DispatchQueue.main.async {
            self.eventSink?(FlutterError(code: code, message: message, details: details))
        }
    }
}

// MARK: - Platform View Factory
class CameraPreviewFactory: NSObject, FlutterPlatformViewFactory {
    let streamHandler: LivenessStreamHandler
    weak var currentView: NativeCameraPreview?
    
    init(streamHandler: LivenessStreamHandler) {
        self.streamHandler = streamHandler
        super.init()
    }
    
    public func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
        let view = NativeCameraPreview(frame: frame, viewId: viewId, streamHandler: streamHandler, args: args)
        self.currentView = view
        return view
    }
    
    public func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
        return FlutterStandardMessageCodec.sharedInstance()
    }
}

// MARK: - Native Camera Preview
class NativeCameraPreview: NSObject, FlutterPlatformView, AVCaptureVideoDataOutputSampleBufferDelegate {
    private var _view: UIView
    private var validFrame: Bool = false
    private let streamHandler: LivenessStreamHandler
    
    private var captureSession: AVCaptureSession?
    private var videoOutput: AVCaptureVideoDataOutput?
    private var photoOutput: AVCapturePhotoOutput? // For high res capture if needed, or we can grab frame
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var faceDetector: FaceDetector?
    
    // Queue for processing video frames
    private let videoQueue = DispatchQueue(label: "com.liveness_detection.videoQueue", qos: .userInteractive)
    
    init(frame: CGRect, viewId: Int64, streamHandler: LivenessStreamHandler, args: Any?) {
        self._view = UIView(frame: frame)
        self.streamHandler = streamHandler
        super.init()
        
        setupCamera()
        setupFaceDetector()
    }
    
    func view() -> UIView {
        return _view
    }
    
    deinit {
        captureSession?.stopRunning()
    }
    
    private func setupFaceDetector() {
        let options = FaceDetectorOptions()
        options.performanceMode = .fast
        options.landmarkMode = .all
        options.classificationMode = .all
        options.minFaceSize = 0.15
        options.isTrackingEnabled = true
        
        faceDetector = FaceDetector.faceDetector(options: options)
    }
    
    private func setupCamera() {
        captureSession = AVCaptureSession()
        captureSession?.sessionPreset = .vga640x480 // Match Android resolution roughly
        
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
              let input = try? AVCaptureDeviceInput(device: device),
              let session = captureSession else {
            print("Failed to get camera device")
            return
        }
        
        if session.canAddInput(input) {
            session.addInput(input)
        }
        
        // Video Output (Frames)
        videoOutput = AVCaptureVideoDataOutput()
        videoOutput?.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        videoOutput?.setSampleBufferDelegate(self, queue: videoQueue)
        
        if let videoOutput = videoOutput, session.canAddOutput(videoOutput) {
            session.addOutput(videoOutput)
            // Fix orientation if needed, usually always portrait for phones
            if let connection = videoOutput.connection(with: .video) {
                connection.videoOrientation = .portrait
                if connection.isVideoMirroringSupported {
                    connection.isVideoMirrored = true // Mirror front camera
                }
            }
        }
        
        // Photo Output (Images)
        photoOutput = AVCapturePhotoOutput()
        if let photoOutput = photoOutput, session.canAddOutput(photoOutput) {
            session.addOutput(photoOutput)
        }
        
        previewLayer = AVCaptureVideoPreviewLayer(session: session)
        previewLayer?.videoGravity = .resizeAspectFill
        previewLayer?.frame = _view.bounds
        if let layer = previewLayer {
            _view.layer.addSublayer(layer)
        }
        
        // Start session on background thread to avoid blocking UI
        DispatchQueue.global(qos: .userInitiated).async {
            session.startRunning()
        }
    }
    
    // MARK: - Capture Logic
    func captureImage(result: @escaping FlutterResult) {
        guard let photoOutput = photoOutput else {
            result(FlutterError(code: "CAMERA_ERROR", message: "Photo output not initialized", details: nil))
            return
        }
        
        let settings = AVCapturePhotoSettings()
        // We create a delegate to handle just this capture
        let delegate = PhotoCaptureDelegate(result: result)
        // We need to retain the delegate somewhere or the capture will fail?
        // Actually AVCapturePhotoOutput captures the delegate strongly during the process usually, 
        // but it's safer to use a dedicated object if we want cleaner code.
        // For simplicity, let's use a nested class.
        
        // Note: The delegate parameter in capturePhoto is weak? No, protocol is not class-bound strictly but usually it is.
        // In Swift, we need to keep the delegate alive.
        // We'll store it in a set of active delegates or similar if we expect multiple concurrent,
        // but here likely one at a time.
        objc_setAssociatedObject(self, "currentCaptureDelegate", delegate, .OBJC_ASSOCIATION_RETAIN)
        
        photoOutput.capturePhoto(with: settings, delegate: delegate)
    }
    
    // MARK: - Video Delegate
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let cvBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        
        // Create MLKit Vision Image
        let image = VisionImage(buffer: sampleBuffer)
        image.orientation = .up // Since we set connection orientation to portrait
        
        do {
            let faces = try faceDetector?.results(in: image)
            processFaces(faces)
        } catch {
            print("Face detection error: \(error)")
        }
    }
    
    private func processFaces(_ faces: [Face]?) {
        guard let faces = faces, !faces.isEmpty else {
            streamHandler.sendEvent(data: ["faceDetected": false])
            return
        }
        
        let face = faces[0]
        
        let smilingProb = face.smilingProbability
        let leftEyeOpen = face.leftEyeOpenProbability
        let rightEyeOpen = face.rightEyeOpenProbability
        let headEulerAngleX = face.headEulerAngleX // Pitch
        let headEulerAngleY = face.headEulerAngleY // Yaw
        let headEulerAngleZ = face.headEulerAngleZ // Roll
        
        // Check for nil since they are optional
        let smile = (smilingProb > 0.8)
        let blink = (leftEyeOpen < 0.2 || rightEyeOpen < 0.2)
        
        let data: [String: Any] = [
            "isSmiling": smile,
            "smileProbability": smilingProb,
            "isBlinking": blink,
            "leftEyeOpen": leftEyeOpen,
            "rightEyeOpen": rightEyeOpen,
            "headRotationX": headEulerAngleX,
            "headRotationY": headEulerAngleY,
            "headRotationZ": headEulerAngleZ,
            "faceDetected": true
        ]
        
        streamHandler.sendEvent(data: data)
    }
}

// MARK: - Photo Capture Delegate
class PhotoCaptureDelegate: NSObject, AVCapturePhotoCaptureDelegate {
    let result: FlutterResult
    
    init(result: @escaping FlutterResult) {
        self.result = result
    }
    
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        if let error = error {
            result(FlutterError(code: "CAPTURE_ERROR", message: error.localizedDescription, details: nil))
            return
        }
        
        guard let data = photo.fileDataRepresentation() else {
            result(FlutterError(code: "CAPTURE_ERROR", message: "No image data", details: nil))
            return
        }
        
        let tempDir = NSTemporaryDirectory()
        let fileName = "liveness_capture_\(Date().timeIntervalSince1970).jpg"
        let fileURL = URL(fileURLWithPath: tempDir).appendingPathComponent(fileName)
        
        do {
            try data.write(to: fileURL)
            // Return path
            result(fileURL.path)
        } catch {
            result(FlutterError(code: "CAPTURE_ERROR", message: "Failed to write file: \(error.localizedDescription)", details: nil))
        }
    }
}
