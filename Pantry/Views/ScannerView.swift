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
private var sessionKey: UInt8 = 0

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
            Color.black.ignoresSafeArea()

            BarcodeCameraView(onBarcode: { code in
                guard scanning else { return }
                scanning = false
                onBarcode(code)
            }, torchOn: $torchOn)
            .ignoresSafeArea()

            // Dim vignette to help guide focus
            RadialGradient(
                colors: [.clear, .black.opacity(0.55)],
                center: .center,
                startRadius: 120,
                endRadius: 340
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)

            VStack(spacing: 0) {
                // ── Top controls ───────────────────────────
                HStack {
                    glassButton {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 17, weight: .semibold))
                    } action: { dismiss() }

                    Spacer()

                    glassButton {
                        Image(systemName: torchOn ? "flashlight.on.fill" : "flashlight.off.fill")
                            .font(.system(size: 17, weight: .medium))
                            .contentTransition(.symbolEffect(.replace))
                    } action: { torchOn.toggle() }
                }
                .padding(.horizontal, 20)
                .padding(.top, 60)

                Spacer()

                // ── Scan guide ─────────────────────────────
                VStack(spacing: 12) {
                    Text(S.scannerSubtitleBarcode)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.75))

                    ScanGuideFrame()
                        .frame(width: 260, height: 140)
                }

                Spacer()

                // ── Skip link ──────────────────────────────
                if let skip = onSkip {
                    Button(action: skip) {
                        Text(S.scannerManualEntry)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 24)
                            .padding(.vertical, 12)
                            .background(.ultraThinMaterial, in: Capsule())
                            .overlay(Capsule().strokeBorder(.white.opacity(0.15), lineWidth: 0.5))
                    }
                    .padding(.bottom, 48)
                }
            }
        }
    }

    @ViewBuilder
    private func glassButton<Label: View>(
        @ViewBuilder label: () -> Label,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            label()
                .frame(width: 42, height: 42)
                .foregroundStyle(.white)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.15), lineWidth: 0.5))
        }
    }
}

// MARK: - Scan guide frame with animated corner brackets

private struct ScanGuideFrame: View {
    @State private var pulse = false

    var body: some View {
        ZStack {
            // Dim mask outside the frame (optional subtle darkening)
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(
                    .white.opacity(pulse ? 0.55 : 0.25),
                    lineWidth: 1
                )
                .animation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true), value: pulse)

            // Corner brackets
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                let len: CGFloat = 22
                let thick: CGFloat = 3
                let r: CGFloat = 6

                ForEach([
                    CGPoint(x: 0, y: 0),
                    CGPoint(x: w, y: 0),
                    CGPoint(x: 0, y: h),
                    CGPoint(x: w, y: h)
                ], id: \.x) { corner in
                    CornerBracket(len: len, thickness: thick, radius: r, corner: corner, size: geo.size)
                        .foregroundStyle(.white)
                }
            }

            // Animated scan line
            ScanLine()
        }
        .onAppear { pulse = true }
    }
}

private struct CornerBracket: Shape {
    let len: CGFloat
    let thickness: CGFloat
    let radius: CGFloat
    let corner: CGPoint
    let size: CGSize

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let isRight = corner.x > 0
        let isBottom = corner.y > 0
        let hSign: CGFloat = isRight ? -1 : 1
        let vSign: CGFloat = isBottom ? -1 : 1

        let x = corner.x
        let y = corner.y

        p.move(to: CGPoint(x: x + hSign * len, y: y))
        p.addLine(to: CGPoint(x: x + hSign * radius, y: y))
        p.addQuadCurve(
            to: CGPoint(x: x, y: y + vSign * radius),
            control: CGPoint(x: x, y: y)
        )
        p.addLine(to: CGPoint(x: x, y: y + vSign * len))

        return p.strokedPath(.init(lineWidth: thickness, lineCap: .round))
    }
}

private struct ScanLine: View {
    @State private var offset: CGFloat = 0
    var body: some View {
        GeometryReader { geo in
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [.clear, .green.opacity(0.8), .clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(height: 2)
                .offset(y: offset)
                .onAppear {
                    withAnimation(
                        .easeInOut(duration: 1.8).repeatForever(autoreverses: true)
                    ) {
                        offset = geo.size.height - 2
                    }
                }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

// MARK: - ItemType

enum ItemType {
    case hasDate, freshProduce, frozen
}
