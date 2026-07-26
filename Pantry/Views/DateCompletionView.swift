import SwiftUI
import AVFoundation

// MARK: - Date camera (continuous frame capture for OCR)

final class DateCameraCoordinator: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    var onDate: (Date) -> Void
    var isActive = true
    init(onDate: @escaping (Date) -> Void) { self.onDate = onDate }

    func captureOutput(_ output: AVCaptureOutput,
                       didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        guard isActive,
              let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer),
              let date = ExpiryDateParser.parse(from: pixelBuffer) else { return }
        DispatchQueue.main.async {
            self.isActive = false
            self.onDate(date)
        }
    }
}

struct DateCameraView: UIViewRepresentable {
    var onDate: (Date) -> Void
    @Binding var torchOn: Bool
    @Binding var scanningActive: Bool

    func makeCoordinator() -> DateCameraCoordinator { .init(onDate: onDate) }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        let session = AVCaptureSession()
        session.sessionPreset = .hd1280x720
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device) else { return view }
        session.addInput(input)
        let output = AVCaptureVideoDataOutput()
        output.setSampleBufferDelegate(context.coordinator, queue: DispatchQueue(label: "dateCamera"))
        session.addOutput(output)
        let preview = AVCaptureVideoPreviewLayer(session: session)
        preview.videoGravity = .resizeAspectFill
        view.layer.addSublayer(preview)
        context.coordinator.session = session
        DispatchQueue.global(qos: .userInitiated).async { session.startRunning() }
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.isActive = scanningActive
        if let layer = uiView.layer.sublayers?.first as? AVCaptureVideoPreviewLayer {
            layer.frame = uiView.bounds
        }
        if let device = context.coordinator.session?.inputs
            .compactMap({ ($0 as? AVCaptureDeviceInput)?.device }).first,
           device.hasTorch {
            try? device.lockForConfiguration()
            device.torchMode = torchOn ? .on : .off
            device.unlockForConfiguration()
        }
    }
}

extension DateCameraCoordinator {
    var session: AVCaptureSession? {
        get { objc_getAssociatedObject(self, &dateCamKey) as? AVCaptureSession }
        set { objc_setAssociatedObject(self, &dateCamKey, newValue, .OBJC_ASSOCIATION_RETAIN) }
    }
}
private var dateCamKey = "dateSession"

// MARK: - DateCompletionView

struct DateCompletionView: View {
    var onDate: (Date) -> Void
    var onCancel: () -> Void

    @State private var detectedDate: Date?
    @State private var scanningActive = true
    @State private var torchOn = false
    @State private var showManualEntry = false

    @State private var selectedDay:   Int
    @State private var selectedMonth: Int
    @State private var selectedYear:  Int

    private let currentYear = Calendar.current.component(.year, from: Date())

    init(onDate: @escaping (Date) -> Void, onCancel: @escaping () -> Void) {
        self.onDate   = onDate
        self.onCancel = onCancel
        let defaultDate = Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()
        let comps = Calendar.current.dateComponents([.day, .month, .year], from: defaultDate)
        _selectedDay   = State(initialValue: comps.day   ?? 1)
        _selectedMonth = State(initialValue: comps.month ?? 1)
        _selectedYear  = State(initialValue: comps.year  ?? Calendar.current.component(.year, from: Date()))
    }

    private var wheelDate: Date? {
        var comps = DateComponents()
        comps.day   = selectedDay
        comps.month = selectedMonth
        comps.year  = selectedYear
        return Calendar.current.date(from: comps)
    }

    private var monthNames: [String] {
        DateFormatter().monthSymbols ?? (1...12).map { "\($0)" }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            // ── Full-screen live camera background ────────────────────
            Color.black.ignoresSafeArea()

            DateCameraView(
                onDate: { date in
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                        detectedDate = date
                        scanningActive = false
                    }
                    let c = Calendar.current.dateComponents([.day, .month, .year], from: date)
                    selectedDay   = c.day   ?? selectedDay
                    selectedMonth = c.month ?? selectedMonth
                    selectedYear  = c.year  ?? selectedYear
                },
                torchOn: $torchOn,
                scanningActive: $scanningActive
            )
            .ignoresSafeArea()

