#!/usr/bin/env node
import { execFileSync } from 'node:child_process';
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { installFonts, manifest } from './fetch.mjs';

const root = new URL('../../', import.meta.url);
const read = name => JSON.parse(readFileSync(new URL(name, root), 'utf8'));
const work = mkdtempSync(join(tmpdir(), 'unimagic-font-table-'));
try {
  installFonts(join(work, 'fonts'));
  const symbols = [...read('unimagic-corpus.json').records, ...read('ios/Resources/BrowseInventory.json').supplements].map(r => r.symbol);
  const scalars = new Set(symbols.map(s => [...s.replace(/[︎️]/gu, '')]).filter(s => s.length === 1).map(([s]) => s.codePointAt(0).toString(16)));
  writeFileSync(join(work, 'scalars.txt'), [...scalars].join('\n'));
  execFileSync('swiftc', ['-O', '-o', join(work, 'table'), '-parse-as-library', new URL('table.swift', import.meta.url).pathname, new URL('ios/Shared/FallbackFonts.swift', root).pathname], { stdio: 'inherit' });
  const output = execFileSync(join(work, 'table'), [join(work, 'fonts'), join(work, 'scalars.txt'), ...manifest.map(f => f.file)], { encoding: 'utf8', maxBuffer: 16 * 1024 * 1024 });
  const table = JSON.parse(output);
  writeFileSync(new URL('fonts/glyph-fonts.json', root), `{"fonts":${JSON.stringify(table.fonts)},\n"runs":[\n${table.runs.map(r => JSON.stringify(r)).join(',\n')}\n]}\n`);
  console.log(`${table.runs.reduce((n, r) => n + r[1] - r[0] + 1, 0)} code points in ${table.runs.length} runs`);
} finally { rmSync(work, { recursive: true, force: true }); }
