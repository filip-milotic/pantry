import SwiftUI

// MARK: - Navigation steps

private enum AddStep: Hashable {
    case barcode(ItemType)
    case dateScanner
    case itemForm
    case receipt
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

    var body: some View {
        NavigationStack(path: $path) {
            ScanFlowView(
                onSelect: startBarcodeFlow(_:),
                onReceipt: { path.append(.receipt) },
                onCancel: { dismiss() }
            )
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: AddStep.self, destination: destination(for:))
        }
    }

    // MARK: - Destinations

    @ViewBuilder
    private func destination(for step: AddStep) -> some View {
        switch step {
        case .barcode(let type):
            ScannerView(
                itemType: type,
                onBarcode: { code in scanBarcode(code, type: type) },
                onSkip:    { skipBarcode(type: type) }
            )
            .toolbar(.hidden, for: .navigationBar)

        case .dateScanner:
            DateCompletionView(
                onDate:   { date in scannedDate = date; path.append(.itemForm) },
                onCancel: { path.removeLast() }
            )
            .toolbar(.hidden, for: .navigationBar)

        case .itemForm:
            AddItemView(
                itemType:        itemType,
                initialBarcode:  scannedBarcode,
                initialProduct:  scannedProduct,
                initialDate:     scannedDate,
                onSave:          { _ in dismiss() }
            )

        case .receipt:
            ReceiptScannerView(
                onImage:  { _ in dismiss() },
                onCancel: { path.removeLast() }
            )
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    // MARK: - Transitions

    private func startBarcodeFlow(_ type: ItemType) {
        itemType = type
        scannedBarcode = ""
        scannedProduct = nil
        scannedDate = nil
        path.append(.barcode(type))
    }

    private func scanBarcode(_ code: String, type: ItemType) {
        scannedBarcode = code
        Task {
            scannedProduct = await OpenFoodFactsService.lookup(barcode: code)
            advanceAfterBarcode(type: type)
        }
    }

    private func skipBarcode(type: ItemType) {
        scannedBarcode = ""
        scannedProduct = nil
        advanceAfterBarcode(type: type)
    }

    private func advanceAfterBarcode(type: ItemType) {
        switch type {
        case .hasDate:                  path.append(.dateScanner)
        case .freshProduce, .frozen:    path.append(.itemForm)
        }
    }
}
