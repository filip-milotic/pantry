import UIKit
import UniformTypeIdentifiers

class ShareViewController: UIViewController {

    private let appGroupID = "group.pantry.shared"
    private var didFinish  = false
    private var statusLabel: UILabel?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor.systemBackground
        statusLabel = showLoadingUI()
        DispatchQueue.main.asyncAfter(deadline: .now() + 15) { [weak self] in
            self?.setStatus("Timeout — försök igen")
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                self?.finish(success: false)
            }
        }
        extractPDF()
    }

    // MARK: - UI

    @discardableResult
    private func showLoadingUI() -> UILabel {
        let stack = UIStackView()
        stack.axis = .vertical; stack.alignment = .center; stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false

        let icon = UIImageView(image: UIImage(systemName: "basket.fill"))
        icon.tintColor = UIColor(red: 0.76, green: 0.54, blue: 0.12, alpha: 1)
        icon.contentMode = .scaleAspectFit
        icon.widthAnchor.constraint(equalToConstant: 48).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 48).isActive = true

        let label = UILabel()
        label.text = "Importerar kvitto…"
        label.font = .systemFont(ofSize: 17, weight: .medium)
        label.textColor = .label; label.textAlignment = .center
        label.numberOfLines = 0

        let spinner = UIActivityIndicatorView(style: .medium)
        spinner.startAnimating()

        [icon, label, spinner].forEach { stack.addArrangedSubview($0) }
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -24)
        ])
        return label
    }

    private func setStatus(_ text: String) {
        DispatchQueue.main.async { self.statusLabel?.text = text }
    }

    // MARK: - Extraction

    private func extractPDF() {
        let providers = (extensionContext?.inputItems ?? [])
            .compactMap { $0 as? NSExtensionItem }
            .flatMap { $0.attachments ?? [] }

        guard !providers.isEmpty else {
            setStatus("Ingen bilaga hittades")
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self.finish(success: false) }
            return
        }

        let provider = providers[0]
        let ranked   = ["com.adobe.pdf", "public.file-url", "public.data", "public.item"]
        let typeID   = ranked.first { provider.hasItemConformingToTypeIdentifier($0) }
                       ?? provider.registeredTypeIdentifiers.first
                       ?? "com.adobe.pdf"

        setStatus("Läser PDF (\(typeID))…")

        // Try all three loading APIs. The first to succeed wins via complete().
        // loadItem  — returns URL or Data directly
        provider.loadItem(forTypeIdentifier: typeID, options: nil) { [weak self] (item: NSSecureCoding?, _) in
            guard let self else { return }
            if let data = self.dataFrom(item: item), data.count > 4 {
                self.setStatus("Sparar (loadItem)…")
                self.complete(with: data); return
            }
            // loadFileRepresentation — copies file to temp dir accessible by extension
            provider.loadFileRepresentation(forTypeIdentifier: typeID) { [weak self] url, _ in
                guard let self else { return }
                if let url, let data = try? Data(contentsOf: url), data.count > 4 {
                    self.setStatus("Sparar (fileRep)…")
                    self.complete(with: data); return
                }
                // Try with public.file-url explicitly as a last resort
                if provider.hasItemConformingToTypeIdentifier("public.file-url") {
                    provider.loadFileRepresentation(forTypeIdentifier: "public.file-url") { [weak self] url, _ in
                        guard let self else { return }
                        if let url, let data = try? Data(contentsOf: url), data.count > 4 {
                            self.setStatus("Sparar (fileURL)…")
                            self.complete(with: data); return
                        }
                        self.setStatus("Kunde inte läsa PDF")
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self.finish(success: false) }
                    }
                } else {
                    self.setStatus("Kunde inte läsa PDF")
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self.finish(success: false) }
                }
            }
        }
    }

    private func dataFrom(item: NSSecureCoding?) -> Data? {
        if let url = item as? URL {
            _ = url.startAccessingSecurityScopedResource()
            let d = try? Data(contentsOf: url)
            url.stopAccessingSecurityScopedResource()
            return d
        }
        if let d = item as? Data   { return d }
        if let d = item as? NSData { return d as Data }
        return nil
    }

    // MARK: - Handoff

    private func complete(with data: Data) {
        guard !didFinish else { return }

        guard let container = FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: appGroupID)
        else {
            setStatus("App Group ej tillgänglig")
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self.finish(success: false) }
            return
        }

        let dest = container.appendingPathComponent("pending_receipt.pdf")
        do {
            try data.write(to: dest, options: .atomic)
            setStatus("Klar! (\(data.count / 1024) kB)")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.finish(success: true) }
        } catch {
            setStatus("Skrivfel: \(error.localizedDescription)")
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self.finish(success: false) }
        }
    }

    private func finish(success: Bool) {
        guard !didFinish else { return }
        didFinish = true
        if success {
            extensionContext?.completeRequest(returningItems: [], completionHandler: nil)
        } else {
            extensionContext?.cancelRequest(withError: NSError(
                domain: "se.pantry.share", code: -1,
                userInfo: [NSLocalizedDescriptionKey: "Kunde inte läsa PDF"]))
        }
    }
}
