import SwiftUI
import AVFoundation

// MARK: - Scan mode

enum ScanMode: Hashable {
    case barcode, expiryDate
}

// MARK: - Camera coordinator

/// Drives both outputs off one session: barcode metadata, and video frames for
/// printed-date OCR. Only the output matching `mode` is acted on.
final class ScannerCoordinator: NSObject,
                                AVCaptureMetadataOutputObjectsDelegate,
                                AVCaptureVideoDataOutputSampleBufferDelegate {
    var onBarcode: (String) -> Void
    var onDate: (Date) -> Void
    var mode: ScanMode = .barcode

    var session: AVCaptureSession?
    let ocrQueue = DispatchQueue(label: "pantry.scanner.ocr")

    private var lastOCR = Date.distantPast

    init(onBarcode: @escaping (String) -> Void, onDate: @escaping (Date) -> Void) {
        self.onBarcode = onBarcode
        self.onDate = onDate
    }

    // MARK: Barcodes

    func metadataOutput(_ output: AVCaptureMetadataOutput,
                        didOutput objects: [AVMetadataObject],
                        from connection: AVCaptureConnection) {
        guard mode == .barcode,
              let obj = objects.compactMap({ $0 as? AVMetadataMachineReadableCodeObject }).first,
              let value = obj.stringValue else { return }
        DispatchQueue.main.async { self.onBarcode(value) }
    }

    // MARK: Printed dates

    /// Runs on `ocrQueue`, so Vision is called synchronously while the pixel
    /// buffer is still valid. Throttled — accurate text recognition is costly.
    func captureOutput(_ output: AVCaptureOutput,
                       didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        guard mode == .expiryDate,
              Date().timeIntervalSince(lastOCR) > 0.35,
              let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        lastOCR = Date()

        guard let date = ExpiryDateParser.parse(from: buffer) else { return }
        DispatchQueue.main.async { self.onDate(date) }
    }
}

// MARK: - Preview layer host

final class ScannerPreviewView: UIView {
    let previewLayer = AVCaptureVideoPreviewLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        previewLayer.videoGravity = .resizeAspectFill
        layer.addSublayer(previewLayer)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        previewLayer.frame = bounds
    }
}

// MARK: - UIViewRepresentable camera

struct ScannerCameraView: UIViewRepresentable {
    var onBarcode: (String) -> Void
    var onDate: (Date) -> Void
    var mode: ScanMode
    @Binding var torchOn: Bool

    func makeCoordinator() -> ScannerCoordinator {
        .init(onBarcode: onBarcode, onDate: onDate)
    }

    func makeUIView(context: Context) -> ScannerPreviewView {
        let view = ScannerPreviewView()
        let session = AVCaptureSession()
        session.sessionPreset = .high

        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else { return view }
        session.addInput(input)

        let meta = AVCaptureMetadataOutput()
        if session.canAddOutput(meta) {
            session.addOutput(meta)
            meta.setMetadataObjectsDelegate(context.coordinator, queue: .main)
            meta.metadataObjectTypes = [.ean13, .ean8, .upce, .qr]
        }

        let video = AVCaptureVideoDataOutput()
        video.alwaysDiscardsLateVideoFrames = true
        if session.canAddOutput(video) {
            session.addOutput(video)
            video.setSampleBufferDelegate(context.coordinator, queue: context.coordinator.ocrQueue)
        }

        view.previewLayer.session = session
        context.coordinator.session = session
        DispatchQueue.global(qos: .userInitiated).async { session.startRunning() }
        return view
    }

    func updateUIView(_ uiView: ScannerPreviewView, context: Context) {
        context.coordinator.mode      = mode
        context.coordinator.onBarcode = onBarcode
        context.coordinator.onDate    = onDate
        setTorch(on: torchOn, context: context)
    }

    static func dismantleUIView(_ uiView: ScannerPreviewView, coordinator: ScannerCoordinator) {
        coordinator.session?.stopRunning()
    }

    private func setTorch(on: Bool, context: Context) {
        guard let device = context.coordinator.session?.inputs
            .compactMap({ ($0 as? AVCaptureDeviceInput)?.device })
            .first, device.hasTorch else { return }
        try? device.lockForConfiguration()
        device.torchMode = on ? .on : .off
        device.unlockForConfiguration()
    }
}

// MARK: - ScannerView

struct ScannerView: View {
    let itemType: ItemType
    /// Delivers whatever was captured — barcode and/or printed expiry date.
    var onFinish: (String?, Date?) -> Void
    var onManualEntry: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss

