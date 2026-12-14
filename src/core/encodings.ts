/**
 * Unimagic core — encodings + escapes generators for the Tier 2 detail card.
 * Pure math over a glyph STRING; zero corpus lookup, zero licensing surface
 * (design.md § "GENERATE": "UTF-8/16 bytes, all escape syntaxes … pure math at
 * render time"). Isomorphic: no Node built-ins, no DOM — `TextEncoder` is a Web
 * global present in both the Obsidian renderer and any PWA host.
 *
 * Feeds detail-card field rows 1–3 (design.md § Tier 2):
 *   1. Codepoints — `codePoints` / `hexList`
 *   2. Encodings  — `utf8Bytes` / `utf16Units`
 *   3. Escapes    — `escapes`
 *
 * The input `g` is a whole glyph and may be many code points (a ZWJ emoji such
 * as "👩‍⚕️", or a VS16 pair like "❤️"). Everything here iterates by code point
 * (`[...g]`) or by UTF-16 unit (`charCodeAt`) — never assuming 1 char = 1 code
 * point — and every escape form covers the ENTIRE sequence, concatenated.
 */

const hex = (n: number): string => n.toString(16).toUpperCase();
const hexPad = (n: number, width: number): string =>
  n.toString(16).toUpperCase().padStart(width, "0");

function utf16CodeUnits(g: string): number[] {
  const units: number[] = [];
  for (let i = 0; i < g.length; i++) units.push(g.charCodeAt(i));
  return units;
}

function utf8ByteValues(g: string): Uint8Array {
  return new TextEncoder().encode(g);
}

// Field 1 — Codepoints (design.md § Tier 2, row 1)

export function codePoints(g: string): number[] {
  return [...g].map((ch) => ch.codePointAt(0) as number);
}

export function hexList(g: string): string[] {
  return codePoints(g).map((cp) => "U+" + hexPad(cp, 4));
}

// Field 2 — Encodings (design.md § Tier 2, row 2 — "pure math")

export function utf8Bytes(g: string): string {
  return Array.from(utf8ByteValues(g), (b) => hexPad(b, 2)).join(" ");
}

export function utf16Units(g: string): string {
  return utf16CodeUnits(g)
    .map((u) => hexPad(u, 4))
    .join(" ");
}

// Field 3 — Escapes (design.md § Tier 2, row 3 — "pure math")

/**
 * The source-escape syntaxes for `g`, one per language/context. Keys match the
 * design.md field-3 list (JS, CSS, HTML numeric, JSON, Python, Swift, URL).
 * Every value covers the WHOLE glyph string, concatenated.
 */
export interface Escapes {
  js: string;
  jsLegacy: string;
  css: string;
  htmlHex: string;
  htmlDec: string;
  json: string;
  pythonName: string;
  pythonU: string;
  swift: string;
  url: string;
}

/**
 * Build every escape syntax for `g` (design.md § Tier 2, row 3).
 *
 * `name` is the primary Unicode name of the glyph, used only for `pythonName`'s
 * `\N{…}` form. Python's `\N{…}` names a single code point, so it is emitted
 * ONLY when `g` is exactly one code point and a `name` is supplied; otherwise
 * `pythonName` falls back to the numeric `pythonU` form (a defensible,
 * always-valid escape for multi-code-point or unnamed glyphs).
 */
export function escapes(g: string, name?: string): Escapes {
  const cps = codePoints(g);
  const units = utf16CodeUnits(g);

  const perUnit = units.map((u) => `\\u${hexPad(u, 4)}`).join("");
  const pythonU = cps
    .map((cp) => (cp > 0xffff ? `\\U${hexPad(cp, 8)}` : `\\u${hexPad(cp, 4)}`))
    .join("");

  const pythonName =
    cps.length === 1 && name ? `\\N{${name.toUpperCase()}}` : pythonU;

  return {
    js: cps.map((cp) => `\\u{${hex(cp)}}`).join(""),
    jsLegacy: perUnit,
    css: cps.map((cp) => `\\${hex(cp)} `).join(""),
    htmlHex: cps.map((cp) => `&#x${hex(cp)};`).join(""),
    htmlDec: cps.map((cp) => `&#${cp};`).join(""),
    json: perUnit,
    pythonName,
    pythonU,
    swift: cps.map((cp) => `\\u{${hex(cp)}}`).join(""),
    url: Array.from(utf8ByteValues(g), (b) => `%${hexPad(b, 2)}`).join(""),
  };
}
