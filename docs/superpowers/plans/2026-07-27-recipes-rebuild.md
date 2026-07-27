# Recipes Page Rebuild — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Rebuild the empty Recipes tab into a page that suggests recipes from expiring pantry items, browses the whole pantry, accepts a free prompt on AI tiers, and lets you cook, shop, save and share the result.

**Architecture:** Five focused units replace the stubbed `RecipeService` — `RecipeCatalog` (bundled JSON), `RecipeMatcher` (pure ranking logic, unit tested), `AIClient` (shared Gemini/OpenAI transport, also used by receipt import), `RecipeGenerator` (three-tier routing), and `RecipeStore` (`@Observable` orchestration). The page paints from local matching synchronously, then optionally enriches from an AI tier.

**Tech Stack:** SwiftUI, SwiftData (+CloudKit), Swift Testing, FoundationModels, CryptoKit, Xcode 26 / Swift 6.3, iOS 26 target.

**Spec:** `docs/superpowers/specs/2026-07-27-recipes-design.md`

---

## Before you start

Read the spec. Then read these files, because every task below builds on their conventions:

- `Pantry/Localization/Strings.swift` — every user-facing string is `S.something` returning `isSv ? "svenska" : "English"`. Never hardcode a display string.
- `Pantry/Theme.swift` — the palette (`Color.pantryAccent`, `.pantryFresh`, `.pantryTextMuted`, …) and `PantryShared` (app group ID, schema, container).
- `Pantry/Services/AIExtractionService.swift` — the three-tier pattern this feature mirrors.
- `Pantry/Views/HomeView.swift:552` (`logAndRemove`) — the consume-and-undo machinery reused by "Jag lagade den här".

### How this Xcode project handles new files

`Pantry.xcodeproj` uses `objectVersion = 70`. The `PantryWidgets` and `PantryShare` targets use synchronised folder groups, **but the main `Pantry` target does not** — it lists every file individually in four places. Dropping a `.swift` file on disk does **not** add it to the build.

Task 1 builds a script to do that correctly. Use it for every new app source file. Do not hand-edit `project.pbxproj`.

### Test commands

```bash
xcodebuild test -project Pantry.xcodeproj -scheme Pantry \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:PantryTests 2>&1 | tail -30
```

Add `/ClassName/testName` to narrow. Builds:

```bash
xcodebuild build -project Pantry.xcodeproj -scheme Pantry \
  -destination 'platform=iOS Simulator,name=iPhone 17' 2>&1 | tail -20
```

---

# Phase 1 — Tooling and the test target

## Task 1: Script for adding files to the Xcode project

**Files:**
- Create: `scripts/xcadd.py`

The script inserts a new file beside an existing "anchor" file that is already in the project, in all four places the pbxproj needs. Anchoring avoids parsing the group hierarchy.

- [ ] **Step 1: Write the script**

```python
#!/usr/bin/env python3
"""Add a Swift file to the Pantry target of Pantry.xcodeproj.

Usage:  scripts/xcadd.py <new-file-name.swift> <anchor-file-name.swift>

The new file is inserted next to the anchor in the PBXBuildFile section, the
PBXFileReference section, the anchor's group children list, and the Sources
build phase. The file must already exist on disk in the same directory as the
anchor. Idempotent: adding a file that is already present is a no-op.
"""
import re
import sys
import uuid
from pathlib import Path

PBXPROJ = Path("Pantry.xcodeproj/project.pbxproj")


def new_uuid() -> str:
    """A 24-char uppercase hex id, the shape Xcode uses."""
    return uuid.uuid4().hex[:24].upper()


def main() -> int:
    if len(sys.argv) != 3:
        print(__doc__)
        return 2

    new_name, anchor = sys.argv[1], sys.argv[2]
    text = PBXPROJ.read_text()

    if f"/* {new_name} */" in text:
        print(f"{new_name} already in project — nothing to do")
        return 0

    build_re = re.compile(
        r"^\t\t([0-9A-F]{24}) /\* " + re.escape(anchor)
        + r" in Sources \*/ = \{isa = PBXBuildFile; fileRef = ([0-9A-F]{24}) .*$",
        re.M,
    )
    build_match = build_re.search(text)
    if not build_match:
        print(f"anchor {anchor} not found in PBXBuildFile section")
        return 1

    anchor_build_id, anchor_file_id = build_match.group(1), build_match.group(2)
    build_id, file_id = new_uuid(), new_uuid()

    # 1. PBXBuildFile entry, directly after the anchor's.
    text = text.replace(
        build_match.group(0),
        build_match.group(0)
        + f"\n\t\t{build_id} /* {new_name} in Sources */ = "
        f"{{isa = PBXBuildFile; fileRef = {file_id} /* {new_name} */; }};",
        1,
    )

    # 2. PBXFileReference entry.
    ref_re = re.compile(
        r"^\t\t" + anchor_file_id + r" /\* " + re.escape(anchor) + r" \*/ = \{isa = PBXFileReference;.*$",
        re.M,
    )
    ref_match = ref_re.search(text)
    if not ref_match:
        print(f"anchor {anchor} not found in PBXFileReference section")
        return 1
    text = text.replace(
        ref_match.group(0),
        ref_match.group(0)
        + f"\n\t\t{file_id} /* {new_name} */ = {{isa = PBXFileReference; "
        f"lastKnownFileType = sourcecode.swift; path = {new_name}; sourceTree = \"<group>\"; }};",
        1,
    )

    # 3. Group children list.
    child = f"\t\t\t\t{anchor_file_id} /* {anchor} */,"
    if child not in text:
        print("anchor not found in any group children list")
        return 1
    text = text.replace(child, child + f"\n\t\t\t\t{file_id} /* {new_name} */,", 1)

    # 4. Sources build phase.
    source = f"\t\t\t\t{anchor_build_id} /* {anchor} in Sources */,"
    if source not in text:
        print("anchor not found in Sources build phase")
        return 1
    text = text.replace(source, source + f"\n\t\t\t\t{build_id} /* {new_name} in Sources */,", 1)

    PBXPROJ.write_text(text)
    print(f"added {new_name} next to {anchor}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
```

- [ ] **Step 2: Make it executable and prove it works on a throwaway file**

```bash
chmod +x scripts/xcadd.py
printf 'enum XcaddProbe { static let ok = true }\n' > Pantry/Services/XcaddProbe.swift
python3 scripts/xcadd.py XcaddProbe.swift RecipeService.swift
```

Expected: `added XcaddProbe.swift next to RecipeService.swift`

- [ ] **Step 3: Build to confirm the project file is still valid**

```bash
xcodebuild build -project Pantry.xcodeproj -scheme Pantry -destination 'platform=iOS Simulator,name=iPhone 17' 2>&1 | tail -5
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 4: Remove the probe**

```bash
rm Pantry/Services/XcaddProbe.swift
git checkout Pantry.xcodeproj/project.pbxproj
```

- [ ] **Step 5: Commit**

```bash
git add scripts/xcadd.py
git commit -m "build: script for adding source files to the Pantry target"
```

---

## Task 2: Create the PantryTests target

**This task needs a human.** Creating a test target means new build configurations, a product reference, a target dependency, a `TEST_HOST` setting and a scheme edit. Scripting that against `project.pbxproj` is far riskier than thirty seconds in the Xcode UI, and there is no `xcodeproj` gem available (system Ruby here is 2.6, below what current versions need).

**Files:**
- Create: `PantryTests/` (by Xcode)
- Create: `PantryTests/RecipeCatalogTests.swift` (placeholder, replaced in Task 8)

- [ ] **Step 1: Ask the user to create the target**

Give them exactly this:

> In Xcode: **File → New → Target… → iOS → Unit Testing Bundle**.
> Product Name: `PantryTests`. Testing System: **Swift Testing**.
> Target to be Tested: `Pantry`. Team/organisation identifier: leave as offered.
> Then **File → Save**, and tell me when it's done.

Wait for confirmation. Do not proceed without it.

- [ ] **Step 2: Verify the target exists and is a synchronised group**

```bash
xcodebuild -list -project Pantry.xcodeproj | head -12
grep -c "PantryTests" Pantry.xcodeproj/project.pbxproj
```

Expected: `PantryTests` appears under Targets, and the grep count is greater than zero.

Xcode 26 creates new targets as `PBXFileSystemSynchronizedRootGroup`, so **test files added to disk from here on need no pbxproj edit** — `scripts/xcadd.py` is only for app sources. Confirm:

```bash
grep -A2 "PBXFileSystemSynchronizedRootGroup section" Pantry.xcodeproj/project.pbxproj | grep -c PantryTests
```

Expected: `1`. If it is `0`, the target lists files individually — say so and stop, because every later task assumes otherwise.

- [ ] **Step 3: Replace Xcode's placeholder test with a real one**

Delete whatever Xcode generated in `PantryTests/` and create `PantryTests/SmokeTests.swift`:

```swift
import Testing
@testable import Pantry

struct SmokeTests {
    @Test func testTargetCanSeeTheAppModule() {
        #expect(PantryShared.appGroupID == "group.pantry.shared")
    }
}
```

- [ ] **Step 4: Run it**

```bash
xcodebuild test -project Pantry.xcodeproj -scheme Pantry \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:PantryTests 2>&1 | tail -20
```

Expected: `** TEST SUCCEEDED **`

- [ ] **Step 5: Commit**

```bash
git add PantryTests Pantry.xcodeproj/project.pbxproj
git commit -m "test: add PantryTests unit test target"
```

---

# Phase 2 — Keychain and the shared AI client

## Task 3: Implement KeychainService

`Pantry/Services/KeychainService.swift` is currently three empty functions. It is already in the project, so no `xcadd.py` needed.

**Files:**
- Modify: `Pantry/Services/KeychainService.swift`
- Create: `PantryTests/KeychainServiceTests.swift`

- [ ] **Step 1: Write the failing test**

`PantryTests/KeychainServiceTests.swift`:

```swift
import Testing
@testable import Pantry

struct KeychainServiceTests {
    private let key = "pantry.test.key"

    @Test func savingThenLoadingReturnsTheValue() {
        KeychainService.delete(key: key)
        KeychainService.save(key: key, value: "AIzaTESTVALUE")
        #expect(KeychainService.load(key: key) == "AIzaTESTVALUE")
        KeychainService.delete(key: key)
    }

    @Test func savingTwiceOverwritesRatherThanFailing() {
        KeychainService.delete(key: key)
        KeychainService.save(key: key, value: "first")
        KeychainService.save(key: key, value: "second")
        #expect(KeychainService.load(key: key) == "second")
        KeychainService.delete(key: key)
    }

    @Test func loadingAnAbsentKeyReturnsNil() {
        KeychainService.delete(key: key)
        #expect(KeychainService.load(key: key) == nil)
    }

    @Test func deletingIsSafeWhenNothingIsStored() {
        KeychainService.delete(key: key)
        KeychainService.delete(key: key)
        #expect(KeychainService.load(key: key) == nil)
    }
}
```

- [ ] **Step 2: Run it and watch it fail**

```bash
xcodebuild test -project Pantry.xcodeproj -scheme Pantry \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:PantryTests/KeychainServiceTests 2>&1 | tail -20
```

Expected: FAIL — `load` currently returns `nil` unconditionally.

- [ ] **Step 3: Implement**

Replace `Pantry/Services/KeychainService.swift` entirely:

```swift
import Foundation
import Security

/// Small wrapper over the keychain for the single secret this app holds: the
/// user's own AI provider key. Deliberately silent on failure — a keychain that
/// refuses to store the key degrades the AI tiers, and callers already handle a
/// missing key, so there is nothing useful to surface.
enum KeychainService {

    private static let service = "pantry.ai"

    private static func query(_ key: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
    }

    static func save(key: String, value: String) {
        guard let data = value.data(using: .utf8) else { return }

        // Overwrite rather than fail with errSecDuplicateItem.
        SecItemDelete(query(key) as CFDictionary)

        var attributes = query(key)
        attributes[kSecValueData as String] = data
        // Readable only on this device, and only once unlocked after first boot.
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(attributes as CFDictionary, nil)
    }