            // Gradient so the glass panel reads clearly over the camera
            LinearGradient(
                colors: [.clear, .black.opacity(0.6)],
                startPoint: .init(x: 0.5, y: 0.35),
                endPoint: .bottom
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)

            // ── Floating glass panel ──────────────────────────────────
            VStack(spacing: 0) {
                // Date chip / waiting state
                dateStatusChip
                    .padding(.horizontal, 20)
                    .padding(.top, 20)

                Text(S.adjustBelow)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.top, 10)
                    .padding(.bottom, 4)

                // 3-column wheel picker — always visible
                HStack(spacing: 0) {
                    Picker("", selection: $selectedDay) {
                        ForEach(1...31, id: \.self) { Text("\($0)").tag($0) }
                    }
                    .pickerStyle(.wheel)
                    .frame(maxWidth: .infinity)

                    Picker("", selection: $selectedMonth) {
                        ForEach(1...12, id: \.self) { i in
                            Text(monthNames[i - 1]).tag(i)
                        }
                    }
                    .pickerStyle(.wheel)
                    .frame(maxWidth: .infinity)

                    Picker("", selection: $selectedYear) {
                        ForEach(currentYear...(currentYear + 6), id: \.self) {
                            Text("\($0)").tag($0)
                        }
                    }
                    .pickerStyle(.wheel)
                    .frame(maxWidth: .infinity)
                }
                .frame(height: 150)
                .padding(.horizontal, 8)

                // Primary CTA
                Button {
                    guard let date = wheelDate else { return }
                    onDate(date)
                } label: {
                    Text(S.useThisDate)
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(.green, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .foregroundStyle(.black)
                }
                .padding(.horizontal, 20)

                // Secondary links
                HStack {
                    Button {
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                            detectedDate = nil
                            scanningActive = true
                        }
                    } label: {
                        Text(S.scanAgainShort)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Button(S.enterManually) { showManualEntry = true }
                        .font(.subheadline)
                        .foregroundStyle(.tint)
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)
                .padding(.bottom, 36)
            }
            .background(
                .ultraThinMaterial,
                in: RoundedRectangle(cornerRadius: 32, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 32, style: .continuous)
                    .strokeBorder(.white.opacity(0.12), lineWidth: 0.5)
            )
            .padding(.horizontal, 12)
            .padding(.bottom, 12)

            // ── Top controls ─────────────────────────────────────────
            VStack {
                HStack {
                    glassIconButton(systemName: "chevron.left", action: onCancel)
                    Spacer()
                    glassIconButton(
                        systemName: torchOn ? "flashlight.on.fill" : "flashlight.off.fill",
                        action: { torchOn.toggle() }
                    )
                }
                .padding(.horizontal, 20)
                .padding(.top, 60)
                Spacer()
            }
        }
        .sheet(isPresented: $showManualEntry) {
            ManualDateEntrySheet { date in
                showManualEntry = false
                onDate(date)
            }
        }
    }

    @ViewBuilder
    private var dateStatusChip: some View {
        if let found = detectedDate {
            HStack(spacing: 10) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .font(.title3)
                VStack(alignment: .leading, spacing: 2) {
                    Text(S.dateFoundLabel)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(found, format: .dateTime.day().month(.wide).year())
                        .font(.subheadline.bold())
                }
                Spacer()
            }
            .padding(14)
            .background(.green.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(.green.opacity(0.35), lineWidth: 0.5)
            )
            .transition(.scale(scale: 0.9).combined(with: .opacity))
        } else {
            HStack(spacing: 10) {
                ProgressView()
                    .tint(.secondary)
                Text(S.noDateYet)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 6)
            .transition(.opacity)
        }
    }

    private func glassIconButton(systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 17, weight: .semibold))
                .frame(width: 42, height: 42)
                .foregroundStyle(.white)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.15), lineWidth: 0.5))
                .contentTransition(.symbolEffect(.replace))
        }
    }
}

// MARK: - Manual date entry fallback

struct ManualDateEntrySheet: View {
    var onDate: (Date) -> Void
    @State private var date = Date()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                DatePicker(S.expiryDateLabel, selection: $date, displayedComponents: .date)
                    .datePickerStyle(.graphical)
            }
            .navigationTitle(S.enterManually)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(S.cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(S.useThisDate) { onDate(date) }
                }
            }
        }
    }
}
