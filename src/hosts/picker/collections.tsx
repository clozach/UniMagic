import { Action, ActionPanel, Form, Icon, List, Toast, showToast, useNavigation } from "@raycast/api";
import { useState } from "react";
import { matchingTitles, type CollectionEdit, type CollectionGlyph, type GlyphCollection } from "../../core/collections";
import { collectionCategoryID, type CollectionUndo, type DesktopBrowse, type DesktopRecord } from "../shared/desktop-browse";
import { symbolID } from "./coverage";
import { inlineSymbol } from "./coverage-state";
import { usePersonalization } from "./personalization";
import { useDefaultTone } from "./tone-state";
import { toned, type ToneId } from "./tones";

const failed = (title: string, error: unknown) =>
  showToast({ style: Toast.Style.Failure, title, message: error instanceof Error ? error.message : String(error) });

async function undoEdit(model: DesktopBrowse, undo: CollectionUndo): Promise<void> {
  try {
    await model.undoCollectionEdit(undo);
    await showToast({ style: Toast.Style.Success, title: `Undone: ${undo.label}` });
  } catch (error) { await failed("Couldn’t undo", error); }
}

async function change(model: DesktopBrowse, edit: CollectionEdit, label: string): Promise<boolean> {
  try {
    if (!await model.editCollection(edit, label)) return false;
    const undo = model.undo;
    await showToast({ style: Toast.Style.Success, title: label,
      primaryAction: undo ? { title: "Undo", onAction: () => void undoEdit(model, undo) } : undefined });
    return true;
  } catch (error) { await failed("Couldn’t change the collection", error); return false; }
}

function memberFrom(record: DesktopRecord, tone: ToneId): CollectionGlyph {
  const symbol = record.browse?.exact ? record.symbol : toned(record, tone);
  return { id: symbol === record.symbol ? record.hexseq : symbolID(symbol), symbol, name: record.name };
}

export function AddToCollection({ model, record, proposedName }: { model: DesktopBrowse; record: DesktopRecord; proposedName: string }) {
  usePersonalization(model);
  const { pop } = useNavigation();
  const glyph = memberFrom(record, useDefaultTone());
  const shown = inlineSymbol(glyph.symbol);
  const [typed, setTyped] = useState("");
  const filter = typed.trim(), name = filter || proposedName.trim();
  const choices = model.collections.map(c => ({ title: c.name, collection: c }));
  const existing = filter ? matchingTitles(filter, choices) : choices;
  const taken = model.collections.some(c => c.name.toLowerCase() === name.toLowerCase());
  const save = async (edit: CollectionEdit, label: string) => { if (await change(model, edit, label)) pop(); };
  return <List filtering={false} onSearchTextChange={setTyped} navigationTitle={`Add ${shown} to a Collection`}
    searchBarPlaceholder="Type a name for a new collection, or choose one">
    {existing.map(({ collection: c }) => {
      const member = c.glyphs.some(g => g.id === glyph.id);
      return <List.Item key={c.id} id={c.id} title={c.name} icon={inlineSymbol(c.glyphs[0].symbol)} subtitle={`${c.glyphs.length.toLocaleString()} glyphs`}
        accessories={member ? [{ text: "Already here" }] : []}
        actions={member ? undefined : <ActionPanel><Action title={`Add to ${c.name}`} icon={Icon.Plus}
          onAction={() => save({ kind: "add", id: c.id, glyph }, `Added ${shown} to ${c.name}`)} /></ActionPanel>} />;
    })}
    {name && !taken && <List.Item key="new" id="new" title={`New Collection “${name}”`} icon={Icon.Plus} subtitle={`starts with ${shown}`}
      actions={<ActionPanel><Action title="Create Collection" icon={Icon.Plus}
        onAction={() => save({ kind: "create", id: crypto.randomUUID().toUpperCase(), name, first: glyph }, `Created “${name}” with ${shown}`)} /></ActionPanel>} />}
    <List.EmptyView title="Type a name" description={`${shown} becomes the first glyph of a new collection.`} />
  </List>;
}

