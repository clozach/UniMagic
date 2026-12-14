// The file format is the iPhone's: ios/Engine/CollectionFile.swift.
export interface CollectionGlyph { id: string; symbol: string; name: string }
export interface GlyphCollection { id: string; name: string; glyphs: [CollectionGlyph, ...CollectionGlyph[]] }
export interface CollectionDocument { schemaVersion: 1; revision: string; retiredStockStarters: true; collections: GlyphCollection[] }

export type CollectionEdit =
  | { kind: "create"; id: string; name: string; first: CollectionGlyph }
  | { kind: "add"; id: string; glyph: CollectionGlyph }
  | { kind: "remove"; id: string; glyphID: string }
  | { kind: "move-glyph"; id: string; glyphID: string; by: -1 | 1 }
  | { kind: "rename"; id: string; name: string }
  | { kind: "move"; id: string; by: -1 | 1 }
  | { kind: "delete"; id: string };

export class CollectionError extends Error {}

const object = (x: unknown): x is Record<string, unknown> => x !== null && typeof x === "object" && !Array.isArray(x);
const filled = (x: unknown): x is string => typeof x === "string" && x.trim().length > 0;
const unique = (ids: string[]) => new Set(ids).size === ids.length;
const unreadable = () => new CollectionError("The saved collections could not be read. Their file has been preserved.");

function isCollection(x: unknown): x is GlyphCollection {
  return object(x) && filled(x.id) && filled(x.name) && Array.isArray(x.glyphs) && x.glyphs.length > 0 &&
    x.glyphs.every(g => object(g) && typeof g.id === "string" && g.id !== "" && typeof g.symbol === "string" && g.symbol !== "" && typeof g.name === "string") &&
    unique(x.glyphs.map(g => g.id));
}

/** `{}` is an absent file. */
export function parseCollections(raw: unknown): { revision: string | null; collections: GlyphCollection[] } {
  if (!object(raw)) throw unreadable();
  if (Object.keys(raw).length === 0) return { revision: null, collections: [] };
  if (typeof raw.schemaVersion === "number" && raw.schemaVersion !== 1) throw new CollectionError("This collection library needs a newer version of UniMagic.");
  if (raw.schemaVersion !== 1 || raw.retiredStockStarters !== true || !filled(raw.revision) || !Array.isArray(raw.collections) ||
      !raw.collections.every(isCollection) || !unique(raw.collections.map(c => c.id))) throw unreadable();
  return { revision: raw.revision, collections: raw.collections };
}

export function collectionDocument(revision: string, collections: GlyphCollection[]): CollectionDocument {
  return { schemaVersion: 1, revision, retiredStockStarters: true, collections };
}

function shifted<T extends { id: string }>(items: T[], id: string, by: -1 | 1): T[] {
  const from = items.findIndex(item => item.id === id), to = from + by;
  if (from < 0 || to < 0 || to >= items.length) return items;
  const next = [...items];
  [next[from], next[to]] = [next[to], next[from]];
  return next;
}

const named = (name: string): string => {
  const trimmed = name.trim();
  if (!trimmed) throw new CollectionError("Enter a collection name.");
  return trimmed;
};

/** Returns the same array when the edit changes nothing. A collection that loses its last glyph goes with it. */
export function editCollections(collections: GlyphCollection[], edit: CollectionEdit): GlyphCollection[] {
  if (edit.kind === "create") return [...collections, { id: edit.id, name: named(edit.name), glyphs: [edit.first] }];
  if (edit.kind === "move") return shifted(collections, edit.id, edit.by);
  const target = collections.find(c => c.id === edit.id);
  if (!target) throw new CollectionError("That collection is gone. Open the list again.");
  const withGlyphs = (glyphs: CollectionGlyph[]): GlyphCollection[] => collections.flatMap(c =>
    c !== target ? [c] : glyphs.length ? [{ ...c, glyphs: glyphs as GlyphCollection["glyphs"] }] : []);
  switch (edit.kind) {
    case "add": return target.glyphs.some(g => g.id === edit.glyph.id) ? collections : withGlyphs([...target.glyphs, edit.glyph]);
    case "remove": return target.glyphs.some(g => g.id === edit.glyphID) ? withGlyphs(target.glyphs.filter(g => g.id !== edit.glyphID)) : collections;
    case "move-glyph": { const next = shifted(target.glyphs, edit.glyphID, edit.by); return next === target.glyphs ? collections : withGlyphs(next); }
    case "rename": { const name = named(edit.name); return name === target.name ? collections : collections.map(c => c === target ? { ...c, name } : c); }
    case "delete": return collections.filter(c => c !== target);
  }
}

const words = (text: string): string[] =>
  text.normalize("NFD").replace(/\p{Mn}/gu, "").toLowerCase().split(/[^\p{L}\p{N}]+/u).filter(Boolean);

/** Ranks titles as the iPhone does (ios/Shared/MixedSearchResults.swift): whole title, then start of title, then any word. */
export function matchingTitles<T extends { title: string }>(query: string, items: T[]): T[] {
  const wanted = words(query), phrase = wanted.join(" ");
  if (!wanted.length) return [];
  return items.flatMap((item, offset) => {
    const tokens = words(item.title), title = tokens.join(" ");
    if (!wanted.every(word => tokens.some(token => token.startsWith(word)))) return [];
    return [{ item, offset, rank: title === phrase ? 0 : title.startsWith(phrase) ? 1 : 2 }];
  }).sort((a, b) => a.rank - b.rank || a.offset - b.offset).map(hit => hit.item);
}
