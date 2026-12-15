# UniMagic releases

## 1.0.24

### Mac

- The picker opens at once again. In 1.0.23 every ⌃⌘Space took over 3 seconds before any glyph appeared; now it takes under a tenth of a second, and about a fifth the first time after UniMagic starts. 1.0.23's own copy of the picker was missing a macOS permission that lets its JavaScript run at full speed. It also reloaded everything on each open, and now loads once. It uses more memory for that, about 470 MB at rest where 1.0.23 used 170.

## 1.0.23

Everything below is new since 1.0.4, the public release before it.

### Mac and iPhone

- The iPhone and the Mac draw the same glyphs. UniMagic includes fonts for characters that Apple's fonts lack, so 39,011 of 39,694 glyphs show their real shape. The other 683 show their code, because no free font has them yet. The fonts make UniMagic about 42 MB larger, twice that on iPhone.
- Both list the same categories in the same order: 29 collections and all 316 Unicode blocks, on by default. *Other Glyphs* and six built-in collections that repeated other categories are retired.
- Type a colour to see every emoji of that colour: *red*, or *red white* for both together. A glyph's details list its colours.
- Type *rune* or *runes* to see all 89 runes. Before, only *runic* found them.
- Collections of your own. Search shows matching collections beside glyphs, and the typed words can start a new one. Collections do not sync between devices yet.

### Mac

- **⌃⌘Space** opens UniMagic itself in any app, and UniMagic no longer has a Tinycast command or hands the shortcut to Tinycast. If you installed that command, remove it in Tinycast's Settings → Extensions; until then one press can open both. Words and history carry over, but choose your default skin tone again.
- **Settings → General → Open at login** keeps the shortcut working after you restart your Mac. It starts off; at login no window appears.
- UniMagic has its app icon, the graphite magic hat, in Finder and Spotlight. 1.0.4 showed a blank one.
- Press **⇧⌘A** on a glyph to add it to a collection or start a new one. Remove, reorder, rename, delete and undo all work from the keyboard.
- Search for **dash** to see how much space each dash takes: a dashed box follows each glyph's width and line height. **⇧⌘B** hides or shows the boxes.
- The Mac no longer hides glyphs it can't draw. Search for *egyptian hieroglyph* or *signwriting* to see some.
- Updates check a publisher signature. From this version on, UniMagic checks a downloaded update's signed description (app, version, download size and SHA-256) before unpacking it, and refuses an unsigned or altered one. 1.0.4 updates as before.
- With automatic updates off, a downloaded update offers **Copy Review Prompt**: a question for an AI assistant about what changed, to read before you install.
- Settings has a new look in UniMagic's earth tones, with two tabs. **Categories** is the full list with a search field (**⌘F**) and a count of how many are on. **General** holds updates, iPhone signing, the picker's shortcuts and **Open at login**. The **Done** button is gone: close the window with its red button, **Esc** or **⌘W**. Rest the pointer on a button to see its keyboard shortcut.
- Automatic updates is now one **Automatic / Manual** choice. Until you choose, neither is selected and no update check runs.
- Maintainer copy: a pink **Publish** button, naming the next version, sits alone in the top-right corner of Settings, on both tabs, as in ClipEdge. It checks the release by itself when Settings opens, fills from left to right while a release is prepared and published, and **⇧⌘P** presses it. The menu-bar menu has the same item. Other copies never show it.
- Maintainer copy: Publish finds the Node version the build needs by itself. Before, a newer Node on the Mac stopped every release at the test step.
- The download is the Mac app only, about 70 MB where it had grown to 126 MB. Copies already installed refuse an update over 100 MB, so this is what lets them update. The iPhone app is built from the source; Settings → General says so under **iPhone signing**.
- Maintainer copy: when a release stops, the dialog opens with what happened and whether anything was published, then the cause in a sentence, then the end of the log. Before, it said only that the release needed attention.
- Settings no longer has **Check iPhone updates**. The section is now **iPhone signing**, under **General**, and shows the renewal result.

### iPhone

