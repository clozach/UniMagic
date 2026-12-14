# Shared macOS releases

Both hosts compile `RK*.swift` directly into their executable. These are the same updater and maintainer Publish implementation; product hosts supply `ReleaseConfiguration`, bundle metadata and save/busy/quit hooks. Ordinary source and release builds hide Publish. An ordinary source build without its feed cannot replace itself. `MaintainerUpdatePolicy` determines whether a maintainer can install public releases: the default `allowPublicReleases` preserves UniMagic's guarded feed, while ClipEdge chooses `preserveBuild`. For that policy, the publisher-enabled build flag blocks checks, installs and old Go Back receipts, including with legacy feeds or a missing helper. Saved consent is retained; the Settings and menu explain rebuilding. For `allowPublicReleases`, a separate `<prefix>MaintainerUpdateFeed` is honored only when the Publish capability resolves and it matches the configured GitHub endpoint. Ordinary sources and releases cannot gain Publish from a stray maintainer-feed key.

`UpdateController.Environment.live(bundle:support:configuration:isBusy:saveBeforeQuit:quit:)` provides the macOS adapter. `choose(.automatic)` is the explicit opt-in, `choose(.manual)` opts out, `check()` checks without enabling automatic installation, and `observe(owner:_:)` supports multiple live surfaces. Existing `state.json` consent survives upgrades. `UpdateStatus.Snapshot` takes the product name. Signature, version, archive bounds, save-before-quit and rollback checks stay in the shared implementation.

`PublishController(environment: .live(bundle:configuration:))` drives a maintainer control through `presentation`, `observe(owner:_:)` and `performAction(presenting:)`. Only the product's configured helper suffix and maintainer metadata grant that capability; a release feed disables it. A released copy (feed, no `<prefix>PublisherEnabled`) shows no Publish control. A copy that has both keys shows a setup message in place of Publish, so a wrong maintainer build is visible rather than silent. Review names the product/version and the exact frozen notes. Approval binds both archive and candidate receipt digests. Publication must pass a fresh public readback before the control hides.

## Download and archive safety

Downloads are streamed to a private file with a 100 MiB compressed ceiling; metadata responses have a 1 MiB ceiling. Announced lengths and every received chunk are checked before writing. HTTPS redirects cannot downgrade to HTTP.

Updater and maintainer candidate preparation use the same ZIP32 preflight before extraction: at most 20,000 regular-file/directory entries, 250 MiB per file and 750 MiB total expanded content. It rejects links/special files, path aliases, duplicate/colliding names, encryption, ZIP64, alternate-path metadata, inconsistent local/central headers and descriptors, overlaps and hidden payload ranges. Streaming raw-deflate validation checks actual expanded size and CRC with a fixed 64 KiB buffer, so lying size fields cannot evade the limits. Extraction disables resource-fork/xattr restoration. Signature and exact-version checks still follow extraction before installation.

Run the synthetic transfer/archive regression suite with `bash release-kit/tests/run-security.sh`.

## Publisher signatures

A release can be signed by its publisher, on top of Apple's code signature. Each product has its own Ed25519 key pair (CryptoKit, no other dependency). The private half lives only in 1Password; release builds carry the public half in `Info.plist` as `<prefix>UpdateSigningKey`.

**What is signed.** `<Name>-manifest.json`, schema 2: `product` (bundle identifier), `version`, `archiveName`, `archiveBytes`, `archiveSHA256`, `sourceDigest`, `fingerprint` and `algorithm`. The signature is the asset `<Name>-manifest.json.sig`: the base64 of the 64-byte signature over the manifest's exact bytes. Its name does not end in `.zip`, so ClipEdge 2.3.4 (first `ClipEdge*.zip`), UniMagic 1.0.4 (exact archive name) and the publisher's archive checks do not mistake it for the app.

**What a copy with a key checks, in order:** the signature over the downloaded manifest bytes; that the manifest names this app and the release's version; that it names the archive asset and its listed length; then, after the download, that the archive's length and SHA-256 equal the manifest's. Only then does the ZIP preflight run, followed by unpacking, the Apple signature check and the version check, all unchanged. The manifest and signature are fetched only when the release is newer than the running copy, with 64 KiB and 1 KiB download limits. Refusals reuse the existing `notClipEdge` failure, so a state file written by this build still decodes after Go Back to an older one. Go Back needs no signature.

