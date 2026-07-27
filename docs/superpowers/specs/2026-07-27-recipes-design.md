# Recipes page rebuild — design

Date: 2026-07-27
Branch: `feature/recipes`, to be cut from `main`
Base: `b9e0a97`

## Problem

The recipes feature was lost and only its skeleton was restored. `RecipesView`
renders `Text("Recipes")`, `RecipeService.suggestions` returns `[]`, and
`RecipeCardView` renders a name. The tab is reachable, badged, and empty.

What survived is worth building on: `RecipeModels.swift` still defines `Recipe`,
`RecipeSuggestion`, `AITier`, `RecipeIngredientScope` and `RecipeError`;
`recipes.json` still ships 48 Swedish recipes; roughly 25 strings from
`Strings.swift:350` onward still describe the intended UI; and Settings still
renders the AI tier picker and the recipe-source radio.

Most valuable of all, `AIExtractionService` is a *working* three-tier AI
pipeline — Foundation Models, then a user-supplied Gemini or OpenAI key, then an
offline heuristic — already shipping for receipt import. The recipes rebuild
should follow that pattern rather than invent a second one.

Three gaps in the surviving design have to be closed rather than restored:

1. `Recipe` has no steps. A bundled recipe can suggest a dish but cannot tell
   you how to cook it.
2. `recipes.json` is Swedish only, in a bilingual app. English users see
   Swedish names and blurbs.
3. The user's API key is stored in `UserDefaults`, while `KeychainService` sits
   stubbed out with three empty functions.

## Goals

- The page answers three questions at once: what rescues my expiring food, what
  can I cook from what I have, and can I ask for something specific.
- It is never empty. Local matching works offline, on every device, always.
- A suggestion can be acted on: cooked, shopped for, saved, shared.
- Ranking rules live in a pure, tested unit rather than inside a view or a
  stateful service.
- The AI tiers add richness without ever being load-bearing.

## Non-goals

- No recipe photography or illustration.
- No portion scaling, quantities, or nutrition data.
- No importing recipes from the web.
- No step-by-step cooking mode with timers.
- No ratings, cooking history, or generation history beyond the single most
  recent cached run.
- No changes to receipt import behaviour beyond the shared-client extraction and
  the Keychain migration.

## The page

One scroll with ranked sections. No mode switch, no segmented control: priority
is expressed by position.

