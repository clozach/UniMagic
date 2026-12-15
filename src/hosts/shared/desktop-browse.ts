import rawCatalogue from "../../../ios/Resources/BrowseInventory.json";
import { defaultBrowsePreferences, resolveCategoryEntries } from "../../core/browse-catalogue";
import type { BrowseCatalogue, BrowseCategoryDefinition, BrowseOrigin, BrowsePreferences, CategoryExemplar } from "../../core/browse-schema";
import type { Corpus, CorpusRecord, UsageEntry } from "../../core/schema";
import type { IndexBundle } from "../../core/search";
import { recordFor } from "../../core/glyphs";
import type { HistoryEvent, HistoryHost, HistoryPage } from "../../core/history-schema";
import { collectionDocument, CollectionError, editCollections, parseCollections, type CollectionEdit, type CollectionGlyph, type GlyphCollection } from "../../core/collections";
import { createPersonalizationStore, type PersonalizationProvider, type PersonalizationStore } from "../../core/personalization-store";

export const catalogue = rawCatalogue as unknown as BrowseCatalogue;
export const categoryByID = new Map(catalogue.categories.map(c => [c.id, c]));
const titleCounts = new Map<string, number>();
for (const category of catalogue.categories) titleCounts.set(category.title, (titleCounts.get(category.title) ?? 0) + 1);
export function categorySourceLabel(category: BrowseCategoryDefinition): string | undefined {
  if (category.source.kind === "collection") return "Your collection";
  if ((titleCounts.get(category.title) ?? 0) < 2) return;
  switch (category.source.kind) {
    case "unichar-observed": return "UniChar collection";
    case "unicode-block": return "Unicode block";
    case "curated-set": return "Curated set";
    case "utility": return undefined;
  }
}
export function categoryDisplayTitle(category: BrowseCategoryDefinition): string {
  if (category.source.kind === "collection" && !titleCounts.has(category.title)) return category.title;
  const source = categorySourceLabel(category); return source ? `${category.title} — ${source}` : category.title;
}
export const collectionCategoryID = (id: string): string => "collection:" + id;
function collectionCategory(c: GlyphCollection): BrowseCategoryDefinition {
  return { id: collectionCategoryID(c.id), title: c.name, source: { kind: "collection", collectionID: c.id }, defaultEnabled: true,
    defaultExemplar: { kind: "unicode", symbol: c.glyphs[0].symbol }, orderKey: [], sample: [], memberCount: c.glyphs.length,
    membership: { kind: "explicit", entries: c.glyphs.map(g => ({ occurrenceID: `${collectionCategoryID(c.id)}:glyph:${g.id}`, glyphID: g.id, symbol: g.symbol, name: g.name })) } };
}
type CollectionLibrary =
  | { kind: "ready"; revision: string | null; collections: GlyphCollection[]; categories: BrowseCategoryDefinition[]; homes: Map<string, Array<{ category: BrowseCategoryDefinition; glyph: CollectionGlyph }>> }
  | { kind: "unreadable"; reason: string };
function library(revision: string | null, collections: GlyphCollection[]): CollectionLibrary {
  const categories = collections.map(collectionCategory);
  const homes = new Map<string, Array<{ category: BrowseCategoryDefinition; glyph: CollectionGlyph }>>();
  collections.forEach((collection, at) => collection.glyphs.forEach(glyph => {
    const home = { category: categories[at], glyph }, known = homes.get(glyph.id);
    if (known) known.push(home); else homes.set(glyph.id, [home]);
  }));
  return { kind: "ready", revision, collections, categories, homes };
}
export interface CollectionUndo { label: string; revision: string; before: GlyphCollection[] }
export const HISTORY_PAGE_SIZE = 100;
export interface DesktopRecord extends CorpusRecord {
  browse?: { key: string; origin?: BrowseOrigin; exact: boolean; history?: HistoryEvent };
}
export const viewKey = (r: DesktopRecord): string => r.browse?.key ?? r.hexseq;
export function historyDescription(record: DesktopRecord): string | undefined {
  const event = record.browse?.history; if (!event) return;
  if (event.provenance.kind === "legacy-aggregate") return `Earlier usage: ${event.provenance.count} picks; individual dates and sequence unavailable`;
  if (event.provenance.kind === "snapshot-import") return `Screenshot snapshot, position ${event.provenance.position + 1}; date/order unknown`;
  return event.occurredAt === null ? "Date unknown" : new Date(event.occurredAt).toLocaleString();
}

