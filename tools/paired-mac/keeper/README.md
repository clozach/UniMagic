# Paired-Mac delivery and frozen signing renewal

For a confirmed fresh Amaanah installation, run `node keeper.mjs install --app /absolute/path/to/signed/PowWorm.app --bootstrap`. Use this only after confirming the previous app and its data were intentionally removed if a release was registered before. The command requires fresh signing and absent app metadata under the shared install lock. It retains any earlier frozen release and saved-file snapshots. It records the new release only after reading back its bundle, version, build and installation URL. If a device install was attempted and verification fails, inspect the attempt listed under `bootstrapAttempt` in `keeper.mjs status`. A reviewed install can be adopted using `keeper.mjs adopt --app <frozen app from bootstrap-intent.json>` once the phone reports the matching version and build.

The existing `keeper.mjs` remains Amaanah’s renewal entry point. Its frozen-release policy, extension set and paused notification behavior are preserved. The paired device identifier now comes from private `native-device.json` (`{"identifier":"…"}`) under the keeper state root, or an explicit `UNIMAGIC_DEVICE_ID` environment value; it is not embedded in source. A missing legacy configuration stops with an error.

`product-cli.mjs` is the standalone, explicitly configured delivery entry point. `products.mjs` supplies UniMagic’s identities; `--config /private/product.json` supplies another operator’s own team, certificate, App Group, extension set, private state and shared lock. New users need matching Apple profiles for their device. There is no paid enrollment or credential collection. All source/profile bootstrap, renewal and installation actions use the shared maintenance lock.

```bash
node product-cli.mjs provision-profiles
node product-cli.mjs sign --app /private/Unimagic.app
node product-cli.mjs install --app /private/signed/Unimagic.app --bootstrap
node product-cli.mjs adopt --app /private/signed/Unimagic.app
node product-cli.mjs check-updates --trusted-app /Applications/UniMagic.app
node product-cli.mjs renew
node product-cli.mjs status
```

Read `status` to see whether the last verified signing expiry is still valid. If Xcode reports an expired or missing Apple Account session, renewal saves an authentication hold and stops before installation. The scheduled and Mac app checks honor this hold, including `renew --force`. After signing back in to the existing Apple Account in Xcode, run `node product-cli.mjs resume-auth`, then `node product-cli.mjs renew`. Verify `status` shows healthy with a new expiry and the same version and build.

A transient error saves a six-hour backoff. A missing or changed frozen artifact, changed installed identity, or uncertain installation result stops renewal, feature-update checks and operator installs for review. Each installation records its intent before the OS install begins, after its final consent check where applicable. Interruption or failure to save the verified receipt leaves the last verified frozen release and receipt registered and blocks another install. Inspect the saved attempt before any installation. The CLI returns renewal failures as JSON on stderr with a nonzero exit and includes the registered expiry when known.

`adopt` is the reviewed way out of an installation hold (`needs_review` or `installing`): for example, when the phone finished installing but its reply never reached the Mac. Under the shared lock it requires a held state, a signed app newer than the registered release, a phone reporting that same version and build, and saved files that match the held attempt's `saved-before` snapshot. It compares against a `saved-after*` snapshot already retained in that attempt, or takes one if none exists. Only when every check passes does it write a receipt and register the release as healthy; any failure leaves the hold untouched. It installs nothing. Do not clear a hold by editing `state.json`.

`provision-profiles` uses `xcodebuild -allowProvisioningUpdates` with the existing Xcode account to request profiles for the app, keyboard and Controls extension. It does not install or launch anything. `sign` uses exact valid cached profiles; an unavailable account/profile is an explicit bootstrap limitation. `--bootstrap` requires an absent destination; subsequent explicitly authorized operator upgrades use `--operator`. Signing renewal only re-signs the registered frozen release; it does not discover a new version or use feature-update consent. Near expiry it requests fresh profiles, retaining the originals if authentication fails. The portable Mac app may check frozen signing every six hours, independently of feature-update consent. Al’s additional vault `renew-unimagic` task checks every fifteen minutes, including while the Mac app is closed. Both call the same idempotent `renew` path and share the installation/build lock; neither discovers a feature release or sends phone alerts. The existing `renew-powworm` task remains separate.

