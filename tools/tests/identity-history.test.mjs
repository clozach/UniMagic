import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';

// The publisher recomputes the fingerprint of the newest public release's source with today's
// identity lists. Dropping a path that an already-published source contains changes that
// fingerprint, and every release check then fails with "manifest, source and app archive do not
// agree". A renamed path keeps its old name here until no public release contains it.
test('paths named by published releases stay in the identity lists', () => {
  const product = JSON.parse(readFileSync('release-product.json', 'utf8'));
  for (const prefix of ['src/hosts/tinycast/']) assert.ok(product.identityPrefixes.includes(prefix), prefix);
  for (const exact of ['esbuild.tinycast.mjs']) assert.ok(product.identityExact.includes(exact), exact);
  assert.ok(product.excludePrefixes.includes('build-tinycast'));
});
