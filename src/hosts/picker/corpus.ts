import CORPUS_TEXT from "unimagic-corpus-text";
import { buildIndex, type Corpus, type IndexBundle } from "../../core";
import { desktopCorpus } from "../shared/desktop-browse";

export function loadIndex(): IndexBundle {
  return buildIndex(desktopCorpus(JSON.parse(CORPUS_TEXT) as Corpus));
}
