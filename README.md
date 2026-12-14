# UniMagic

A Unicode picker that learns your words. Find a character, browse a category, teach an alias, then paste the exact Unicode string. Glyph search, browsing and learning work offline.

<a href="docs/showcase/showcase.mp4"><img src="docs/showcase/showcase.webp" width="720" alt="UniMagic's showcase film, 27 seconds, looping; the picture links to the film as an MP4 file. A sorcerer's hat flies from scene to scene. On three iPhone screens, a search for “alch” finds Alchemical Symbols, the app learns the word “huh” for ‽, and the UniMagic keyboard puts ♞ into a message. On a Mac, a search for “hiero” finds hieroglyphs. At the end the hat pours out characters while a counter labelled “characters already in this Mac's fonts” runs up to 27,377."></a>

The film shows UniMagic 1.0.18 on iPhone and 1.0.13 on Mac, recorded in December 2026. The current release does everything it shows; the sections below describe the rest. Version 1.0.4 and earlier look and work differently: they have no hat and no collections of your own, and the iPhone app and the UniMagic keyboard use older colours, the keyboard an older layout. Each release offers one app to download, the Mac app, which carries the iPhone app as an unsigned build. Installing that takes your own Apple development signing and a Mac paired with your iPhone ([Install](#install)).

The number at the end, 27,377, is a count from the Mac that rendered the film: of the 39,626 Unicode characters and sequences in UniMagic's character list at the time, 27,377 had a visible shape in that Mac's fonts. Blank ones, such as spaces, are not counted. Another Mac can count differently. The picture links to the film, an MP4 file of 4.8 MB, which GitHub offers as a download, not a player. [The film's own page](docs/showcase/README.md) says how it was made and [which parts are staged](docs/showcase/README.md#what-is-staged).

On Mac, UniMagic is a menu-bar app. Nothing else has to be installed or running. Its picker window is built from a pinned copy of the open-source launcher Tinycast’s window code, which runs inside UniMagic as a separate process ([Licenses](#licenses)).

Press **Control–Command–Space** in any app to open the picker. The shortcut works while UniMagic is running; turn on **Settings → General → Open at login** to have it ready after a restart. Press it again immediately to dismiss. Navigate to an emoji with skin tones and the same shortcut opens its tone choices. Arrow keys move the selection while the search field is empty. Scroll past the last visible row to load more automatically. **Return** inserts the selection, **Command–Return** inserts and keeps the picker open, and **Command–K** opens its actions.

On Mac, search for **dash** to see how much space each dash occupies in text. The dashed box around a glyph follows its advance width and line height. Use **⇧⌘B** or open **⌘K → Hide Selection Boxes** to hide the outlines. **Show Selection Boxes** restores them. UniMagic remembers the choice.

The iPhone and Mac list the same categories and draw the same glyphs. UniMagic includes fonts for characters that Apple's fonts lack, which adds about 42 MB, twice on iPhone. Search for **egyptian hieroglyph** or **signwriting** to see some. 683 glyphs show their code because no free font has them yet.

On iPhone, tap a glyph to copy it or hold it for details. Search mixes glyphs with matching collections. Tap a collection result to jump to its place in the grid. Back restores your search. In the keyboard, tapping a glyph inserts it into the host field. By default, a dashed outline shows how much space each glyph takes. In the app, tap **Show category headers** and use **Selection boxes** to hide or show those outlines in both the app and the keyboard.

Tap the category-header button beside the logo or the hat below the grid to see every available category header in place. The eye on each header controls whether the category appears while browsing. Tap a shown header to reveal its glyphs. Tap its symbol for artwork or member editing. Manual collections sit below Recents and by Frequency of Use. Swipe a manual header to rename or delete it. Hold and drag to move it, or release after the lift to pin it for a group move.

Use the stack-plus button to add a glyph to a new or existing collection. From search, **Create “…” collection** takes the typed words as its name. Pick the first glyph to save it. Removing the last glyph removes its collection in the same edit. Undo restores the collection and its last glyph together. Manual collections work offline. The keyboard reads the app’s saved collections with Full Access off.

Type a colour to see every emoji of that colour: **red**, or **red white** for both together. Colours are red, orange, yellow, green, blue, purple, pink, brown, black, white and gray. They describe Apple's drawings, so they're the same on the iPhone and the Mac. A glyph's details list its colours.

Tap the keyboard-and-down-chevron button at the keyboard's bottom right to **Hide Keyboard**. It stays in the same place in Browse and Search. Your text and current search are kept; tap the text field to bring the keyboard back.

On Mac, press **⇧⌘A** on a glyph to add it to a collection, or type a name there to start a new one. Type part of a collection's name in search to find it, then press Return to open it. Inside, **⌃⇧X** removes a glyph and **⌥⌘←** or **⌥⌘→** moves it. Rename, reorder and delete collections from **⌘K** in Category Settings. The Mac and the iPhone keep separate collections for now.

The dial to the right of the app logo or at the end of the keyboard’s category strip sets the number of lines in **Recents** and **by Frequency of Use**. Set either to **All** for the full history. The app and keyboard remember their line counts independently.

## Install

Download the Apple Silicon Mac app from [Releases](https://github.com/clozach/UniMagic/releases). From 1.0.22 the download is the Mac app only; the iPhone app is built from this source with your own signing. Current direct downloads are development-certificate signed, not Developer ID notarized; macOS may require an explicit security allowance. No App Store/TestFlight distribution is offered yet. The iPhone build uses your own Apple development signing and a paired Mac; an app cannot install its own iOS updates.

**Version 1.0.4 and later require macOS 26+.** If you already use 1.0.3 on a compatible Mac, download the new app once from Releases. Its opt-in updater follows subsequent compatible releases. Macs running macOS 14–15 stay on [1.0.3](https://github.com/clozach/UniMagic/releases/tag/v1.0.3). GitHub’s Latest badge stays on that legacy release because its updater cannot check operating-system requirements. The newer public releases appear in the release list.

If another app also uses Control–Command–Space, one press can open both: clear the shortcut in the other app. Versions up to 1.0.22 could also install a Tinycast command. If you did, remove **Unimagic** in Tinycast’s Settings → Extensions. Your words and history stay; a default skin tone set there has to be chosen again here.

On iPhone, the header view shows the installed version and build. On Mac, Settings contains category visibility and update consent. Automatic feature updates start off. From 1.0.12 the iPhone app has no update switch: install each iPhone build from your Mac with the paired-Mac CLI (`sign`, then `install --operator`). The first launch of 1.0.12 deletes an update choice saved by an earlier version. Mac releases up to 1.0.4 still show **Check iPhone updates** under Settings → Updates; for a phone on 1.0.12 or later it reports that no update choice is available and installs nothing. Later Mac releases show **iPhone signing** there, with the renewal result and no update check. Re-signing the installed release is separate maintenance and still depends on available Apple signing access. Updates never use keyboard Full Access.

If Apple sign-in expires, renewal stops and retains the installed release and its data. Sign in again in Xcode → Settings → Apple Accounts, run the paired-Mac CLI's `resume-auth`, then `renew`. The CLI's `status` reports current expiry and any authentication or preservation hold; an old successful installation is not evidence that signing is still valid.

## Build from source

The shared Mac picker uses the macOS 26 SDK and runs on macOS 26 or later. Building it requires Xcode, XcodeGen, Git, Node **22.21.1** and pnpm. The test and release scripts find that Node themselves (fnm, nvm, Volta, asdf or `UNIMAGIC_NODE`), so a newer `node` earlier on your PATH does no harm. The build fetches a pinned public Tinycast revision for the dedicated picker host. The Mac build bundles that pinned runtime and its full license; installed users do not need Node. Set `UNIMAGIC_NODE` to that executable if your shell uses another Node version.

```bash
pnpm install --frozen-lockfile
pnpm gen
pnpm test
pnpm typecheck
node macos/build.mjs
```

The app is written to `macos/build/UniMagic.app`. A source build has no automatic-update feed and does not publish anything. The canonical maintainer build exposes Publish; another trusted checkout can request it with UNIMAGIC_MAINTAINER=1. Public release builds strip this machine-local capability. The release pipeline freezes the source, runs checks, builds one signed candidate, reviews version/notes, verifies its artifacts, then publishes that same candidate. `release-product.json` configures the shared engine. Default release build numbers advance with the semantic version; the Mac and embedded phone payload must match.

The iOS project and CLI recipes live in `ios/`. Build an unsigned portable payload with `node ios/package-payload.mjs OUTPUT_DIRECTORY`. Use your own signing team, certificate and device configuration for installation; provisioning profiles and device identifiers are not public source inputs. The paired-Mac CLI lives in `tools/paired-mac/keeper/product-cli.mjs`.

## Data and recovery

The Mac app keeps its library on your Mac, in `~/Library/Application Support/UniMagic/Library`. Migration preserves both learning/usage and the separate full-history/category-preferences store from the retired Obsidian host. Native iPhone app and keyboard histories, learning and symbol overrides remain separate. There is no automatic Mac–phone vocabulary sync.

Paired-Mac installation takes preservation snapshots and verifies installed identity and saved data. Migration must be verified before an old app is retired. Keep recovery snapshots private; they are not test fixtures or public release artifacts.

## Licenses

UniMagic’s own picker command, controller, and release tools use the [MIT license](LICENSE). The bundled PickerHost process and its modifications use [AGPL-3.0-or-later](macos/picker-host/LICENSE). Its exact [Tinycast revision](macos/picker-host/TINYCAST_REVISION), [source modifications](macos/picker-host) and [build script](macos/build-picker-host.mjs) are public. Unicode data, inherited curation and bundled dependencies retain their [third-party notices](THIRD_PARTY_NOTICES.md). Categories, keywords and character coverage are preserved; the copied UniChar category-icon font is replaced with system artwork.

The bundled fonts keep the SIL Open Font License 1.1. [Fonts and copyrights](licenses/Fonts-OFL.txt) · [versions and sources](fonts/manifest.json)

### App artwork

The app uses the selected H06 graphite wizard-hat artwork. `branding/AppIcon.png` is the master; `node branding/build-icons.mjs` exports the macOS icon, iOS universal asset and picker image. Both platform build commands regenerate these assets.

The hat at the bottom of the iPhone app is cut from the same drawing. `branding/hat/cut-hat.swift` writes its light and dark images into `ios/Resources/Assets.xcassets/Hat.imageset`; run it again only when the master artwork changes:

```bash
swiftc -O branding/hat/cut-hat.swift -o /tmp/cut-hat && /tmp/cut-hat branding/AppIcon.png ios/Resources/Assets.xcassets/Hat.imageset
```

### Selection transformers on iPhone

In an editor, select text, open the UniMagic keyboard and tap **Aa** for Upcase or Downcase. Search by name or keyword. In the standalone app, tap the type-size button beside search to teach aliases, inspect steps and try a sample. Describe a new command at the end of the list or request a change inside an existing command. Review before saving. The optional OpenRouter request uses your own key, saved in the device Keychain, and may cost money. It sends the request and current definition, excluding learned words and sample text. The keyboard executes validated steps locally with Full Access off. Sign both targets with the same App Group to share edits. Secure fields and some editors prevent custom keyboard access.
