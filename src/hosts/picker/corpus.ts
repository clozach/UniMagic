import CORPUS_TEXT from "unimagic-corpus-text";
import { buildIndex, type Corpus, type IndexBundle } from "../../core";
import { desktopCorpus } from "../shared/desktop-browse";

let index: IndexBundle | null = null;

/** The index outlives a close: the helper keeps this module loaded, so only the first call builds it. */
export function loadIndex(): IndexBundle {
  return index ??= buildIndex(desktopCorpus(JSON.parse(CORPUS_TEXT) as Corpus));
}

export const loadedIndex = (): IndexBundle | null => index;
