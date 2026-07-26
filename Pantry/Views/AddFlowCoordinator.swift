import SwiftUI

// MARK: - Navigation steps

private enum AddStep: Hashable {
    case barcode(ItemType)
    /// Carries its own type so the destination never depends on separately
    /// updated state that may not have propagated yet.
    case itemForm(ItemType)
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
                onSelect: start(_:),
                onCancel: { dismiss() }
            )
            .navigationDestination(for: AddStep.self, destination: destination(for:))
        }
        .tint(Color.pantryAccent)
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
