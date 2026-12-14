/**
 * Unimagic core — full-corpus search. MiniSearch for the word fields, plus
 * three hand-wired signals the tokenizer can't express cleanly: whole-query
 * SIGN matching (`->`, `1/2`), codepoint/hex resolution, and injected
 * learned/provisional aliases. Isomorphic: no Node, no DOM.
 *
 * Ranking model (design.md Tier 1, cross-checked against the blessed mock):
 * per glyph, SUM the signals. Field boosts descend signs > name > tags >
 * entities > category — the mock's proven order (signs 60 > name 30 > tags 24
 * > entities 10); design.md's prose "descending boosts" over the field list is
 * ambiguous on which field wins, so we take the mock's concrete ordering.
 * Ties break by curated dataset `order` (base-then-skins adjacency).
 */

import MiniSearch, { type Options as MiniSearchOptions } from "minisearch";
import { Corpus, CorpusRecord } from "./schema";
import { learnedMatches, normQuery } from "./learning";
import { UnimagicData } from "./schema";
import { normalizeSearchText, wordTokenize } from "./search-text";
import { recordFor } from "./glyphs";
import { colorQuery, colorRank, namesColors, type GlyphColor } from "./colors";

export interface SearchHit {
  hexseq: string;
  score: number;
  record: CorpusRecord;
}

export const WEIGHTS = {
  sign: 60,
  text: 1,
  learned: 40,
  codepoint: 1000,
  paste: 1000,
  canonical: 500,
  curation: 50,
  color: 1000,
} as const;

export const FIELD_BOOSTS = {
  signs: 6,
  name: 5,
  tags: 3,
  entities: 2,
  category: 1,
} as const;

interface Doc {
  id: string;
  name: string;
  tags: string;
  entities: string;
  category: string;
}

function toDoc(r: CorpusRecord): Doc {
  const tokens = new Set(r.keywords.map((k) => k.token));
  if (r.primaryShortcode) for (const p of r.primaryShortcode.split("_")) tokens.add(p);
  return {
    id: r.hexseq,
    name: r.name,
    tags: [...tokens].join(" "),
    entities: r.entities.join(" "),
    category: [r.set, r.block, r.script, r.group, r.subgroup]
      .filter(Boolean)
      .join(" "),
  };
}

export const MINISEARCH_OPTIONS: MiniSearchOptions = {
  idField: "id",
  fields: ["name", "tags", "entities", "category"],
  tokenize: wordTokenize,
  processTerm: (term) => term.toLowerCase(),
};

export interface IndexBundle {
  mini: MiniSearch;
  byId: Map<string, CorpusRecord>;
  signs: Map<string, string[]>;
  canonical: Map<string, string[]>;
  build: string;
}

export function buildIndex(corpus: Corpus): IndexBundle {
  const byId = new Map<string, CorpusRecord>();
  const signs = new Map<string, string[]>();
  const canonical = new Map<string, string[]>();
  const push = (map: Map<string, string[]>, key: string, hexseq: string) => {
    const arr = map.get(key);
    if (arr) arr.push(hexseq);
    else map.set(key, [hexseq]);
  };
  for (const r of corpus.records) {
    byId.set(r.hexseq, r);
    for (const sign of r.signs) push(signs, sign.toLowerCase(), r.hexseq);
    if (r.primaryShortcode) push(canonical, r.primaryShortcode.toLowerCase(), r.hexseq);
  }
  const mini = new MiniSearch(MINISEARCH_OPTIONS);
  mini.addAll(corpus.records.map(toDoc));
  return { mini, byId, signs, canonical, build: corpus.build };
}

export function serializeIndex(bundle: IndexBundle): string {
  return JSON.stringify(bundle.mini);
}

export function resolveCodepoint(q: string, byId: Map<string, CorpusRecord>): string[] {
  const nq = q.trim();
  let cp: number | undefined;
  const hex = nq.match(/^(?:u\+|0x)?([0-9a-f]{2,6})$/i);
  if (hex) cp = parseInt(hex[1], 16);
  const dec = nq.match(/^([0-9]{1,7})$/);
  if (hex && dec) {
    const asHex = codepointHexseqs(parseInt(hex[1], 16), byId);
    if (asHex.length) return asHex;
    return codepointHexseqs(parseInt(dec[1], 10), byId);
  }
  if (cp === undefined && dec) cp = parseInt(dec[1], 10);
  if (cp === undefined) return [];
  return codepointHexseqs(cp, byId);
}

