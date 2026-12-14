#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
source tools/pinned-node.sh

least_icon_pixels=512
check_icon() {
    local app=$1 icon
    icon=$(plutil -extract CFBundleIconFile raw -o - "$app/Contents/Info.plist" 2>/dev/null) \
        || { echo "$app has no app icon: its Info.plist names none (CFBundleIconFile)." >&2; return 1; }
    case $icon in *.icns) ;; *) icon="$icon.icns" ;; esac
    [[ -s $app/Contents/Resources/$icon ]] && sips -g pixelWidth "$app/Contents/Resources/$icon" 2>/dev/null | awk -v least="$least_icon_pixels" '/pixelWidth/ { found = ($2 >= least) } END { exit !found }' \
        || { echo "$app has no app icon: Contents/Resources/$icon is missing, empty or not an icon file." >&2; return 1; }
}

for input in branding/AppIcon.png branding/build-icons.mjs; do
    node -e 'const [f, i] = process.argv.slice(1); if (!JSON.parse(require("fs").readFileSync(f, "utf8")).identityExact.includes(i)) { console.error(`release-product.json identityExact must list ${i}, or an icon change would not ask for a rebuild.`); process.exit(1); }' release-product.json "$input"
done
bash release-kit/tests/run-security.sh
bash release-kit/tests/run-initial-publish.sh
bash release-kit/tests/run-release-tree.sh
bash release-kit/tests/run-publish-watch.sh
bash release-kit/tests/run-process-tree.sh
pnpm run build:picker
for notice in LICENSE THIRD_PARTY_NOTICES.md licenses/MiniSearch-LICENSE.txt licenses/emojibase-LICENSE.txt licenses/EmojiOne-LICENSE.md licenses/Fonts-OFL.txt assets/Notices.txt assets/GLYPHFINDER-NOTICE.md assets/EMOTIF-NOTICE.md; do
    test -s "build-picker/$notice"
done
node macos/build.mjs
check_icon "$PWD/macos/build/UniMagic.app"
node macos/verify-bridge.mjs
node macos/verify-native.mjs
node macos/verify-picker.mjs "$PWD/macos/build/UniMagic.app"
