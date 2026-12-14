/**
 * Key normalization + token partitioning for the corpus generator.
 *
 * The join key (design.md merge recipe step 1): uppercase hex, single-space
 * separated, FE0F tokens stripped, each codepoint zero-padded to ≥4 digits
 * (matching the seed convention: "0022", "00A0", "1F441 200D 1F5E8").
 *
 * The words/signs partition (merge recipe step 4) is a hard contract: sign
 * tokens (`->`, `(c)`, `1/2`, single punctuation) go to `signs`; word tokens
 * (letters/digits only) go to `keywords`.
 */

export function cpToHex(cp: number): string {
  const h = cp.toString(16).toUpperCase();
  return h.length < 4 ? h.padStart(4, "0") : h;
}

export function normalizeHexseq(raw: string): string {
  return raw
    .trim()
    .split(/[\s-]+/)
    .filter((t) => t.length > 0)
    .map((t) => t.toUpperCase())
    .filter((t) => t !== "FE0F")
    .map((t) => cpToHex(parseInt(t, 16)))
    .join(" ");
}

export function looseHexseq(raw: string): string {
  return normalizeHexseq(raw)
    .split(" ")
    .filter((t) => t !== "200D")
    .join(" ");
}

export function hexseqToCps(hexseq: string): number[] {
  return hexseq.split(" ").map((h) => parseInt(h, 16));
}

export function cpsToSymbol(cps: number[]): string {
  return String.fromCodePoint(...cps);
}

const WORD_RE = /^[\p{L}\p{N}]+$/u;

export function isSign(token: string): boolean {
  return token.length > 0 && !WORD_RE.test(token);
}

export function splitPhrase(str: string): string[] {
  return str
    .toLowerCase()
    .split(/[\s\-_/:;,.()[\]{}<>"'|]+/)
    .map((t) => t.trim())
    .filter((t) => t.length > 0);
}

export function partitionTokens(tokens: string[]): {
  words: string[];
  signs: string[];
} {
  const words: string[] = [];
  const signs: string[] = [];
  for (const raw of tokens) {
    const t = raw.trim();
    if (t.length === 0) continue;
    if (isSign(t)) signs.push(t);
    else words.push(t.toLowerCase());
  }
  return { words, signs };
}

export function partitionPhrase(str: string): { words: string[]; signs: string[] } {
  return partitionTokens(splitPhrase(str));
}