`check-updates` reads the iPhone’s current `paired-mac-updates-v1.json` under the install lock. Missing, malformed, inaccessible or off policy means no network release lookup, except a fresh manual check request permits discovery. The default-off “Install updates through my paired Mac” switch is app-owned. A manual check does not authorize installation while off. This check uses `clozach/UniMagic`’s stable `v<version>` release and the single `UniMagic-<version>-macOS-arm64.zip` asset. It verifies the downloaded Mac app against the independently installed app’s certificate-backed designated requirement and bundle identity. The signed Mac app seals `Contents/Resources/iOS/{manifest.json,UniMagic-iOS.unsigned.zip}`. The manifest pins product/version/build and archive digest. Target identities, profile team, signed entitlements, certificate, extension set, matching corpus, Full Access off and data preservation are checked before/after installation. Current consent is re-read immediately before installation; a changed revision defers it. Results return to `paired-mac-update-status-v1.json` for in-app status. A digest or a GitHub URL alone is not accepted as authenticity.

Device build/signing material and migration exports stay private. Public iOS payloads contain no provisioning profiles, copied icon font or personal screenshot-history seed. The public Mac archive must avoid resource-fork `__MACOSX` entries (`ditto --norsrc`) and contain a single `UniMagic.app` root.

## Separate app and keyboard migration

Run these only while the source/destination app and keyboards are stopped. No process is terminated by these tools.

```bash
node product-cli.mjs migration-export --out /private/new-source-export
node product-cli.mjs migration-verify --snapshot /private/new-source-export
node product-cli.mjs migration-inspect --destination --out /private/new-destination-baseline
node product-cli.mjs migration-import --snapshot /private/new-source-export --out /private/new-import-receipt
# If the standalone app has already created initial stores, explicitly approve
# that observed baseline; any later changes still refuse the import:
node product-cli.mjs migration-import --snapshot /private/new-source-export --out /private/new-import-receipt --expected /private/new-destination-baseline/manifest.json
```

The exporter performs two stable reads, verifies SQLite integrity/version, and keeps app/keyboard learning, preferences and histories separate. No histories are merged. SQLite sidecars stop transfer until a clean checkpoint/close. The importer snapshots the destination, accepts only absent/identical files or an explicit exact baseline, rechecks each host before writing, skips identical retry files and verifies every transferred byte. Existing or newer unapproved data stops the operation. Originals, destination snapshots and receipts remain private. These primitives do not retire PowWorm’s embedded picker or keyboard; that follows verified standalone migration and physical acceptance in the parent delivery run.

Tests: `node --test *.test.mjs`. Fixture tests cover default-off and malformed consent, fresh-read revocation, manual discovery without install authority, signature/archive boundaries, bootstrap readback, distinct app/keyboard stores, byte preservation, idempotence and refusal to overwrite newer data. Tests and Simulator captures do not certify physical-phone delivery.

After one successful OS install, both bootstrap and in-place delivery poll installed metadata for at most 20 seconds (500 ms intervals). Verification requires the exact bundle, version, build and nonempty app URL; when the OS receipt supplies its installation URL, the queried URL must also match it, including same-build renewals. No install is repeated. Abort, wrong identity or timeout stops before the saved-after snapshot and maintenance-state update; retain the receipt and backups for inspection.

### One-time PowWorm keyboard retirement

PowWorm build 16 ships the app and notification service. Builds 10–15 retain their original keyboard for frozen-release renewal. From the signed build-15 installation, first close both keyboards, then run the following with the private path to the original verified transfer receipt:

    node keeper.mjs catch-up-keyboard --receipt <original-transfer-receipt.json>

This copies only changed keyboard files while their destination still matches the approved baseline and retains private backups. A divergent standalone edit stops the copy. After verifying an insertion using standalone UniMagic with Full Access off, install the signed build 16 using the receipt returned above:

    node keeper.mjs retire-keyboard --app <signed-PowWorm16.app> --transfer-receipt <catch-up-receipt.json>

The installer requires the registered build-15 identity, checks the transferred history against the standalone database and archives the retired keyboard and shared container. It verifies surviving PowWorm files after installation before registering build 16 for renewal. The ordinary install command refuses the transition. For rollback, retain the private attempt, reintroduce the old keyboard in a higher, deliberately supported build, and restore its archived stores only after comparing the destination. Never uninstall PowWorm to roll back. Independent paired-Mac UniMagic updates still use the standalone product configuration.

### Shelf Lens

The [Shelf Lens driver](../../../shelf-lens/renewal.md) uses the shared product keeper with one app target, no extensions, corpus or App Group, and separate private storage. Enrollment requires an exact signed hash and an installed identity matching the original installation URL. The app-only configuration is restricted to Shelf Lens. UniMagic retains its own keyboard, corpus and sharing checks.
