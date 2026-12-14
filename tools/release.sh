#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
source tools/pinned-node.sh
exec node tools/release.mjs
