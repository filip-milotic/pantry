import SwiftUI
import UIKit

// MARK: - Source picker

/// Camera or Kivra PDF. Same row idiom as ScanFlowView so the add flow reads
/// as one continuous chain.
struct ReceiptSourceView: View {
    let onCamera: () -> Void
    let onKivra: () -> Void

    @State private var pressedRow: Int? = nil

    var body: some View {
        ZStack {
            Color(.systemGroupedBackground).ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer()

                Text(S.receiptSourceTitle)
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 28)

                VStack(spacing: 10) {
                    row(index: 0,
                        icon: "camera.viewfinder",
                        iconColor: .pantryAccent,
                        iconBg: .pantryAccentBg,
                        title: S.receiptCamera,
                        subtitle: S.receiptCameraSub,
                        action: onCamera)

                    row(index: 1,
                        icon: "doc.text.fill",
                        iconColor: .pantryFresh,
                        iconBg: .pantryFreshBg,
                        title: S.receiptKivra,
                        subtitle: S.receiptKivraSub,
                        action: onKivra)
                }
                .padding(.horizontal, 20)

                Spacer()
                Spacer()
            }
        }
        .navigationTitle(S.scanReceipt)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(
        index: Int,
        icon: String,
        iconColor: Color,
        iconBg: Color,
        title: String,
        subtitle: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 16) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(iconBg)
                        .frame(width: 54, height: 54)
                    Image(systemName: icon)
                        .font(.system(size: 23, weight: .medium))
                        .foregroundStyle(iconColor)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color(.tertiaryLabel))
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
            )
            .scaleEffect(pressedRow == index ? 0.97 : 1.0)
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    withAnimation(.easeOut(duration: 0.1)) { pressedRow = index }
                }
                .onEnded { _ in
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { pressedRow = nil }
                }
        )
    }
}

// MARK: - Kivra instructions

/// Kivra has no import API — the PDF arrives through the iOS share sheet and
/// PantryShare. This screen just explains that round trip.
struct KivraImportView: View {
    @State private var showNotInstalled = false

    private static let candidateSchemes = ["kivra://", "se.kivra.app://"]

    var body: some View {
        ZStack {
            Color(.systemGroupedBackground).ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(Color.pantryAccentBg)
                            .frame(width: 68, height: 68)
                        Image(systemName: "doc.text.fill")
                            .font(.system(size: 30, weight: .medium))
                            .foregroundStyle(Color.pantryAccent)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 12)
                    .padding(.bottom, 20)

                    Text(S.kivraIntro)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, 20)

                    VStack(alignment: .leading, spacing: 16) {
                        step(1, S.kivraStep1)
                        step(2, S.kivraStep2)
                        step(3, S.kivraStep3)
                        step(4, S.kivraStep4)
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(Color(.secondarySystemGroupedBackground))
                    )

                    Button(action: openKivra) {
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.up.forward.app.fill")
                            Text(S.kivraOpenButton)
                        }
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(Color.pantryAccent)
                        )
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 24)

                    if showNotInstalled {
                        Text(S.kivraNotInstalled)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 10)
                    }
                }
                .padding(20)
            }
        }
        .navigationTitle(S.kivraTitle)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func step(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Text("\(number)")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Color.pantryAccent)
                .frame(width: 28, height: 28)
                .background(Circle().fill(Color.pantryAccentBg))
            Text(text)
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    private func openKivra() {
        for scheme in Self.candidateSchemes {
            if let url = URL(string: scheme), UIApplication.shared.canOpenURL(url) {
                UIApplication.shared.open(url)
                return
            }
        }
        // Not installed (or the scheme isn't declared) — send them to the store page.
        if let store = URL(string: "https://apps.apple.com/se/app/kivra/id931927541") {
            UIApplication.shared.open(store)
        }
        showNotInstalled = true
    }
}
