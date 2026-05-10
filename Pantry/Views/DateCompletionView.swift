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
        VStack(spacing: 0) {
            // Nav bar
            HStack {
                Button(S.cancel, action: onCancel)
                    .foregroundStyle(.white)
                Spacer()
                Text(S.scannerTitleExpiry)
                    .font(.caption).bold()
                    .foregroundStyle(.white.opacity(0.8))
                Spacer()
                Button { torchOn.toggle() } label: {
                    Image(systemName: torchOn ? "flashlight.on.fill" : "flashlight.off.fill")
                        .foregroundStyle(.white)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)

            // Camera
            DateCameraView(
                onDate: { date in
                    detectedDate = date
                    scanningActive = false
                    let c = Calendar.current.dateComponents([.day, .month, .year], from: date)
                    selectedDay   = c.day   ?? selectedDay
                    selectedMonth = c.month ?? selectedMonth
                    selectedYear  = c.year  ?? selectedYear
                },
                torchOn: $torchOn,
                scanningActive: $scanningActive
            )
            .frame(height: 140)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .padding(.horizontal, 14)

            // State chip
            Group {
                if let found = detectedDate {
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(S.dateFoundLabel).font(.caption2).foregroundStyle(.secondary)
                            Text(found, format: .dateTime.day().month(.wide).year())
                                .font(.subheadline).bold()
                        }
                        Spacer()
                    }
                    .padding(12)
                    .background(.green.opacity(0.1), in: RoundedRectangle(cornerRadius: Theme.Radius.card))
                    .overlay(RoundedRectangle(cornerRadius: Theme.Radius.card).stroke(.green.opacity(0.3)))
                    .padding(.horizontal, 14)
                } else {
                    Text(S.noDateYet)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 8)
                }
            }
            .padding(.top, 10)

            Text(S.adjustBelow)
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .padding(.top, 6)

            // 3-column wheel picker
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
                    ForEach(currentYear...(currentYear + 6), id: \.self) { Text("\($0)").tag($0) }
                }
                .pickerStyle(.wheel)
                .frame(maxWidth: .infinity)
            }
            .frame(height: 140)
            .padding(.horizontal, 14)

            // Primary CTA
            Button {
                guard let date = wheelDate else { return }
                onDate(date)
            } label: {
                Text(S.useThisDate)
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(.green, in: RoundedRectangle(cornerRadius: Theme.Radius.button))
                    .foregroundStyle(.black)
            }
            .padding(.horizontal, 14)

            Button {
                detectedDate   = nil
                scanningActive = true
            } label: {
                Text(S.scanAgainShort)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 6)

            Button(S.enterManually) { showManualEntry = true }
                .font(.footnote)
                .foregroundStyle(Color.accentColor)
                .padding(.top, 4)
                .padding(.bottom, 16)
        }
        .background(.black)
        .sheet(isPresented: $showManualEntry) {
            ManualDateEntrySheet { date in
                showManualEntry = false
                onDate(date)
            }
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
