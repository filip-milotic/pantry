import Foundation

/// Transport for the user's own cloud key. Shared by receipt extraction and
/// recipe generation: both send a prompt and get text back, and neither should
/// own a second copy of this.
struct AIClient {

    enum Provider { case gemini, openAI }

    enum Failure: LocalizedError {
        case noProvider
        case badResponse

        var errorDescription: String? {
            switch self {
            case .noProvider:  return S.apiKeyUnknownType
            case .badResponse: return S.aiBadResponse
            }
        }
    }

    let apiKey: String
    /// Generation can hang on a slow network; callers must not spin forever.
    var timeout: TimeInterval = 30

    var provider: Provider? {
        if apiKey.hasPrefix("AIza") { return .gemini }
        if apiKey.hasPrefix("sk-")  { return .openAI }
        return nil
    }

    /// Sends `prompt`, returns the model's raw text.
    func complete(_ prompt: String, expectingJSON: Bool = true) async throws -> String {
        guard let provider else { throw Failure.noProvider }
        switch provider {
        case .gemini: return try await callGemini(prompt, expectingJSON: expectingJSON)
        case .openAI: return try await callOpenAI(prompt)
        }
    }

    // MARK: Providers

    private func callGemini(_ input: String, expectingJSON: Bool) async throws -> String {
        var request = URLRequest(url: URL(
            string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent?key=\(apiKey)"
        )!)
        request.httpMethod = "POST"
        request.timeoutInterval = timeout
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        var body: [String: Any] = ["contents": [["parts": [["text": input]]]]]
        if expectingJSON {
            body["generationConfig"] = ["responseMimeType": "application/json"]
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, _) = try await URLSession.shared.data(for: request)
        guard
            let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let candidates = root["candidates"] as? [[String: Any]],
            let content = candidates.first?["content"] as? [String: Any],
            let parts = content["parts"] as? [[String: Any]],
            let text = parts.first?["text"] as? String
        else { throw Failure.badResponse }
        return text
    }

    private func callOpenAI(_ input: String) async throws -> String {
        var request = URLRequest(url: URL(string: "https://api.openai.com/v1/responses")!)
        request.httpMethod = "POST"
        request.timeoutInterval = timeout
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "model": "gpt-4o-mini",
            "input": input
        ])

        let (data, _) = try await URLSession.shared.data(for: request)
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw Failure.badResponse
        }
        // The Responses API exposes a flattened convenience field; fall back to
        // walking the output array when it isn't present.
        if let text = root["output_text"] as? String { return text }
        guard
            let output = root["output"] as? [[String: Any]],
            let content = output.first(where: { $0["type"] as? String == "message" })?["content"] as? [[String: Any]],
            let text = content.compactMap({ $0["text"] as? String }).first
        else { throw Failure.badResponse }
        return text
    }

    // MARK: Response cleanup

    /// Models wrap JSON in code fences despite being told not to.
    static func stripFences(_ raw: String) -> String {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleaned.hasPrefix("```") else { return cleaned }
        cleaned = cleaned
            .replacingOccurrences(of: #"^```(json)?"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"```$"#, with: "", options: .regularExpression)
        return cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