    static func load(key: String) -> String? {
        var attributes = query(key)
        attributes[kSecReturnData as String] = true
        attributes[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: CFTypeRef?
        guard SecItemCopyMatching(attributes as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func delete(key: String) {
        SecItemDelete(query(key) as CFDictionary)
    }
}
```

- [ ] **Step 4: Run the tests**

```bash
xcodebuild test -project Pantry.xcodeproj -scheme Pantry \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:PantryTests/KeychainServiceTests 2>&1 | tail -20
```

Expected: `** TEST SUCCEEDED **`, 4 tests passing.

- [ ] **Step 5: Commit**

```bash
git add Pantry/Services/KeychainService.swift PantryTests/KeychainServiceTests.swift
git commit -m "feat(security): implement KeychainService over the Security framework"
```

---

## Task 4: Move the API key into the keychain

The key currently lives in `UserDefaults` under `"apiKey"`, read by `AIExtractionService` (line 37) and written by `SettingsView`. This task introduces one accessor, migrates any existing value, and repoints both call sites.

**Files:**
- Create: `Pantry/Services/AICredentials.swift`
- Create: `PantryTests/AICredentialsTests.swift`
- Modify: `Pantry/Services/AIExtractionService.swift:37-39`
- Modify: `Pantry/Views/SettingsView.swift` (the `apiKeyRow` area, around line 616)

- [ ] **Step 1: Write the failing test**

`PantryTests/AICredentialsTests.swift`:

```swift
import Foundation
import Testing
@testable import Pantry

struct AICredentialsTests {

    private func reset() {
        KeychainService.delete(key: AICredentials.keychainKey)
        UserDefaults.standard.removeObject(forKey: AICredentials.legacyDefaultsKey)
    }

    @Test func storesAndReadsBackAKey() {
        reset()
        AICredentials.store("AIzaABC")
        #expect(AICredentials.apiKey == "AIzaABC")
        reset()
    }

    @Test func absentKeyReadsAsEmpty() {
        reset()
        #expect(AICredentials.apiKey.isEmpty)
    }

    @Test func migratesAnExistingDefaultsValueAndClearsIt() {
        reset()
        UserDefaults.standard.set("sk-legacy", forKey: AICredentials.legacyDefaultsKey)

        AICredentials.migrateFromDefaultsIfNeeded()

        #expect(AICredentials.apiKey == "sk-legacy")
        #expect(UserDefaults.standard.string(forKey: AICredentials.legacyDefaultsKey) == nil)
        reset()
    }

    @Test func migrationDoesNotOverwriteAKeyAlreadyInTheKeychain() {
        reset()
        AICredentials.store("AIzaCURRENT")
        UserDefaults.standard.set("sk-stale", forKey: AICredentials.legacyDefaultsKey)

        AICredentials.migrateFromDefaultsIfNeeded()

        #expect(AICredentials.apiKey == "AIzaCURRENT")
        reset()
    }

    @Test func clearingRemovesTheKey() {
        reset()
        AICredentials.store("AIzaABC")
        AICredentials.clear()
        #expect(AICredentials.apiKey.isEmpty)
    }
}
```

- [ ] **Step 2: Run it and watch it fail**

```bash
xcodebuild test -project Pantry.xcodeproj -scheme Pantry \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:PantryTests/AICredentialsTests 2>&1 | tail -20
```

Expected: FAIL — `AICredentials` does not exist.

- [ ] **Step 3: Implement**

`Pantry/Services/AICredentials.swift`:

```swift
import Foundation

/// The one place the user's AI provider key is read or written.
///
/// The key used to live in UserDefaults, which is world-readable to anything
/// that can see the app container and gets swept into unencrypted backups.
/// `migrateFromDefaultsIfNeeded` moves an existing key across once, at launch.
enum AICredentials {

    static let keychainKey = "apiKey"
    static let legacyDefaultsKey = "apiKey"

    static var apiKey: String {
        KeychainService.load(key: keychainKey) ?? ""
    }

    static var hasKey: Bool { !apiKey.isEmpty }

    static func store(_ key: String) {
        KeychainService.save(key: keychainKey, value: key)
    }

    static func clear() {
        KeychainService.delete(key: keychainKey)
    }

    /// Idempotent. A key already in the keychain always wins — a stale
    /// UserDefaults value must never clobber the current one.
    static func migrateFromDefaultsIfNeeded() {
        guard let legacy = UserDefaults.standard.string(forKey: legacyDefaultsKey),
              !legacy.isEmpty else { return }

        if KeychainService.load(key: keychainKey) == nil {
            KeychainService.save(key: keychainKey, value: legacy)
        }
        UserDefaults.standard.removeObject(forKey: legacyDefaultsKey)
    }
}
```

- [ ] **Step 4: Add it to the project and run the tests**

```bash
python3 scripts/xcadd.py AICredentials.swift KeychainService.swift
xcodebuild test -project Pantry.xcodeproj -scheme Pantry \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:PantryTests/AICredentialsTests 2>&1 | tail -20
```

Expected: `** TEST SUCCEEDED **`, 5 tests passing.

- [ ] **Step 5: Repoint AIExtractionService**

In `Pantry/Services/AIExtractionService.swift`, replace:

```swift
    private var apiKey: String {
        UserDefaults.standard.string(forKey: "apiKey") ?? ""
    }
```

with:

```swift
    private var apiKey: String { AICredentials.apiKey }
```

- [ ] **Step 6: Repoint SettingsView**

In `Pantry/Views/SettingsView.swift`, find the `@AppStorage("apiKey")` declaration and the `apiKeyRow` that reads and writes it. Replace the `@AppStorage` property with local state backed by `AICredentials`:

```swift
    @State private var apiKeyField: String = AICredentials.apiKey
```

Wherever the row saved the key, call `AICredentials.store(apiKeyField)`; wherever it removed the key, call `AICredentials.clear()` and set `apiKeyField = ""`. Every read of the stored key becomes `AICredentials.apiKey`.

- [ ] **Step 7: Run the migration at launch**

In `Pantry/PantryApp.swift`, inside the `App`'s `init()`, add as the first line:

```swift
        AICredentials.migrateFromDefaultsIfNeeded()
```

- [ ] **Step 8: Verify no UserDefaults reads of the key survive**

```bash
grep -rn --include="*.swift" 'forKey: "apiKey"\|AppStorage("apiKey")' Pantry
```

Expected: only the two references inside `AICredentials.swift`.

- [ ] **Step 9: Build and test**

```bash
xcodebuild test -project Pantry.xcodeproj -scheme Pantry \
  -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:PantryTests 2>&1 | tail -20
```

Expected: `** TEST SUCCEEDED **`

- [ ] **Step 10: Manually verify the migration against a real value**

This is the risky change in the whole plan: a misfire silently drops a user with a working key to the heuristic tier. Verify by hand.

1. Launch the app in the simulator, go to Settings → AI & Recept, choose "Egen API-nyckel", paste `AIzaTESTKEY123`, save. (This writes via the new path.)
2. Stop the app. In a scratch build, temporarily set the legacy value before migration runs, by adding to `init()` above the migration call: `UserDefaults.standard.set("AIzaLEGACY", forKey: "apiKey")`, and clear the keychain via Settings → "Ta bort nyckel" first.
3. Relaunch. Settings should show a saved key, and it should be `AIzaLEGACY`.
4. Remove the temporary line.

Record the result in the commit message.

- [ ] **Step 11: Commit**

```bash
git add Pantry/Services/AICredentials.swift PantryTests/AICredentialsTests.swift \
        Pantry/Services/AIExtractionService.swift Pantry/Views/SettingsView.swift \
        Pantry/PantryApp.swift Pantry.xcodeproj/project.pbxproj
git commit -m "fix(security): store the AI key in the keychain, not UserDefaults"
```

---

## Task 5: Extract AIClient from CloudReceiptExtractor

`CloudReceiptExtractor` owns provider inference, two HTTP calls and fence stripping. `RecipeGenerator` needs all three. Lift them; leave receipt-specific prompting and decoding where they are.

**Files:**
- Create: `Pantry/Services/AIClient.swift`
- Create: `PantryTests/AIClientTests.swift`
- Modify: `Pantry/Services/AIExtractionService.swift:174-280`

- [ ] **Step 1: Write the failing test**

`PantryTests/AIClientTests.swift`:

```swift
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
```

- [ ] **Step 2: Run it and watch it fail**

```bash
xcodebuild test -project Pantry.xcodeproj -scheme Pantry \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:PantryTests/AIClientTests 2>&1 | tail -20
```

Expected: FAIL — `AIClient` does not exist.

- [ ] **Step 3: Implement**

`Pantry/Services/AIClient.swift`:

```swift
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
```

- [ ] **Step 4: Add the string it references**

In `Pantry/Localization/Strings.swift`, in the AI settings section:

```swift
    static var aiBadResponse:           String { isSv ? "Oväntat svar från AI-tjänsten."            : "Unexpected response from the AI service." }
```

- [ ] **Step 5: Rewrite CloudReceiptExtractor to use it**

In `Pantry/Services/AIExtractionService.swift`, replace the whole `CloudReceiptExtractor` struct (from `struct CloudReceiptExtractor {` to the end of the file) with:

```swift
/// Uses the key the user pasted in Settings. Transport lives in `AIClient`;
/// what stays here is the receipt-specific prompt and decoding.
struct CloudReceiptExtractor {
    let apiKey: String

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
        let raw = try await AIClient(apiKey: apiKey).complete(prompt + text)
        return try Self.decode(raw)
    }

    static func decode(_ raw: String) throws -> [ExtractedReceiptItem] {
        let cleaned = AIClient.stripFences(raw)
        guard let data = cleaned.data(using: .utf8),
              let payload = try? JSONDecoder().decode(Payload.self, from: data) else {
            throw ReceiptExtractionError.badResponse
        }
        return payload.items.map {
            ExtractedReceiptItem(name: $0.name, category: $0.category ?? "")
        }
    }
}
```

- [ ] **Step 6: Add to project, build and test**

```bash
python3 scripts/xcadd.py AIClient.swift AIExtractionService.swift
xcodebuild test -project Pantry.xcodeproj -scheme Pantry \
  -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:PantryTests 2>&1 | tail -20
```

Expected: `** TEST SUCCEEDED **`

- [ ] **Step 7: Commit**

```bash
git add Pantry/Services/AIClient.swift PantryTests/AIClientTests.swift \
        Pantry/Services/AIExtractionService.swift Pantry/Localization/Strings.swift \
        Pantry.xcodeproj/project.pbxproj
git commit -m "refactor(ai): extract AIClient so recipes and receipts share one transport"
```

---

# Phase 3 — The recipe domain

## Task 6: Bilingual Recipe model

Replaces the Swedish-only, step-less `Recipe`. Note the blurb is named `blurb` in Swift and `description` in JSON — a stored property called `description` shadows awkwardly against `CustomStringConvertible`.

**Files:**
- Modify: `Pantry/Models/RecipeModels.swift`
- Create: `PantryTests/RecipeModelTests.swift`

- [ ] **Step 1: Write the failing test**

`PantryTests/RecipeModelTests.swift`:

```swift
import Foundation
import Testing
@testable import Pantry

struct RecipeModelTests {

    private let json = """
    [
      {
        "id": "11111111-0003-0000-0000-000000000000",
        "name": { "sv": "Blåbärspannkakor", "en": "Blueberry pancakes" },
        "description": { "sv": "Fluffiga pannkakor.", "en": "Fluffy pancakes." },
        "ingredients": [
          { "sv": "blåbär", "en": "blueberries" },
          { "sv": "mjölk", "en": "milk" }
        ],
        "steps": { "sv": ["Vispa smeten.", "Grädda."], "en": ["Whisk the batter.", "Fry."] },
        "cookingTime": 20,
        "difficulty": "Enkel"
      },
      { "name": "this entry is malformed" }
    ]
    """

    @Test func decodesAWellFormedRecipe() throws {
        let recipes = try RecipeCatalog.decode(Data(json.utf8))
        #expect(recipes.count == 1)

        let recipe = try #require(recipes.first)
        #expect(recipe.name.sv == "Blåbärspannkakor")
        #expect(recipe.name.en == "Blueberry pancakes")
        #expect(recipe.ingredients.count == 2)
        #expect(recipe.ingredients[0].sv == "blåbär")
        #expect(recipe.steps.sv.count == 2)
        #expect(recipe.cookingTime == 20)
        #expect(recipe.difficulty == .easy)
    }

    @Test func dropsMalformedEntriesRatherThanFailingTheFile() throws {
        // The second entry has no ingredients, steps or times. One bad recipe
        // must never blank the page.
        #expect(try RecipeCatalog.decode(Data(json.utf8)).count == 1)
    }

    @Test func missingDifficultyDefaultsToEasy() throws {
        let minimal = """
        [{ "id": "11111111-0009-0000-0000-000000000000",
           "name": { "sv": "A", "en": "A" },
           "description": { "sv": "B", "en": "B" },
           "ingredients": [{ "sv": "salt", "en": "salt" }],
           "steps": { "sv": ["x"], "en": ["x"] },
           "cookingTime": 5 }]
        """
        let recipe = try #require(try RecipeCatalog.decode(Data(minimal.utf8)).first)
        #expect(recipe.difficulty == .easy)
    }

    @Test func ingredientTokenIsTheLowercasedSwedishName() {
        #expect(RecipeIngredient(sv: "Blåbär", en: "Blueberries").token == "blåbär")
    }
}
```

- [ ] **Step 2: Run it and watch it fail**

```bash
xcodebuild test -project Pantry.xcodeproj -scheme Pantry \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:PantryTests/RecipeModelTests 2>&1 | tail -20
```

Expected: FAIL — `RecipeCatalog` and `RecipeIngredient` do not exist.

- [ ] **Step 3: Rewrite RecipeModels.swift**

Replace `Pantry/Models/RecipeModels.swift` entirely:

```swift
import Foundation

// MARK: - Localised content

/// A string authored in both languages. Matching always reads `sv`; display
/// reads whichever the user is running.
struct LocalizedText: Codable, Hashable {
    let sv: String
    let en: String

    var resolved: String { S.isSv ? sv : en }
}

struct LocalizedSteps: Codable, Hashable {
    let sv: [String]
    let en: [String]

    var resolved: [String] { S.isSv ? sv : en }

    static let empty = LocalizedSteps(sv: [], en: [])
}

/// Display is localised; `token` is the Swedish form the matcher works in.
struct RecipeIngredient: Codable, Hashable, Identifiable {
    let sv: String
    let en: String

    var id: String { sv }
    var token: String { sv.lowercased() }
    var display: String { S.isSv ? sv : en }
}

// MARK: - Difficulty

enum RecipeDifficulty: String, Codable, CaseIterable {
    case easy = "Enkel"
    case medium = "Medel"
    case advanced = "Avancerad"

    var label: String {
        switch self {
        case .easy:     return S.difficultyEasy
        case .medium:   return S.difficultyMedium
        case .advanced: return S.difficultyAdvanced
        }
    }
}

// MARK: - Recipe

struct Recipe: Codable, Identifiable, Hashable {
    let id: UUID
    let name: LocalizedText
    let blurb: LocalizedText
    let ingredients: [RecipeIngredient]
    let steps: LocalizedSteps
    let cookingTime: Int
    let difficulty: RecipeDifficulty
    /// True for recipes composed by an AI tier. Not part of the bundled JSON.
    var isGenerated: Bool = false

    enum CodingKeys: String, CodingKey {
        case id, name, ingredients, steps, cookingTime, difficulty
        case blurb = "description"
    }

    init(
        id: UUID = UUID(),
        name: LocalizedText,
        blurb: LocalizedText,
        ingredients: [RecipeIngredient],
        steps: LocalizedSteps = .empty,
        cookingTime: Int,
        difficulty: RecipeDifficulty = .easy,
        isGenerated: Bool = false
    ) {
        self.id = id
        self.name = name
        self.blurb = blurb
        self.ingredients = ingredients
        self.steps = steps
        self.cookingTime = cookingTime
        self.difficulty = difficulty
        self.isGenerated = isGenerated
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
        name = try c.decode(LocalizedText.self, forKey: .name)
        blurb = try c.decode(LocalizedText.self, forKey: .blurb)
        ingredients = try c.decode([RecipeIngredient].self, forKey: .ingredients)
        steps = (try? c.decode(LocalizedSteps.self, forKey: .steps)) ?? .empty
        cookingTime = try c.decode(Int.self, forKey: .cookingTime)
        difficulty = (try? c.decode(RecipeDifficulty.self, forKey: .difficulty)) ?? .easy
        isGenerated = false
    }
}

// MARK: - Pantry snapshot

/// The matcher's view of the pantry — a value type, so ranking logic can be
/// tested without a ModelContainer.
struct PantryToken: Hashable {
    let name: String
    let category: String
    let daysUntilExpiry: Int

    /// How much rescuing this item is worth. Zero beyond a week out.
    var urgencyWeight: Int {
        switch daysUntilExpiry {
        case ..<1:   return 4   // expired or today
        case 1...2:  return 3
        case 3...4:  return 2
        case 5...7:  return 1
        default:     return 0
        }
    }
}

// MARK: - Suggestion

struct RecipeSuggestion: Identifiable, Hashable {
    let recipe: Recipe
    let matched: [RecipeIngredient]
    let missing: [RecipeIngredient]
    let rescuedItems: [PantryToken]
    let rescueScore: Int
    let coverage: Double

    var id: UUID { recipe.id }

    /// The most urgent item this recipe saves, for the card's rescue line.
    var mostUrgentItem: PantryToken? {
        rescuedItems.min { $0.daysUntilExpiry < $1.daysUntilExpiry }
    }
}

// MARK: - AI Tier

enum AITier: String, CaseIterable {
    case localDB            = "localDB"
    case appleIntelligence  = "apple"
    case apiKey             = "apiKey"

    static var current: AITier {
        AITier(rawValue: UserDefaults.standard.string(forKey: "aiTier") ?? "localDB") ?? .localDB
    }
}

// MARK: - Errors

enum RecipeError: LocalizedError {
    case bundleFileNotFound
    case decodingFailed(Error)
    case appleIntelligenceUnavailable
    case apiKeyMissing
    case invalidResponse
    case noRecipeSourceItems

    var errorDescription: String? {
        switch self {
        case .bundleFileNotFound:           return S.recipeFileMissing
        case .decodingFailed(let e):        return S.recipeDecodeFailed(e.localizedDescription)
        case .appleIntelligenceUnavailable: return S.aiTierAppleUnavailable
        case .apiKeyMissing:                return S.apiKeyMissingMessage
        case .invalidResponse:              return S.aiBadResponse
        case .noRecipeSourceItems:          return S.recipesEmptyAllSub
        }
    }
}
```

Note `AITier`'s raw values now match the strings `AIExtractionService` and `SettingsView` already write (`"apple"`, not `"appleIntelligence"`), and `RecipeIngredientScope` is gone with the scope setting it served.

- [ ] **Step 4: Add the strings**

In `Pantry/Localization/Strings.swift`, replace the `recipeSource*` block (six strings, now unused) with:

```swift
    static var difficultyEasy:          String { isSv ? "Enkel"                                  : "Easy" }
    static var difficultyMedium:        String { isSv ? "Medel"                                  : "Medium" }
    static var difficultyAdvanced:      String { isSv ? "Avancerad"                              : "Advanced" }
    static var recipeFileMissing:       String { isSv ? "Receptfilen saknas i appen."            : "The recipe file is missing from the app." }
    static func recipeDecodeFailed(_ detail: String) -> String {
        isSv ? "Kunde inte läsa recept: \(detail)" : "Couldn't read recipes: \(detail)"
    }
    static var apiKeyMissingMessage:    String { isSv ? "Ingen API-nyckel har sparats."          : "No API key has been saved." }
```

Also delete `S.recipeSourceHeader`, `.recipeSourceFooter`, `.recipeSourceExpiring`, `.recipeSourceAll`, `.recipeSourceExpiringSub`, `.recipeSourceAllSub`.

- [ ] **Step 5: Build — expect failures, and fix them**

```bash
xcodebuild build -project Pantry.xcodeproj -scheme Pantry -destination 'platform=iOS Simulator,name=iPhone 17' 2>&1 | grep -E "error:" | head -20
```

`SettingsView.swift` will fail on the deleted `recipeSource*` strings and `RecipeCardView.swift` on `recipe.name` now being a `LocalizedText`. Fix by deleting `recipeSourceSection` and its call site in `SettingsView`, and by making `RecipeCardView` render `recipe.name.resolved` for now — it is rewritten properly in Task 16.

- [ ] **Step 6: Commit** (tests still fail; `RecipeCatalog` arrives next)

```bash
git add Pantry/Models/RecipeModels.swift Pantry/Localization/Strings.swift \
        Pantry/Views/SettingsView.swift Pantry/Views/RecipeCardView.swift \
        PantryTests/RecipeModelTests.swift
git commit -m "feat(recipes): bilingual Recipe model with steps and a pantry snapshot type"
```

---

## Task 7: RecipeCatalog

**Files:**
- Create: `Pantry/Services/RecipeCatalog.swift`

- [ ] **Step 1: Implement**

`Pantry/Services/RecipeCatalog.swift`:

```swift
import Foundation

/// Loads the bundled recipe file. Decoding is tolerant per entry: one bad
/// recipe drops out rather than blanking the page.
enum RecipeCatalog {

    /// Decoded once and reused. `nonisolated(unsafe)` is sound here — the cache
    /// is only ever written on first access from the main actor.
    nonisolated(unsafe) private static var cached: [Recipe]?

    static func load() throws -> [Recipe] {
        if let cached { return cached }

        guard let url = Bundle.main.url(forResource: "recipes", withExtension: "json") else {
            throw RecipeError.bundleFileNotFound
        }
        let data: Data
        do { data = try Data(contentsOf: url) }
        catch { throw RecipeError.decodingFailed(error) }

        let recipes = try decode(data)
        cached = recipes
        return recipes
    }

    /// Separate from `load` so tests can feed it a literal.
    static func decode(_ data: Data) throws -> [Recipe] {
        do {
            return try JSONDecoder()
                .decode([FailableDecodable<Recipe>].self, from: data)
                .compactMap(\.value)
        } catch {
            throw RecipeError.decodingFailed(error)
        }
    }
}

/// Wrapper that turns a decoding failure into a nil rather than an error,
/// so a malformed element cannot fail the whole array.
struct FailableDecodable<T: Decodable>: Decodable {
    let value: T?

    init(from decoder: Decoder) throws {
        value = try? T(from: decoder)
    }
}
```

- [ ] **Step 2: Add to project and run the Task 6 tests**

```bash
python3 scripts/xcadd.py RecipeCatalog.swift RecipeService.swift
xcodebuild test -project Pantry.xcodeproj -scheme Pantry \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:PantryTests/RecipeModelTests 2>&1 | tail -20
```

Expected: `** TEST SUCCEEDED **`, 4 tests passing.

- [ ] **Step 3: Commit**

```bash
git add Pantry/Services/RecipeCatalog.swift Pantry.xcodeproj/project.pbxproj
git commit -m "feat(recipes): RecipeCatalog with per-entry tolerant decoding"
```

---

## Task 8: RecipeMatcher

The product rules live here. Pure functions, no SwiftData, fully tested.

**Files:**
- Create: `Pantry/Services/RecipeMatcher.swift`
- Create: `PantryTests/RecipeMatcherTests.swift`

- [ ] **Step 1: Write the failing tests**

`PantryTests/RecipeMatcherTests.swift`:

```swift
import Foundation
import Testing
@testable import Pantry

struct RecipeMatcherTests {

    // MARK: Fixtures

    private func ingredient(_ sv: String) -> RecipeIngredient {
        RecipeIngredient(sv: sv, en: sv)
    }

    private func recipe(
        _ name: String,
        _ ingredients: [String],
        cookingTime: Int = 10
    ) -> Recipe {
        Recipe(
            name: LocalizedText(sv: name, en: name),
            blurb: LocalizedText(sv: "", en: ""),
            ingredients: ingredients.map(ingredient),
            cookingTime: cookingTime
        )
    }

    private func token(_ name: String, days: Int, category: String = "Other") -> PantryToken {
        PantryToken(name: name, category: category, daysUntilExpiry: days)
    }

    // MARK: Urgency weights

    @Test func expiredAndTodayWeighTheMost() {
        #expect(token("x", days: -3).urgencyWeight == 4)
        #expect(token("x", days: 0).urgencyWeight == 4)
        #expect(token("x", days: 2).urgencyWeight == 3)
        #expect(token("x", days: 4).urgencyWeight == 2)
        #expect(token("x", days: 7).urgencyWeight == 1)
        #expect(token("x", days: 8).urgencyWeight == 0)
    }

    // MARK: Ingredient matching

    @Test func matchesABrandedProductNameContainingTheIngredient() {
        #expect(RecipeMatcher.matches(ingredient("mjölk"), token("Arla Mellanmjölk 1,5%", days: 2)))
    }

    @Test func doesNotFoldSwedishDiacritics() {
        // "mål" must never match "mal" — folding å/ä/ö changes the word.
        #expect(!RecipeMatcher.matches(ingredient("mal"), token("mål", days: 1)))
        #expect(!RecipeMatcher.matches(ingredient("sas"), token("sås", days: 1)))
    }

    @Test func doesNotMatchOnFragmentsShorterThanThreeCharacters() {
        #expect(!RecipeMatcher.matches(ingredient("ris"), token("is", days: 1)))
    }

    @Test func matchesThroughTheCategoryMap() {
        // The product name says nothing, but its category does.
        #expect(RecipeMatcher.matches(ingredient("mjölk"), token("Favorit", days: 2, category: "Dairy – milk")))
    }

    // MARK: Staples

    @Test func staplesAreNeverCountedAsMissing() {
        let suggestions = RecipeMatcher.suggestions(
            recipes: [recipe("Pannkakor", ["mjölk", "salt", "socker", "olja"])],
            tokens: [token("Mjölk", days: 1)]
        )
        let hit = try? #require(suggestions.rescue.first)
        #expect(hit?.missing.isEmpty == true)
        #expect(hit?.coverage == 1.0)
    }

    // MARK: Bands

    @Test func recipesUsingExpiringFoodLandInTheRescueBand() {
        let result = RecipeMatcher.suggestions(
            recipes: [recipe("Smoothie", ["jordgubbar", "banan"])],
            tokens: [token("Jordgubbar", days: 1), token("Banan", days: 2)]
        )
        #expect(result.rescue.count == 1)
        #expect(result.pantry.isEmpty)
    }

    @Test func recipesUsingOnlyFreshFoodLandInThePantryBand() {
        let result = RecipeMatcher.suggestions(
            recipes: [recipe("Smoothie", ["jordgubbar", "banan"])],
            tokens: [token("Jordgubbar", days: 30), token("Banan", days: 40)]
        )
        #expect(result.rescue.isEmpty)
        #expect(result.pantry.count == 1)
    }

    @Test func theTwoBandsNeverShareARecipe() {
        let recipes = [
            recipe("A", ["jordgubbar", "banan"]),
            recipe("B", ["ost", "bröd"])
        ]
        let result = RecipeMatcher.suggestions(
            recipes: recipes,
            tokens: [token("Jordgubbar", days: 1), token("Banan", days: 20),
                     token("Ost", days: 40), token("Bröd", days: 40)]
        )
        let rescueIDs = Set(result.rescue.map(\.id))
        let pantryIDs = Set(result.pantry.map(\.id))
        #expect(rescueIDs.isDisjoint(with: pantryIDs))
    }

    @Test func rescueBandIsOrderedByUrgencyNotCoverage() {
        // "Akut" has worse coverage but rescues food expiring today.
        let recipes = [
            recipe("Bekväm", ["ost", "bröd"]),
            recipe("Akut", ["spenat", "grädde", "pasta"])
        ]
        let result = RecipeMatcher.suggestions(
            recipes: recipes,
            tokens: [token("Ost", days: 6), token("Bröd", days: 6),
                     token("Spenat", days: 0), token("Grädde", days: 0)]
        )
        #expect(result.rescue.first?.recipe.name.sv == "Akut")
    }

    // MARK: Cutoffs

    @Test func recipesMissingMoreThanThreeIngredientsAreDropped() {
        let result = RecipeMatcher.suggestions(
            recipes: [recipe("Kalas", ["ost", "skinka", "oliver", "kapris", "basilika"])],
            tokens: [token("Ost", days: 1)]
        )
        #expect(result.rescue.isEmpty)
        #expect(result.pantry.isEmpty)
    }

    @Test func recipesMatchingNothingAreDropped() {
        let result = RecipeMatcher.suggestions(
            recipes: [recipe("Okänd", ["tofu", "misopasta"])],
            tokens: [token("Ost", days: 40)]
        )
        #expect(result.pantry.isEmpty)
    }

    @Test func anEmptyPantryProducesEmptyBands() {
        let result = RecipeMatcher.suggestions(
            recipes: [recipe("Smoothie", ["jordgubbar", "banan"])],
            tokens: []
        )
        #expect(result.rescue.isEmpty)
        #expect(result.pantry.isEmpty)
    }

    // MARK: Rescue line

    @Test func rescuedItemsAreDeduplicatedAndTheMostUrgentIsExposed() {
        let result = RecipeMatcher.suggestions(
            recipes: [recipe("Sallad", ["spenat", "ost"])],
            tokens: [token("Spenat", days: 1), token("Spenat", days: 1), token("Ost", days: 5)]
        )
        let hit = try? #require(result.rescue.first)
        #expect(hit?.mostUrgentItem?.name == "Spenat")
    }
}
```

- [ ] **Step 2: Run and watch it fail**

```bash
xcodebuild test -project Pantry.xcodeproj -scheme Pantry \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:PantryTests/RecipeMatcherTests 2>&1 | tail -20
```

Expected: FAIL — `RecipeMatcher` does not exist.

- [ ] **Step 3: Implement**

`Pantry/Services/RecipeMatcher.swift`:

```swift
import Foundation

/// Ranks recipes against the pantry. Pure: no state, no I/O, no SwiftData.
/// Everything the product decides about "what should I cook" lives here.
enum RecipeMatcher {

    /// Assumed present in every kitchen, so they never count as missing.
    static let staples: Set<String> = [
        "salt", "peppar", "vatten", "olja", "olivolja", "socker", "vetemjöl", "bakpulver"
    ]

    /// Category names as stored on PantryItem, mapped to the Swedish words a
    /// recipe would use. Lets a product called "Favorit" match "mjölk".
    static let categoryTokens: [String: [String]] = [
        "Berries":          ["bär", "jordgubbar", "hallon", "blåbär"],
        "Other fruit":      ["frukt", "äpple", "banan", "citron", "apelsin"],
        "Leafy greens":     ["sallad", "spenat", "grönsaker", "kål"],
        "Root vegetables":  ["potatis", "morot", "lök", "rotfrukter", "rödbeta"],
        "Dairy – milk":     ["mjölk", "grädde", "yoghurt", "filmjölk"],
        "Dairy – cheese":   ["ost", "fetaost", "parmesan"],
        "Meat":             ["kött", "kyckling", "fläsk", "nötfärs", "bacon", "korv"],
        "Bread":            ["bröd", "toast", "bulle"],
        "Leftovers":        [],
        "Other":            []
    ]

    /// Lowercase only. Diacritic folding would collapse mål/mal and sås/sas,
    /// which are different words — Swedish matching must keep å, ä and ö.
    static func normalise(_ text: String) -> String { text.lowercased() }

    /// Containment in either direction, so "mjölk" matches "Arla Mellanmjölk"
    /// and "Jordgubbar 250g" matches "jordgubbar". Guarded on length, because
    /// two-letter fragments match almost anything.
    private static func contains(_ haystack: String, _ needle: String) -> Bool {
        needle.count >= 3 && haystack.contains(needle)
    }

    static func matches(_ ingredient: RecipeIngredient, _ token: PantryToken) -> Bool {
        let ing = normalise(ingredient.token)
        let name = normalise(token.name)

        if contains(name, ing) || contains(ing, name) { return true }

        return (categoryTokens[token.category] ?? []).contains { categoryWord in
            contains(ing, categoryWord) || contains(categoryWord, ing)
        }
    }

    /// The two bands the Recipes page renders.
    struct Result {
        let rescue: [RecipeSuggestion]
        let pantry: [RecipeSuggestion]
    }

    static func suggestions(
        recipes: [Recipe],
        tokens: [PantryToken],
        maxMissing: Int = 3
    ) -> Result {
        let evaluated = recipes.compactMap { evaluate($0, against: tokens, maxMissing: maxMissing) }

        let rescue = evaluated
            .filter { $0.rescueScore > 0 }
            .sorted {
                if $0.rescueScore != $1.rescueScore { return $0.rescueScore > $1.rescueScore }
                if $0.coverage != $1.coverage { return $0.coverage > $1.coverage }
                return $0.recipe.cookingTime < $1.recipe.cookingTime
            }

        let pantry = evaluated
            .filter { $0.rescueScore == 0 }
            .sorted {
                if $0.coverage != $1.coverage { return $0.coverage > $1.coverage }
                return $0.recipe.cookingTime < $1.recipe.cookingTime
            }

        return Result(rescue: rescue, pantry: pantry)
    }

    /// nil when the recipe fails a cutoff: too much missing, or nothing matched.
    private static func evaluate(
        _ recipe: Recipe,
        against tokens: [PantryToken],
        maxMissing: Int
    ) -> RecipeSuggestion? {
        let required = recipe.ingredients.filter { !staples.contains(normalise($0.token)) }
        guard !required.isEmpty else { return nil }

        var matched: [RecipeIngredient] = []
        var missing: [RecipeIngredient] = []
        var rescued: [PantryToken] = []

        for ingredient in required {
            let hits = tokens.filter { matches(ingredient, $0) }
            if hits.isEmpty {
                missing.append(ingredient)
            } else {
                matched.append(ingredient)
                rescued.append(contentsOf: hits.filter { $0.urgencyWeight > 0 })
            }
        }

        guard !matched.isEmpty, missing.count <= maxMissing else { return nil }

        // A pantry can hold two cartons of the same thing; each item should
        // only be counted once towards the score.
        let uniqueRescued = Array(Set(rescued))

        return RecipeSuggestion(
            recipe: recipe,
            matched: matched,
            missing: missing,
            rescuedItems: uniqueRescued,
            rescueScore: uniqueRescued.reduce(0) { $0 + $1.urgencyWeight },
            coverage: Double(matched.count) / Double(required.count)
        )
    }
}
```

- [ ] **Step 4: Add to project and run the tests**

```bash
python3 scripts/xcadd.py RecipeMatcher.swift RecipeCatalog.swift
xcodebuild test -project Pantry.xcodeproj -scheme Pantry \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:PantryTests/RecipeMatcherTests 2>&1 | tail -25
```

Expected: `** TEST SUCCEEDED **`, 15 tests passing.

- [ ] **Step 5: Commit**

```bash
git add Pantry/Services/RecipeMatcher.swift PantryTests/RecipeMatcherTests.swift Pantry.xcodeproj/project.pbxproj
git commit -m "feat(recipes): RecipeMatcher with urgency ranking and staple suppression"
```

---

## Task 9: Pantry fingerprint

Decides when the cached AI suggestions are stale. It must be stable **across launches**, which rules out Swift's `Hasher` — that is seeded randomly per process, so it would invalidate the cache on every cold start.

**Files:**
- Create: `Pantry/Services/PantryFingerprint.swift`
- Create: `PantryTests/PantryFingerprintTests.swift`

- [ ] **Step 1: Write the failing tests**

`PantryTests/PantryFingerprintTests.swift`:

```swift
import Testing
@testable import Pantry

struct PantryFingerprintTests {

    private func token(_ name: String, days: Int) -> PantryToken {
        PantryToken(name: name, category: "Other", daysUntilExpiry: days)
    }

    @Test func reorderingThePantryDoesNotChangeTheFingerprint() {
        let a = [token("Mjölk", days: 2), token("Ost", days: 9)]
        let b = [token("Ost", days: 9), token("Mjölk", days: 2)]
        #expect(PantryFingerprint.value(for: a) == PantryFingerprint.value(for: b))
    }

    @Test func aDayPassingWithinTheSameBucketDoesNotChangeIt() {
        // 5 and 7 days are both the same urgency bucket.
        let a = [token("Mjölk", days: 5)]
        let b = [token("Mjölk", days: 7)]
        #expect(PantryFingerprint.value(for: a) == PantryFingerprint.value(for: b))
    }

    @Test func crossingIntoANewUrgencyBucketChangesIt() {
        let a = [token("Mjölk", days: 5)]
        let b = [token("Mjölk", days: 2)]
        #expect(PantryFingerprint.value(for: a) != PantryFingerprint.value(for: b))
    }

    @Test func addingAnItemChangesIt() {
        let a = [token("Mjölk", days: 2)]
        let b = [token("Mjölk", days: 2), token("Ost", days: 2)]
        #expect(PantryFingerprint.value(for: a) != PantryFingerprint.value(for: b))
    }

    @Test func anEmptyPantryHasAStableFingerprint() {
        #expect(PantryFingerprint.value(for: []) == PantryFingerprint.value(for: []))
        #expect(!PantryFingerprint.value(for: []).isEmpty)
    }
}
```

- [ ] **Step 2: Run and watch it fail**

```bash
xcodebuild test -project Pantry.xcodeproj -scheme Pantry \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:PantryTests/PantryFingerprintTests 2>&1 | tail -20
```

Expected: FAIL — `PantryFingerprint` does not exist.

- [ ] **Step 3: Implement**

`Pantry/Services/PantryFingerprint.swift`:

```swift
import CryptoKit
import Foundation

/// Identifies "the pantry as the generator saw it", so cached AI suggestions
/// can be reused until something meaningful changes.
///
/// SHA256 rather than `Hasher`: Swift's hashing is seeded per process, so a
/// `Hasher`-based fingerprint would differ on every cold launch and regenerate
/// suggestions — and spend the user's API credits — every single time.
enum PantryFingerprint {

    /// Days bucketed by urgency, so an ordinary day passing does not
    /// invalidate the cache but crossing into "expires tomorrow" does.
    private static func bucket(_ days: Int) -> Int {
        switch days {
        case ..<1:   return 0
        case 1...2:  return 1
        case 3...4:  return 2
        case 5...7:  return 3
        default:     return 4
        }
    }

    static func value(for tokens: [PantryToken]) -> String {
        // Sorted so pantry order never matters; language included because the
        // cached recipes are localised text.
        let parts = tokens
            .map { "\($0.name.lowercased())#\(bucket($0.daysUntilExpiry))" }
            .sorted()
            .joined(separator: "|")

        let payload = "\(S.isSv ? "sv" : "en")::\(parts)"
        let digest = SHA256.hash(data: Data(payload.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
```

- [ ] **Step 4: Add to project and run**

```bash
python3 scripts/xcadd.py PantryFingerprint.swift RecipeMatcher.swift
xcodebuild test -project Pantry.xcodeproj -scheme Pantry \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:PantryTests/PantryFingerprintTests 2>&1 | tail -20
```

Expected: `** TEST SUCCEEDED **`, 5 tests passing.

- [ ] **Step 5: Commit**

```bash
git add Pantry/Services/PantryFingerprint.swift PantryTests/PantryFingerprintTests.swift Pantry.xcodeproj/project.pbxproj
git commit -m "feat(recipes): stable pantry fingerprint for cache invalidation"
```

---

# Phase 4 — Generation and cache

## Task 10: Recipe generation on Apple Intelligence

**Files:**
- Modify: `Pantry/Services/FoundationModelsInference.swift`

- [ ] **Step 1: Add the guided-output types and the two calls**

Append to `Pantry/Services/FoundationModelsInference.swift`, inside no type (top level) for the `@Generable` structs and inside `FoundationModelsInference` for the methods:

```swift
// MARK: - Recipe generation output

@Generable
struct GeneratedRecipesOutput {
    @Guide(description: "Between two and four recipes that use the listed ingredients.")
    var recipes: [GeneratedRecipeOutput]
}

@Generable
struct GeneratedRecipeOutput {
    @Guide(description: "The dish name, in the requested language.")
    var name: String

    @Guide(description: "Two sentences describing the dish, in the requested language.")
    var blurb: String

    @Guide(description: "Every ingredient needed, as everyday singular words in the requested language.")
    var ingredients: [String]

    @Guide(description: "Numbered cooking steps, one sentence each, in the requested language.")
    var steps: [String]

    @Guide(description: "Total cooking time in minutes.")
    var cookingTime: Int
}

@Generable
struct GeneratedStepsOutput {
    @Guide(description: "Numbered cooking steps, one sentence each, in the requested language.")
    var steps: [String]
}
```

And these methods inside `FoundationModelsInference`:

```swift
    static let recipeInstructions = """
    You suggest home cooking based on what someone already has. Given a list of \
    ingredients in their fridge, propose realistic everyday dishes that use as \
    many of them as possible, prioritising the ones marked as expiring soonest.

    Prefer simple dishes with few extra ingredients. Do not invent exotic \
    components. Never suggest anything unsafe to eat.
    """

    func generateRecipes(
        fromIngredients ingredients: [String],
        prompt: String?,
        language: String
    ) async throws -> GeneratedRecipesOutput {
        let session = LanguageModelSession(instructions: Self.recipeInstructions)
        var request = "Answer in \(language).\n\nIngredients available:\n\(ingredients.joined(separator: ", "))"
        if let prompt, !prompt.isEmpty {
            request += "\n\nThe cook also asked for: \(prompt)"
        }
        return try await session.respond(to: request, generating: GeneratedRecipesOutput.self).content
    }

    func generateSteps(
        forRecipeNamed name: String,
        ingredients: [String],
        language: String
    ) async throws -> [String] {
        let session = LanguageModelSession(instructions: Self.recipeInstructions)
        let request = """
        Answer in \(language).

        Write the cooking steps for "\(name)", using: \(ingredients.joined(separator: ", ")).
        """
        return try await session.respond(to: request, generating: GeneratedStepsOutput.self).content.steps
    }
```

- [ ] **Step 2: Build**

```bash
xcodebuild build -project Pantry.xcodeproj -scheme Pantry -destination 'platform=iOS Simulator,name=iPhone 17' 2>&1 | tail -5
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 3: Commit**

```bash
git add Pantry/Services/FoundationModelsInference.swift
git commit -m "feat(recipes): guided recipe and step generation on Apple Intelligence"
```

---

## Task 11: RecipeGenerator

**Files:**
- Create: `Pantry/Services/RecipeGenerator.swift`
- Create: `PantryTests/RecipeGeneratorTests.swift`

- [ ] **Step 1: Write the failing tests**

Only the pure parts are testable — prompt shaping, token capping and JSON decoding. Network and model calls are verified by hand in Task 22.

`PantryTests/RecipeGeneratorTests.swift`:

```swift
import Foundation
import Testing
@testable import Pantry

struct RecipeGeneratorTests {

    private func token(_ name: String, days: Int) -> PantryToken {
        PantryToken(name: name, category: "Other", daysUntilExpiry: days)
    }

    @Test func promptTokensPutExpiringItemsFirst() {
        let tokens = [token("Ost", days: 40), token("Spenat", days: 1), token("Mjölk", days: 3)]
        let ordered = RecipeGenerator.promptTokens(from: tokens)
        #expect(ordered.first == "Spenat")
    }

    @Test func promptTokensAreCappedAtTwentyFive() {
        let tokens = (0..<60).map { token("Vara \($0)", days: $0) }
        #expect(RecipeGenerator.promptTokens(from: tokens).count == 25)
    }

    @Test func cappingKeepsTheMostUrgentItems() {
        var tokens = (0..<40).map { token("Gammal \($0)", days: 100) }
        tokens.append(token("Brådskande", days: 0))
        #expect(RecipeGenerator.promptTokens(from: tokens).contains("Brådskande"))
    }

    @Test func decodesGeneratedRecipesFromJSON() throws {
        let raw = """
        {"recipes":[{"name":"Spenatpaj","blurb":"God paj.","ingredients":["spenat","ost"],
        "steps":["Sätt ugnen på 200 grader.","Grädda i 25 minuter."],"cookingTime":45}]}
        """
        let recipes = try RecipeGenerator.decodeGenerated(raw)
        #expect(recipes.count == 1)

        let recipe = try #require(recipes.first)
        #expect(recipe.name.sv == "Spenatpaj")
        #expect(recipe.isGenerated)
        #expect(recipe.steps.sv.count == 2)
        #expect(recipe.ingredients.map(\.sv) == ["spenat", "ost"])
    }

    @Test func decodingToleratesCodeFences() throws {
        let raw = """
        ```json
        {"recipes":[{"name":"A","blurb":"B","ingredients":["c"],"steps":["d"],"cookingTime":5}]}
        ```
        """
        #expect(try RecipeGenerator.decodeGenerated(raw).count == 1)
    }

    @Test func decodingGarbageThrows() {
        #expect(throws: (any Error).self) {
            try RecipeGenerator.decodeGenerated("not json at all")
        }
    }

    @Test func generatedRecipesCarryTheSameTextInBothLanguageSlots() throws {
        // A model answers in one language; both slots hold that answer so the
        // rest of the app can treat generated and bundled recipes identically.
        let raw = """
        {"recipes":[{"name":"Soup","blurb":"Warm.","ingredients":["carrot"],"steps":["Boil."],"cookingTime":20}]}
        """
        let recipe = try #require(try RecipeGenerator.decodeGenerated(raw).first)
        #expect(recipe.name.sv == recipe.name.en)
        #expect(recipe.name.en == "Soup")
    }
}
```

- [ ] **Step 2: Run and watch it fail**

```bash
xcodebuild test -project Pantry.xcodeproj -scheme Pantry \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:PantryTests/RecipeGeneratorTests 2>&1 | tail -20
```

Expected: FAIL — `RecipeGenerator` does not exist.

- [ ] **Step 3: Implement**

`Pantry/Services/RecipeGenerator.swift`:

```swift
import Foundation

/// Routes recipe generation across the AI tiers, mirroring
/// `AIExtractionService.interpret`. There is no offline fallback tier: local
/// matches already fill the page, so a failure here means "no extra
/// suggestions", never an empty screen.
struct RecipeGenerator {

    /// Keeps prompts bounded on a large pantry.
    static let promptTokenCap = 25

    private var tier: AITier { AITier.current }
    private var apiKey: String { AICredentials.apiKey }
    private var language: String { S.isSv ? "Swedish" : "English" }

    // MARK: Prompt shaping

    /// Most urgent first, capped — so truncation never drops the items the
    /// whole feature exists to rescue.
    static func promptTokens(from tokens: [PantryToken]) -> [String] {
        tokens
            .sorted { $0.daysUntilExpiry < $1.daysUntilExpiry }
            .prefix(promptTokenCap)
            .map(\.name)
    }

    private func suggestionPrompt(_ ingredients: [String], userPrompt: String?) -> String {
        var text = """
        \(FoundationModelsInference.recipeInstructions)

        Answer in \(language). Reply with JSON only, no prose and no code fences, \
        shaped exactly like:
        {"recipes":[{"name":"Spenatpaj","blurb":"En kort beskrivning.",\
        "ingredients":["spenat","ost"],"steps":["Steg ett.","Steg två."],"cookingTime":45}]}

        Ingredients available:
        \(ingredients.joined(separator: ", "))
        """
        if let userPrompt, !userPrompt.isEmpty {
            text += "\n\nThe cook also asked for: \(userPrompt)"
        }
        return text
    }

    // MARK: Suggestions

    func generateSuggestions(from tokens: [PantryToken], prompt: String? = nil) async throws -> [Recipe] {
        guard !tokens.isEmpty else { throw RecipeError.noRecipeSourceItems }
        let ingredients = Self.promptTokens(from: tokens)

        switch tier {
        case .localDB:
            return []

        case .appleIntelligence:
            guard FoundationModelsInference.isAvailable else {
                throw RecipeError.appleIntelligenceUnavailable
            }
            let output = try await FoundationModelsInference()
                .generateRecipes(fromIngredients: ingredients, prompt: prompt, language: language)
            return output.recipes.map { Self.recipe(from: $0) }

        case .apiKey:
            guard !apiKey.isEmpty else { throw RecipeError.apiKeyMissing }
            let raw = try await AIClient(apiKey: apiKey)
                .complete(suggestionPrompt(ingredients, userPrompt: prompt))
            return try Self.decodeGenerated(raw)
        }
    }

    // MARK: Steps

    func steps(for recipe: Recipe) async throws -> [String] {
        // Bundled recipes already carry steps; nothing to generate.
        if !recipe.steps.resolved.isEmpty { return recipe.steps.resolved }

        let ingredients = recipe.ingredients.map(\.display)

        switch tier {
        case .localDB:
            throw RecipeError.appleIntelligenceUnavailable

        case .appleIntelligence:
            guard FoundationModelsInference.isAvailable else {
                throw RecipeError.appleIntelligenceUnavailable
            }
            return try await FoundationModelsInference().generateSteps(
                forRecipeNamed: recipe.name.resolved,
                ingredients: ingredients,
                language: language
            )

        case .apiKey:
            guard !apiKey.isEmpty else { throw RecipeError.apiKeyMissing }
            let prompt = """
            Answer in \(language). Reply with JSON only, no prose and no code fences, \
            shaped exactly like: {"steps":["Steg ett.","Steg två."]}

            Write the cooking steps for "\(recipe.name.resolved)", \
            using: \(ingredients.joined(separator: ", ")).
            """
            let raw = try await AIClient(apiKey: apiKey).complete(prompt)
            return try Self.decodeSteps(raw)
        }
    }

    // MARK: Decoding

    private struct GeneratedPayload: Decodable {
        struct Item: Decodable {
            let name: String
            let blurb: String
            let ingredients: [String]
            let steps: [String]
            let cookingTime: Int
        }
        let recipes: [Item]
    }

    private struct StepsPayload: Decodable {
        let steps: [String]
    }

    /// A model answers in one language. Both slots hold that answer, so
    /// generated and bundled recipes are interchangeable everywhere else.
    static func decodeGenerated(_ raw: String) throws -> [Recipe] {
        let cleaned = AIClient.stripFences(raw)
        guard let data = cleaned.data(using: .utf8),
              let payload = try? JSONDecoder().decode(GeneratedPayload.self, from: data) else {
            throw RecipeError.invalidResponse
        }
        return payload.recipes.map { item in
            Recipe(
                name: LocalizedText(sv: item.name, en: item.name),
                blurb: LocalizedText(sv: item.blurb, en: item.blurb),
                ingredients: item.ingredients.map { RecipeIngredient(sv: $0, en: $0) },
                steps: LocalizedSteps(sv: item.steps, en: item.steps),
                cookingTime: item.cookingTime,
                difficulty: .easy,
                isGenerated: true
            )
        }
    }

    static func decodeSteps(_ raw: String) throws -> [String] {
        let cleaned = AIClient.stripFences(raw)
        guard let data = cleaned.data(using: .utf8),
              let payload = try? JSONDecoder().decode(StepsPayload.self, from: data) else {
            throw RecipeError.invalidResponse
        }
        return payload.steps
    }

    private static func recipe(from output: GeneratedRecipeOutput) -> Recipe {
        Recipe(
            name: LocalizedText(sv: output.name, en: output.name),
            blurb: LocalizedText(sv: output.blurb, en: output.blurb),
            ingredients: output.ingredients.map { RecipeIngredient(sv: $0, en: $0) },
            steps: LocalizedSteps(sv: output.steps, en: output.steps),
            cookingTime: output.cookingTime,
            difficulty: .easy,
            isGenerated: true
        )
    }
}
```

- [ ] **Step 4: Add to project and run**

```bash
python3 scripts/xcadd.py RecipeGenerator.swift PantryFingerprint.swift
xcodebuild test -project Pantry.xcodeproj -scheme Pantry \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:PantryTests/RecipeGeneratorTests 2>&1 | tail -20
```

Expected: `** TEST SUCCEEDED **`, 7 tests passing.

- [ ] **Step 5: Commit**

```bash
git add Pantry/Services/RecipeGenerator.swift PantryTests/RecipeGeneratorTests.swift Pantry.xcodeproj/project.pbxproj
git commit -m "feat(recipes): RecipeGenerator routing suggestions and steps across AI tiers"
```

---

## Task 12: Suggestion cache

**Files:**
- Create: `Pantry/Services/SuggestionCache.swift`
- Create: `PantryTests/SuggestionCacheTests.swift`

- [ ] **Step 1: Write the failing tests**

`PantryTests/SuggestionCacheTests.swift`:

```swift
import Foundation
import Testing
@testable import Pantry

struct SuggestionCacheTests {

    private func recipe(_ name: String) -> Recipe {
        Recipe(
            name: LocalizedText(sv: name, en: name),
            blurb: LocalizedText(sv: "", en: ""),
            ingredients: [RecipeIngredient(sv: "ost", en: "cheese")],
            cookingTime: 10,
            isGenerated: true
        )
    }

    @Test func writingThenReadingReturnsTheSamePayload() throws {
        SuggestionCache.clear()
        SuggestionCache.write(fingerprint: "abc", recipes: [recipe("Paj")])

        let loaded = try #require(SuggestionCache.read())
        #expect(loaded.fingerprint == "abc")
        #expect(loaded.recipes.count == 1)
        #expect(loaded.recipes.first?.name.sv == "Paj")
        SuggestionCache.clear()
    }

    @Test func generatedFlagSurvivesTheRoundTrip() throws {
        SuggestionCache.clear()
        SuggestionCache.write(fingerprint: "abc", recipes: [recipe("Paj")])
        let loaded = try #require(SuggestionCache.read())
        #expect(loaded.recipes.first?.isGenerated == true)
        SuggestionCache.clear()
    }

    @Test func readingAnEmptyCacheReturnsNil() {
        SuggestionCache.clear()
        #expect(SuggestionCache.read() == nil)
    }

    @Test func writingReplacesTheEarlierEntry() throws {
        SuggestionCache.clear()
        SuggestionCache.write(fingerprint: "one", recipes: [recipe("A")])
        SuggestionCache.write(fingerprint: "two", recipes: [recipe("B")])

        let loaded = try #require(SuggestionCache.read())
        #expect(loaded.fingerprint == "two")
        #expect(loaded.recipes.count == 1)
        #expect(loaded.recipes.first?.name.sv == "B")
        SuggestionCache.clear()
    }

    @Test func stepsCanBeStoredAgainstARecipeAndReadBack() throws {
        SuggestionCache.clear()
        let paj = recipe("Paj")
        SuggestionCache.write(fingerprint: "abc", recipes: [paj])
        SuggestionCache.writeSteps(["Steg ett."], for: paj.id)

        let loaded = try #require(SuggestionCache.read())
        #expect(loaded.steps[paj.id.uuidString] == ["Steg ett."])
        SuggestionCache.clear()
    }
}
```

- [ ] **Step 2: Run and watch it fail**

```bash
xcodebuild test -project Pantry.xcodeproj -scheme Pantry \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:PantryTests/SuggestionCacheTests 2>&1 | tail -20
```

Expected: FAIL — `SuggestionCache` does not exist.

- [ ] **Step 3: Implement**

`Pantry/Services/SuggestionCache.swift`:

```swift
import Foundation

/// The most recent AI generation, on disk in the app group.
///
/// A plain file rather than SwiftData: this is disposable data keyed on a
/// fingerprint, and it should not cost a schema migration or push CloudKit
/// records for something the next pantry change throws away.
enum SuggestionCache {

    struct Payload: Codable {
        let fingerprint: String
        let generatedAt: Date
        let recipes: [Recipe]
        /// Recipe id (as a UUID string) to its generated steps.
        var steps: [String: [String]]
    }

    private static var fileURL: URL? {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: PantryShared.appGroupID)?
            .appendingPathComponent("recipe-cache.json")
    }

    static func read() -> Payload? {
        guard let fileURL, let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(Payload.self, from: data)
    }

    static func write(fingerprint: String, recipes: [Recipe]) {
        // A new generation invalidates the steps cached against the old one.
        save(Payload(fingerprint: fingerprint, generatedAt: .now, recipes: recipes, steps: [:]))
    }

    static func writeSteps(_ steps: [String], for id: UUID) {
        guard var payload = read() else { return }
        payload.steps[id.uuidString] = steps
        save(payload)
    }

    static func clear() {
        guard let fileURL else { return }
        try? FileManager.default.removeItem(at: fileURL)
    }

    private static func save(_ payload: Payload) {
        guard let fileURL, let data = try? JSONEncoder().encode(payload) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
```

`Recipe.isGenerated` has a default value and is declared `var`, so the synthesised `Codable` conformance encodes and decodes it — which is what keeps generated recipes distinguishable after a round trip.

- [ ] **Step 4: Add to project and run**

```bash
python3 scripts/xcadd.py SuggestionCache.swift RecipeGenerator.swift
xcodebuild test -project Pantry.xcodeproj -scheme Pantry \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:PantryTests/SuggestionCacheTests 2>&1 | tail -20
```

Expected: `** TEST SUCCEEDED **`, 5 tests passing.

- [ ] **Step 5: Commit**

```bash
git add Pantry/Services/SuggestionCache.swift PantryTests/SuggestionCacheTests.swift Pantry.xcodeproj/project.pbxproj
git commit -m "feat(recipes): on-disk cache for generated suggestions"
```

---

# Phase 5 — Persistence and settings

## Task 13: SavedRecipe model and schema bump

**Files:**
- Create: `Pantry/Models/SavedRecipe.swift`
- Modify: `Pantry/Models/PantryMigrationPlan.swift`
- Modify: `Pantry/Theme.swift` (the `PantryShared.schema` list, around line 226)

- [ ] **Step 1: Create the model**

`Pantry/Models/SavedRecipe.swift`:

```swift
import Foundation
import SwiftData

/// A recipe the user kept. Deliberately a copy, not a reference: generated
/// recipes vanish on the next regeneration, and surviving that is the whole
/// reason saving exists.
///
/// Every property is non-optional with a default, as CloudKit requires.
@Model
final class SavedRecipe {
    var id: UUID = UUID()
    var nameSv: String = ""
    var nameEn: String = ""
    var blurbSv: String = ""
    var blurbEn: String = ""
    /// Parallel arrays: index i of each is the same ingredient.
    var ingredientsSv: [String] = []
    var ingredientsEn: [String] = []
    var stepsSv: [String] = []
    var stepsEn: [String] = []
    var cookingTime: Int = 0
    var difficultyRaw: String = RecipeDifficulty.easy.rawValue
    var savedDate: Date = Date()
    var isGenerated: Bool = false

    init(recipe: Recipe) {
        self.id = recipe.id
        self.nameSv = recipe.name.sv
        self.nameEn = recipe.name.en
        self.blurbSv = recipe.blurb.sv
        self.blurbEn = recipe.blurb.en
        self.ingredientsSv = recipe.ingredients.map(\.sv)
        self.ingredientsEn = recipe.ingredients.map(\.en)
        self.stepsSv = recipe.steps.sv
        self.stepsEn = recipe.steps.en
        self.cookingTime = recipe.cookingTime
        self.difficultyRaw = recipe.difficulty.rawValue
        self.savedDate = Date()
        self.isGenerated = recipe.isGenerated
    }

    var recipe: Recipe {
        Recipe(
            id: id,
            name: LocalizedText(sv: nameSv, en: nameEn),
            blurb: LocalizedText(sv: blurbSv, en: blurbEn),
            ingredients: zip(ingredientsSv, ingredientsEn).map { RecipeIngredient(sv: $0, en: $1) },
            steps: LocalizedSteps(sv: stepsSv, en: stepsEn),
            cookingTime: cookingTime,
            difficulty: RecipeDifficulty(rawValue: difficultyRaw) ?? .easy,
            isGenerated: isGenerated
        )
    }

    /// Steps arrive later when a recipe was saved from the list without ever
    /// opening the detail view.
    func updateSteps(_ steps: [String], isSwedish: Bool) {
        if isSwedish { stepsSv = steps } else { stepsEn = steps }
    }
}
```

- [ ] **Step 2: Add the schema version**

In `Pantry/Models/PantryMigrationPlan.swift`, append after `PantrySchemaV4`:

```swift
// MARK: - Schema V5 (adds SavedRecipe)

enum PantrySchemaV5: VersionedSchema {
    static var versionIdentifier = Schema.Version(5, 0, 0)
    static var models: [any PersistentModel.Type] {
        [PantryItem.self, ConsumptionLog.self, ShoppingListItem.self, ShoppingList.self, SavedRecipe.self]
    }
}
```

and update the plan:

```swift
    static var schemas: [any VersionedSchema.Type] {
        [PantrySchemaV1.self, PantrySchemaV2.self, PantrySchemaV3.self, PantrySchemaV4.self, PantrySchemaV5.self]
    }
```

adding to `stages`:

```swift
            MigrationStage.lightweight(fromVersion: PantrySchemaV4.self, toVersion: PantrySchemaV5.self)
```

- [ ] **Step 3: Register the model in the shared schema**

In `Pantry/Theme.swift`, add `SavedRecipe.self` to `PantryShared.schema`:

```swift
    static let schema = Schema([
        PantryItem.self,
        ConsumptionLog.self,
        ShoppingListItem.self,
        ShoppingList.self,
        SavedRecipe.self
    ])
```

- [ ] **Step 4: Add to project and build**

```bash
python3 scripts/xcadd.py SavedRecipe.swift ShoppingList.swift
xcodebuild build -project Pantry.xcodeproj -scheme Pantry -destination 'platform=iOS Simulator,name=iPhone 17' 2>&1 | tail -5
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 5: Verify the migration against an existing store**

A schema bump is the part of this build that can lose data. Verify it on a populated store, not an empty one.

1. Check out `main` in a scratch worktree, build and run, add three pantry items and a shopping list entry.
2. Without erasing the simulator, switch back to this branch, build and run.
3. Confirm the items and the list are still there, and that the app did not crash on launch.

Record the result in the commit message.

- [ ] **Step 6: Commit**

```bash
git add Pantry/Models/SavedRecipe.swift Pantry/Models/PantryMigrationPlan.swift \
        Pantry/Theme.swift Pantry.xcodeproj/project.pbxproj
git commit -m "feat(recipes): SavedRecipe model and schema V5"
```

---

## Task 14: Settings — auto-generate toggle

The scope radio was already removed in Task 6. This adds its replacement.

**Files:**
- Modify: `Pantry/Views/SettingsView.swift`
- Modify: `Pantry/Localization/Strings.swift`

- [ ] **Step 1: Add the strings**

```swift
    static var autoGenerateTitle:       String { isSv ? "Generera automatiskt"                    : "Generate automatically" }
    static var autoGenerateSub:         String { isSv ? "Nya förslag när skafferiet ändrats"      : "New suggestions when your pantry changes" }
    static var autoGenerateFooter:      String { isSv ? "Med egen API-nyckel kostar varje generering pengar. Stäng av för att bara generera när du trycker på knappen." : "With your own API key, each generation costs money. Turn this off to generate only when you tap the button." }
```

- [ ] **Step 2: Add the toggle to the AI section**

In `Pantry/Views/SettingsView.swift`, add the storage property alongside the other `@AppStorage` declarations:

```swift
    @AppStorage("recipeAutoGenerate") private var autoGenerate = true
```

and inside `aiSection`'s `SCard`, after the API-key rows:

```swift
                Divider().padding(.leading, 16)

                Toggle(isOn: $autoGenerate) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(S.autoGenerateTitle)
                            .font(.body)
                            .foregroundStyle(Color.pantryText)
                        Text(S.autoGenerateSub)
                            .font(.footnote)
                            .foregroundStyle(Color.pantryTextMuted)
                    }
                }
                .tint(Color.pantryAccent)
                .padding(.horizontal, 16)
                .frame(minHeight: 52)
```

Then add `SFooter(S.autoGenerateFooter)` beneath the card, next to the existing `SFooter(S.aiSettingsFooter)`.

- [ ] **Step 3: Build and check by eye**

```bash
xcodebuild build -project Pantry.xcodeproj -scheme Pantry -destination 'platform=iOS Simulator,name=iPhone 17' 2>&1 | tail -5
```

Run the app, open Settings, confirm the toggle renders in the AI & Recept section, defaults to on, and that no "Ingredienser för recept" section remains.

- [ ] **Step 4: Commit**

```bash
git add Pantry/Views/SettingsView.swift Pantry/Localization/Strings.swift
git commit -m "feat(settings): auto-generate toggle, replacing the recipe scope radio"
```

---

## Task 15: RecipeStore

**Files:**
- Create: `Pantry/Services/RecipeStore.swift`
- Delete: `Pantry/Services/RecipeService.swift`

- [ ] **Step 1: Implement**

`Pantry/Services/RecipeStore.swift`:

```swift
import Foundation
import Observation
import SwiftData

/// Orchestrates the Recipes page: local matching first and synchronously, then
/// AI enrichment when the tier allows and the pantry has actually changed.
@MainActor
@Observable
final class RecipeStore {

    // MARK: State

    private(set) var rescue: [RecipeSuggestion] = []
    private(set) var pantry: [RecipeSuggestion] = []
    /// Generated recipes, shown above the rescue band.
    private(set) var generated: [RecipeSuggestion] = []
    /// Results of a free prompt; when non-nil these replace both bands.
    private(set) var promptResults: [RecipeSuggestion]?

    private(set) var isGenerating = false
    private(set) var error: String?
    private(set) var catalogFailed = false

    private var tokens: [PantryToken] = []
    private var stepsCache: [UUID: [String]] = [:]

    private let generator = RecipeGenerator()

    private var autoGenerate: Bool {
        UserDefaults.standard.object(forKey: "recipeAutoGenerate") as? Bool ?? true
    }

    // MARK: Refresh

    /// Called on appear and whenever the pantry query changes. Local matching
    /// is synchronous so the page never paints empty.
    func refresh(items: [PantryItem]) {
        tokens = items
            .filter { !$0.expiryDateUnknown }
            .map { PantryToken(name: $0.name, category: $0.category, daysUntilExpiry: $0.daysUntilExpiry) }

        let recipes: [Recipe]
        do {
            recipes = try RecipeCatalog.load()
            catalogFailed = false
        } catch {
            catalogFailed = true
            rescue = []
            pantry = []
            return
        }

        let result = RecipeMatcher.suggestions(recipes: recipes, tokens: tokens)
        rescue = result.rescue
        pantry = result.pantry

        loadCachedGeneration()
    }

    /// Decides whether to spend a generation. Call after `refresh`.
    func generateIfStale() async {
        guard autoGenerate, AITier.current != .localDB, !tokens.isEmpty else { return }

        let fingerprint = PantryFingerprint.value(for: tokens)
        guard SuggestionCache.read()?.fingerprint != fingerprint else { return }

        await generate()
    }

    /// The explicit "Generera nya förslag" action.
    func generate(prompt: String? = nil) async {
        guard !isGenerating else { return }
        isGenerating = true
        error = nil
        defer { isGenerating = false }

        do {
            let recipes = try await generator.generateSuggestions(from: tokens, prompt: prompt)
            let suggestions = recipes.map { asSuggestion($0) }

            if let prompt, !prompt.isEmpty {
                promptResults = suggestions
            } else {
                generated = suggestions
                SuggestionCache.write(
                    fingerprint: PantryFingerprint.value(for: tokens),
                    recipes: recipes
                )
            }
        } catch {
            self.error = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    func clearPromptResults() {
        promptResults = nil
    }

    func dismissError() {
        error = nil
    }

    // MARK: Steps

    /// Bundled recipes answer instantly; generated ones hit the cache, then the
    /// model. Throws so the detail view can offer a retry.
    func steps(for recipe: Recipe) async throws -> [String] {
        if !recipe.steps.resolved.isEmpty { return recipe.steps.resolved }
        if let cached = stepsCache[recipe.id] { return cached }
        if let cached = SuggestionCache.read()?.steps[recipe.id.uuidString] {
            stepsCache[recipe.id] = cached
            return cached
        }

        let generated = try await generator.steps(for: recipe)
        stepsCache[recipe.id] = generated
        SuggestionCache.writeSteps(generated, for: recipe.id)
        return generated
    }

    // MARK: Helpers

    private func loadCachedGeneration() {
        guard let payload = SuggestionCache.read(),
              payload.fingerprint == PantryFingerprint.value(for: tokens) else {
            generated = []
            return
        }
        generated = payload.recipes.map { asSuggestion($0) }
    }

    /// Generated recipes get run through the matcher against a single recipe so
    /// their chips show what you have and what you don't, exactly like a
    /// bundled one. If it fails a cutoff it is still shown — the model was
    /// asked for it, so hiding it would be baffling.
    private func asSuggestion(_ recipe: Recipe) -> RecipeSuggestion {
        let matched = RecipeMatcher.suggestions(recipes: [recipe], tokens: tokens)
        if let hit = (matched.rescue + matched.pantry).first { return hit }

        return RecipeSuggestion(
            recipe: recipe,
            matched: [],
            missing: recipe.ingredients,
            rescuedItems: [],
            rescueScore: 0,
            coverage: 0
        )
    }
}
```

- [ ] **Step 2: Remove the old service**

```bash
git rm Pantry/Services/RecipeService.swift
python3 - <<'PY'
import re, pathlib
p = pathlib.Path("Pantry.xcodeproj/project.pbxproj")
t = p.read_text()
t = "\n".join(l for l in t.split("\n") if "RecipeService.swift" not in l)
p.write_text(t)
print("removed RecipeService.swift from the project")
PY
```

- [ ] **Step 3: Add the store to the project and build**

```bash
python3 scripts/xcadd.py RecipeStore.swift SuggestionCache.swift
xcodebuild build -project Pantry.xcodeproj -scheme Pantry -destination 'platform=iOS Simulator,name=iPhone 17' 2>&1 | tail -5
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 4: Commit**

```bash
git add Pantry/Services/RecipeStore.swift Pantry.xcodeproj/project.pbxproj
git commit -m "feat(recipes): RecipeStore orchestrating matching, generation and caching"
```

---

# Phase 6 — The page

SwiftUI views are not unit tested here; each task ends with a build and a look in the simulator. That is a deliberate limit, not an oversight — the logic worth testing was pushed into the units above precisely so the views could stay thin.

## Task 16: RecipeCardView

**Files:**
- Modify: `Pantry/Views/RecipeCardView.swift`
- Modify: `Pantry/Localization/Strings.swift`

- [ ] **Step 1: Add the strings**

```swift
    static var recipeBandRescue:        String { isSv ? "ANVÄND FÖRST"                            : "USE THESE FIRST" }
    static var recipeBandPantry:        String { isSv ? "FRÅN SKAFFERIET"                         : "FROM YOUR PANTRY" }
    static var recipeBandPrompt:        String { isSv ? "SVAR"                                    : "ANSWER" }
    static var recipeGeneratedBadge:    String { isSv ? "AI"                                      : "AI" }
    static func recipeMinutes(_ n: Int) -> String { isSv ? "\(n) min" : "\(n) min" }
    static func recipeRescues(_ n: Int) -> String {
        isSv ? "Räddar \(n) \(n == 1 ? "vara" : "varor")" : "Rescues \(n) \(n == 1 ? "item" : "items")"
    }
    static func recipeExpiresIn(_ name: String, days: Int) -> String {
        switch days {
        case ..<0: return isSv ? "\(name) har gått ut" : "\(name) has expired"
        case 0:    return isSv ? "\(name) går ut idag" : "\(name) expires today"
        case 1:    return isSv ? "\(name) går ut imorgon" : "\(name) expires tomorrow"
        default:   return isSv ? "\(name) går ut om \(days) dagar" : "\(name) expires in \(days) days"
        }
    }
```

- [ ] **Step 2: Implement the card**

Replace `Pantry/Views/RecipeCardView.swift` entirely:

```swift
import SwiftUI

/// One suggestion, as a tappable card. Chips carry the whole have/need story —
/// green for what's in the pantry, muted for what isn't.
struct RecipeCardView: View {
    let suggestion: RecipeSuggestion

    private var recipe: Recipe { suggestion.recipe }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header

            if !rescueLine.isEmpty {
                Text(rescueLine)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.pantryExpiring)
            }

            Text(recipe.blurb.resolved)
                .font(.system(size: 14))
                .foregroundStyle(Color.pantryTextMuted)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            chips
        }
        .padding(16)
        .background(Color.pantrySurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.pantrySep, lineWidth: 1)
        )
        .contentShape(Rectangle())
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(recipe.name.resolved)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.pantryText)

            if recipe.isGenerated {
                Text(S.recipeGeneratedBadge)
                    .font(.system(size: 10, weight: .bold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.pantryAccentBg, in: Capsule())
                    .foregroundStyle(Color.pantryAccent)
            }

            Spacer(minLength: 0)

            Text(S.recipeMinutes(recipe.cookingTime))
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Color.pantryTextMuted)
        }
    }

    private var rescueLine: String {
        guard suggestion.rescueScore > 0, let urgent = suggestion.mostUrgentItem else { return "" }
        let count = suggestion.rescuedItems.count
        return "\(S.recipeRescues(count)) · \(S.recipeExpiresIn(urgent.name, days: urgent.daysUntilExpiry))"
    }

    private var chips: some View {
        // A simple wrapping row: recipes have few enough ingredients that a
        // flow layout would be more machinery than the problem deserves.
        FlowRow(spacing: 6) {
            ForEach(suggestion.matched) { chip($0, available: true) }
            ForEach(suggestion.missing) { chip($0, available: false) }
        }
    }

    private func chip(_ ingredient: RecipeIngredient, available: Bool) -> some View {
        Text(ingredient.display)
            .font(.system(size: 12, weight: .medium))
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(
                available ? Color.pantryFreshBg : Color.pantrySurfaceAlt,
                in: Capsule()
            )
            .foregroundStyle(available ? Color.pantryFresh : Color.pantryTextDim)
            .accessibilityLabel("\(ingredient.display), \(available ? S.ingredientAvailable : S.ingredientMissing)")
    }
}

/// Minimal wrapping HStack. SwiftUI has no built-in for this and the chips
/// need it in two places.
struct FlowRow: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > maxWidth, x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: maxWidth, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, x > bounds.minX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
```

- [ ] **Step 3: Build**

```bash
xcodebuild build -project Pantry.xcodeproj -scheme Pantry -destination 'platform=iOS Simulator,name=iPhone 17' 2>&1 | tail -5
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 4: Commit**

```bash
git add Pantry/Views/RecipeCardView.swift Pantry/Localization/Strings.swift
git commit -m "feat(recipes): recipe card with rescue line and have/need chips"
```

---

## Task 17: RecipesView

**Files:**
- Modify: `Pantry/Views/RecipesView.swift`
- Modify: `Pantry/Localization/Strings.swift`

- [ ] **Step 1: Add the strings**

```swift
    static var recipeAskPlaceholder:    String { isSv ? "Fråga efter något…"                      : "Ask for something…" }
    static var recipeSearchPlaceholder: String { isSv ? "Sök recept"                              : "Search recipes" }
    static var recipeSavedTitle:        String { isSv ? "Sparade recept"                          : "Saved recipes" }
    static var recipeSavedEmpty:        String { isSv ? "Inga sparade recept än."                 : "No saved recipes yet." }
    static var recipeRetry:             String { isSv ? "Försök igen"                             : "Try again" }
    static var recipeDismiss:           String { isSv ? "Stäng"                                   : "Dismiss" }
```

- [ ] **Step 2: Implement the page**

Replace `Pantry/Views/RecipesView.swift` entirely:

```swift
import SwiftData
import SwiftUI

struct RecipesView: View {
    @Query(
        filter: #Predicate<PantryItem> { $0.needsDateTriage == false },
        sort: \PantryItem.expiryDate,
        order: .forward
    ) private var items: [PantryItem]

    @State private var store = RecipeStore()
    @State private var query = ""
    @State private var showSaved = false
    @State private var selected: Recipe?
    @FocusState private var askFocused: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isRevealed = false

    /// The ask field only prompts on a tier that can; otherwise it searches.
    private var canPrompt: Bool { AITier.current != .localDB }

    private var expiringCount: Int {
        items.filter { $0.daysUntilExpiry <= 7 && !$0.expiryDateUnknown }.count
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20, pinnedViews: []) {
                header
                askField

                if let error = store.error {
                    errorNotice(error)
                }

                if store.catalogFailed {
                    emptyState(title: S.recipeFileMissing, subtitle: "")
                } else if items.isEmpty {
                    emptyState(title: S.recipesEmptyAllTitle, subtitle: S.recipesEmptyAllSub)
                } else if let results = store.promptResults {
                    band(S.recipeBandPrompt, results)
                } else {
                    if !store.generated.isEmpty || !store.rescue.isEmpty {
                        band(S.recipeBandRescue, store.generated + filtered(store.rescue))
                    }
                    if !store.pantry.isEmpty {
                        band(S.recipeBandPantry, filtered(store.pantry))
                    }
                    generateButton
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 120)
            .opacity(isRevealed ? 1 : 0)
            .offset(y: isRevealed ? 0 : 12)
        }
        .background(Color.pantryBg.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $selected) { recipe in
            RecipeDetailView(recipe: recipe, store: store)
        }
        .sheet(isPresented: $showSaved) {
            SavedRecipesSheet(store: store)
        }
        .task {
            store.refresh(items: items)
            withAnimation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.85)) {
                isRevealed = true
            }
            await store.generateIfStale()
        }
        .onChange(of: items.count) { _, _ in
            store.refresh(items: items)
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(S.recipesTab)
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Color.pantryText)
                Text(S.expiringItemCount(expiringCount))
                    .font(.system(size: 13))
                    .foregroundStyle(Color.pantryTextMuted)
            }

            Spacer()

            Button { showSaved = true } label: {
                Image(systemName: "bookmark")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.pantryAccent)
                    .frame(width: 40, height: 40)
                    .background(Color.pantryAccentBg, in: Circle())
            }
            .accessibilityLabel(S.recipeSavedTitle)
        }
        .padding(.top, 8)
    }

    // MARK: Ask

    private var askField: some View {
        HStack(spacing: 10) {
            Image(systemName: canPrompt ? "sparkles" : "magnifyingglass")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Color.pantryTextDim)

            TextField(canPrompt ? S.recipeAskPlaceholder : S.recipeSearchPlaceholder, text: $query)
                .focused($askFocused)
                .submitLabel(canPrompt ? .go : .search)
                .foregroundStyle(Color.pantryText)
                .onSubmit {
                    guard canPrompt, !query.isEmpty else { return }
                    Task { await store.generate(prompt: query) }
                }

            if !query.isEmpty {
                Button {
                    query = ""
                    store.clearPromptResults()
                    askFocused = false
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color.pantryTextDim)
                }
                .accessibilityLabel(S.recipeDismiss)
            }

            if store.isGenerating {
                ProgressView().controlSize(.small)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 46)
        .background(Color.pantrySurface, in: Capsule())
        .overlay(Capsule().stroke(Color.pantrySep, lineWidth: 1))
    }

