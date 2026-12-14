#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
source tools/pinned-node.sh
pnpm install --frozen-lockfile --ignore-scripts
pnpm gen
pnpm exec tsc --noEmit
pnpm test
node --test tools/tests/*.test.mjs
