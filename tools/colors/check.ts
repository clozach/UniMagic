/**
 * Compares the colour list with what this Mac's emoji font draws.
 * Run after a macOS update, or when the generator adds emoji:
 *   swiftc -O tools/colors/measure.swift -o /tmp/measure-colors
 *   node_modules/.bin/tsx tools/colors/check.ts /tmp/measure-colors
 * A glyph it reports as missing needs a look by eye, then a line in src/generator/data/glyph-colors.json.
 */
import { execFileSync } from "node:child_process";
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import type { Corpus } from "../../src/core/schema.js";
import data from "../../src/generator/data/glyph-colors.json";
import { dominantColors, type Swatch } from "./measured-colors.js";

const listed = data.glyphs as Record<string, string>;
const corpus = JSON.parse(readFileSync("unimagic-corpus.json", "utf8")) as Corpus;
const folder = mkdtempSync(join(tmpdir(), "unimagic-colors-"));
try {
  const symbols = join(folder, "symbols.json"), palette = join(folder, "palette.json");
  writeFileSync(symbols, JSON.stringify(corpus.records.map((r) => [r.hexseq, r.symbol])));
  execFileSync(process.argv[2], [symbols, palette], { stdio: "inherit" });
  const drawn = JSON.parse(readFileSync(palette, "utf8")) as { font: string; glyphs: Record<string, Swatch[]> };
  const name = new Map(corpus.records.map((r) => [r.hexseq, `${r.symbol} ${r.name}`]));
  const missing = Object.keys(drawn.glyphs).filter((id) => !listed[id]);
  const gone = Object.keys(listed).filter((id) => !drawn.glyphs[id]);
  const apart = Object.keys(listed).filter((id) => drawn.glyphs[id] && !dominantColors(drawn.glyphs[id]).some((c) => listed[id].split(" ").includes(c)));
  console.log(`Font here: ${drawn.font}. Font when labelled: ${data.font}.`);
  console.log(`${Object.keys(listed).length} glyphs listed. Drawn in colour but not listed: ${missing.length}. Listed but not drawn in colour: ${gone.length}.`);
  for (const id of [...missing, ...gone]) console.log(`  ${name.get(id) ?? id}`);
  console.log(`${apart.length} listed glyphs share no colour with the pixel measurement (dark gray read as black, tan read as brown, and the like).`);
  if (missing.length || gone.length) process.exitCode = 1;
} finally {
  rmSync(folder, { recursive: true, force: true });
}
