/**
 * Unimagic core — corpus + learning schema, and the ported Emotif score
 * constants. Isomorphic: no Node built-ins, no DOM.
 *
 * This file is the single canonical record of the Emotif score constants
 * (design.md § Tier 1) — Emotif's Swift source isn't in the vault, only on
 * disk at ~/Documents/4-Archives/emotif/. Change these only against that
 * source or an explicit decision.
 */

import type { GlyphColor } from "./colors";

/**
 * Where a keyword/sign token came from. Every merged token is provenance-tagged
 * (design.md merge recipe step 3) so attribution and score seeding stay honest.
 */
export type Provenance =
  | "ucd"
  | "cldr"
  | "glyphfinder-sheet"
  | "entity-lookup"
  | "emotif-builtin"
  | "apple-color"
  | "everyday-word";

export type CuratedSet =
  | "Dashes"
  | "Fractions"
  | "Quotes"
  | "Keys"
  | "Spaces"
  | "Currencies"
  | "Arrows"
  | "Emojis"
  | "Other Glyphs";

export const CURATED_SETS: readonly CuratedSet[] = [
  "Dashes",
  "Fractions",
  "Quotes",
  "Keys",
  "Spaces",
  "Currencies",
  "Arrows",
  "Emojis",
  "Other Glyphs",
] as const;

export interface KeywordToken {
  token: string;
  source: Provenance;
}

/**
 * One glyph in the union corpus. Shape from design.md § Union dataset spec
 * (record shape). Skin-tone families are collapsed to a base record
 * (`skinModifiable`), expanded at render time — the 1,445 duplicated GF rows
 * are dropped (zero search signal). `variants` are likewise NOT stored as an
 * array; they're derived at render time from `skinModifiable` /
 * `genderVariants` / `textPresentation`.
 */
export interface CorpusRecord {
  symbol: string;
  /**
   * Normalized codepoint-sequence key: uppercase hex, single-space separated,
   * FE0F tokens stripped (design.md merge recipe step 1). This is THE join key
   * and the corpus's unique id.
   */
  hexseq: string;
  name: string;
  block?: string;
  script?: string;
  age?: string;
  group?: string;
  /** emoji subgroup — drives Related computation (design.md Tier 2 field 8). */
  subgroup?: string;
  set?: CuratedSet;
  entities: string[];
  keywords: KeywordToken[];
  signs: string[];
  twins: string[];
  related: string[];
  annotations?: string[];
  skinModifiable?: boolean;
  genderVariants?: string[];
  textPresentation?: boolean;
  primaryShortcode?: string;
  /** The colours that make up a real part of Apple's drawing, largest first. Absent on glyphs drawn in the text colour. */
  colors?: GlyphColor[];
  /**
   * Stable dataset order for secondary tie-break sorting (design.md Tier 1) —
   * curated sections first, base-then-skins adjacency preserved.
   */
  order: number;
}

export interface Corpus {
  build: string;
  records: CorpusRecord[];
}

export type AliasType = "builtin" | "learned" | "provisional";

export interface LearnedAlias {
  term: string;
  hexseq: string;
  type: "learned" | "provisional";
  score: number;
}

export interface UsageEntry {
  hexseq: string;
  count: number;
}

export interface UnimagicData {
  /** settingsVersion for migration + index invalidation (design.md). */
  version: number;
  usage: UsageEntry[];
  learned: LearnedAlias[];
}

/**
 * Emotif score constants — ported from Emotif's `Emoji.swift`. design.md is the
 * only spec record of these; keep them in sync with that doc.
 *
 * Builtin seeds (blended at search time from corpus keyword provenance):
 *   - name / ASCII-shortcut  → 3
 *   - keyword                → 2
 *   - soft-alias             → 0
 * Learned (query→glyph on pick): starts 1, +1 each repeat pick.
 * Provisional (co-occurring word): starts 0, +1 each repeat; graduates to
 *   learned on the next exact pick.
 */
export const SCORE = {
  builtinName: 3,
  builtinKeyword: 2,
  builtinSoftAlias: 0,
  learnedStart: 1,
  provisionalStart: 0,
  upVoteIncrement: 1,
} as const;

export function builtinScore(source: Provenance): number {
  switch (source) {
    case "ucd":
    case "entity-lookup":
      return SCORE.builtinName;
    case "cldr":
    case "emotif-builtin":
    case "glyphfinder-sheet":
    case "everyday-word":
      return SCORE.builtinKeyword;
    default:
      return SCORE.builtinSoftAlias;
  }
}

export const CURRENT_DATA_VERSION = 1;

export function emptyData(): UnimagicData {
  return { version: CURRENT_DATA_VERSION, usage: [], learned: [] };
}