function codepointHexseqs(cp: number, byId: Map<string, CorpusRecord>): string[] {
  if (!Number.isFinite(cp) || cp < 0 || cp > 0x10ffff) return [];
  const target = cp.toString(16).toUpperCase().replace(/^0+/, "") || "0";
  const hits: CorpusRecord[] = [];
  for (const [hexseq, r] of byId) {
    const first = hexseq.split(" ")[0].replace(/^0+/, "") || "0";
    if (first === target) hits.push(r);
  }
  hits.sort(
    (a, b) =>
      a.hexseq.split(" ").length - b.hexseq.split(" ").length || a.order - b.order,
  );
  return hits.map((r) => r.hexseq);
}

export interface SearchEnv {
  index: IndexBundle;
  data: UnimagicData;
}

/** Result cap before virtualization (design.md ~500). */
export const RESULT_CAP = 500;

export function search(env: SearchEnv, query: string): SearchHit[] {
  const nq = normQuery(query);
  if (!nq) return [];
  const { index, data } = env;

  const asked = colorQuery(wordTokenize(nq));
  if (asked) return colorSearch(env, nq, asked);

  const cps = resolveCodepoint(nq, index.byId);
  if (cps.length && /^(?:u\+|0x)/i.test(nq)) return toHits(cps, WEIGHTS.codepoint, index);

  const raw = query.trim();
  const pasted: string[] = [];
  for (const [hexseq, r] of index.byId) {
    if (r.symbol === raw) pasted.push(hexseq);
  }
  if (!pasted.length && /[\p{Emoji}\uFE0E\uFE0F]/u.test(raw)) {
    const neutral = raw.replace(/[\uFE0E\uFE0F]/gu, "");
    for (const [hexseq, r] of index.byId) {
      if (r.symbol.replace(/[\uFE0E\uFE0F]/gu, "") === neutral) pasted.push(hexseq);
      if (pasted.length === RESULT_CAP) break;
    }
  }

  const scores = new Map<string, number>();
  const add = (hexseq: string, s: number) =>
    scores.set(hexseq, (scores.get(hexseq) ?? 0) + s);
  cps.forEach((hexseq, position) => add(hexseq, WEIGHTS.codepoint - position));
  for (const hexseq of pasted) add(hexseq, WEIGHTS.paste);

  const results = index.mini.search(nq, {
    prefix: true,
    fuzzy: (term) => (term.length >= 6 && /^[\p{L}]/u.test(term) ? 0.2 : false),
    combineWith: "AND",
    boost: FIELD_BOOSTS,
  });
  for (const res of results) add(res.id, res.score * WEIGHTS.text);

  const signHits = index.signs.get(nq);
  if (signHits) for (const hexseq of signHits) add(hexseq, WEIGHTS.sign);

  for (const [hexseq, s] of learnedMatches(data, nq)) {
    add(hexseq, WEIGHTS.learned * (s + 1));
  }

  const canon = index.canonical.get(normalizeSearchText(nq));
  if (canon) for (const hexseq of canon) add(hexseq, WEIGHTS.canonical);

  const n = index.byId.size || 1;
  const hits: SearchHit[] = [];
  for (const [hexseq, score] of scores) {
    const record = recordFor(index, hexseq);
    if (!record) continue;
    const curated = WEIGHTS.curation * (1 - record.order / n);
    hits.push({ hexseq, score: score + curated, record });
  }
  hits.sort(byScore);
  return hits.slice(0, RESULT_CAP);
}

/**
 * A search made of colour words alone ("red", "red white") lists the glyphs of
 * that colour: taught words first, then glyphs of only that colour, then those
 * it leads, then those it shares. Glyphs named for the colour follow, such as
 * BLACK STAR or a person with red hair. Nothing is cut off.
 */
function colorSearch({ index, data }: SearchEnv, nq: string, asked: GlyphColor[]): SearchHit[] {
  const n = index.byId.size || 1;
  const hits = new Map<string, SearchHit>();
  const add = (hexseq: string, score: number, record = recordFor(index, hexseq)) => {
    if (record && !hits.has(hexseq)) hits.set(hexseq, { hexseq, score: score + (1 - record.order / n), record });
  };
  for (const [hexseq, s] of learnedMatches(data, nq)) add(hexseq, WEIGHTS.color * (4 + s));
  for (const record of index.byId.values()) {
    const rank = record.colors ? colorRank(record.colors, asked) : null;
    if (rank !== null) add(record.hexseq, WEIGHTS.color * (3 - rank), record);
    else if (namesColors(record.name, asked)) add(record.hexseq, 0, record);
  }
  return [...hits.values()].sort(byScore);
}

const byScore = (a: SearchHit, b: SearchHit) => b.score - a.score || a.record.order - b.record.order;

function toHits(hexseqs: string[], score: number, index: IndexBundle): SearchHit[] {
  const hits: SearchHit[] = [];
  for (const hexseq of hexseqs) {
    const record = index.byId.get(hexseq);
    if (record) hits.push({ hexseq, score, record });
  }
  return hits;
}
