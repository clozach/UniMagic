# Native corpus engine

Run from `projects/unimagic/src`. Generate SQLite from the canonical corpus, add the reviewed compact browse projection, then run the pure checks:

```bash
node --no-warnings scripts/ios-corpus.mjs /tmp/unimagic-build/corpus.sqlite
node --no-warnings ios/Engine/Tests/inventory.mjs /tmp/unimagic-build/corpus.sqlite
node --no-warnings ios/prepare-inventory.mjs /tmp/unimagic-build/corpus.sqlite
swiftc ios/Engine/*.swift ios/Engine/Tests/main.swift ios/Engine/Tests/BrowseEngineTests.swift -o /tmp/unimagic-build/engine-tests -lsqlite3
/tmp/unimagic-build/engine-tests /tmp/unimagic-build/corpus.sqlite ios/Resources/BrowseInventory.json unimagic-corpus.json
```

Exercise collection migration, atomic edits, Undo and stale-writer recovery using the phone corpus. A second optional argument accepts a copy of a saved v1 collection file. The transformer check sends no requests.

```bash
swiftc -parse-as-library ios/Engine/*.swift ios/Shared/PickerModel*.swift ios/Shared/PickerSearchWorker.swift ios/Shared/PickerBrowseSection.swift ios/Engine/Tests/ManualCollectionTests.swift -lsqlite3 -framework SwiftUI -o /tmp/unimagic-build/collection-tests
/tmp/unimagic-build/collection-tests /tmp/unimagic-build/corpus.sqlite
swiftc -parse-as-library ios/Engine/*.swift ios/App/ModelRequest.swift ios/App/ModelKey.swift ios/App/TransformerGenerator.swift ios/Engine/Tests/TransformerGeneratorTests.swift -lsqlite3 -o /tmp/unimagic-build/transformer-tests
/tmp/unimagic-build/transformer-tests
```

The generators import the shared tokenizer, field definitions, weights, score constants, sets and skin variants. App and keyboard bundle the generated database and original system-symbol mapping `CategoryArtwork.json`; the source catalogue is `Resources/BrowseInventory.json`. Fresh installs start with empty history. The copied font and personal screenshot seed are not shipped. The normal build scripts regenerate resources and mirror source-owned staging directories, removing obsolete source files without discarding signing/cache siblings.

## Catalogue and paging

The shared catalogue has 347 destinations on iPhone and Mac: 29 collections, 316 Unicode blocks and two history sections. Other Glyphs (the union of the blocks) and six redundant range-based collections are gone, including on upgrades with saved visibility overrides. All 39,694 glyphs retain a browse destination. The Mac hosts keep the shared catalogue. Emoji is the first fixed category with exact default 🐻‍❄️. Other fixed categories use immutable lowest-member numeric scalar-sequence order; utilities sit outside that order. Same-title or overlapping collections retain distinct stable IDs and source labels. Exemplar overrides never reorder membership.

All **39,626 canonical rows remain unchanged**. The native projection adds 68 absent exact strings, making 39,694 searchable records. All 6,825 observed UniChar sample occurrences retain source order, duplicates, variation selectors and multi-scalar strings; representative samples and complete membership are separate. Complete iPhone traversal covers 47,196 occurrences across 345 ordinary built-in destinations. Unresolved source metadata is explicit, not guessed corpus content. See [catalogue contract](../../../research/browse-catalogue.md) and [native browse API](../../../native-browse-engine.md).

`GlyphSearch(databaseURL:) throws` opens a read-only database. It is deliberately not Sendable: a serial worker owns SQLite and decoding. Search and legacy browsing default to 100 and cap at 500. The native UI consumes occurrence-aware pages/cursors through `PickerModel`, including preceding windows and keyset history pages. Each page window holds up to 300 occurrences. The cache keeps visible categories, the active and most recently loaded windows, three additional warm windows, and up to 512 glyphs. A jump to an unseen history page starts from the first page’s saved cursor, so newer picks cannot shift an active browsing session. Late set/block pages use indexed order rather than sorting large payload prefixes. Unsupported native glyphs display codepoints while keeping exact copying/insertion strings.

`BrowseCategory` identifies a destination; `BrowseOccurrence` identifies an ordered source occurrence or history event. A `PickerGlyphItem` carries either a search record or an exact browse occurrence. New UI uses category IDs and occurrence IDs, preserving duplicate names and repeated characters. Context targets retain the selected exact glyph, category, source occurrence and absolute position; hidden destinations can be previewed without changing visibility. Back restores the prior query or browse anchor.

## Native interfaces

The iPhone app shows one continuous list. Section heights are available before glyph pages load, so fast scrolling can go straight to a distant row. Tap the hat or the header filter to view the full category list in place. The management rows reuse the grid’s section headers. The eye toggles visibility and the symbol tile offers exemplar choices. A shown title takes you to its glyphs. The keyboard’s category strip navigates the visible sections. The dial sets the two history line limits independently in each host.

Create a manual collection by adding its first glyph, or start from a name in Search and choose a glyph. The app stores custom collections in its App Group. Removing the last glyph deletes its collection in the same write. Undo restores its name, contents and position. In the headers list, swipe right to rename or left to delete, or hold and drag to reorder. Hold and release to pin a collection for a grouped move. Ordinary search, browsing and manual collection changes work offline.

