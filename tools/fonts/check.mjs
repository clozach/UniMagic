#!/usr/bin/env node
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { installFonts } from './fetch.mjs';

const simulator = process.argv[2];
assert.ok(simulator, 'Usage: node tools/fonts/check.mjs <booted simulator id>');
const root = new URL('../../', import.meta.url);
const read = name => JSON.parse(readFileSync(new URL(name, root), 'utf8'));
const work = mkdtempSync(join(tmpdir(), 'unimagic-font-check-'));
try {
  const fonts = join(work, 'fonts'), symbols = join(work, 'symbols.json');
  installFonts(fonts);
  writeFileSync(symbols, JSON.stringify([...read('unimagic-corpus.json').records, ...read('ios/Resources/BrowseInventory.json').supplements].map(r => r.symbol)));
  const sources = ['-O', '-parse-as-library', new URL('check.swift', import.meta.url).pathname, new URL('ios/Shared/FallbackFonts.swift', root).pathname];
  const count = (sdk, target, launch) => {
    const binary = join(work, sdk);
    execFileSync('xcrun', ['--sdk', sdk, 'swiftc', ...target, ...sources, '-o', binary], { stdio: 'inherit' });
    return JSON.parse(execFileSync(launch[0] ?? binary, [...launch.slice(1), ...(launch.length ? [binary] : []), fonts, symbols], { encoding: 'utf8', maxBuffer: 16 * 1024 * 1024 }));
  };
  const mac = count('macosx', [], []);
  const phone = count('iphonesimulator', ['-target', 'arm64-apple-ios18.0-simulator'], ['xcrun', 'simctl', 'spawn', simulator]);
  for (const [name, r] of [['Mac', mac], ['iPhone', phone]]) console.log(`${name}: system ${r.system}, bundled ${r.bundled}, shown as a code ${r.codes.length}`);
  assert.deepEqual(phone.codes, mac.codes, 'The Mac and the iPhone draw the same glyphs');
  console.log('The Mac and the iPhone draw the same glyphs');
} finally { rmSync(work, { recursive: true, force: true }); }
