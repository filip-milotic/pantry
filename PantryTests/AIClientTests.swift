import Testing
@testable import Pantry

struct AIClientTests {

    @Test func infersGeminiFromKeyPrefix() {
        #expect(AIClient(apiKey: "AIzaSyABC").provider == .gemini)
    }

    @Test func infersOpenAIFromKeyPrefix() {
        #expect(AIClient(apiKey: "sk-proj-ABC").provider == .openAI)
    }

    @Test func unknownPrefixHasNoProvider() {
        #expect(AIClient(apiKey: "hunter2").provider == nil)
        #expect(AIClient(apiKey: "").provider == nil)
    }

    @Test func stripsJSONCodeFences() {
        let fenced = "```json\n{\"items\":[]}\n```"
        #expect(AIClient.stripFences(fenced) == "{\"items\":[]}")
    }

    @Test func stripsBareCodeFences() {
        #expect(AIClient.stripFences("```\n{\"a\":1}\n```") == "{\"a\":1}")
    }

    @Test func leavesUnfencedTextAlone() {
        #expect(AIClient.stripFences("  {\"a\":1}  ") == "{\"a\":1}")
    }
}
