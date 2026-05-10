import Vision
import CoreImage

enum ExpiryDateParser {

    // Parse candidate date strings from raw recognized text.
    // Returns the best candidate Date, or nil if nothing plausible found.
    static func parse(from recognizedText: [String]) -> Date? {
        let joined = recognizedText.joined(separator: " ")
        return bestDate(from: joined)
    }

    // Called with a CVPixelBuffer from AVFoundation; runs Vision synchronously on a background queue.
    static func parse(from pixelBuffer: CVPixelBuffer) -> Date? {
        var result: Date?
        let request = VNRecognizeTextRequest { req, _ in
            let strings = (req.results as? [VNRecognizedTextObservation])?
                .compactMap { $0.topCandidates(1).first?.string } ?? []
            result = parse(from: strings)
        }
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false

        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, options: [:])
        try? handler.perform([request])
        return result
    }

    // MARK: - Private

    private static func bestDate(from text: String) -> Date? {
        let candidates = [
            tryDMY(text),
            tryISO(text),
            trySlash(text),
            tryMonthYear(text),
        ].compactMap { $0 }

        let now = Date()
        let fiveYears = Calendar.current.date(byAdding: .year, value: 5, to: now)!
        return candidates.first { $0 >= now && $0 <= fiveYears }
    }

    private static let locale = Locale(identifier: "en_US_POSIX")

    private static func tryDMY(_ text: String) -> Date? {
        let pattern = #"(\d{1,2})\s+([A-Za-z]{3,})\s+(\d{2,4})"#
        guard let m = text.range(of: pattern, options: .regularExpression) else { return nil }
        let matched = String(text[m])
        for fmt in ["d MMM yyyy", "d MMM yy", "d MMMM yyyy"] {
            let f = DateFormatter(); f.locale = locale; f.dateFormat = fmt
            if let d = f.date(from: matched) { return d }
        }
        return nil
    }

    private static func tryISO(_ text: String) -> Date? {
        let pattern = #"\d{4}-\d{2}-\d{2}"#
        guard let m = text.range(of: pattern, options: .regularExpression) else { return nil }
        let f = ISO8601DateFormatter(); f.formatOptions = [.withFullDate]
        return f.date(from: String(text[m]))
    }

    private static func trySlash(_ text: String) -> Date? {
        let pattern = #"(\d{1,2})[/.](\d{1,2})[/.](\d{2,4})"#
        guard let m = text.range(of: pattern, options: .regularExpression) else { return nil }
        let matched = String(text[m])
        for fmt in ["dd/MM/yyyy", "dd/MM/yy", "dd.MM.yyyy", "dd.MM.yy"] {
            let f = DateFormatter(); f.locale = locale; f.dateFormat = fmt
            if let d = f.date(from: matched) { return d }
        }
        return nil
    }

    private static func tryMonthYear(_ text: String) -> Date? {
        let pattern = #"([A-Za-z]{3,})\s+(\d{4})"#
        guard let m = text.range(of: pattern, options: .regularExpression) else { return nil }
        let matched = String(text[m])
        for fmt in ["MMM yyyy", "MMMM yyyy"] {
            let f = DateFormatter(); f.locale = locale; f.dateFormat = fmt
            if let d = f.date(from: matched) { return d }
        }
        return nil
    }
}