**Copies without a key** (ClipEdge 2.3.4, UniMagic 1.0.4, forks, source builds) work as before: they neither fetch nor trust a signature. That is how they reach the first signed release. A key that is present but not 32 bytes of base64 fails closed: every check stops with "this copy's check for the publisher's signature is damaged".

**Publishing.** `release-product.json` (or ClipEdge's default in `publisher/ProductSpec.swift`) names `updateSigningKey` (the public half) and `signingKeyScript` (a relative path). With no `updateSigningKey`, publishing is unsigned, as before. With one:
- `prepare` passes `RELEASE_KIT_UPDATE_KEY` to the release script and refuses a build whose `Info.plist` does not carry that exact key. A build that carries a key the settings do not name is refused too.
- `publish` signs before it clones or pushes anything, so declining leaves nothing public. It runs `signingKeyScript read`, reads the base64 private half from the script's standard output through a pipe (never `Command.run`, a temporary file, a log or the progress file), checks that it matches `updateSigningKey`, signs, checks the signature and drops the key. A signature already in the candidate folder that still verifies is reused, so a retry asks once.
- Exit 77 from the script means "You declined the signing request. Nothing was published."; 69, the request could not be shown; 64, it was incomplete.
- The signature is uploaded with the archive, read back from the draft and checked before the draft is made public, then checked again in the public readback.
- A prior release with a schema 1 manifest (ClipEdge 2.3.4) is still read as the latest.

`src/release-kit/tests/run-security.sh` runs `SignatureTests.swift`; ClipEdge's `tools/publisher/Tests.swift` covers the signed publishing round and `tools/test-self-update.sh` the installed-app scenarios.

### The key scripts and first-time setup

ClipEdge's script is `tools/release-key.sh`; UniMagic's is `tools/private/release-key.sh`. Neither is exported to the public source. Both ask for the owner's approval each time, through the maintainer's own approval wrapper.

- `read` prints the private half from the 1Password item *ClipEdge release signing* or *UniMagic release signing*.
- `create` runs once per product. It asks 1Password whether the item already exists and refuses if it does. Otherwise it generates the pair with a small CryptoKit program in a private temporary folder, writes the 1Password item template there (mode 0600, folder 0700), saves the item through `op-reason`, removes the folder, and prints only the public half and the line to add to the release settings. The private half stays out of every command line, which `op-reason` records.

First time, for each product: run `bash tools/release-key.sh create` (UniMagic: `bash tools/private/release-key.sh create`), approve both windows, paste the printed line into the release settings, rebuild the maintainer copy (the settings are part of the content fingerprint), then publish as usual. The first signed release is the first one whose copies check signatures.

### If the private half is lost or leaks

There is no key rotation. If the 1Password item is lost, copies that carry the public half refuse every later release, so their people need to download a new version from the release page by hand. Keep a backup copy of the item. If the private half leaks, someone who also holds the Apple signing certificate could publish an update those copies accept; anyone holding only one of the two still cannot.

## Review prompt

With automatic updates off, once an update is ready, ClipEdge's Updates menu and UniMagic's Updates settings offer **Copy Review Prompt**. It copies a fixed prompt naming the installed and new versions, the release page, the GitHub comparison between the two tags, the archive SHA-256 and source digest when the copy checked a signature, and whether it did, and asks an assistant for a plain install / do-not-install answer. It is not offered in automatic mode.

## Immutable candidate engine

Run `bash release-kit/publisher/run.sh SOURCE_ROOT identity|status|prepare|publish [options]`. The source root supplies `release-product.json`; `publisher/ProductSpec.swift` defines its fields. Script hooks are relative file paths run as separate arguments, with no interpolated shell command. The export hook receives a new destination directory. Verification hooks run against that frozen export. The release hook writes the configured app/archive paths with `{version}` substituted. It receives `RELEASE_KIT_UPDATE_FEED` (plus the legacy ClipEdge variable) and, for a product with a publisher key, `RELEASE_KIT_UPDATE_KEY`.

`identityPrefixes` and `identityExact` select runtime/build inputs. `excludePrefixes` skips derived/private trees before examining symlinks. `sourceMappings` projects canonical relative fallback files/directories into portable export paths; an existing real export path takes precedence. Export and local fingerprints must match. Source mappings apply only to source roots carrying the product spec, never to a signed app's tree digest.

`prepare --running-fingerprint HEX64` freezes, verifies, builds, hashes and verifies the signed app/archive. `publish --running-fingerprint HEX64 --candidate ID --archive-sha256 HEX64 --receipt-sha256 HEX64 --approve` uploads those frozen bytes. The decoder in `RKPublishProtocol.swift` defines the native response protocol. `--progress-file` optionally names an already-created writable JSONL file. The built app must have an icon: `CFBundleIconFile` names a file in `Contents/Resources` (with or without `.icns`, as ClipEdge's `AppIcon.icns` and UniMagic's `AppIcon`) that starts with the `icns` signature. Otherwise nothing is published.

The app watches the helper with the `PublishWatch` state machine in `RKPublishWatch.swift` and stops it when it stalls or reaches its ceiling. The helper then stops every command it started, with their children: each command runs in its own process group, which gets SIGTERM and, 3 seconds later, SIGKILL, inside the app's own 5-second grace. Run from Terminal, commands stay in the terminal's group, so Control-C reaches them and a password prompt still works.

Initial publication requires `allowInitialRelease: true`, a verified GitHub 404 for latest release, an existing main commit as the concurrency baseline and a certificate-signed first app. Later candidates must satisfy the preceding release's signing requirement. A product whose `PublisherProduct.rebuild` names its build script, built app and reinstall script offers **Rebuild** when its source moved on: the helper builds, refuses a build whose `<prefix>ContentFingerprint` differs from the source or whose `Info.plist` would hide Publish and Rebuild (no `<prefix>PublisherEnabled`, or a `<prefix>UpdateFeed` beside it), then starts the reinstall detached so it outlives the app it replaces (the reinstall script reopens the app). A product without `rebuild` keeps the **Rebuild needed** notice. Both products have it: ClipEdge's scripts are in its `tools/`, UniMagic's in `tools/private/` ([UniMagic maintainer build](../tools/private/README.md)). Source publication preserves contributor commits and refuses uncontained public changes. A public file whose bytes the vault source once committed at the same path (for example, documentation synchronized to public main between releases) is an earlier copy of vault source: the candidate supersedes it rather than counting it as a missing change. A file the vault never held, or a public deletion, is still refused until reconciled. No operation overwrites an unrelated public tag or silently treats a network failure as equality.

## ClipEdge packaging

Canonical ClipEdge root files are compatibility stubs; its shell tools compile the shared kit. Its portable exporter writes the same shared files under their original root filenames and includes the standalone identity dependencies. The public export builds without the vault. Content identity overlays the effective shared bytes for canonical ClipEdge only, so it matches the portable frozen tree.

## Verification

The kit's runners are `tests/run-security.sh`, `run-initial-publish.sh` (candidate, icon and rebuild checks), `run-release-tree.sh`, `run-publish-watch.sh` (stall limits and setup messages) and `run-process-tree.sh` (a stopped helper leaves no child or grandchild running). UniMagic's `tools/test-release.sh` runs all five. `tests/SourceGraphTests.swift` checks the canonical/frozen source graph with synthetic files, exclusions and symlink refusals. The ClipEdge retained updater, file, self-update, installer, Publish and Settings suites exercise the shared implementation. No real history or personal store is required by these checks.

## Protecting an old Mac release

UniMagic's product config pins GitHub’s **Latest** label to `v1.0.3`. Older copies read that endpoint and can otherwise replace themselves with an application requiring a newer system. New UniMagic builds read the 12 most recent GitHub releases, select the largest stable three-part version with a complete, exact-name Apple Silicon archive, and verify the app signature, declared macOS floor and version before replacement. Publishing checks the protected tag, promotes the reviewed draft with `--latest=false`, then verifies the public artifact and both endpoints. Incomplete metadata, a changed protected tag, or a list without a matching stable archive stops that operation. Products without a protected tag retain the single-release behavior.

On macOS 26 or later, install the first new UniMagic build manually from the full Releases list. An existing v1.0.3 update checker cannot discover the new lane, even if automatic updates were enabled. Replacing the app bundle preserves its external library and consent. Mac builds with the new paired helper select the same stable release for phone payloads, still subject to that phone’s current consent, signing, artifact checks and device verification. A paired Mac staying on 1.0.3 continues to see its original feed.
