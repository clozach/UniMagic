import type { CorpusRecord } from "../../core";
import { skinVariants } from "../../core/glyphs";

export const TONES = [
  { id: "none", name: "No skin tone" },
  { id: "light", name: "Light" },
  { id: "mediumLight", name: "Medium-light" },
  { id: "medium", name: "Medium" },
  { id: "mediumDark", name: "Medium-dark" },
  { id: "dark", name: "Dark" },
] as const;

export type ToneId = (typeof TONES)[number]["id"];

export function parseTone(raw: unknown): ToneId {
  return TONES.find((t) => t.id === raw)?.id ?? "none";
}

export function toneName(tone: ToneId): string {
  return TONES.find((t) => t.id === tone)?.name ?? "No skin tone";
}

export function toned(record: CorpusRecord, tone: ToneId): string {
  const variants = skinVariants(record);
  return variants[TONES.findIndex((t) => t.id === tone)] ?? record.symbol;
}
