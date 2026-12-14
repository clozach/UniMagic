# Verify the Mac picker

Run from the source root after building the app:

```sh
node macos/verify-bridge.mjs
node macos/verify-native.mjs
node macos/verify-picker.mjs macos/build/UniMagic.app /tmp/unimagic-picker-proof
```

The last command starts the actual bundled PickerHost process using a temporary synthetic home and its own non-key palette. It sends window-local events, reads the focused AppKit field editor and the picker’s render tree, captures the light and dark windows, and closes the helper by closing its input pipe. It does not post system keyboard events or paste into other apps. The fixtures use a disposable library and disable the global shortcut. The bridge and settings fixtures cover persisted category changes, external category changes, serialized keeper checks and the phone renewal cadence.

Use these gestures to check the visible result:

- Invoke the picker twice without another interaction. The second press dismisses it.
- Search for `dash`. Compare the widths of the en dash and em dash. Open ⌘K, type `Selection Boxes`, then press Return on **Hide Selection Boxes**. The outlines disappear and the selected dash stays in place. Press ⇧⌘B to restore them. Reopen the picker to check your choice.
- Search for `arrow`. Scroll past the end of the first batch and continue through the results.
- With the caret at the end of the search text, press ⌘A and type `x`. Only `x` should remain.
- Clear the focused search field and press Right. The selection should move one tile.
- Navigate to 👋, press ⌃⌘Space and choose a tone. Escape returns to that search.
- Open Settings from the menu or `unimagic://settings`. It opens on **General**: check update consent (the **Automatic / Manual** choice; neither is chosen before you choose) and read the version in the lower corner. Press **⌘1** for **Categories**, type in the search field (**⌘F** returns to it), and change a category: the count at the right of the search field follows. **⌘2** returns to General. **Esc** clears a typed search first, then closes the window; **⌘W** and the red button close it too.
- Maintainer copy only (built by `tools/private/build.sh`): a pink **Publish** button naming the next version sits alone in the top-right corner of Settings on both tabs, and the menu-bar menu has the same item. Rest the pointer on it to read what it will do and its shortcut, **⇧⌘P**. Do not press it unless you mean to start a release. A copy built any other way shows neither.
- Settings pictures without touching your library: `UNIMAGIC_FIXTURE=1 UNIMAGIC_CAPTURE_SETTINGS=1 UNIMAGIC_LIBRARY=<empty folder> UNIMAGIC_CAPTURE=<file.png> macos/build/UniMagic.app/Contents/MacOS/UniMagic` writes the General tab; add `UNIMAGIC_CAPTURE_SETTINGS_CATEGORIES=1` for Categories, `UNIMAGIC_APPEARANCE=dark`, `UNIMAGIC_FIXTURE_UPDATES=unasked|manual|automatic|ready|failed|maintainer` for an update state and `UNIMAGIC_FIXTURE_PUBLISH=bright|progress|neutral` for the Publish button. `node macos/verify-native.mjs` runs three of these with `UNIMAGIC_CHECK_PUBLISH` and `UNIMAGIC_CHECK_TABS`, which fail the run if Publish is not hidden or pink in its corner as expected, if ⇧⌘P presses it when it cannot be pressed (or fails to when it can), if a press on a tab does not open it, or if ⌘1, ⌘2, ⌘F or Esc stop working. The presses are sent to the fixture's own window only.
- Press ⌃⌘Space in another app. The picker opens over it. Turn **Settings → General → Open at login** on (**⌥⌘L**) or off (**⇧⌥⌘L**) and compare System Settings → General → Login Items. `UNIMAGIC_FIXTURE_LOGIN=on|approval` shows its other states in a settings picture.
- To check delivery manually, invoke UniMagic over a disposable editor, insert a glyph and try ⌘Return to keep the picker open. Without Accessibility permission UniMagic copies the glyph and explains how to allow insertion.

The standalone helper has a separate bundle identity. It sends normal and keep-open text insertions back to the signed UniMagic controller. The controller validates the captured target process and current pasteboard contents before posting a PID-specific ⌘V. The isolated fixture does not validate macOS permission on a particular user's live machine.

## November 5 verification

The independent standalone fixture passed in light and dark appearances against public Tinycast commit `250280455c682c310b45459cde42e87ffc5f2323`. Actual appearance readbacks were `NSAppearanceNameAqua` and `NSAppearanceNameDarkAqua`.

Verified through the real bundled extension and native panel:

- The untouched second shortcut invocation hides the picker.
- Scrolling the native viewport to the loaded edge increases the item count beyond 200.
- ⌘A changes the focused field’s selection from a caret at 5 to range 0…5. Typing x replaces arrow.
- With the empty field still focused, Right moves the selected grid cell.
- The selected U+1F44B opens six skin tones through the original command action.
- Escape returns to the exact query and selected glyph.
- The Settings model persists category visibility and sees an externally updated category file.
- Both paste modes use the fixture-only pasteboard without changing the system pasteboard.
- The assembled bundle passes deep, strict code-signature verification and its helper links only system libraries. The minimum system is 26.0 and the URL scheme is unimagic.

The window-local tests avoid sending system keyboard events and avoid activating any of the user’s applications. Therefore they do not establish a particular live Accessibility grant or physical paste into another app. The parent release verification owns signed installation and coexistence with the live launcher.

The forced-dark bitmap fixture reports DarkAqua but SwiftUI’s primary footer label can retain the system color scheme when the view is captured without activation. Treat that bitmap’s footer contrast as a capture limitation until compared with the displayed window.

Cohesion review found the source files under 200 lines. The controller owns app entry points, the picker process owns the helper lifetime/pipe, the shortcut owns global registration, the login item owns opening at login, and the paste service owns target validation. These are separate runtime concerns. The retired standalone grid/detail models and views are removed.