    /// On a prompting tier the field's text is a request, not a filter, so it
    /// must not also narrow the bands.
    private func filtered(_ suggestions: [RecipeSuggestion]) -> [RecipeSuggestion] {
        guard !canPrompt, !query.isEmpty else { return suggestions }
        return suggestions.filter {
            $0.recipe.name.resolved.localizedCaseInsensitiveContains(query) ||
            $0.recipe.ingredients.contains { $0.display.localizedCaseInsensitiveContains(query) }
        }
    }

    // MARK: Bands

    private func band(_ title: String, _ suggestions: [RecipeSuggestion]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Color.pantryTextDim)
                .tracking(0.6)

            ForEach(suggestions) { suggestion in
                Button { selected = suggestion.recipe } label: {
                    RecipeCardView(suggestion: suggestion)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var generateButton: some View {
        Button {
            Task { await store.generate() }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                Text(store.isGenerating ? S.generatingSuggestions : S.regenerateSuggestions)
            }
            .font(.system(size: 15, weight: .semibold))
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(Color.pantryAccentBg, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .foregroundStyle(Color.pantryAccent)
        }
        .buttonStyle(.plain)
        .disabled(store.isGenerating || AITier.current == .localDB)
        .opacity(AITier.current == .localDB ? 0 : 1)
    }

    // MARK: Notices

    private func errorNotice(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Color.pantrySoon)

            Text(message)
                .font(.system(size: 13))
                .foregroundStyle(Color.pantryText)

            Spacer(minLength: 0)

            Button(S.recipeDismiss) { store.dismissError() }
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.pantryAccent)
        }
        .padding(12)
        .background(Color.pantrySoonBg, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func emptyState(title: String, subtitle: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "fork.knife")
                .font(.system(size: 32))
                .foregroundStyle(Color.pantryTextDim)
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.pantryText)
            if !subtitle.isEmpty {
                Text(subtitle)
                    .font(.system(size: 14))
                    .foregroundStyle(Color.pantryTextMuted)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }
}
```

- [ ] **Step 3: Build — `RecipeDetailView` and `SavedRecipesSheet` do not exist yet**

Expect two "cannot find in scope" errors. They arrive in Tasks 18 and 19. Do not commit a broken build; continue to Task 18 and build there.

---

## Task 18: RecipeDetailView and the four actions

**Files:**
- Create: `Pantry/Views/RecipeDetailView.swift`
- Modify: `Pantry/Localization/Strings.swift`

- [ ] **Step 1: Add the strings**

```swift
    static var recipeSteps:             String { isSv ? "Gör så här"                              : "Method" }
    static var recipeIngredients:       String { isSv ? "Ingredienser"                            : "Ingredients" }
    static var recipeCookedIt:          String { isSv ? "Jag lagade den här"                      : "I cooked this" }
    static var recipeSave:              String { isSv ? "Spara"                                   : "Save" }
    static var recipeSaved:             String { isSv ? "Sparat"                                  : "Saved" }
    static var recipeShare:             String { isSv ? "Dela"                                    : "Share" }
    static var recipeStepsFailed:       String { isSv ? "Kunde inte hämta instruktioner."         : "Couldn't load the method." }
    static func recipeConsumed(_ n: Int) -> String {
        isSv ? "\(n) \(n == 1 ? "vara" : "varor") bortplockade" : "\(n) \(n == 1 ? "item" : "items") used up"
    }
    static func recipeAddedToList(_ n: Int) -> String {
        isSv ? "\(n) \(n == 1 ? "vara" : "varor") tillagda i inköpslistan" : "\(n) \(n == 1 ? "item" : "items") added to the shopping list"
    }
