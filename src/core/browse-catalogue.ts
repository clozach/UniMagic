import type { CorpusRecord } from "./schema";
import type { BrowseCatalogue, BrowseCategoryDefinition, BrowseOccurrence, BrowsePreferences } from "./browse-schema";

export const unicodeScalars = (symbol: string): number[] => Array.from(symbol, c => c.codePointAt(0)!);

export function compareScalarSequences(a: readonly number[], b: readonly number[]): number {
  for (let i = 0; i < Math.min(a.length, b.length); i++) {
    if (a[i] !== b[i]) return a[i] - b[i];
  }
  return a.length - b.length;
}

export function compareCategories(a: BrowseCategoryDefinition, b: BrowseCategoryDefinition): number {
  if (a.id === "set:Emojis") return b.id === a.id ? 0 : -1;
  if (b.id === "set:Emojis") return 1;
  return compareScalarSequences(a.orderKey, b.orderKey) || (a.id < b.id ? -1 : a.id > b.id ? 1 : 0);
}

type RecordGroups = { sets: Map<string, CorpusRecord[]>; blocks: Map<string, CorpusRecord[]> };
const groupedRecords = new WeakMap<readonly CorpusRecord[], RecordGroups>();

/** One pass over the glyphs serves every category; a pass per category took over a second on the Mac. */
function recordGroups(records: readonly CorpusRecord[]): RecordGroups {
  const known = groupedRecords.get(records);
  if (known) return known;
  const groups: RecordGroups = { sets: new Map(), blocks: new Map() };
  const add = (map: Map<string, CorpusRecord[]>, key: string | undefined, record: CorpusRecord) => {
    if (key === undefined) return;
    const group = map.get(key);
    if (group) group.push(record); else map.set(key, [record]);
  };
  for (const record of records) {
    add(groups.sets, record.set, record);
    if (record.set === "Other Glyphs") add(groups.blocks, record.block, record);
  }
  groupedRecords.set(records, groups);
  return groups;
}

function ruleMembers(category: BrowseCategoryDefinition, records: readonly CorpusRecord[]): CorpusRecord[] {
  switch (category.source.kind) {
    case "curated-set": return recordGroups(records).sets.get(category.source.set) ?? [];
    case "unicode-block": return recordGroups(records).blocks.get(category.source.block) ?? [];
    default: return [];
  }
}

export function resolveCategoryEntries(category: BrowseCategoryDefinition, records: readonly CorpusRecord[]): BrowseOccurrence[] {
  if (category.membership.kind === "explicit") return category.membership.entries;
  return ruleMembers(category, records).map(r => ({ occurrenceID: `${category.id}:full:${r.hexseq}`, glyphID: r.hexseq, symbol: r.symbol, name: r.name }));
}

export function enabledCategories(catalogue: BrowseCatalogue, preferences: BrowsePreferences): BrowseCategoryDefinition[] {
  return catalogue.categories.filter(category => preferences.categoryVisibility[category.id] ?? category.defaultEnabled);
}

export function defaultBrowsePreferences(catalogue: BrowseCatalogue): BrowsePreferences {
  return { schemaVersion: 1, catalogueRevision: catalogue.revision, categoryVisibility: {}, exemplarOverrides: {}, appliedMigrations: [] };
}