- A new look: earth-tone colours in the app and the keyboard, and the hat from the app icon at the bottom of the app. The hat is the category button, glyphs rise out of it, and a picked glyph gives off a few sparks. Reduce Motion skips the motion.
- The stack-plus button adds a glyph to a new or existing collection. The keyboard reads your collections with Full Access off.
- A dashed outline shows how much space each glyph takes. **Selection boxes** in the category-header view turns it on or off.
- Select text, open the UniMagic keyboard and tap **Aa** for Upcase, Downcase and other text transformers you can search and teach in the app.
- The keyboard has a **Hide Keyboard** button at its bottom right.
- A dial sets how many lines **Recents** and **by Frequency of Use** show, up to All.
- The app has no update switch. Install each iPhone build from your Mac with the paired-Mac tool. The app is portrait only for now.

## 1.0.22 · Mac and iPhone

- Type a colour to see every emoji of that colour: *red*, or *red white* for both together. All 1,949 emoji are labelled with the colours that make up a real part of Apple's drawing, and a glyph's details list them.
- 352 colour words that didn't match the drawing are gone, such as *grey* on the blue arrow buttons.
- iPhone: *Suggest glyphs with OpenRouter* is removed from collections. Describing a text transformer still uses OpenRouter, with your own key.
- Mac: the *Related* heading in a glyph's details is shorter.

## 1.0.21 · Mac

- Collections, as on iPhone. Press **⇧⌘A** on a glyph to add it to a collection or start a new one. Search shows matching collections and categories under the first row of glyphs. Remove, reorder, rename, delete and undo all work from the keyboard.
- Collections do not sync between devices yet.

## 1.0.20 · Mac and iPhone

- The iPhone and the Mac draw the same glyphs. UniMagic now includes fonts for characters that Apple's fonts lack, so 39,011 of 39,694 glyphs show their real shape. The other 683 show their code, because no free font has them yet.
- The Mac no longer hides glyphs it can't draw. Search for *egyptian hieroglyph* or *signwriting* to see some.
- Both show the same categories in the same order: 29 collections and all 316 Unicode blocks, on by default. *Other Glyphs* and six built-in collections that repeated other categories are retired on the Mac, as they were on iPhone in 1.0.17.
- UniMagic is larger: the fonts add about 42 MB, and the iPhone carries them twice, once for the app and once for the keyboard.

## 1.0.19 · local iPhone build

- Selection transformers: Upcase, Downcase and a searchable, teachable library in the keyboard. Edit recipes in the app, with optional OpenRouter help.

## 1.0.18 · iPhone

- A dashed outline shows each glyph’s typographic bounds in Browse, Search, details and the keyboard. **Selection boxes** in the app’s category-header view turns the outlines on or off for both the app and keyboard. It starts on.

## 1.0.17 · iPhone

- Search shows matching collections alongside glyphs. Tap a collection to browse it, or use the typed words to start a new one. Clear Search appears when there is text.
- The stack-plus button adds a glyph to a new or existing collection. Removing the last glyph and its collection is one undoable edit. Open the header list to change visibility, rename, reorder or edit members. The keyboard reads saved collections with Full Access off.
- Other Glyphs and six redundant built-in destinations are retired, including on upgrades with saved visibility overrides. All 39,694 glyph records remain accessible. The Help button is retired.
- Optional OpenRouter suggestions preview actual glyphs before saving. Visual requests use an Apple-rendered contact sheet. Busy requests wait before retrying within the same generation budget.

## 1.0.16 · local iPhone build

- Browse and search share a continuous picker in both the app and keyboard. Category settings and Back sit to the left of the logo, with history line limits and Help on the right. Back appears when there is a previous context.
- Search keeps fast typing and pasted characters intact while results update. The category filter stays visible when the keyboard opens. Returning from a glyph’s context restores its position in the grid.
- The experimental custom collections, page swiping and prompt generator were retired. The update preserves saved data from that experiment. The independent Recents and frequency dials still run from one line to All.

## 1.0.15 · local iPhone build

- **Undo learning** stays hidden until a learning change can be undone. Its reserved space keeps the picker controls in place when it appears or disappears.

## 1.0.14 · local iPhone build

- The iPhone keyboard has a **Hide Keyboard** button at the bottom right, using the upright keyboard-and-down-chevron icon. It dismisses the keyboard from Browse or Search without changing your text or clearing the query.

## 1.0.13 · local iPhone and Mac builds