```

- [ ] **Step 2: Implement**

`Pantry/Views/RecipeDetailView.swift`:

```swift
import SwiftData
import SwiftUI

struct RecipeDetailView: View {
    let recipe: Recipe
    let store: RecipeStore

    @Environment(\.modelContext) private var modelContext
    @Query private var items: [PantryItem]
    @Query private var savedRecipes: [SavedRecipe]

    @State private var steps: [String] = []
    @State private var stepsFailed = false
    @State private var isLoadingSteps = false
    @State private var toast: ToastContent?
    @State private var shareText: String?

    private var isSaved: Bool { savedRecipes.contains { $0.id == recipe.id } }

    /// Pantry items this recipe actually uses — the ones "cooked it" consumes.
    private var matchedItems: [PantryItem] {
        items.filter { item in
            let token = PantryToken(
                name: item.name,
                category: item.category,
                daysUntilExpiry: item.daysUntilExpiry
            )
            return recipe.ingredients.contains { RecipeMatcher.matches($0, token) }
        }
    }

    private var missingIngredients: [RecipeIngredient] {
        recipe.ingredients.filter { ingredient in
            !items.contains { item in
                RecipeMatcher.matches(ingredient, PantryToken(
                    name: item.name,
                    category: item.category,
                    daysUntilExpiry: item.daysUntilExpiry
                ))
            }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                title
                ingredientsSection
                stepsSection
                actions
            }
            .padding(20)
            .padding(.bottom, 120)
        }
        .background(Color.pantryBg.ignoresSafeArea())
        .navigationTitle(recipe.name.resolved)
        .navigationBarTitleDisplayMode(.inline)
        .pantryToast($toast, onAction: {}, onUndo: {})
        .sheet(item: Binding(
            get: { shareText.map { SharePayload(text: $0) } },
            set: { shareText = $0?.text }
        )) { payload in
            ShareSheet(text: payload.text)
        }
        .task { await loadSteps() }
    }

    // MARK: Sections

    private var title: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(recipe.name.resolved)
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Color.pantryText)

            HStack(spacing: 10) {
                Text(S.recipeMinutes(recipe.cookingTime))
                Text("·")
                Text(recipe.difficulty.label)
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(Color.pantryTextMuted)

            Text(recipe.blurb.resolved)
                .font(.system(size: 15))
                .foregroundStyle(Color.pantryTextMuted)
                .padding(.top, 4)
        }
    }

    private var ingredientsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(S.recipeIngredients)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Color.pantryTextDim)
                .tracking(0.6)

            FlowRow(spacing: 6) {
                ForEach(recipe.ingredients) { ingredient in
                    let available = !missingIngredients.contains(ingredient)
                    Text(ingredient.display)
                        .font(.system(size: 13, weight: .medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(available ? Color.pantryFreshBg : Color.pantrySurfaceAlt, in: Capsule())
                        .foregroundStyle(available ? Color.pantryFresh : Color.pantryTextDim)
                }
            }
        }
    }

    private var stepsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(S.recipeSteps)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Color.pantryTextDim)
                .tracking(0.6)

            if isLoadingSteps {
                ForEach(0..<3, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color.pantrySurfaceAlt)
                        .frame(height: 16)
                        .frame(maxWidth: .infinity)
                }
            } else if stepsFailed {
                HStack(spacing: 12) {
                    Text(S.recipeStepsFailed)
                        .font(.system(size: 14))
                        .foregroundStyle(Color.pantryTextMuted)
                    Button(S.recipeRetry) { Task { await loadSteps() } }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color.pantryAccent)
                }
            } else {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .top, spacing: 10) {
                        Text("\(index + 1)")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Color.pantryAccent)
                            .frame(width: 22, height: 22)
                            .background(Color.pantryAccentBg, in: Circle())

                        Text(step)
                            .font(.system(size: 15))
                            .foregroundStyle(Color.pantryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private var actions: some View {
        VStack(spacing: 10) {
            Button { cookIt() } label: {
                actionLabel(S.recipeCookedIt, icon: "checkmark.circle.fill", prominent: true)
            }
            .buttonStyle(.plain)
            .disabled(matchedItems.isEmpty)

            if !missingIngredients.isEmpty {
                Button { addMissingToList() } label: {
                    actionLabel(S.addMissingToListTitle, icon: "cart.badge.plus", prominent: false)
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 10) {
                Button { toggleSave() } label: {
                    actionLabel(isSaved ? S.recipeSaved : S.recipeSave,
                                icon: isSaved ? "bookmark.fill" : "bookmark",
                                prominent: false)
                }
                .buttonStyle(.plain)

                Button { shareText = shareBody } label: {
                    actionLabel(S.recipeShare, icon: "square.and.arrow.up", prominent: false)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func actionLabel(_ title: String, icon: String, prominent: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
            Text(title)
        }
        .font(.system(size: 15, weight: .semibold))
        .frame(maxWidth: .infinity)
        .frame(height: 50)
        .background(
            prominent ? Color.pantryAccent : Color.pantrySurface,
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
        .foregroundStyle(prominent ? Color.pantryOnAccent : Color.pantryAccent)
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(prominent ? .clear : Color.pantrySep, lineWidth: 1)
        )
    }

    // MARK: Behaviour

    private func loadSteps() async {
        guard steps.isEmpty else { return }
        isLoadingSteps = true
        stepsFailed = false
        defer { isLoadingSteps = false }

        do {
            steps = try await store.steps(for: recipe)
            backfillSavedSteps()
        } catch {
            stepsFailed = true
        }
    }

    /// A recipe saved straight from the list has no method yet. Once it loads,
    /// write it into the saved copy so it is there offline next time.
    private func backfillSavedSteps() {
        guard !steps.isEmpty,
              let saved = savedRecipes.first(where: { $0.id == recipe.id }),
              (S.isSv ? saved.stepsSv : saved.stepsEn).isEmpty else { return }

        saved.updateSteps(steps, isSwedish: S.isSv)
        try? modelContext.save()
    }

    /// Logs and removes every pantry item the recipe used. Household sync can
    /// delete an item underneath us, so the count reported is the count that
    /// actually went through.
    private func cookIt() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()

        var consumed = 0
        for item in matchedItems {
            guard item.modelContext != nil else { continue }
            modelContext.insert(ConsumptionLog(
                productName: item.name,
                category: item.category.isEmpty ? "Other" : item.category,
                addedDate: item.addedDate,
                loggedDate: .now,
                actualDuration: item.daysSincePurchase,
                outcome: .consumed
            ))
            modelContext.delete(item)
            consumed += 1
        }
        try? modelContext.save()

        toast = ToastContent(message: S.recipeConsumed(consumed))
    }

    private func addMissingToList() {
        guard let list = ShoppingList.defaultList(in: modelContext) else { return }
        for ingredient in missingIngredients {
            modelContext.insert(ShoppingListItem(name: ingredient.display, list: list))
        }
        try? modelContext.save()
        toast = ToastContent(message: S.recipeAddedToList(missingIngredients.count))
    }

    private func toggleSave() {
        if let existing = savedRecipes.first(where: { $0.id == recipe.id }) {
            modelContext.delete(existing)
        } else {
            var toSave = recipe
            // Persist whatever steps we have; a recipe saved before the method
            // loaded gets them filled in on first open.
            if !steps.isEmpty, recipe.steps.resolved.isEmpty {
                toSave = Recipe(
                    id: recipe.id,
                    name: recipe.name,
                    blurb: recipe.blurb,
                    ingredients: recipe.ingredients,
                    steps: LocalizedSteps(sv: steps, en: steps),
                    cookingTime: recipe.cookingTime,
                    difficulty: recipe.difficulty,
                    isGenerated: recipe.isGenerated
                )
            }
            modelContext.insert(SavedRecipe(recipe: toSave))
        }
        try? modelContext.save()
    }

    private var shareBody: String {
        var lines = [recipe.name.resolved, "", recipe.blurb.resolved, "", S.recipeIngredients]
        lines += recipe.ingredients.map { "· \($0.display)" }
        if !steps.isEmpty {
            lines += ["", S.recipeSteps]
            lines += steps.enumerated().map { "\($0.offset + 1). \($0.element)" }
        }
        return lines.joined(separator: "\n")
    }
}

// MARK: - Share

private struct SharePayload: Identifiable {
    let text: String
    var id: String { text }
}

private struct ShareSheet: UIViewControllerRepresentable {
    let text: String

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [text], applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
```

- [ ] **Step 3: Check the toast modifier's name**

`Pantry/Views/PantryToast.swift` defines the modifier; confirm the `View` extension is called `pantryToast` and takes those arguments:

```bash
grep -n "func pantryToast" Pantry/Views/PantryToast.swift
```

Adjust the call in `RecipeDetailView` to match the real signature.

- [ ] **Step 4: Add to project and build**

```bash
python3 scripts/xcadd.py RecipeDetailView.swift RecipeCardView.swift
xcodebuild build -project Pantry.xcodeproj -scheme Pantry -destination 'platform=iOS Simulator,name=iPhone 17' 2>&1 | grep -E "error:" | head -10
```

`SavedRecipesSheet` is still missing — that is the only error you should see.

---

## Task 19: SavedRecipesSheet

**Files:**
- Create: `Pantry/Views/SavedRecipesSheet.swift`

- [ ] **Step 1: Implement**

`Pantry/Views/SavedRecipesSheet.swift`:

```swift
import SwiftData
import SwiftUI

struct SavedRecipesSheet: View {
    let store: RecipeStore

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \SavedRecipe.savedDate, order: .reverse) private var saved: [SavedRecipe]

    var body: some View {
        NavigationStack {
            Group {
                if saved.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "bookmark")
                            .font(.system(size: 32))
                            .foregroundStyle(Color.pantryTextDim)
                        Text(S.recipeSavedEmpty)
                            .font(.system(size: 15))
                            .foregroundStyle(Color.pantryTextMuted)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(saved) { item in
                                NavigationLink {
                                    RecipeDetailView(recipe: item.recipe, store: store)
                                } label: {
                                    RecipeCardView(suggestion: RecipeSuggestion(
                                        recipe: item.recipe,
                                        matched: [],
                                        missing: [],
                                        rescuedItems: [],
                                        rescueScore: 0,
                                        coverage: 0
                                    ))
                                }
                                .buttonStyle(.plain)
                                .swipeActions {
                                    Button(role: .destructive) {
                                        modelContext.delete(item)
                                        try? modelContext.save()
                                    } label: {
                                        Image(systemName: "trash")
                                    }
                                }
                            }
                        }
                        .padding(20)
                    }
                }
            }
            .background(Color.pantryBg.ignoresSafeArea())
            .navigationTitle(S.recipeSavedTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(S.ok) { dismiss() }
                        .foregroundStyle(Color.pantryAccent)
                }
            }
        }
    }
}
```

Saved cards show no chips, because a saved recipe is a keepsake rather than a live match against today's pantry — the detail view still computes have/need when you open it.

- [ ] **Step 2: Add to project and build**

```bash
python3 scripts/xcadd.py SavedRecipesSheet.swift RecipeDetailView.swift
xcodebuild build -project Pantry.xcodeproj -scheme Pantry -destination 'platform=iOS Simulator,name=iPhone 17' 2>&1 | tail -5
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 3: Run the whole test suite**

