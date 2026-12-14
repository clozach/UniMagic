export type CategoryID = string;
export type GlyphID = string;

export type CategoryExemplar =
  | { kind: "unicode"; symbol: string }
  | { kind: "emoji"; symbol: string }
  | { kind: "custom-font"; symbol: string; font: "UniCharCategories" };

export type CategorySource =
  | { kind: "curated-set"; set: string }
  | { kind: "unichar-observed"; referenceID: string }
  | { kind: "unicode-block"; block: string; startScalar: number }
  | { kind: "utility"; utility: "recents" | "frequent" }
  | { kind: "collection"; collectionID: string };

export interface BrowseOccurrence {
  occurrenceID: string;
  glyphID: GlyphID;
  symbol: string;
  name?: string;
}

export interface BrowseCategoryDefinition {
  id: CategoryID;
  title: string;
  source: CategorySource;
  defaultEnabled: boolean;
  defaultExemplar: CategoryExemplar;
  orderKey: number[];
  sample: BrowseOccurrence[];
  membership:
    | { kind: "source-rule" }
    | { kind: "explicit"; entries: BrowseOccurrence[] };
  memberCount: number;
  unresolvedSourceSymbols?: string[];
}

export interface BrowseCatalogue {
  schemaVersion: 2;
  revision: string;
  corpusBuild: string;
  sourceSHA256: string;
  font: { file: string; sha256: string };
  categories: BrowseCategoryDefinition[];
  supplements: { glyphID: string; symbol: string; name: string }[];
  counts: { canonical: number; supplements: number; collections: number; blocks: number; observedSampleOccurrences: number };
}

export interface BrowsePreferences {
  schemaVersion: 1;
  catalogueRevision: string;
  categoryVisibility: Record<CategoryID, boolean>;
  exemplarOverrides: Record<CategoryID, CategoryExemplar>;
  appliedMigrations: string[];
  showSelectionBoxes?: boolean;
}

export interface BrowseOrigin {
  categoryID: CategoryID;
  occurrenceID: string;
}

export interface BrowsePreferenceAdapter {
  readPreferences(): Promise<BrowsePreferences>;
  setShowSelectionBoxes(shown: boolean): Promise<BrowsePreferences>;
  setCategoryEnabled(categoryID: CategoryID, enabled: boolean): Promise<BrowsePreferences>;
  setCategoryExemplar(categoryID: CategoryID, exemplar: CategoryExemplar | null): Promise<BrowsePreferences>;
  applyCategoryDefaults(migrationID: string, categoryIDs: CategoryID[]): Promise<BrowsePreferences>;
}