- The iPhone app and keyboard have six editable collection pages. Create a collection with an on-device Apple Intelligence query, add or reorder glyphs by hand, and manage collection rows with swipe and drag gestures. Separate history line controls set the depth of Recents and frequency lists in each picker.
- The Mac app's Settings → Updates no longer has **Check iPhone updates** or the unattended iPhone update check behind it. The section is now **iPhone signing** and shows the renewal result. Signing renewal keeps its six-hour cadence while the app runs.

## 1.0.12 · local iPhone build

- The iPhone app's Settings no longer has **Install updates through my paired Mac**, **Check for updates** or their status line. Settings opens on the category list; the version stays in the bottom corner.
- The first launch deletes an update choice saved by an earlier version, so a phone that had the switch on stops asking the Mac for unattended installs.

## 1.0.11 · local iPhone build

- Six range-based collections that held nothing unique (Writing, Numbers, Stars & bullets, Enclosed numbers, Enclosed letters, Music) are off by default on iPhone. They remain in category settings.

## 1.0.10 · local iPhone build

- Tap sparks are bigger and random: 9 to 12 stars of mixed sizes and colours that travel past a fingertip.
- The iPhone app is portrait only for now.
- A glyph picked from a search shows under Recents and Frequently used as soon as the search is cleared.

## 1.0.9 · local iPhone build

- The glow behind the hat takes the colour of the current category's tile and changes as you scroll or choose.
- The category list runs in the same order as the grid, top to bottom, and opens with the current category in view. Find category stays below the list.
- Choosing a category makes its glyphs rise out of the hat, as pressing Search does. The burst now waits until the glyphs are loaded.
- On iPhone every Unicode block (Georgian, Telugu and 314 more) is its own category by default, in place of the single Other Glyphs category. Saved choices in category settings still win.

## 1.0.8 · local iPhone appearance build

- The hat from the app icon sits at the bottom of the iPhone app and is the category button. The current category's symbol floats above it, a warm glow rises from it behind the glyphs, and the category list opens out of it.
- New results rise out of the hat, and a picked glyph gives off a few sparks. Both are skipped when Reduce Motion is on.
- One balanced title row: category settings on the left, the UniMagic wordmark in the middle, help on the right. Search sits in its own rounded field below. Every button draws its own shape, so iOS Button Shapes no longer adds overlapping blobs.
- Section headings carry a coloured tile for the category symbol, in five mosaic colours, and the category list uses the same tiles.

## 1.0.7 · local iPhone appearance build

- Earth-tone palette on iPhone and in the keyboard: cream paper and umber glyphs in light mode, dark loam and parchment glyphs in dark mode, with a terracotta accent.
- Glyph tiles and the floating category chooser no longer show underlines when iOS Button Shapes is on.

## 1.0.6 · local maintenance build

- Signing-profile requests explicitly select the paired iPhone and allow its registration, so renewal can recover after Apple sign-in.
- Report expired iPhone signing and retain authentication failures until explicit recovery after Xcode sign-in.
- Stop uncertain installation retries and preserve the last verified release and saved-data receipt.
- Require verified renewal results before the Mac app displays success. Feature-update choices remain separate.

## 1.0.5 · local icon build

- Apply the selected graphite magic-hat artwork to the native apps and optional Tinycast command.

## 1.0.4

- The standalone Mac app and the integrated Tinycast command run the same Unicode palette. The Mac app includes a dedicated picker host and can run independently.
- Restore the category dropdown, on-demand details, automatic paging and keyboard navigation. An immediate repeat of Control–Command–Space closes the picker. After choosing an eligible emoji it opens skin tones.
- The shared Mac picker requires macOS 26+. Upgrade from 1.0.3 with one manual download, then opt into automatic updates if desired. Older Macs retain 1.0.3.

## 1.0.3

- The iPhone picker keeps its momentum across glyph pages during fast flicks. Slow drags keep their precision.
- Browsing loads glyphs around the visible area, and returning from Details restores the selected Recents entry.

## 1.0.2

- A native Mac menu-bar picker, available without Tinycast, with the existing Unicode search, learning, browsing and glyph details.
- A standalone iPhone app and keyboard, preserving separate native histories and no Full Access requirement.
- Optional Tinycast access to the same Mac library, with migration from the retired Obsidian plugin.
- Clear opt-in updates, easy opt-out, category visibility settings and visible installed versions.
- Verified paired-Mac iPhone updates and signing renewal, with data preservation and recovery.
- A reusable maintainer Publish workflow and portable public source with third-party notices.
