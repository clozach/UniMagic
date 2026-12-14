import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { dirname } from 'node:path';
import test from 'node:test';

const pin = readFileSync('tools/pinned-node.sh', 'utf8').match(/^pinned_node_version=(\S+)$/m)[1];

test('the scripts and the Mac build name the same Node version', () => {
  assert.equal(readFileSync('macos/build.mjs', 'utf8').match(/expectedNode='([^']+)'/)[1], pin);
});

test('every script that runs Node picks the pinned copy first', () => {
  for (const script of ['tools/test-source.sh', 'tools/test-release.sh', 'tools/release.sh', 'tools/private/build.sh'].filter(s => {
    try { readFileSync(s); return true; } catch { return false; }
  })) assert.match(readFileSync(script, 'utf8'), /^source tools\/pinned-node\.sh$/m, script);
});

test('a different node first on PATH does not win', () => {
  const found = execFileSync('/bin/bash', ['-c', 'source tools/pinned-node.sh && node -p process.versions.node'], {
    encoding: 'utf8', env: { HOME: process.env.HOME, PATH: `/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:${dirname(process.execPath)}` },
  }).trim();
  assert.equal(found, pin);
});
