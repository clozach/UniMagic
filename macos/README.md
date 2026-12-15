# UniMagic on macOS

Open UniMagic.app, choose Open UniMagic from its menu-bar menu, or press ⌃⌘Space in any app. UniMagic needs nothing else installed or running. The picker window is a pinned copy of the Tinycast launcher’s window code, built into `Contents/Helpers/PickerHost.app`; it has no connection to an installed Tinycast. It uses macOS 26.

The picker opens on ⌃⌘Space. Press again immediately to close. After navigating to an emoji with skin tones, press the same chord for its variants. Type to search, use the arrows to navigate, and scroll to continue through results. Return inserts the glyph, ⌘Return inserts and keeps the picker open, and ⌘K opens its actions. Use the menu bar item or `unimagic://settings` for category visibility, automatic-update consent and the version. The updates tab includes the Publish controls on a maintainer build.

Search for **dash** to compare character widths. Each drawable glyph has a dashed outline showing its advance width and line height. Press **⇧⌘B** to switch outlines off or on, or choose **Hide Selection Boxes** or **Show Selection Boxes** in **⌘K**. Browse, search and the skin-tone grid use the choice saved in the Mac library.

Settings → General also shows iPhone signing results under **iPhone signing**. A downloaded release carries no iPhone app or paired-Mac helper, and says so there; a copy built with the helper beside it renews. While the app runs it asks the paired-Mac helper to `renew` every six hours; it does not check for or install iPhone feature updates, so install each iPhone build with the helper's `sign` and `install --operator`. Authentication failures stop automatic account attempts. After signing in again in Xcode → Settings → Apple Accounts, use the paired-Mac helper's `resume-auth` and `renew` commands. An expired date or incomplete installation receipt cannot produce a successful renewal message. This maintenance depends on the Mac and phone being available; it cannot keep the phone signed while Apple authentication is unavailable.

UniMagic registers ⌃⌘Space itself and holds it while it runs, so **Settings → General → Open at login** decides whether the shortcut works after a restart. At login UniMagic starts its picker process without showing a window. macOS lets two apps register the same chord, so if another app uses it too, one press can open both: clear it in the other app. The menu-bar item always opens the picker. The library is `~/Library/Application Support/UniMagic/Library`. Accessibility permission for UniMagic allows it to insert into the preceding application. The controller copies the glyph if permission is unavailable.

## Build

Use macOS 26+, Xcode 26+ command-line tools, XcodeGen, pnpm, and the Node 22.21.1 distribution (including its license). From the source root:

```sh
pnpm install --frozen-lockfile
node macos/build.mjs
```

The app is written to `macos/build/UniMagic.app`. The original UniMagic sources are MIT. The standalone renderer in `Contents/Helpers/PickerHost.app` is a separate AGPL-3.0-or-later process. The build fetches the exact public Tinycast commit named in `macos/picker-host/TINYCAST_REVISION`, applies the single-command patch and compiles one target. The build excludes the Tinycast app entry point, dictation/indexing helpers and launcher startup services. It is signed with the `allow-jit` permission (`macos/picker-host/PickerHost.entitlements`); without it macOS runs the picker's JavaScript uncompiled and every open takes over 3 seconds, so `build.mjs` refuses a build that lost it. The helper loads the picker once at startup and keeps it loaded between opens (`warmUp` in the patch, `warm` in `src/hosts/picker/unimagic.tsx`), so module state there outlives a close. `macos/verify-picker.mjs` fails if reopening takes 700 ms or more. Its license, upstream commit, build scripts, and exact helper adaptations travel inside the signed helper’s Resources/CorrespondingSource directory.

`UNIMAGIC_TINYCAST_SOURCE` can point to an existing Git repository containing the pinned commit. Only the committed tree is read. `UNIMAGIC_BUILD_DIR`, `UNIMAGIC_NODE`, `BUILD_VERSION`, `BUILD_NUMBER` and `SIGN_IDENTITY` configure output and signing. The built app includes the JS engine and the picker command, so users can run it offline.
