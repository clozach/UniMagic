import { type CorpusRecord } from "../../core";
import { hexList } from "../../core/encodings";
import { spaceDemo } from "../../core/glyphs";
import type { GlyphInk } from "./coverage";
import { toned, type ToneId } from "./tones";

export interface GlyphSection {
  title: string;
  records: CorpusRecord[];
}

type TileRecord = CorpusRecord & { browse?: { exact: boolean } };

const DOTTED_CIRCLE = "◌";
const SYSTEM: GlyphInk = { kind: "system" };

export function windowSections(sections: GlyphSection[], paging: { kind: "history" } | { kind: "browse"; limit: number }): GlyphSection[] {
  if (paging.kind === "history") return sections;
  let remaining = paging.limit;
  return sections.map(section => {
    const records = section.records.slice(0, Math.max(0, remaining));
    remaining -= records.length;
    return { ...section, records };
  });
}

export function tileText(record: TileRecord, tone: ToneId = "none", ink: GlyphInk = SYSTEM): string {
  if (record.set === "Spaces") return spaceDemo(record);
  if (ink.kind === "code") return hexList(record.symbol).join(" ");
  if (/^\p{M}/u.test(record.symbol)) return ink.kind === "bundled" && ink.bare ? record.symbol : DOTTED_CIRCLE + record.symbol;
  return record.browse?.exact ? record.symbol : toned(record, tone);
}

export function glyphTile(record: TileRecord, tone: ToneId, showBoxes: boolean, ink: GlyphInk = SYSTEM, tooltip = record.name) {
  const content = { value: tileText(record, tone, ink), tooltip };
  if (record.set === "Spaces" || /^[\p{White_Space}\p{Cc}\p{Cf}]*$/u.test(record.symbol)) return { content };
  switch (ink.kind) {
    case "system": return { content, showsGlyphSelectionBox: showBoxes };
    case "bundled": return { content, showsGlyphSelectionBox: showBoxes, glyphFont: `fonts/${ink.font}` };
    case "code": return { content, showsGlyphSelectionBox: false };
  }
}
