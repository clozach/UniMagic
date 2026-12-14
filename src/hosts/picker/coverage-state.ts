import { Toast, environment, showToast } from "@raycast/api";
import { release } from "node:os";
import { useEffect, useSyncExternalStore } from "react";
import { hexList } from "../../core/encodings";
import { coverageKey, coveragePaths, drawPictures, glyphBuild, inkOf, readCoverage, scanCoverage, symbolID, type Coverage, type GlyphInk } from "./coverage";

type State = { kind: "waiting" } | { kind: "scanning" } | { kind: "ready"; coverage: Coverage; pictures: ReadonlyMap<string, string> };

const NOTHING: Coverage = new Map();
const requested = new Set<string>();
const listeners = new Set<() => void>();
let state: State = { kind: "waiting" };

function become(next: State): void {
  state = next;
  for (const listener of [...listeners]) listener();
}

const paths = () => coveragePaths(environment.assetsPath, environment.supportPath);
const ready = (coverage: Coverage) => become({ kind: "ready", coverage, pictures: new Map() });

export function loadCoverage(): void {
  if (state.kind !== "waiting") return;
  const key = coverageKey(glyphBuild(paths().glyphs), release());
  const cached = readCoverage(paths().cache, key);
  if (cached) return ready(cached);
  become({ kind: "scanning" });
  void showToast({ style: Toast.Style.Animated, title: "Choosing a font for every glyph…" });
  scanCoverage(paths(), key).then(
    (found) => {
      ready(found);
      void showToast({ style: Toast.Style.Success, title: "Fonts chosen", message: `${[...found.values()].filter((ink) => ink.kind === "code").length.toLocaleString("en-US")} glyphs have no font yet and show their code.` });
    },
    (error: Error) => {
      become({ kind: "waiting" });
      void showToast({ style: Toast.Style.Failure, title: "Couldn't choose fonts for the rarer glyphs", message: error.message });
    },
  );
}

export function useCoverage(): Coverage {
  const current = useSyncExternalStore(
    (listener) => {
      listeners.add(listener);
      return () => listeners.delete(listener);
    },
    () => state,
  );
  return current.kind === "ready" ? current.coverage : NOTHING;
}

export const inkForSymbol = (symbol: string): GlyphInk => inkOf(symbolID(symbol), state.kind === "ready" ? state.coverage : NOTHING);
export const pictureOf = (symbol: string): string | undefined => (state.kind === "ready" ? state.pictures.get(symbol) : undefined);
export const inlineSymbol = (symbol: string): string => (inkForSymbol(symbol).kind === "system" ? symbol : hexList(symbol).join(" "));

export function usePictures(symbols: string[]): void {
  const coverage = useCoverage();
  useEffect(() => {
    const wanted = [...new Set(symbols)].filter((symbol) => !requested.has(symbol) && inkForSymbol(symbol).kind === "bundled");
    if (!wanted.length) return;
    for (const symbol of wanted) requested.add(symbol);
    void drawPictures(paths(), wanted).then((drawn) => {
      if (state.kind === "ready") become({ ...state, pictures: new Map([...state.pictures, ...Object.entries(drawn)]) });
    }, () => { for (const symbol of wanted) requested.delete(symbol); });
  }, [coverage, symbols.join(" ")]);
}