```bash
xcodebuild test -project Pantry.xcodeproj -scheme Pantry \
  -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:PantryTests 2>&1 | tail -20
```

Expected: `** TEST SUCCEEDED **`

- [ ] **Step 4: Commit the whole page**

```bash
git add Pantry/Views/RecipesView.swift Pantry/Views/RecipeDetailView.swift \
        Pantry/Views/SavedRecipesSheet.swift Pantry/Localization/Strings.swift \
        Pantry.xcodeproj/project.pbxproj
git commit -m "feat(recipes): rebuild the page with ranked bands, detail view and saved sheet"
```

---

# Phase 7 — Content

## Task 20: Bilingual recipes.json

The machinery works against the old Swedish file up to here, because `RecipeCatalog` drops entries it cannot decode — which, until this task, is all 48 of them. **The page will show no local recipes until this task lands.** That is expected; it is also why this task must not be skipped.

**Files:**
- Modify: `Pantry/recipes.json`
- Create: `PantryTests/RecipeContentTests.swift`

- [ ] **Step 1: Write the content guard test first**

`PantryTests/RecipeContentTests.swift`:

```swift
import Foundation
import Testing
@testable import Pantry

struct RecipeContentTests {

    private func loadShipped() throws -> [Recipe] {
        let url = try #require(Bundle.main.url(forResource: "recipes", withExtension: "json"))
        return try RecipeCatalog.decode(Data(contentsOf: url))
    }

    @Test func allFortyEightRecipesDecode() throws {
        #expect(try loadShipped().count == 48)
    }

    @Test func noRecipeIsHalfTranslated() throws {
        for recipe in try loadShipped() {
            #expect(!recipe.name.sv.isEmpty, "\(recipe.name.sv) has no Swedish name")
            #expect(!recipe.name.en.isEmpty, "\(recipe.name.sv) has no English name")
            #expect(!recipe.blurb.sv.isEmpty, "\(recipe.name.sv) has no Swedish blurb")
            #expect(!recipe.blurb.en.isEmpty, "\(recipe.name.sv) has no English blurb")
            #expect(recipe.name.sv != recipe.name.en, "\(recipe.name.sv) looks untranslated")
        }
    }

    @Test func everyRecipeHasStepsInBothLanguages() throws {
        for recipe in try loadShipped() {
            #expect(recipe.steps.sv.count >= 2, "\(recipe.name.sv) has too few Swedish steps")
            #expect(recipe.steps.en.count == recipe.steps.sv.count,
                    "\(recipe.name.sv) has mismatched step counts")
        }
    }

    @Test func everyIngredientIsTranslated() throws {
        for recipe in try loadShipped() {
            #expect(!recipe.ingredients.isEmpty, "\(recipe.name.sv) has no ingredients")
            for ingredient in recipe.ingredients {
                #expect(!ingredient.sv.isEmpty && !ingredient.en.isEmpty,
                        "\(recipe.name.sv) has an untranslated ingredient")
            }
        }
    }

    @Test func recipeIDsAreUnique() throws {
        let recipes = try loadShipped()
        #expect(Set(recipes.map(\.id)).count == recipes.count)
    }

    @Test func cookingTimesAreSane() throws {
        for recipe in try loadShipped() {
            #expect(recipe.cookingTime > 0 && recipe.cookingTime <= 240,
                    "\(recipe.name.sv) has an implausible cooking time")
        }
    }
}
```

