import SwiftUI

// MARK: - Toast content

/// A transient message with up to two actions. Built as a value so callers can
/// swap the whole thing in one assignment rather than juggling several pieces of
/// state.
struct ToastContent: Equatable {
    var message: String
    var actionTitle: String?
    var undoTitle: String?

    /// Identity so a replacing toast restarts the dismissal timer.
    let id = UUID()

    static func == (lhs: ToastContent, rhs: ToastContent) -> Bool { lhs.id == rhs.id }
}

// MARK: - Presentation

private struct PantryToastModifier: ViewModifier {
    @Binding var toast: ToastContent?
    let onAction: () -> Void
    let onUndo: () -> Void

    /// Clears above the bottom bar's 64pt button plus its 20pt inset.
    private let bottomInset: CGFloat = 100
    private let duration: Duration = .seconds(4)

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if let toast {
                    bar(for: toast)
                        .padding(.horizontal, 20)
                        .padding(.bottom, bottomInset)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        // Keyed on the toast's identity so a replacement restarts
                        // the countdown instead of inheriting the old one.
                        .task(id: toast.id) {
                            try? await Task.sleep(for: duration)
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                                self.toast = nil
                            }
                        }
                }
            }
            .animation(.spring(response: 0.32, dampingFraction: 0.85), value: toast)
    }

    private func bar(for toast: ToastContent) -> some View {
        HStack(spacing: 12) {
            Text(toast.message)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Color.pantryText)
                .lineLimit(2)

            Spacer(minLength: 0)

            if let undoTitle = toast.undoTitle {
                Button(undoTitle) {
                    onUndo()
                    dismiss()
                }
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.pantryTextMuted)
                .buttonStyle(.plain)
            }

            if let actionTitle = toast.actionTitle {
                Button(actionTitle) {
                    onAction()
                }
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.pantryAccent)
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .background {
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay {
                    Capsule().strokeBorder(Color.white.opacity(0.30), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.14), radius: 16, y: 6)
        }
    }

    private func dismiss() {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) { toast = nil }
    }
}

extension View {
    /// Presents a transient bar above the bottom bar. The modifier owns its own
    /// dismissal timing, so callers only set and clear `toast`.
    func pantryToast(
        _ toast: Binding<ToastContent?>,
        onAction: @escaping () -> Void = {},
        onUndo: @escaping () -> Void = {}
    ) -> some View {
        modifier(PantryToastModifier(toast: toast, onAction: onAction, onUndo: onUndo))
    }
}
