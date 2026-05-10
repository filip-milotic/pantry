import SwiftUI
import AVFoundation

// MARK: - Camera coordinator

final class BarcodeScannerCoordinator: NSObject, AVCaptureMetadataOutputObjectsDelegate {
    var onBarcode: (String) -> Void
    init(onBarcode: @escaping (String) -> Void) { self.onBarcode = onBarcode }

    func metadataOutput(_ output: AVCaptureMetadataOutput,
                        didOutput objects: [AVMetadataObject],
                        from connection: AVCaptureConnection) {
        guard let obj = objects.compactMap({ $0 as? AVMetadataMachineReadableCodeObject })
                               .first,
              let value = obj.stringValue else { return }
        DispatchQueue.main.async { self.onBarcode(value) }
    }
}

// MARK: - UIViewRepresentable camera

struct BarcodeCameraView: UIViewRepresentable {
    var onBarcode: (String) -> Void
    @Binding var torchOn: Bool

    func makeCoordinator() -> BarcodeScannerCoordinator { .init(onBarcode: onBarcode) }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        let session = AVCaptureSession()
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device) else { return view }
        session.addInput(input)
        let output = AVCaptureMetadataOutput()
        session.addOutput(output)
        output.setMetadataObjectsDelegate(context.coordinator, queue: .main)
        output.metadataObjectTypes = [.ean13, .ean8, .upce, .qr]
        let preview = AVCaptureVideoPreviewLayer(session: session)
        preview.videoGravity = .resizeAspectFill
        view.layer.addSublayer(preview)
        context.coordinator.session = session
        DispatchQueue.global(qos: .userInitiated).async { session.startRunning() }
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        if let layer = uiView.layer.sublayers?.first as? AVCaptureVideoPreviewLayer {
            layer.frame = uiView.bounds
        }
        if let device = context.coordinator.session?.inputs
            .compactMap({ ($0 as? AVCaptureDeviceInput)?.device })
            .first, device.hasTorch {
            try? device.lockForConfiguration()
            device.torchMode = torchOn ? .on : .off
            device.unlockForConfiguration()
        }
    }
}

extension BarcodeScannerCoordinator {
    var session: AVCaptureSession? {
        get { objc_getAssociatedObject(self, &sessionKey) as? AVCaptureSession }
        set { objc_setAssociatedObject(self, &sessionKey, newValue, .OBJC_ASSOCIATION_RETAIN) }
    }
}
private var sessionKey = "session"

// MARK: - ScannerView

struct ScannerView: View {
    let itemType: ItemType
    var onBarcode: (String) -> Void
    var onSkip: (() -> Void)?

    @State private var torchOn  = false
    @State private var scanning = true
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            BarcodeCameraView(onBarcode: { code in
                guard scanning else { return }
                scanning = false
                onBarcode(code)
            }, torchOn: $torchOn)
            .ignoresSafeArea()

            VStack {
                HStack {
                    Button(S.cancel) { dismiss() }
                        .foregroundStyle(.white)
                        .padding()
                    Spacer()
                    Button { torchOn.toggle() } label: {
                        Image(systemName: torchOn ? "flashlight.on.fill" : "flashlight.off.fill")
                            .foregroundStyle(.white)
                    }
                    .padding()
                }
                Spacer()
                Text(S.scannerTitleBarcode)
                    .font(.caption).bold()
                    .foregroundStyle(.white.opacity(0.7))
                    .padding(.bottom, 4)
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(.white.opacity(0.5), lineWidth: 1.5)
                    .frame(height: 120)
                    .padding(.horizontal, 40)
                Spacer()
                if let skip = onSkip {
                    Button(S.scannerManualEntry) { skip() }
                        .foregroundStyle(.white.opacity(0.8))
                        .padding(.bottom, 32)
                }
            }
        }
        .navigationBarHidden(true)
    }
}

// MARK: - ItemType

enum ItemType {
    case hasDate, freshProduce, frozen
}