Note `name.sv != name.en` catches copy-paste translation. A handful of dishes are legitimately identical in both languages — if one appears, add it to an explicit allowlist in the test rather than dropping the check.

- [ ] **Step 2: Run and watch it fail**

```bash
xcodebuild test -project Pantry.xcodeproj -scheme Pantry \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:PantryTests/RecipeContentTests 2>&1 | tail -20
```

Expected: FAIL — zero recipes decode from the old Swedish-only schema.

- [ ] **Step 3: Rewrite the file**

Convert all 48 entries in `Pantry/recipes.json` to the new schema, keeping each existing `id` so saved recipes from any earlier build still resolve. For each recipe:

- `name` and `description` become `{ "sv": …, "en": … }` — the existing Swedish text moves into `sv`, and `en` is a real translation, not a transliteration.
- Every ingredient becomes `{ "sv": …, "en": … }`. **Keep the Swedish token exactly as it is** — the matcher and its category map depend on these words.
- `steps` is new: 4–8 imperative sentences per language, in the same order. Write plausible method, with real temperatures and times.
- `cookingTime` and `difficulty` are unchanged.

Worked example, from the existing third entry:

```json
  {
    "id": "11111111-0003-0000-0000-000000000000",
    "name": { "sv": "Blåbärspannkakor", "en": "Blueberry pancakes" },
    "description": {
      "sv": "Fluffiga pannkakor fyllda med blåbär som spricker när man biter i dem. Servera med lönnsirap.",
      "en": "Fluffy pancakes studded with blueberries that burst as you bite in. Serve with maple syrup."
    },
    "ingredients": [
      { "sv": "blåbär", "en": "blueberries" },
      { "sv": "mjölk", "en": "milk" },
      { "sv": "ägg", "en": "eggs" },
      { "sv": "vetemjöl", "en": "plain flour" }
    ],
    "steps": {
      "sv": [
        "Vispa ihop mjöl, mjölk och ägg till en slät smet och låt den svälla i tio minuter.",
        "Vänd försiktigt ner blåbären i smeten.",
        "Hetta upp en stekpanna på medelvärme och smöra den lätt.",
        "Grädda pannkakorna cirka två minuter per sida tills de är gyllene.",
        "Servera direkt med lönnsirap."
      ],
      "en": [
        "Whisk the flour, milk and eggs into a smooth batter and let it rest for ten minutes.",
        "Fold the blueberries gently through the batter.",
        "Heat a frying pan over medium heat and butter it lightly.",
        "Fry the pancakes for about two minutes per side, until golden.",
        "Serve straight away with maple syrup."
      ]
    },
    "cookingTime": 20,
    "difficulty": "Enkel"
  },
```

