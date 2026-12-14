import { wordTokenize } from "./search-text";

/**
 * The colours UniMagic knows coloured glyphs by. Apple draws every emoji on the
 * Mac and the iPhone, so one list is true on both. A glyph names the colours
 * that make up a real part of it, largest first.
 */
export const GLYPH_COLORS = ["red", "orange", "yellow", "green", "blue", "purple", "pink", "brown", "black", "white", "gray"] as const;
export type GlyphColor = (typeof GLYPH_COLORS)[number];

/** Every word someone may type for a colour. */
export const COLOR_WORDS: Readonly<Record<string, GlyphColor>> = {
  ...(Object.fromEntries(GLYPH_COLORS.map((c) => [c, c])) as Record<GlyphColor, GlyphColor>),
  grey: "gray",
  violet: "purple",
};

const own = (word: string): GlyphColor | undefined => (Object.prototype.hasOwnProperty.call(COLOR_WORDS, word) ? COLOR_WORDS[word] : undefined);

/** The colours a search asks for when it is made of colour words alone; null for any other search. */
export function colorQuery(words: readonly string[]): GlyphColor[] | null {
  const colors = words.map(own);
  return colors.length > 0 && colors.every((c) => c !== undefined) ? [...new Set(colors as GlyphColor[])] : null;
}

/** 0: nothing but these colours. 1: one of them leads. 2: they are there, but another colour leads. null: one is missing. */
export function colorRank(glyph: readonly GlyphColor[], asked: readonly GlyphColor[]): 0 | 1 | 2 | null {
  if (!asked.every((c) => glyph.includes(c))) return null;
  if (glyph.length === asked.length) return 0;
  return asked.includes(glyph[0]) ? 1 : 2;
}

const anyColorWord = new RegExp(Object.keys(COLOR_WORDS).join("|"), "i");

/** Whether a name says all these colours, in any of their words. */
export function namesColors(name: string, asked: readonly GlyphColor[]): boolean {
  if (!anyColorWord.test(name)) return false;
  const said = wordTokenize(name).map(own);
  return asked.every((c) => said.includes(c));
}
