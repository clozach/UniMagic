/** Prints every labelled glyph, grouped by colour: node_modules/.bin/tsx tools/colors/print.ts <page.html> */
import { readFileSync, writeFileSync } from "node:fs";
import { colorRank, GLYPH_COLORS } from "../../src/core/colors.js";
import type { Corpus, CorpusRecord } from "../../src/core/schema.js";

const records = (JSON.parse(readFileSync("unimagic-corpus.json", "utf8")) as Corpus).records.filter((r) => r.colors).sort((a, b) => a.order - b.order);
const swatch = { red: "#d22", orange: "#f80", yellow: "#fc2", green: "#2a3", blue: "#27e", purple: "#94d", pink: "#f6a", brown: "#964", black: "#111", white: "#fff", gray: "#999" };
const safe = (text: string) => text.replace(/[&<>"]/g, (c) => `&#${c.charCodeAt(0)};`);
const glyph = (r: CorpusRecord) => `<span title="${safe(`${r.name}: ${r.colors!.join(", ")}`)}">${r.symbol}</span>`;
const groups = ["Only this colour", "Mostly this colour", "Partly this colour"];
const sections = GLYPH_COLORS.map((color) => {
  const ranked = groups.map((_, rank) => records.filter((r) => colorRank(r.colors!, [color]) === rank));
  const body = ranked.map((list, i) => (list.length ? `<h3>${groups[i]} · ${list.length}</h3><p>${list.map(glyph).join("")}</p>` : "")).join("\n");
  return `<section id="${color}"><h2><i style="background:${swatch[color]}"></i>${color[0].toUpperCase()}${color.slice(1)} · ${ranked.flat().length}</h2>\n${body}</section>`;
});
writeFileSync(process.argv[2], `<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>UniMagic glyphs by colour</title>
<style>:root{color-scheme:light dark}body{font:16px/1.5 system-ui;max-width:1100px;margin:0 auto;padding:24px}nav{position:sticky;top:0;background:Canvas;padding:10px 0;display:flex;flex-wrap:wrap;gap:6px 18px;z-index:1}nav a{color:inherit}section{scroll-margin-top:70px}h2{margin:36px 0 4px}h3{font-size:14px;margin:16px 0 4px;opacity:.7}i{display:inline-block;width:18px;height:18px;border-radius:50%;border:1px solid #8888;margin-right:10px;vertical-align:-2px}p{margin:0;display:grid;grid-template-columns:repeat(auto-fill,46px);font:32px/46px "Apple Color Emoji"}p span{text-align:center}</style>
<h1>UniMagic glyphs by colour</h1><div>${records.length.toLocaleString("en")} glyphs, drawn by this device. A glyph with several colours appears under each. Rest the pointer on one for its name and colours.</div>
<nav>${GLYPH_COLORS.map((c) => `<a href="#${c}">${c}</a>`).join("")}</nav>
${sections.join("\n")}</html>
`);
