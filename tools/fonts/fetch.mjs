#!/usr/bin/env node
import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { copyFileSync, existsSync, mkdirSync, mkdtempSync, readFileSync, renameSync, rmSync, writeFileSync } from 'node:fs';
import { homedir, tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const folder = resolve(dirname(fileURLToPath(import.meta.url)), '../../fonts');
export const manifest = JSON.parse(readFileSync(join(folder, 'manifest.json'), 'utf8')).fonts;
const cache = process.env.UNIMAGIC_FONT_CACHE ?? join(homedir(), 'Library/Caches/UniMagic/fonts');
const digest = bytes => createHash('sha256').update(bytes).digest('hex');

function download(source) {
  return execFileSync('curl', ['--fail', '--silent', '--show-error', '--location', '--retry', '4', '--retry-all-errors', '--max-time', '300', source],
    { maxBuffer: 64 * 1024 * 1024 });
}

function member(archive, name) {
  const work = mkdtempSync(join(tmpdir(), 'unimagic-font-'));
  try {
    const path = join(work, 'archive.zip');
    writeFileSync(path, archive);
    return execFileSync('unzip', ['-p', path, name], { maxBuffer: 64 * 1024 * 1024 });
  } finally { rmSync(work, { recursive: true, force: true }); }
}

export function cachedFont(font) {
  const path = join(cache, font.sha256);
  if (existsSync(path) && digest(readFileSync(path)) === font.sha256) return path;
  const original = font.source.startsWith('https://') ? download(font.source) : readFileSync(join(folder, font.source));
  const bytes = font.member ? member(original, font.member) : original;
  if (digest(bytes) !== font.sha256) throw Error(`${font.file} from ${font.source} does not match its pinned SHA-256`);
  mkdirSync(cache, { recursive: true });
  const staging = `${path}.${process.pid}`;
  writeFileSync(staging, bytes);
  renameSync(staging, path);
  return path;
}

export function installFonts(output) {
  rmSync(output, { recursive: true, force: true });
  mkdirSync(output, { recursive: true });
  for (const font of manifest) copyFileSync(cachedFont(font), join(output, font.file));
  const table = join(folder, 'glyph-fonts.json');
  if (existsSync(table)) copyFileSync(table, join(output, 'glyph-fonts.json'));
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  if (!process.argv[2]) throw Error('Usage: node tools/fonts/fetch.mjs <output folder>');
  installFonts(resolve(process.argv[2]));
  console.log(`${manifest.length} fonts, ${(manifest.reduce((n, f) => n + f.bytes, 0) / 1e6).toFixed(1)} MB`);
}
