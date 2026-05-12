import SwiftUI

// MARK: - Flow state

private enum AddStep {
    case picker
    case scanner(ItemType)
    case dateScanner(ItemType, String, OFFProduct?)   // type, barcode, product
    case form(ItemType, String, OFFProduct?, Date?)   // type, barcode, product, date
    case receiptScanner
}

// MARK: - Coordinator

/// Owns the entire add-item flow in one fullScreenCover, avoiding
/// inter-sheet timing issues from chaining multiple presentations.
struct AddFlowCoordinator: View {
    var onDismiss: () -> Void

    @State private var step: AddStep = .picker

    var body: some View {
        ZStack {
            switch step {
            case .picker:
                ScanFlowView(
                    onSelect: { type in step = .scanner(type) },
                    onReceipt: { step = .receiptScanner },
                    onCancel:  { onDismiss() }
                )

            case .scanner(let type):
                ScannerView(
                    itemType: type,
                    onBarcode: { code in
                        Task {
                            let product = await OpenFoodFactsService.lookup(barcode: code)
                            if type == .hasDate {
                                step = .dateScanner(type, code, product)
                            } else {
                                step = .form(type, code, product, nil)
                            }
                        }
                    },
                    onSkip: {
                        if type == .hasDate {
                            step = .dateScanner(type, "", nil)
                        } else {
                            step = .form(type, "", nil, nil)
                        }
                    }
                )
                .transition(.opacity)

            case .dateScanner(let type, let barcode, let product):
                DateCompletionView(
                    onDate: { date in
                        step = .form(type, barcode, product, date)
                    },
                    onCancel: { step = .scanner(type) }
                )
                .transition(.opacity)

            case .form(let type, let barcode, let product, let date):
                AddItemView(
                    itemType: type,
                    initialBarcode: barcode,
                    initialProduct: product,
                    initialDate: date,
                    onSave: { _ in onDismiss() }
                )
                .transition(.move(edge: .bottom))

            case .receiptScanner:
                ReceiptScannerView(
                    onImage: { _ in onDismiss() },
                    onCancel: { step = .picker }
                )
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: stepID)
    }

    private var stepID: Int {
        switch step {
        case .picker:        return 0
        case .scanner:       return 1
        case .dateScanner:   return 2
        case .form:          return 3
        case .receiptScanner: return 4
        }
    }
}
