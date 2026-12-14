/**
 * Gives each glyph that Apple draws in colour its dominant colours, and removes
 * colour words the drawing contradicts. The seed layers describe other vendors'
 * emoji, so they called the heart-eyed smiley red and the blue arrows grey.
 */
import type { CorpusRecord } from "../core/schema.js";
import { COLOR_WORDS, type GlyphColor } from "../core/colors.js";
import data from "./data/glyph-colors.json";

export const COLOR_FONT = data.font;
const glyphs = data.glyphs as Record<string, string>;
const words = Object.keys(COLOR_WORDS);

export interface ColorReport { colored: number; removed: number; unmatched: string[] }

export function applyColors(records: CorpusRecord[]): ColorReport {
  const unmatched = new Set(Object.keys(glyphs));
  let removed = 0;
  for (const record of records) {
    const listed = glyphs[record.hexseq];
    if (!listed) continue;
    unmatched.delete(record.hexseq);
    const colors = listed.split(" ") as GlyphColor[];
    record.colors = colors;
    const wrong = (token: string) => words.includes(token) && !colors.includes(COLOR_WORDS[token]);
    const kept = record.keywords.filter((k) => k.source === "ucd" || !wrong(k.token));
    removed += record.keywords.length - kept.length;
    for (const token of words) {
      if (colors.includes(COLOR_WORDS[token])) kept.push({ token, source: "apple-color" });
    }
    record.keywords = kept.sort((a, b) => (a.token === b.token ? a.source.localeCompare(b.source) : a.token.localeCompare(b.token)));
  }
  return { colored: Object.keys(glyphs).length - unmatched.size, removed, unmatched: [...unmatched] };
}
