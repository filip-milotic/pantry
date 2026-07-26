import UIKit
import Vision
import PDFKit

struct ExtractedReceiptItem {
    var name: String
    var category: String
}

enum ReceiptExtractionError: LocalizedError {
    case noTextFound
    case noItemsFound
    case badResponse

    var errorDescription: String? {
        switch self {
        case .noTextFound:  return S.receiptFailMessage
        case .noItemsFound: return S.receiptNoItemsFound
        case .badResponse:  return S.receiptFailMessage
        }
    }
}

/// Which engine interpreted a receipt — surfaced so the UI can explain a poor result.
enum ExtractionTier: String {
    case apple, apiKey, heuristic
}

/// Receipt → line items. OCR always runs on-device; only the interpretation of
/// that text is routed to whichever AI tier the user picked in Settings.
struct AIExtractionService {

    private var selectedTier: String {
        UserDefaults.standard.string(forKey: "aiTier") ?? "localDB"
    }

    private var apiKey: String {
        UserDefaults.standard.string(forKey: "apiKey") ?? ""
    }

    // MARK: - Entry points

    func extract(from image: UIImage) async throws -> [ExtractedReceiptItem] {
        try await extractDetailed(from: image).items
    }

    func extractDetailed(from image: UIImage) async throws -> (items: [ExtractedReceiptItem], tier: ExtractionTier) {
        let text = try Self.recognizeText(in: image)
        return try await interpret(text)
    }

    func extractDetailed(fromPDF url: URL) async throws -> (items: [ExtractedReceiptItem], tier: ExtractionTier) {
        let text = try Self.text(fromPDF: url)
        return try await interpret(text)
    }

    // MARK: - Routing

    private func interpret(_ text: String) async throws -> (items: [ExtractedReceiptItem], tier: ExtractionTier) {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ReceiptExtractionError.noTextFound
        }

        // Apple Intelligence, when chosen and actually usable.
        if selectedTier == "apple", FoundationModelsInference.isAvailable {
            if let items = try? await FoundationModelsInference().extractItems(fromReceiptText: text),
               !items.isEmpty {
                return (items, .apple)
            }
        }

        // The user's own cloud key.
        if selectedTier == "apiKey", !apiKey.isEmpty {
            if let items = try? await CloudReceiptExtractor(apiKey: apiKey).extractItems(fromReceiptText: text),
               !items.isEmpty {
                return (items, .apiKey)
            }
        }

        // Always leave something usable rather than an empty triage list.
        let fallback = Self.heuristicItems(from: text)
        guard !fallback.isEmpty else { throw ReceiptExtractionError.noItemsFound }
        return (fallback, .heuristic)
    }

    // MARK: - OCR

    static func recognizeText(in image: UIImage) throws -> String {
        guard let cg = image.cgImage else { throw ReceiptExtractionError.noTextFound }

        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.recognitionLanguages = ["sv-SE", "en-US"]

        try VNImageRequestHandler(cgImage: cg, options: [:]).perform([request])

        let lines = (request.results as? [VNRecognizedTextObservation])?
            .compactMap { $0.topCandidates(1).first?.string } ?? []
        return lines.joined(separator: "\n")
    }

    static func text(fromPDF url: URL) throws -> String {
        guard let doc = PDFDocument(url: url) else { throw ReceiptExtractionError.noTextFound }

        // Kivra receipts carry a real text layer; fall back to OCR for scans.
        if let embedded = doc.string?.trimmingCharacters(in: .whitespacesAndNewlines),
           embedded.count > 40 {
            return embedded
        }

        var pages: [String] = []
        for index in 0..<min(doc.pageCount, 5) {
            guard let page = doc.page(at: index) else { continue }
            let bounds = page.bounds(for: .mediaBox)
            let scale: CGFloat = 2
            let renderer = UIGraphicsImageRenderer(
                size: CGSize(width: bounds.width * scale, height: bounds.height * scale)
            )
            let image = renderer.image { ctx in
                UIColor.white.setFill()
                ctx.fill(CGRect(origin: .zero, size: renderer.format.bounds.size))
                ctx.cgContext.scaleBy(x: scale, y: -scale)
                ctx.cgContext.translateBy(x: 0, y: -bounds.height)
                page.draw(with: .mediaBox, to: ctx.cgContext)
            }
            if let text = try? recognizeText(in: image) { pages.append(text) }
        }
        return pages.joined(separator: "\n")
    }

    // MARK: - Offline fallback

    /// No AI available: keep lines that look like product rows and drop the
    /// obvious receipt furniture. Deliberately conservative — triage lets the
    /// user delete anything wrong, but inventing names would be worse.
    static func heuristicItems(from text: String) -> [ExtractedReceiptItem] {
        let noise = [
            "total", "summa", "moms", "netto", "brutto", "kort", "kontant", "betalt",
            "öresavrundning", "oresavrundning", "kvitto", "org", "orgnr", "tel",
            "butik", "kassa", "kassör", "kassor", "datum", "tid", "bonus", "medlem",
            "rabatt", "återbäring", "aterbaring", "pant", "att betala", "kundnr",
            "terminal", "referens", "avrundning", "moms%", "vat", "subtotal"
        ]

        return text
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { line in
                let lower = line.lowercased()
                guard line.count >= 3, line.count <= 48 else { return false }
                guard !noise.contains(where: { lower.contains($0) }) else { return false }
                // Needs at least a couple of letters; pure price/quantity rows are noise.
                let letters = line.filter { $0.isLetter }
                return letters.count >= 3
            }
            .map { line in
                // Strip a trailing price such as "Mjölk 3% 24,90" or "Bröd  32.00 kr".
                let cleaned = line.replacingOccurrences(
                    of: #"\s+\d+[.,]\d{2}\s*(kr)?$"#,
                    with: "",
                    options: [.regularExpression, .caseInsensitive]
                ).trimmingCharacters(in: .whitespaces)
                return ExtractedReceiptItem(name: cleaned, category: "")
            }
            .filter { !$0.name.isEmpty }
    }
}

