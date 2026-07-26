import SwiftUI

// MARK: - Navigation steps

private enum AddStep: Hashable {
    case barcode(ItemType)
    /// Carries its own type so the destination never depends on separately
    /// updated state that may not have propagated yet.
    case itemForm(ItemType)
    case receiptSource
    case receiptCamera
    case kivra
}

// MARK: - Coordinator

/// Single fullScreenCover entry point for the entire add-item flow.
/// Owns a NavigationStack so each step slides in/out naturally.
/// All inter-step data lives here — no global state, no chained sheets.
struct AddFlowCoordinator: View {
    @Environment(\.dismiss) private var dismiss
    @State private var path: [AddStep] = []

    @State private var itemType: ItemType = .hasDate
    @State private var scannedBarcode = ""
    @State private var scannedProduct: OFFProduct? = nil
    @State private var scannedDate: Date? = nil

    @Environment(\.modelContext) private var modelContext
    @State private var isReadingReceipt = false
    @State private var receiptItems: [PantryItem] = []
    @State private var receiptError: String? = nil

    var body: some View {
        NavigationStack(path: $path) {
            ScanFlowView(
                onSelect: start(_:),
                onReceipt: { path.append(.receiptSource) },
                onCancel: { dismiss() }
            )
            .navigationDestination(for: AddStep.self, destination: destination(for:))
        }
        .tint(Color.pantryAccent)
        .overlay {
            if isReadingReceipt {
                ZStack {
                    Color.black.opacity(0.35).ignoresSafeArea()
                    VStack(spacing: 14) {
                        ProgressView()
                        Text(S.readingReceipt).font(.subheadline)
                    }
                    .padding(28)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
            }
        }
        .fullScreenCover(isPresented: .constant(!receiptItems.isEmpty)) {
            ReceiptTriageView(items: receiptItems) {
                receiptItems = []
                dismiss()
            }
        }
        .alert(S.receiptFailTitle, isPresented: .constant(receiptError != nil)) {
            Button(S.ok) { receiptError = nil }
        } message: {
            Text(receiptError ?? "")
        }
    }

    // MARK: - Destinations

    @ViewBuilder
    private func destination(for step: AddStep) -> some View {
        switch step {
        case .barcode(let type):
            ScannerView(
                itemType: type,
                onFinish: { code, date in finishScan(code, date) },
                onManualEntry: { finishScan(nil, nil) }
            )
            .toolbar(.hidden, for: .navigationBar)

        case .itemForm(let type):
            AddItemView(
                itemType:        type,
                initialBarcode:  scannedBarcode,
                initialProduct:  scannedProduct,
                initialDate:     scannedDate,
                embedInNavigationStack: false,
                onSave:          { _ in dismiss() }
            )

        case .receiptSource:
            ReceiptSourceView(
                onCamera: { path.append(.receiptCamera) },
                onKivra:  { path.append(.kivra) }
            )

        case .receiptCamera:
            ReceiptScannerView(
                onImage:  { image in readReceipt(image) },
                onCancel: { path.removeLast() }
            )
            .toolbar(.hidden, for: .navigationBar)

        case .kivra:
            KivraImportView()
        }
    }

    // MARK: - Receipt

    private func readReceipt(_ image: UIImage) {
        isReadingReceipt = true
        Task {
            defer { isReadingReceipt = false }
            do {
                let items = try await ReceiptImportService.shared
                    .importItems(from: image, into: modelContext)
                guard !items.isEmpty else {
                    receiptError = S.receiptNoItemsFound
                    return
                }
                receiptItems = items
            } catch {
                receiptError = error.localizedDescription
            }
        }
    }

    // MARK: - Transitions

    private func start(_ type: ItemType) {
        itemType       = type
        scannedBarcode = ""
        scannedProduct = nil
        scannedDate    = nil

        switch type {
        // Fresh produce has no barcode to scan — straight to manual entry.
        case .freshProduce:
            path.append(.itemForm(type))
        // Both of these start at the camera.
        case .hasDate, .frozen:
            path.append(.barcode(type))
        }
    }

    /// Single exit from the scanner. Either value may be absent — the form's own
    /// fields cover whatever wasn't captured.
    private func finishScan(_ code: String?, _ date: Date?) {
        scannedBarcode = code ?? ""
        scannedDate    = date

        guard let code, !code.isEmpty else {
            path.append(.itemForm(itemType))
            return
        }

        Task {
            scannedProduct = await OpenFoodFactsService.lookup(barcode: code)
            path.append(.itemForm(itemType))
        }
    }
}