export function desktopCorpus(corpus: Corpus): Corpus {
  const known = new Set(corpus.records.map(r => r.hexseq));
  const additions = catalogue.supplements.filter(s => !known.has(s.glyphID));
  return { ...corpus, records: [...corpus.records, ...additions.map((s, i): CorpusRecord => ({
    hexseq: s.glyphID, symbol: s.symbol, name: s.name, order: corpus.records.length + i,
    entities: [], keywords: [], signs: [], twins: [], related: [],
  }))] };
}

export function historyRecord(event: HistoryEvent, index: IndexBundle): DesktopRecord {
  const base = recordFor(index, event.glyphID) ?? {
    hexseq: event.glyphID, symbol: event.symbol, name: event.symbol, order: -1,
    entities: [], keywords: [], signs: [], twins: [], related: [],
  };
  return { ...base, symbol: event.symbol, browse: { key: event.eventID, origin: event.origin, exact: true, history: event } };
}

export class DesktopBrowse {
  readonly store: PersonalizationStore;
  preferences: BrowsePreferences = defaultBrowsePreferences(catalogue);
  private listeners = new Set<() => void>();
  private entries = new Map<string, DesktopRecord[]>();
  private contextIndex: Map<string, { category: BrowseCategoryDefinition; record: DesktopRecord }[]> | null = null;
  readonly canonical: CorpusRecord[];
  private library: CollectionLibrary = library(null, []);
  undo: CollectionUndo | null = null;
  constructor(readonly index: IndexBundle, provider: PersonalizationProvider, private collectionFile?: PersonalizationProvider) {
    this.store = createPersonalizationStore(provider, catalogue.revision);
    this.canonical = [...index.byId.values()].filter(r => r.order < catalogue.counts.canonical);
  }
  subscribe = (f: () => void): (() => void) => { this.listeners.add(f); return () => this.listeners.delete(f); };
  private emit(): void { for (const f of this.listeners) f(); }
  async refresh(): Promise<void> {
    await this.readCollections();
    this.preferences = await this.store.readPreferences(); this.emit();
  }
  private async readCollections(): Promise<void> {
    if (!this.collectionFile) return;
    try {
      const { revision, collections } = parseCollections(await this.collectionFile.read());
      if (this.library.kind !== "ready" || this.library.revision !== revision) this.library = library(revision, collections);
      if (this.undo && this.undo.revision !== revision) this.undo = null;
    } catch (error) { this.library = { kind: "unreadable", reason: error instanceof CollectionError ? error.message : String(error) }; }
  }
  get collections(): GlyphCollection[] { return this.library.kind === "ready" ? this.library.collections : []; }
  get collectionsProblem(): string | null { return this.library.kind === "unreadable" ? this.library.reason : null; }
  get keepsCollections(): boolean { return this.collectionFile !== undefined; }
  private async writeCollections(change: (current: GlyphCollection[], revision: string | null) => GlyphCollection[]): Promise<{ before: GlyphCollection[]; revision: string } | null> {
    if (!this.collectionFile) throw new CollectionError("This picker has no collections.");
    const written = await this.collectionFile.transaction(raw => {
      const current = parseCollections(raw);
      const collections = change(current.collections, current.revision);
      if (collections === current.collections) return { document: raw, result: null };
      const revision = crypto.randomUUID().toUpperCase();
      return { document: collectionDocument(revision, collections), result: { before: current.collections, collections, revision } };
    });
    if (!written) return null;
    this.library = library(written.revision, written.collections);
    return written;
  }
  async editCollection(edit: CollectionEdit, label: string): Promise<boolean> {
    const written = await this.writeCollections(current => editCollections(current, edit));
    if (!written) return false;
    this.undo = { label, revision: written.revision, before: written.before };
    this.emit();
    return true;
  }
  async undoCollectionEdit(undo: CollectionUndo): Promise<void> {
    await this.writeCollections((_, revision) => {
      if (revision !== undo.revision) throw new CollectionError("Your collections have changed since, so nothing was undone.");
      return undo.before;
    });
    this.undo = null;
    this.emit();
  }
  async initialize(): Promise<void> { await this.refresh(); }
  async importLegacyUsage(usage: UsageEntry[]): Promise<void> {
    const importID = "desktop-shared-legacy-usage-v1";
    if (this.preferences.appliedMigrations.includes(importID)) return;
    const events = usage.flatMap((entry): HistoryEvent[] => {
      const record = this.index.byId.get(entry.hexseq);
      return record ? [{ eventID: `${importID}:${entry.hexseq}`, glyphID: entry.hexseq, symbol: record.symbol, occurredAt: null,
        provenance: { kind: "legacy-aggregate", source: "Desktop shared data.json usage before full history; individual picks and dates unavailable", count: entry.count } }] : [];
    });
    await this.store.importHistory({ importID, events });
    this.preferences = await this.store.applyCategoryDefaults(importID, []); this.emit();
  }
  categories(enabledOnly = false): BrowseCategoryDefinition[] {
    const own = this.library.kind === "ready" ? this.library.categories : [];
    const all = own.length ? [...catalogue.categories.filter(c => c.source.kind === "utility"), ...own, ...catalogue.categories.filter(c => c.source.kind !== "utility")] : catalogue.categories;
    return all.filter(c => !enabledOnly || (this.preferences.categoryVisibility[c.id] ?? c.defaultEnabled));
  }
  category(id: string): BrowseCategoryDefinition | undefined {
    return categoryByID.get(id) ?? (this.library.kind === "ready" ? this.library.categories.find(c => c.id === id) : undefined);
  }
  enabled(id: string): boolean { return this.preferences.categoryVisibility[id] ?? this.category(id)?.defaultEnabled ?? false; }
  get showsSelectionBoxes(): boolean { return this.preferences.showSelectionBoxes ?? true; }
  async setShowSelectionBoxes(shown: boolean): Promise<void> {
    this.preferences = await this.store.setShowSelectionBoxes(shown);
    this.emit();
  }
  exemplar(id: string): CategoryExemplar {
    return this.preferences.exemplarOverrides[id] ?? this.category(id)?.defaultExemplar ?? { kind: "unicode", symbol: "◌" };
  }
  async setEnabled(id: string, enabled: boolean): Promise<void> { this.preferences = await this.store.setCategoryEnabled(id, enabled); this.emit(); }
  async setExemplar(id: string, symbol: string | null): Promise<void> {
    this.preferences = await this.store.setCategoryExemplar(id, symbol === null ? null : { kind: "unicode", symbol }); this.emit();
  }
  members(id: string): DesktopRecord[] {
    const own = this.library.kind === "ready" ? this.library.collections.find(c => collectionCategoryID(c.id) === id) : undefined;
    if (own) return own.glyphs.map(glyph => this.collectionMember(id, glyph));
    const cached = this.entries.get(id); if (cached) return cached;
    const category = categoryByID.get(id); if (!category) return [];
    const entries = resolveCategoryEntries(category, this.canonical).flatMap(occurrence => {
      const base = this.index.byId.get(occurrence.glyphID);
      return base ? [{ ...base, symbol: occurrence.symbol, browse: { key: occurrence.occurrenceID, origin: { categoryID: id, occurrenceID: occurrence.occurrenceID }, exact: true } }] : [];
    });
    this.entries.set(id, entries); return entries;
  }
  private collectionMember(categoryID: string, glyph: CollectionGlyph): DesktopRecord {
    const base = recordFor(this.index, glyph.id) ?? { hexseq: glyph.id, symbol: glyph.symbol, name: glyph.name, order: -1, entities: [], keywords: [], signs: [], twins: [], related: [] };
    const key = `${categoryID}:glyph:${glyph.id}`;
    return { ...base, symbol: glyph.symbol, browse: { key, origin: { categoryID, occurrenceID: key }, exact: true } };
  }
  contexts(record: DesktopRecord): { category: BrowseCategoryDefinition; record: DesktopRecord }[] {
    if (!this.contextIndex) {
      this.contextIndex = new Map();
      for (const category of catalogue.categories) for (const member of this.members(category.id)) {
        const entries = this.contextIndex.get(member.hexseq) ?? [];
        entries.push({ category, record: member }); this.contextIndex.set(member.hexseq, entries);
      }
    }
    const groups = new Map<string, { category: BrowseCategoryDefinition; record: DesktopRecord }[]>();
    for (const context of this.contextIndex.get(record.hexseq) ?? []) {
      const group = groups.get(context.category.id) ?? []; group.push(context); groups.set(context.category.id, group);
    }
    const own = (this.library.kind === "ready" ? this.library.homes.get(record.hexseq) ?? [] : [])
      .map(({ category, glyph }) => ({ category, record: this.collectionMember(category.id, glyph) }));
    return [...own, ...[...groups.values()].map(group => group.find(c => c.record.browse?.origin?.occurrenceID === record.browse?.origin?.occurrenceID)
      ?? group.find(c => c.record.symbol === record.symbol) ?? group[0])];
  }
  history(cursor?: string): Promise<HistoryPage> { return this.store.readHistoryPage({ cursor, limit: HISTORY_PAGE_SIZE }); }
  async picked(record: DesktopRecord, symbol: string, host: HistoryHost, action: "copy" | "insert"): Promise<void> {
    await this.store.appendHistoryEvent({ eventID: `${host}:${Date.now().toString(36)}:${Math.random().toString(36).slice(2)}`,
      glyphID: record.hexseq, symbol, occurredAt: Date.now(), provenance: { kind: "pick", host, action }, origin: record.browse?.origin });
    this.emit();
  }
}
