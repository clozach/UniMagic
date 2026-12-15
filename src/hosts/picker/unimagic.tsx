import { Action, ActionPanel, Grid, Icon, Toast, showToast } from "@raycast/api";
import { useEffect, useMemo, useRef, useState } from "react";
import { search, frequentlyUsed, type IndexBundle } from "../../core";
import { recordFor } from "../../core/glyphs";
import { GlyphActions } from "./actions";
import { glyphTile, windowSections } from "./browse";
import { SelectionBoxAction } from "./selection-box-action";
import { historyRecord, viewKey, type DesktopBrowse, type DesktopRecord } from "../shared/desktop-browse";
import { CategoryGrid, CategorySettings, categoryTitle, categoryIcon, categoryPictures } from "./category-browser";
import { matchingTitles } from "../../core/collections";
import { ManageCollection } from "./collections";
import { openPersonalization, usePersonalization } from "./personalization";
import { loadedIndex, loadIndex } from "./corpus";
import { inkOf } from "./coverage";
import { loadCoverage, useCoverage, usePictures } from "./coverage-state";
import { learnedData, openLearning, useLearning } from "./learning";
import { loadDefaultTone, useDefaultTone } from "./tone-state";
import type { SharedData } from "./shared-store";
import { ensureMacLibrary } from "./shared-mac-store";

function warnIfLearningOff(launch: SharedData): void {
  if (launch.kind === "missing") {
    void showToast({
      style: Toast.Style.Failure,
      title: "Learning is off",
      message: `No UniMagic library folder at ${launch.dir}.`,
    });
  } else if (launch.kind === "unreadable") {
    void showToast({
      style: Toast.Style.Failure,
      title: "Learned words are read-only",
      message: `${launch.file}: ${launch.reason}`,
    });
  }
}

function ScopeDropdown({ model, value, onChange }: { model: DesktopBrowse | null; value: string; onChange: (id: string) => void }) {
  return <Grid.Dropdown tooltip="Browse categories" storeValue={false} value={value} onChange={onChange}>
    <Grid.Dropdown.Item value="browse" title="Browse enabled categories" />
    {model?.categories(true).map(category => <Grid.Dropdown.Item key={category.id} value={category.id} icon={categoryIcon(model, category.id)} title={categoryTitle(model, category.id)} />)}
  </Grid.Dropdown>;
}

const COLUMNS = 8;

/** The first page as last seen, so the next open draws Recents at once and nothing shifts under the pointer. */
let lastHistory: DesktopRecord[] = [];

/** Run by the helper at startup, before the first open. */
export function warm(): void {
  const model = openPersonalization(loadIndex(), ensureMacLibrary());
  model.contexts(model.canonical[0]);
}

