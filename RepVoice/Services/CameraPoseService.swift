import Foundation
import AVFoundation
import Vision
import CoreMedia
import CoreVideo
import CoreGraphics

/// Camera frames are analysed in memory on a serial queue and never saved.
nonisolated final class CameraPoseService: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "repvoice.pose.capture")
    private let request = VNDetectHumanBodyPoseRequest()
    private var lastFrameTime = 0.0
    private var configured = false
    private let usesKnee: Bool
    private var trackedSide: Int?
    private let onAngle: @Sendable (Double?) -> Void
    private let onStatus: @Sendable (String) -> Void
    init(usesKnee: Bool = true, onAngle: @escaping @Sendable (Double?) -> Void, onStatus: @escaping @Sendable (String) -> Void) {
        self.usesKnee = usesKnee; self.onAngle = onAngle; self.onStatus = onStatus; super.init()
    }
    func start() {
        queue.async { [self] in
            if !configured {
                guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back), let input = try? AVCaptureDeviceInput(device: camera) else { onStatus("Rear camera unavailable."); return }
                let output = AVCaptureVideoDataOutput()
                output.alwaysDiscardsLateVideoFrames = true
                session.beginConfiguration(); session.sessionPreset = .vga640x480
                guard session.canAddInput(input), session.canAddOutput(output) else { session.commitConfiguration(); onStatus("Camera configuration unavailable."); return }
                session.addInput(input); session.addOutput(output)
                output.setSampleBufferDelegate(self, queue: queue)
                if let connection = output.connection(with: .video), connection.isVideoRotationAngleSupported(90) { connection.videoRotationAngle = 90 }
                session.commitConfiguration(); configured = true
            }
            if !session.isRunning { session.startRunning() }
            onStatus(session.isRunning ? "Camera active. Stand side-on with your whole body visible." : "Camera did not start.")
        }
    }
    func stop() { queue.async { [self] in if session.isRunning { session.stopRunning() } } }
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        let now = CMSampleBufferGetPresentationTimeStamp(sampleBuffer).seconds
        guard now - lastFrameTime >= 0.15 || now < lastFrameTime else { return }
        lastFrameTime = now
        guard let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { onAngle(nil); return }
        do {
            try VNImageRequestHandler(cvPixelBuffer: buffer, orientation: .up).perform([request])
            guard let observations = request.results, observations.count == 1, let pose = observations.first else { onAngle(nil); return }
            let width = Double(CVPixelBufferGetWidth(buffer)), height = Double(CVPixelBufferGetHeight(buffer))
            let sides: [(VNHumanBodyPoseObservation.JointName, VNHumanBodyPoseObservation.JointName, VNHumanBodyPoseObservation.JointName)] = usesKnee ? [(.leftHip, .leftKnee, .leftAnkle), (.rightHip, .rightKnee, .rightAnkle)] : [(.leftShoulder, .leftElbow, .leftWrist), (.rightShoulder, .rightElbow, .rightWrist)]
            var best: (angle: Double, confidence: Float, side: Int)?
            for (side, joints) in sides.enumerated() {
                if let trackedSide, trackedSide != side { continue }; let (hip, knee, ankle) = joints
                guard let h = try? pose.recognizedPoint(hip), let k = try? pose.recognizedPoint(knee), let a = try? pose.recognizedPoint(ankle) else { continue }
                let confidence = min(h.confidence, min(k.confidence, a.confidence)); guard confidence >= 0.55 else { continue }
                let x1 = Double(h.location.x-k.location.x)*width, y1 = Double(h.location.y-k.location.y)*height
                let x2 = Double(a.location.x-k.location.x)*width, y2 = Double(a.location.y-k.location.y)*height
                let length = hypot(x1,y1)*hypot(x2,y2); guard length > 1 else { continue }
                let angle = acos(max(-1, min(1, (x1*x2+y1*y2)/length))) * 180 / .pi
                if best == nil || confidence > best!.confidence { best = (angle, confidence, side) }
            }
            if let best { trackedSide = best.side; onAngle(best.angle) } else { trackedSide = nil; onAngle(nil) }
        } catch { onAngle(nil) }
    }
}