// MARK: - Cloud extraction

/// Uses the key the user pasted in Settings. Provider is inferred from the key
/// prefix, matching the format hint that Settings already shows.
struct CloudReceiptExtractor {
    let apiKey: String

    private enum Provider { case gemini, openAI }

    private var provider: Provider? {
        if apiKey.hasPrefix("AIza") { return .gemini }
        if apiKey.hasPrefix("sk-")  { return .openAI }
        return nil
    }

    private var prompt: String {
        """
        \(FoundationModelsInference.instructions)

        Reply with JSON only, no prose and no code fences, shaped exactly like:
        {"items":[{"name":"Mjölk 3%","category":"dairy"}]}

        Receipt text:

        """
    }

    private struct Payload: Decodable {
        struct Item: Decodable { let name: String; let category: String? }
        let items: [Item]
    }

    func extractItems(fromReceiptText text: String) async throws -> [ExtractedReceiptItem] {
        guard let provider else { throw ReceiptExtractionError.badResponse }
        let raw: String
        switch provider {
        case .gemini: raw = try await callGemini(prompt + text)
        case .openAI: raw = try await callOpenAI(prompt + text)
        }
        return try Self.decode(raw)
    }

    // MARK: Providers

    private func callGemini(_ input: String) async throws -> String {
        var request = URLRequest(url: URL(
            string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent?key=\(apiKey)"
        )!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "contents": [["parts": [["text": input]]]],
            "generationConfig": ["responseMimeType": "application/json"]
        ])

        let (data, _) = try await URLSession.shared.data(for: request)
        guard
            let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let candidates = root["candidates"] as? [[String: Any]],
            let content = candidates.first?["content"] as? [String: Any],
            let parts = content["parts"] as? [[String: Any]],
            let text = parts.first?["text"] as? String
        else { throw ReceiptExtractionError.badResponse }
        return text
    }

    private func callOpenAI(_ input: String) async throws -> String {
        var request = URLRequest(url: URL(string: "https://api.openai.com/v1/responses")!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "model": "gpt-4o-mini",
            "input": input
        ])

        let (data, _) = try await URLSession.shared.data(for: request)
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw ReceiptExtractionError.badResponse
        }
        // The Responses API exposes a flattened convenience field; fall back to
        // walking the output array when it isn't present.
        if let text = root["output_text"] as? String { return text }
        guard
            let output = root["output"] as? [[String: Any]],
            let content = output.first(where: { $0["type"] as? String == "message" })?["content"] as? [[String: Any]],
            let text = content.compactMap({ $0["text"] as? String }).first
        else { throw ReceiptExtractionError.badResponse }
        return text
    }

    // MARK: Decoding

    static func decode(_ raw: String) throws -> [ExtractedReceiptItem] {
        // Models sometimes wrap JSON in fences despite being told not to.
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("```") {
            cleaned = cleaned
                .replacingOccurrences(of: #"^```(json)?"#, with: "", options: .regularExpression)
                .replacingOccurrences(of: #"```$"#, with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard let data = cleaned.data(using: .utf8),
              let payload = try? JSONDecoder().decode(Payload.self, from: data) else {
            throw ReceiptExtractionError.badResponse
        }
        return payload.items.map {
            ExtractedReceiptItem(name: $0.name, category: $0.category ?? "")
        }
    }
}