- [ ] **Step 4: Validate the JSON before building**

```bash
python3 -c "import json; d=json.load(open('Pantry/recipes.json')); print(len(d), 'recipes')"
```

Expected: `48 recipes`

- [ ] **Step 5: Run the content tests**

```bash
xcodebuild test -project Pantry.xcodeproj -scheme Pantry \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:PantryTests/RecipeContentTests 2>&1 | tail -25
```

Expected: `** TEST SUCCEEDED **`, 6 tests passing.

- [ ] **Step 6: Ask for a content review**

Tell the user the content is ready and needs their eye, specifically for Swedish idiom and whether the method for each dish is actually plausible. No test can judge either. Wait for their response before committing.

- [ ] **Step 7: Commit**

```bash
git add Pantry/recipes.json PantryTests/RecipeContentTests.swift
git commit -m "content(recipes): bilingual recipe file with cooking steps"
```

---

# Phase 8 — Verification

## Task 21: Full manual verification

Automated tests cover the ranking rules and the content shape. Everything below they cannot reach.

- [ ] **Step 1: Local database tier, offline**

Set Settings → AI to "Lokal databas". Turn on airplane mode in the simulator (Settings → Airplane Mode, or `xcrun simctl status_bar <udid> override --cellularMode notSupported`). Open Recipes.