export default function Unimagic() {
  const [file] = useState(() => ensureMacLibrary());
  const [launch] = useState(() => openLearning(file));
  const shared = useLearning();
  const [index, setIndex] = useState<IndexBundle | null>(loadedIndex);
  const [query, setQuery] = useState("");
  const [scopeKey, setScopeKey] = useState("browse");
  const [limit, setLimit] = useState(200);
  const [history, setHistory] = useState<DesktopRecord[]>(() => lastHistory);
  const [cursor, setCursor] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);
  const historyInFlight = useRef(false);
  const model = useMemo(() => index ? openPersonalization(index, file) : null, [index, file]);
  usePersonalization(model);
  const tone = useDefaultTone();
  useEffect(() => warnIfLearningOff(launch), [launch]);
  useEffect(() => void loadDefaultTone(), []);
  useEffect(() => { if (index) return; const timer = setTimeout(() => setIndex(loadIndex()), 0); return () => clearTimeout(timer); }, []);
  useEffect(() => {
    if (!model) return;
    void model.initialize().then(() => model.importLegacyUsage(learnedData(launch).usage)).catch(error => showToast({ style: Toast.Style.Failure, title: "Personalization unavailable", message: String(error) }));
  }, [model]);
  const loadHistory = async (after?: string) => {
    if (!model || !index || historyInFlight.current) return;
    historyInFlight.current = true;
    setLoading(true);
    try {
      const page = await model.history(after);
      const records = page.events.map(e => historyRecord(e, index));
      if (!after) lastHistory = records;
      setHistory(previous => after ? [...previous, ...records] : records);
      setCursor(page.nextCursor);
    } catch (error) { void showToast({ style: Toast.Style.Failure, title: "Could not read history", message: String(error) }); }
    finally { historyInFlight.current = false; setLoading(false); }
  };
  useEffect(() => {
    if (!model) return;
    void loadHistory();
    return model.subscribe(() => void loadHistory());
  }, [model]);
  useEffect(() => setLimit(200), [query, scopeKey]);
  useEffect(loadCoverage, []);
  const coverage = useCoverage();
  usePictures(model ? categoryPictures(model) : []);
  useEffect(() => {
    if (model?.collectionsProblem) void showToast({ style: Toast.Style.Failure, title: "Your collections are unavailable", message: model.collectionsProblem });
  }, [model?.collectionsProblem]);
  useEffect(() => {
    if (scopeKey !== "browse" && model && !model.category(scopeKey)) setScopeKey("browse");
  }, [model, scopeKey, model?.collections]);
  const matches = useMemo(() => model && scopeKey === "browse" && query.trim() ? matchingTitles(query, model.categories(true)).slice(0, COLUMNS) : [],
    [model, scopeKey, query, model?.preferences, model?.collections]);
  const sections = useMemo((): { title: string; records: DesktopRecord[] }[] => {
    if (!index || !model) return [];
    if (query.trim()) {
      let records: DesktopRecord[] = search({ index, data: learnedData(shared) }, query).map(h => h.record);
      if (scopeKey !== "browse" && scopeKey !== "utility:recents" && scopeKey !== "utility:frequent") {
        const ids = new Set(model.members(scopeKey).map(r => r.hexseq)); records = records.filter(r => ids.has(r.hexseq));
      }
      return [{ title: "Results", records }];
    }
    const frequent = frequentlyUsed(learnedData(shared), 25).flatMap(id => recordFor(index, id) ?? []);
    if (scopeKey === "utility:recents") return [{ title: "Recents · full history", records: history }];
    if (scopeKey === "utility:frequent") return [{ title: categoryTitle(model, scopeKey), records: frequent }];
    if (scopeKey !== "browse") return [{ title: categoryTitle(model, scopeKey), records: model.members(scopeKey) }];
    return model.categories(true).map(category => ({ title: category.title,
      records: category.id === "utility:recents" ? history.slice(0, 20) : category.id === "utility:frequent" ? frequent : model.members(category.id) }));
  }, [index, model, query, scopeKey, shared, history, model?.preferences, model?.collections]);
  const total = sections.reduce((n, s) => n + s.records.length, 0);
  const isHistory = scopeKey === "utility:recents" && !query.trim();
  const shown = windowSections(sections, isHistory ? { kind: "history" } : { kind: "browse", limit });
  const hasMore = isHistory ? cursor !== null : total > limit;
  const tile = (record: DesktopRecord) => <Grid.Item key={viewKey(record)} id={viewKey(record)}
    {...glyphTile(record, tone, model?.showsSelectionBoxes ?? true, inkOf(record.hexseq, coverage))}
    actions={<GlyphActions record={record} index={index!} query={query} model={model ?? undefined} />} />;
  // Return still pastes the best glyph: one row of glyphs comes before the matching collections.
  const rows = matches.length ? [{ title: "Results", records: shown.flatMap(s => s.records).slice(0, COLUMNS) },
    { title: "More results", records: shown.flatMap(s => s.records).slice(COLUMNS) }] : shown;
  return <Grid columns={COLUMNS} inset={Grid.Inset.Medium} isLoading={!index || loading} filtering={false}
    onSearchTextChange={setQuery} searchBarPlaceholder="Search glyphs: a word, ->, U+2014, or paste one"
    searchBarAccessory={<ScopeDropdown model={model} value={scopeKey} onChange={setScopeKey} />}
    pagination={{ pageSize: 200, hasMore, onLoadMore: () => { if (isHistory && cursor) void loadHistory(cursor); else setLimit(n => n + 200); } }}
    actions={model && index ? <ActionPanel><Action.Push title="Category Settings…" icon={Icon.Gear} target={<CategorySettings model={model} index={index} />} /><SelectionBoxAction model={model} /></ActionPanel> : undefined}>
    {index && !total && !matches.length && <Grid.EmptyView title={query.trim() ? `No glyph answers to “${query.trim()}” yet` : "No glyphs in this view"} description="Category Settings shows every available set and Unicode block." />}
    {index && rows.slice(0, matches.length ? 1 : undefined).map((section, i) => <Grid.Section key={i} title={section.title}>{section.records.map(tile)}</Grid.Section>)}
    {index && model && matches.length > 0 && <Grid.Section title="Collections">
      {matches.map(category => <Grid.Item key={category.id} id={category.id} title={category.title}
        content={{ value: categoryIcon(model, category.id) ?? "◌", tooltip: `${categoryTitle(model, category.id)} · ${category.memberCount.toLocaleString()} glyphs` }}
        actions={<ActionPanel>
          <Action.Push title={`Open ${category.title}`} icon={Icon.ArrowRight} target={<CategoryGrid model={model} index={index} categoryID={category.id} />} />
          <ManageCollection model={model} categoryID={category.id} />
        </ActionPanel>} />)}
    </Grid.Section>}
    {index && matches.length > 0 && <Grid.Section title={rows[1].title}>{rows[1].records.map(tile)}</Grid.Section>}
  </Grid>;
}
