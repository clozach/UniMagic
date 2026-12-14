#!/bin/bash
set -euo pipefail
kit=$(cd "$(dirname "$0")/.." && pwd)
fixture=$(mktemp -d "${TMPDIR:-/tmp}/publish-watch.XXXXXX")
trap 'rm -rf "$fixture"' EXIT
xcrun swiftc -swift-version 5 "$kit"/RK*.swift "$kit/tests/PublishWatchTests.swift" -o "$fixture/tests"
"$fixture/tests"