function RenameCollection({ model, collection }: { model: DesktopBrowse; collection: GlyphCollection }) {
  const { pop } = useNavigation();
  return <Form navigationTitle={`Rename ${collection.name}`} actions={<ActionPanel>
    <Action.SubmitForm title="Rename Collection" onSubmit={async ({ name }: { name: string }) => {
      if (name.trim() === collection.name || await change(model, { kind: "rename", id: collection.id, name }, `Renamed ${collection.name} to ${name.trim()}`)) pop();
    }} />
  </ActionPanel>}>
    <Form.TextField id="name" title="Name" defaultValue={collection.name} autoFocus />
  </Form>;
}

export function UndoCollectionEdit({ model }: { model: DesktopBrowse }) {
  const undo = model.undo;
  return undo && <Action title={`Undo: ${undo.label}`} icon={Icon.Undo} onAction={() => undoEdit(model, undo)} />;
}

export function ManageCollection({ model, categoryID }: { model: DesktopBrowse; categoryID: string }) {
  const at = model.collections.findIndex(c => collectionCategoryID(c.id) === categoryID);
  const collection = model.collections[at];
  if (!collection) return null;
  const { id, name } = collection;
  return <ActionPanel.Section title={name}>
    <Action.Push title="Rename Collection…" icon={Icon.Pencil} target={<RenameCollection model={model} collection={collection} />} />
    {at > 0 && <Action title="Move Collection Up" icon={Icon.ArrowUp} shortcut={{ modifiers: ["cmd", "opt"], key: "arrowUp" }}
      onAction={() => change(model, { kind: "move", id, by: -1 }, `Moved ${name} up`)} />}
    {at < model.collections.length - 1 && <Action title="Move Collection Down" icon={Icon.ArrowDown} shortcut={{ modifiers: ["cmd", "opt"], key: "arrowDown" }}
      onAction={() => change(model, { kind: "move", id, by: 1 }, `Moved ${name} down`)} />}
    <Action title="Delete Collection" icon={Icon.Trash} style={Action.Style.Destructive}
      onAction={() => change(model, { kind: "delete", id }, `Deleted ${name}`)} />
  </ActionPanel.Section>;
}

export function CollectionActions({ model, record, query }: { model?: DesktopBrowse; record: DesktopRecord; query: string }) {
  usePersonalization(model);
  if (!model?.keepsCollections) return null;
  const home = model.collections.find(c => collectionCategoryID(c.id) === record.browse?.origin?.categoryID);
  const at = home ? home.glyphs.findIndex(g => g.id === record.hexseq) : -1;
  const shown = inlineSymbol(record.symbol);
  const move = (by: -1 | 1) => change(model, { kind: "move-glyph", id: home!.id, glyphID: record.hexseq, by }, `Moved ${shown} ${by < 0 ? "earlier" : "later"} in ${home!.name}`);
  return <ActionPanel.Section title="Your Collections">
    <Action.Push title="Add to Collection…" icon={Icon.Plus} shortcut={{ modifiers: ["cmd", "shift"], key: "a" }}
      target={<AddToCollection model={model} record={record} proposedName={query} />} />
    {home && at >= 0 && <>
      <Action title={`Remove from ${home.name}`} icon={Icon.Minus} shortcut={{ modifiers: ["ctrl", "shift"], key: "x" }}
        onAction={() => change(model, { kind: "remove", id: home.id, glyphID: record.hexseq },
          home.glyphs.length === 1 ? `Removed ${shown}, the last glyph in ${home.name}` : `Removed ${shown} from ${home.name}`)} />
      {at > 0 && <Action title="Move Glyph Earlier" icon={Icon.ArrowLeft} shortcut={{ modifiers: ["cmd", "opt"], key: "arrowLeft" }} onAction={() => move(-1)} />}
      {at < home.glyphs.length - 1 && <Action title="Move Glyph Later" icon={Icon.ArrowRight} shortcut={{ modifiers: ["cmd", "opt"], key: "arrowRight" }} onAction={() => move(1)} />}
    </>}
    <UndoCollectionEdit model={model} />
  </ActionPanel.Section>;
}
