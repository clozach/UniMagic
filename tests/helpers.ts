import { existsSync, readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import type { Corpus, CorpusRecord } from "../src/core/schema";

export function loadCorpus(): Corpus | null {
  const path = fileURLToPath(new URL("../unimagic-corpus.json", import.meta.url));
  if (!existsSync(path)) return null;
  return JSON.parse(readFileSync(path, "utf8")) as Corpus;
}

export function rec(p: Partial<CorpusRecord> & Pick<CorpusRecord, "symbol" | "hexseq" | "name" | "order">): CorpusRecord {
  return {
    entities: [],
    keywords: [],
    signs: [],
    twins: [],
    related: [],
    ...p,
  };
}