**Header.** Title, the existing `S.expiringItemCount` line ("5 varor går ut inom
7 dagar"), and a bookmark button opening saved recipes. Entrance uses the same
staggered `isRevealed` cascade as `HomeView`, honouring
`accessibilityReduceMotion`.

**Ask field**, directly beneath the header, degrading by tier:

| Tier | Behaviour |
| --- | --- |
| Apple Intelligence / API key | Free prompt — "något snabbt med kyckling" |
| Local database | Plain text search across the 48 bundled recipes |

Same control in the same place at every tier. A tier that cannot prompt still
gets a useful field rather than a dead or hidden one.

Search filters both bands in place, preserving their ranking. A prompt is
different: its results replace both bands with a single "Svar" section until the
field is cleared, because a prompted answer is not ranked against the pantry the
way a match is.

**Band A — "Använd först" / "Use these first".** Recipes that rescue expiring
food, ranked by urgency. Each card carries a rescue line: "Räddar 3 varor ·
spenat går ut imorgon". This band owns the top of the screen.

**Band B — "Från skafferiet" / "From your pantry".** Coverage-ranked across the
whole pantry, excluding anything already shown in band A.

AI-generated suggestions are composed against the expiring items, so they enter
at the top of band A, marked as generated. They are ordered ahead of local
matches rather than interleaved by score: a generated recipe has no comparable
rescue score, and inventing one to sort by would be a fiction.

**Card.** Name, cooking time, difficulty pill, blurb, and ingredient chips —
green for present, grey for missing. Tapping pushes the detail view.

**Detail view.** Meta row, chips, numbered steps, then four actions:

- *Jag lagade den här* — consumes the matched pantry items, writes
  `ConsumptionLog` entries and shows the undo toast, reusing the machinery at
  `HomeView.swift:560`.
- *Lägg saknade i inköpslistan* — pushes missing ingredients onto the default
  list via `ShoppingList.defaultList(in:)`.
- Save — persists the recipe so it survives regeneration.
- Share — the recipe as text, through the system share sheet.

Steps load on demand: instant for bundled recipes, generated with a shimmer
placeholder on the AI tiers.

**Saved recipes** open as a sheet from the header bookmark, not as a third band.
A shelf above band A would push the rescue band off the fold, and that band's
position is the whole point.

## Generation and freshness

Local matching runs synchronously on appear, so the page paints fully populated
before any network or model work begins.

AI generation then runs automatically when all three hold:

1. the `recipeAutoGenerate` setting is on (default), and
2. the selected tier is not `localDB`, and
3. the **pantry fingerprint** differs from the one stored with the cache.

The fingerprint is a stable hash over the source items' names and expiry-day
buckets, computed from a sorted sequence. Reordering the pantry must not
invalidate the cache; an item crossing into a new urgency bucket must.

Users who watch their API spend can turn `recipeAutoGenerate` off, at which
point generation only ever happens from the explicit "Generera nya förslag"
button. The Settings footer states plainly that generation on the API-key tier
costs money.

## Architecture

Five units, each with one job, replacing the single `RecipeService`.

### RecipeCatalog

Decodes `recipes.json` once, lazily, and resolves display strings to the current
language. Throws the existing `.bundleFileNotFound` and `.decodingFailed`.

Decoding is **tolerant per entry**: the array decodes through a failable wrapper
and drops bad entries, so one malformed recipe cannot blank the page.

### RecipeMatcher

Pure functions. No SwiftData import, no state, no I/O. It takes a value
snapshot rather than model objects:

```swift
struct PantryToken {
    let name: String
    let category: String
    let daysUntilExpiry: Int
}
```

This is what makes the product rules testable without a `ModelContainer`.

**Normalisation is lowercase only — no diacritic folding.** Folding å/ä/ö would
collapse *mål* with *mal* and *sås* with *sas*. Swedish matching must preserve
them.

**Staples never count as missing:** salt, peppar, vatten, olja, olivolja,
socker, vetemjöl, bakpulver. One constant, tunable in one place.

**Category matching** keeps the Swedish category-to-token mapping from the
previous implementation, so an item categorised "Dairy – milk" matches a recipe
calling for "mjölk" even when the product name is a brand.

**Scoring.** Each matched item contributes an urgency weight:

| Days until expiry | Weight |
| --- | --- |
| Expired or today | 4 |
| 1–2 | 3 |
| 3–4 | 2 |
| 5–7 | 1 |
| 8 or more | 0 |

A recipe's rescue score is the sum over its matched items. Coverage is matched
non-staple ingredients over total non-staple ingredients.

- Band A: rescue score above zero, sorted by rescue score, then coverage.
- Band B: everything else, sorted by coverage, then ascending cooking time.
- Both bands drop any recipe missing more than three non-staple ingredients.

### AIClient

The narrow extraction from `CloudReceiptExtractor`: provider inference from the
key prefix (`AIza` → Gemini, `sk-` → OpenAI), the two HTTP calls, and the
code-fence stripping that models need despite being told otherwise.

`CloudReceiptExtractor` keeps its own prompt and decoding and calls through this
client. Its observable behaviour does not change.

### RecipeGenerator

Tier routing mirroring `AIExtractionService.interpret`: Apple Intelligence when
selected and `FoundationModelsInference.isAvailable`, then the API key when
selected and present, then nil. No heuristic fallback tier — local matches
already fill the page, so a failed generation degrades to "no extra
suggestions", not to an empty screen.

Two entry points:

- `generateSuggestions(from: [PantryToken], prompt: String?) -> [Recipe]`
- `steps(for: Recipe) -> [String]`

The token list it is fed is the items expiring within seven days, padded up to a
cap of 25 tokens with the rest of the pantry in ascending expiry order. The cap
keeps prompts bounded on a large pantry; the ordering keeps the urgent items in
the prompt even when it truncates.

Both instruct the model to answer in the user's language, keyed off `S.isSv`.
Apple Intelligence uses new `@Generable` output structs alongside the existing
receipt ones.

### RecipeStore

`@MainActor @Observable`. The only stateful unit. Holds `localSuggestions`,
`aiSuggestions`, `isGenerating`, `error` and `stepsCache`, and orchestrates the
flow: tokens in, matcher synchronously, then generator conditionally, then cache
write.

## Persistence

Two kinds of data, deliberately stored differently.

**Generated suggestions** go to a JSON file in the `group.pantry.shared`
container: `{ fingerprint, generatedAt, recipes, steps }`. Throwaway data should
not cost a schema migration or churn CloudKit.

**Saved recipes** become a SwiftData model, so they sync across a household like
everything else:

```
SavedRecipe
  id: UUID
  name: String
  ingredients: [String]
  recipeDescription: String
  cookingTime: Int
  difficultyRaw: String
  steps: [String]
  savedDate: Date
  sourceRaw: String        "bundled" or "ai"
```

Every property is non-optional with a default, following the CloudKit discipline
documented on `ShoppingList`. This requires a `PantryMigrationPlan` schema
version bump.

Saving stores whatever steps exist at that moment; `steps` is empty when a
recipe is saved from the list without opening the detail. Opening a saved recipe
with empty steps fetches them the same way the detail view otherwise would, then
writes them back. A saved recipe is a copy, not a reference — it must survive
the next regeneration, which is the entire reason saving exists.

## Content

The JSON schema goes bilingual. Ingredients become objects so chips can be
localised while matching stays Swedish:

```json
{
  "id": "11111111-0003-0000-0000-000000000000",
  "name":        { "sv": "Blåbärspannkakor", "en": "Blueberry pancakes" },
  "description": { "sv": "…", "en": "…" },
  "ingredients": [ { "sv": "blåbär", "en": "blueberries" } ],
  "steps":       { "sv": ["…"], "en": ["…"] },
  "cookingTime": 20,
  "difficulty":  "Enkel"
}
```

Matching reads the `sv` side of each ingredient; chips and detail read the
user's language.

`RecipeDifficulty` keeps its Swedish raw values as the storage key — they are
already written into the shipped JSON — but gains `S.difficultyEasy`,
`S.difficultyMedium` and `S.difficultyAdvanced` for display. It currently
renders its raw Swedish value to English users.

Authoring 48 recipes × (name + blurb + 4–8 steps) × 2 languages is the largest
single task in this build, and the one most in need of review for Swedish idiom
and plausible method.

## Settings

- Remove the `recipeSourceAll` radio (`SettingsView.swift:251`). The page now
  shows both bands at once, so the preference has nothing to control.
- Add a "Generera automatiskt" toggle, key `recipeAutoGenerate`, default on,
  with a footer noting the cost on the API-key tier.
- **Move the API key from `UserDefaults` into the Keychain.** Implement the
  stubbed `KeychainService` with `SecItemAdd` / `SecItemCopyMatching` /
  `SecItemDelete`, and migrate any existing value on first launch, deleting the
  `UserDefaults` copy afterwards. Both receipt import and recipes read this key,
  so the call sites get touched once instead of twice.

## Failure handling

The governing rule: the local tier never leaves the user with nothing.

| Failure | Behaviour |
| --- | --- |
| AI generation fails | Local matches still render; dismissible inline notice above band A with retry |
| Steps generation fails | Inline retry beneath the chips; the rest of the recipe stays readable |
| Tier selected but unusable | Falls through silently; the inline notice links to Settings |
| Generation hangs | 30-second request timeout; `isGenerating` cleared in a `defer` |
| Item deleted mid-cook by household sync | Skipped silently; the undo toast reports the count actually consumed |
| `recipes.json` fails to load | The existing `.bundleFileNotFound` empty state |

Notices are inline and dismissible, never blocking alerts.

## Files

New:

- `Pantry/Services/RecipeCatalog.swift`
- `Pantry/Services/RecipeMatcher.swift`
- `Pantry/Services/RecipeGenerator.swift`
- `Pantry/Services/RecipeStore.swift`
- `Pantry/Services/AIClient.swift`
- `Pantry/Models/SavedRecipe.swift`
- `Pantry/Views/RecipeDetailView.swift`
- `Pantry/Views/SavedRecipesSheet.swift`
- `PantryTests/` — a new unit test target

Rewritten:

- `Pantry/Views/RecipesView.swift`
- `Pantry/Views/RecipeCardView.swift`
- `Pantry/Services/KeychainService.swift`
- `Pantry/recipes.json`

Modified:

- `Pantry/Models/RecipeModels.swift` — bilingual `Recipe`, steps, tolerant
  decode; delete `RecipeIngredientScope`, which the removed scope radio was its
  only consumer of
- `Pantry/Services/AIExtractionService.swift` — `CloudReceiptExtractor` routes
  through `AIClient`; key read moves to the Keychain
- `Pantry/Services/FoundationModelsInference.swift` — recipe `@Generable` structs
- `Pantry/Models/PantryMigrationPlan.swift` — schema bump for `SavedRecipe`
- `Pantry/Views/SettingsView.swift` — remove scope radio, add auto-generate toggle
- `Pantry/Localization/Strings.swift` — difficulty labels, band headers, the
  auto-generate toggle and its footer; delete the six now-unused
  `recipeSource*` strings

Deleted:

- `Pantry/Services/RecipeService.swift` — replaced by the five units above

## Verification

`Pantry.xcodeproj` has **no test target**. The `PantryTests.swift` in the tree
belongs to `Pantry/Pantry/`, a separate abandoned Xcode scaffold from
2026-04-20 with its own git repository, which the real project does not
reference. Step one of implementation is therefore creating a real unit test
target using Swift Testing.

Tests:

- **Matcher** — ranking order under urgency weights; staple suppression; the
  three-missing cutoff; diacritic preservation (`mål` must not match `mal`);
  category-to-token mapping; bands A and B are disjoint; empty pantry yields
  empty bands.
- **Fingerprint** — reordering the pantry yields the same hash; an item crossing
  an urgency bucket yields a different one.
- **Catalog** — the shipped JSON decodes, all 48 recipes are present, no recipe
  is half-translated, and a deliberately malformed entry is dropped rather than
  failing the file.
- **AIClient** — provider inference from key prefixes, and fence stripping.

Not unit tested: network calls, model output, and SwiftUI views. Those are
verified by hand in the simulator across all three tiers, including airplane
mode on the local tier.

## Risks

**Content quality.** 48 recipes with generated steps in two languages is a lot
of text that no test can judge. Bad Swedish idiom or implausible method would
undermine the feature more than any bug. Needs human review.

**Keychain migration.** Reading the key from a new location touches shipped
receipt-import behaviour. If migration misfires, a user with a working key
silently drops to the heuristic tier. The migration must be verified against an
existing `UserDefaults` value before the old copy is deleted.

**Schema bump.** Adding `SavedRecipe` requires a migration stage. The existing
plan is lightweight; this addition should stay lightweight, but it is the part
of the build that can lose user data if it is wrong.

**Cost surprise.** Auto-generation on the API-key tier spends the user's money
without an explicit tap. The default is on because the feature feels dead
otherwise, but the toggle and its footer are the mitigation and must be clear.
