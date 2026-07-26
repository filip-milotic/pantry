import SwiftUI
import AVFoundation

final class ReceiptCameraCoordinator: NSObject, AVCapturePhotoCaptureDelegate {
    var onCapture: (UIImage) -> Void
    init(onCapture: @escaping (UIImage) -> Void) { self.onCapture = onCapture }

    func photoOutput(_ output: AVCapturePhotoOutput,
                     didFinishProcessingPhoto photo: AVCapturePhoto,
                     error: Error?) {
        guard let data = photo.fileDataRepresentation(),
              let image = UIImage(data: data) else { return }
        DispatchQueue.main.async { self.onCapture(image) }
    }
}

struct ReceiptCameraUIView: UIViewRepresentable {
    var onCapture: (UIImage) -> Void
    @Binding var triggerCapture: Bool

    func makeCoordinator() -> ReceiptCameraCoordinator { .init(onCapture: onCapture) }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        let session = AVCaptureSession()
        session.sessionPreset = .photo
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device) else { return view }
        session.addInput(input)
        let output = AVCapturePhotoOutput()
        session.addOutput(output)
        let preview = AVCaptureVideoPreviewLayer(session: session)
        preview.videoGravity = .resizeAspectFill
        view.layer.addSublayer(preview)
        context.coordinator.session = session
        context.coordinator.photoOutput = output
        DispatchQueue.global(qos: .userInitiated).async { session.startRunning() }
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        if let layer = uiView.layer.sublayers?.first as? AVCaptureVideoPreviewLayer {
            layer.frame = uiView.bounds
        }
        if triggerCapture {
            let settings = AVCapturePhotoSettings()
            context.coordinator.photoOutput?.capturePhoto(with: settings, delegate: context.coordinator)
        }
    }
}

extension ReceiptCameraCoordinator {
    var session: AVCaptureSession? {
        get { objc_getAssociatedObject(self, &rSessionKey) as? AVCaptureSession }
        set { objc_setAssociatedObject(self, &rSessionKey, newValue, .OBJC_ASSOCIATION_RETAIN) }
    }
    var photoOutput: AVCapturePhotoOutput? {
        get { objc_getAssociatedObject(self, &rOutputKey) as? AVCapturePhotoOutput }
        set { objc_setAssociatedObject(self, &rOutputKey, newValue, .OBJC_ASSOCIATION_RETAIN) }
    }
}
private var rSessionKey: UInt8 = 0
private var rOutputKey:  UInt8 = 0

struct ReceiptScannerView: View {
    var onImage: (UIImage) -> Void
    var onCancel: () -> Void

    @State private var triggerCapture = false

    var body: some View {
        ZStack(alignment: .bottom) {
            // Chrome here is white; without this the whole screen is white-on-white
            // whenever the feed is absent or slow to start.
            Color.black.ignoresSafeArea()

            ReceiptCameraUIView(onCapture: { image in
                triggerCapture = false
                onImage(image)
            }, triggerCapture: $triggerCapture)
            .ignoresSafeArea()

            VStack(spacing: 16) {
                Text(S.scanReceiptSub)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.8))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                Button {
                    triggerCapture = true
                } label: {
                    Circle()
                        .fill(.white)
                        .frame(width: 64, height: 64)
                        .overlay(
                            Circle()
                                .stroke(.white.opacity(0.3), lineWidth: 4)
                                .frame(width: 72, height: 72)
                        )
                }
                .padding(.bottom, 32)
            }

            HStack {
                Button(S.cancel, action: onCancel)
                    .foregroundStyle(.white)
                    .padding()
                Spacer()
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
    }
}