    @State private var mode: ScanMode = .barcode
    @State private var torchOn = false
    @State private var capturedBarcode: String? = nil
    @State private var finished = false

    /// Only the has-a-date flow scans a printed date; frozen items are barcode-only.
    private var scansDate: Bool { itemType == .hasDate }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            ScannerCameraView(
                onBarcode: handleBarcode,
                onDate: handleDate,
                mode: mode,
                torchOn: $torchOn
            )
            .ignoresSafeArea()

            Color.black.opacity(0.25)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            VStack(spacing: 0) {
                topBar
                Spacer()
                scanFrame
                Spacer()
                bottomBar
            }
        }
        .statusBarHidden(false)
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack(spacing: 12) {
            circleButton(
                systemName: "xmark",
                size: 44,
                accessibility: S.cancel
            ) { dismiss() }

            Spacer(minLength: 8)

            if scansDate { modePicker }
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
    }

    private var modePicker: some View {
        HStack(spacing: 8) {
            modePill(.barcode,    title: S.scannerStepBarcode)
            modePill(.expiryDate, title: S.scannerStepExpiry)
        }
    }

    private func modePill(_ target: ScanMode, title: String) -> some View {
        let active = mode == target
        return Button {
            guard !active else { return }
            UISelectionFeedbackGenerator().selectionChanged()
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { mode = target }
        } label: {
            HStack(spacing: 8) {
                Circle()
                    .fill(active ? Color.white : Color.white.opacity(0.35))
                    .frame(width: 12, height: 12)
                Text(title)
                    .font(.system(size: 16, weight: active ? .semibold : .regular))
                    .foregroundStyle(active ? .white : .white.opacity(0.7))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .background(
                Capsule().fill(.ultraThinMaterial)
                    .opacity(active ? 1 : 0.55)
            )
            .overlay(
                Capsule().strokeBorder(.white.opacity(active ? 0.25 : 0.1), lineWidth: 0.5)
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? [.isSelected] : [])
    }

    // MARK: - Scan frame

    private var scanFrame: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(.white, lineWidth: 3)

            // Centre sight line
            Rectangle()
                .fill(.white.opacity(0.55))
                .frame(height: 1)

            VStack {
                Spacer()
                Text(mode == .barcode ? S.scannerTitleBarcode : S.scannerTitleExpiry)
                    .font(.system(size: 13, weight: .semibold))
                    .tracking(3)
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(.bottom, 12)
            }
        }
        .frame(width: 285, height: 145)
        .animation(.easeInOut(duration: 0.2), value: mode)
    }

    // MARK: - Bottom bar

    private var bottomBar: some View {
        VStack(spacing: 22) {
            Text(mode == .barcode ? S.scannerSubtitleBarcode : S.scannerSubtitleExpiry)
                .font(.system(size: 17))
                .multilineTextAlignment(.center)
                .foregroundStyle(.white)
                .padding(.horizontal, 22)
                .padding(.vertical, 13)
                .background(Capsule().fill(.ultraThinMaterial))
                .padding(.horizontal, 24)

            HStack {
                if let manual = onManualEntry {
                    Button(action: manual) {
                        Text(S.scannerManualEntry)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 11)
                            .background(Capsule().fill(.ultraThinMaterial))
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                circleButton(
                    systemName: torchOn ? "bolt.fill" : "bolt.slash.fill",
                    size: 56,
                    accessibility: torchOn ? S.scannerTorchOff : S.scannerTorchOn
                ) { torchOn.toggle() }
            }
            .padding(.horizontal, 24)
        }
        .padding(.bottom, 28)
    }

    // MARK: - Shared control

    private func circleButton(
        systemName: String,
        size: CGFloat,
        accessibility: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: size * 0.38, weight: .medium))
                .foregroundStyle(.white)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: size, height: size)
                .background(Circle().fill(.ultraThinMaterial))
                .overlay(Circle().strokeBorder(.white.opacity(0.15), lineWidth: 0.5))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibility)
    }

    // MARK: - Capture handling

    private func handleBarcode(_ code: String) {
        guard !finished, capturedBarcode == nil else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        capturedBarcode = code

        // Has-a-date items continue straight into the printed-date scan.
        if scansDate {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { mode = .expiryDate }
        } else {
            finish(date: nil)
        }
    }

    private func handleDate(_ date: Date) {
        guard !finished, mode == .expiryDate else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        finish(date: date)
    }

    private func finish(date: Date?) {
        guard !finished else { return }
        finished = true
        onFinish(capturedBarcode, date)
    }
}

// MARK: - ItemType

enum ItemType {
    case hasDate, freshProduce, frozen
}
