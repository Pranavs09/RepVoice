import SwiftUI
import AVFoundation
import UIKit

struct SquatFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var model = SquatFormViewModel()
    var movement: FormMovement = .squat
    var onReview: ((Int) -> Void)? = nil
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("\(movement.rawValue) check · beta").font(.title2.bold())
                    Text("Use only for the selected comfortable movement. Keep the whole body in the frame with no other people. This experimental 2D estimate cannot assess joint health, load, balance, or safe form. Do not chase an angle or depth.").font(.subheadline).foregroundStyle(.secondary)
                    if let session = model.captureSession { CameraPreview(session: session).frame(height: 300).clipShape(RoundedRectangle(cornerRadius: 18)) }
                    Text(model.status).font(.caption)
                    if let angle = model.angle { Text("Estimated \(movement.angleLabel.lowercased()) angle: \(Int(angle.rounded()))°").foregroundStyle(AppStyle.lime) }
                    else if model.active { Text("Tracking uncertain. Reposition the camera; no rep counted.").foregroundStyle(.secondary) }
                    Text("\(model.counter.reps) estimated reps").font(.largeTitle.bold())
                    if let feedback = model.feedback { Text(feedback).font(.subheadline).foregroundStyle(AppStyle.lime) }
                    Toggle("Speak estimated rep count", isOn: $model.announceReps)
                    Button(model.active ? "Stop camera" : "Start camera") { if model.active { model.stop() } else { model.start(movement: movement) } }.buttonStyle(SessionButtonStyle())
                    if let onReview, !model.active, (1...100).contains(model.counter.reps) {
                        Button("Review estimated set") { onReview(model.counter.reps); dismiss() }.buttonStyle(SessionButtonStyle())
                    }
                    Text("Standalone practice. Estimates require your confirmation before logging. Camera frames stay in memory and are never saved.").font(.footnote).foregroundStyle(.secondary)
                }.padding(20)
            }.background(AppStyle.background).navigationTitle("Camera check").navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .topBarLeading) { RepVoiceBackButton { model.stop(); dismiss() } } }
        }.onDisappear { model.stop() }.onChange(of: scenePhase) { _, phase in if phase == .background { model.stop() } }
    }
}
struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession
    func makeUIView(context: Context) -> PreviewView { let view = PreviewView(); view.previewLayer.session = session; view.previewLayer.videoGravity = .resizeAspectFill; if let c = view.previewLayer.connection, c.isVideoRotationAngleSupported(90) { c.videoRotationAngle = 90 }; return view }
    func updateUIView(_ uiView: PreviewView, context: Context) { uiView.previewLayer.session = session }
    final class PreviewView: UIView { override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }; var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer } }
}