Expect: both bands populated, the ask field showing the search placeholder and a magnifying glass, no generate button, no spinner, no error notice. Typing filters both bands.

- [ ] **Step 2: Rescue ranking is real**

Add three items expiring today whose names match bundled recipes (e.g. `Spenat`, `Grädde`, `Pasta`), and three expiring in 30 days.

Expect: recipes using the urgent items sit at the top of "Använd först" with a rescue line naming the soonest item; the fresh ones appear only under "Från skafferiet".

- [ ] **Step 3: Cook the loop closed**

Open a recipe from "Använd först", tap *Jag lagade den här*.

Expect: a toast reporting the count, those items gone from the Pantry tab, and matching `ConsumptionLog` entries visible in Statistics.

- [ ] **Step 4: Shopping list**

Open a recipe with grey chips, tap *Lägg saknade i inköpslistan*.

Expect: a toast with the count, and exactly those ingredients on the default shopping list.

- [ ] **Step 5: Save, share and persistence**

Save a recipe, force-quit the app, relaunch, open the bookmark sheet.

Expect: the recipe is still there. Open it — steps render. Share produces sensible plain text.

- [ ] **Step 6: Apple Intelligence tier**

Switch to Apple Intelligence on a device or simulator where it is available.

Expect: generated cards appear at the top of "Använd först" with the AI badge, a prompt in the ask field returns a "Svar" band, and clearing the field restores the two bands. On hardware where it is unavailable, expect the local bands plus a dismissible notice.

- [ ] **Step 7: API key tier, including failure**

Paste a valid key, confirm generation works. Then paste an invalid one and regenerate.

Expect: local matches still render, with a dismissible notice above them. The page never goes blank. Turn off airplane mode mid-generation and confirm the spinner clears within 30 seconds rather than hanging.

- [ ] **Step 8: Auto-generate toggle**

With a valid key and auto-generate on, change the pantry and reopen Recipes — expect one generation. Reopen without changing anything — expect none (the fingerprint matched). Turn the toggle off, change the pantry, reopen — expect no generation until the button is tapped.

- [ ] **Step 9: Language**

Switch the device to English and relaunch.

Expect: every string, recipe name, blurb, ingredient chip and step in English. Nothing Swedish left on screen except the app's own proper nouns.

- [ ] **Step 10: Accessibility**

Turn on Reduce Motion — the entrance cascade should not animate. Turn on VoiceOver — chips should read as "blåbär, tillgänglig" or "blueberries, missing".

- [ ] **Step 11: Report**

Write up what passed and what did not. Do not claim the feature is done while anything above is failing.

---

## Notes for the implementer

**If a task's test won't pass, stop and say so.** Do not weaken an assertion to make it green — every one of them encodes a decision from the spec. The diacritic test in particular looks pedantic and is not: folding å/ä/ö silently corrupts Swedish matching in ways nobody notices until a user does.

**The two risky moments** are Task 4 step 10 (keychain migration against a real value) and Task 13 step 5 (schema migration against a populated store). Both are manual, both are easy to skip, and both can lose something the user cares about. Neither is optional.
