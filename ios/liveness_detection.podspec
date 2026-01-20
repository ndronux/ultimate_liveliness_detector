Pod::Spec.new do |s|
  s.name             = 'liveness_detection'
  s.version          = '1.0.0'
  s.summary          = 'A Flutter plugin for face liveness detection.'
  s.description      = <<-DESC
A Flutter plugin for face liveness detection with configurable tasks (Smile, Blink, Motion).
Uses ML Kit for face detection on Android. iOS implementation is a stub.
                       DESC
  s.homepage         = 'https://github.com/yourusername/liveness_detection'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Your Name' => 'your@email.com' }
  s.source           = { :path => '.' }
  s.source_files     = 'Classes/**/*'
  s.dependency 'Flutter'
  s.dependency 'GoogleMLKit/FaceDetection', '~> 3.2.0'
  s.platform         = :ios, '12.0'

  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version    = '5.0'
end