## History, learning and search

`LearningStore` remains a Codable value for aliases, provisional votes and usage; it is separate from full pick history. Native personalization uses indexed SQLite. Each successful glyph copy/insertion records its actual string and a stable event ID, retaining repeated picks. Metadata-only copies do not become glyph picks; Undo learning does not erase history. Historical aggregates have explicit aggregate provenance/counts and unknown dates, not invented repeated events. Existing imported history keeps its original timestamps/provenance; production startup no longer imports a screenshot seed. Recents keeps its snapshot while paging/picking and refreshes on return or explicit selection. [Storage API and checks](../../../personalization-storage.md) describe preservation, migration and provider selection.

Native search uses FTS5 prefix AND with diacritic folding disabled, canonical pretokenized fields and BM25 field boosts. It does not implement MiniSearch fuzzy recall or claim exact cross-host ranking parity. Canonical curation influences the 500-result candidate window; exact/learned signals and bounded canonical completions add candidates. Codepoints, pasted glyphs, names, shortcodes and aliases retain their documented weights; presentation-selector-only differences resolve through canonical identity. Generated metadata exports the shared SCORE values. Search runs off the main actor and updates as the query changes.

A query made only of colour words reads the `colors` table instead, in the order `colorSearch` in `src/core/search.ts` defines, so the phone and the Mac list the same coloured glyphs in the same order. Glyphs named for the colour follow, also in corpus order. Nothing is cut off.

Details retain entities, twins, related IDs, block/script/age, annotations and presentation metadata. Sibling IDs resolve on demand through `glyph(id:)`; the UI does not keep a second full corpus map. Skin variants use the shared TypeScript helper; history records the resulting inserted string. A tapped tone learns under its own id (`1F9D8 1F3FB 200D 2640`); `glyph(id:)` rebuilds such ids from their base, mirroring `recordFor` in core/glyphs.ts.

## Verification

Engine, projection, model and persistence commands/results live in the linked owner notes. Native UI verification uses the separate `ios/UITests/project.yml` runner, with no application test hooks. Build/install with `ios/build.sh simulator`; copy the test sources outside the vault, run `xcodegen generate`, then:

```bash
xcodebuild -project UnimagicUI.xcodeproj -scheme UnimagicUITests \
  -destination 'platform=iOS Simulator,id=<owned-device-id>' \
  -collect-test-diagnostics never test
```

The default app bundle is `com.clozach.unimagic`; runner environment `UNIMAGIC_TEST_APP_BUNDLE=com.clozach.amaanah.alerts` selects PowWorm and its `--show-unimagic` route. Keep one owner per simulator. Set appearance through `simctl ui <device-id> appearance light|dark` and inspect actual pixels; a requested style alone is insufficient. UI checks cover continuous paging, exact context/Back, stable chooser geometry, history refresh, font kinds, exact copies/insertion, settings and own-keyboard app geometry. Source and simulator proof do not replace the managed release's physical-device and saved-data checks.

## Standalone category controls and paired-Mac delivery

UniMagic 1.0.0 has its own application and keyboard identifiers. The inline header view holds category visibility and symbol controls and shows the bundle version and build at its lower edge. Versions 1.0.0 to 1.0.11 also had a default-off “Install updates through my paired Mac” switch with a manual check request and status; 1.0.12 removed it, and its first launch deletes the two files the switch saved (`paired-mac-updates-v1.json`, `paired-mac-update-status-v1.json`), so the paired Mac reads no update choice and installs nothing unattended. App and keyboard learning, history and exemplar overrides stay local. The app shares category visibility with the keyboard through the configured App Group, with Full Access off.

`ios/build.sh simulator` builds without account access. `ios/build.sh unsigned-device` produces an unsigned device app. `node ios/package-payload.mjs /tmp/unimagic-public-ios` prepares a profile-free, seed-free ZIP and digest manifest for sealing inside the signed Mac release. A digest alone is not authenticity: the paired Mac verifies the outer release against the independently trusted installed Mac app’s designated signing requirement before accepting the archive.

Private delivery/operator primitives live in the vault’s `iphone-agent-alerts/src/keeper/product-cli.mjs`, separately from the public iOS source. The explicit product config selects bundle, extension set, signing certificate, App Group, private state and the global signing/install lock. `provision-profiles` uses the existing Xcode account’s official CLI; no new enrollment is attempted. `sign` uses matching cached profiles. `install --bootstrap` requires an absent app; automatic upgrades require fresh phone consent under the same lock and immediately before installation. `renew` re-signs only the registered frozen release, separately from feature updates. Automatic invocation belongs to the vault scheduler.

Migration commands export both PowWorm-owned native stores without merging them, require stopped source/destination processes, verify stable source hashes and SQLite integrity, retain destination snapshots, and compare expected bytes before writing. Newer/unapproved destination data stops the import. Byte-identical retries are idempotent. Keep migration exports private; they contain personal learning/history. These commands do not remove the embedded picker or keyboard. Retirement requires the parent run’s verified physical standalone acceptance.
