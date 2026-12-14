/** Turns measured ink into the everyday colour words people search for: the first of two opinions on each glyph. */
import { GLYPH_COLORS, type GlyphColor } from "../../src/core/colors.js";

/** [share of the painted area, OKLCH lightness, chroma, hue in degrees] */
export type Swatch = readonly [number, number, number, number];

/** A colour must cover this much of a glyph to name it; the largest always does. */
export const DOMINANT_SHARE = 0.25;

export function colorName([, l, c, h]: Swatch): GlyphColor {
  if (c < 0.035 || (l < 0.25 && c < 0.06)) return l > 0.85 ? "white" : l < 0.36 ? "black" : "gray";
  if (l > 0.93 && c < 0.05) return "white";
  if (h >= 325 || h < 18) return l > 0.62 ? "pink" : h >= 325 && (l < 0.5 || h < 350) ? "purple" : "red";
  if (h < 42) return l > 0.72 ? "pink" : l < 0.5 && c < 0.12 ? "brown" : "red";
  if (h < 69) return l > 0.8 && h < 55 ? "pink" : l < 0.62 || c < 0.095 ? "brown" : "orange";
  if (h < 112) return l < 0.6 || (l < 0.75 && c < 0.1) ? "brown" : "yellow";
  if (h < 190) return "green";
  return h < 282 ? "blue" : "purple";
}

export function colorShares(swatches: readonly Swatch[]): Array<[GlyphColor, number]> {
  const shares = new Map<GlyphColor, number>();
  for (const swatch of swatches) {
    const name = colorName(swatch);
    shares.set(name, (shares.get(name) ?? 0) + swatch[0]);
  }
  return [...shares].sort((a, b) => b[1] - a[1] || GLYPH_COLORS.indexOf(a[0]) - GLYPH_COLORS.indexOf(b[0]));
}

export function dominantColors(swatches: readonly Swatch[]): GlyphColor[] {
  return colorShares(swatches).filter(([, share], place) => place === 0 || share >= DOMINANT_SHARE).map(([name]) => name);
}
