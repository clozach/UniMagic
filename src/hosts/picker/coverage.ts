import { execFile } from "node:child_process";
import * as fs from "node:fs";
import * as path from "node:path";
import { codePoints } from "../../core/encodings";

export type GlyphInk = { kind: "system" } | { kind: "bundled"; font: string; bare: boolean } | { kind: "code" };
export type Coverage = ReadonlyMap<string, GlyphInk>;

const SYSTEM: GlyphInk = { kind: "system" };

export interface CoveragePaths {
  helper: string;
  glyphs: string;
  fonts: string;
  cache: string;
}

export function coveragePaths(assetsPath: string, supportPath: string): CoveragePaths {
  return {
    helper: path.join(assetsPath, "unimagic-coverage"),
    glyphs: path.join(assetsPath, "glyphs.tsv"),
    fonts: path.join(assetsPath, "fonts"),
    cache: path.join(supportPath, "coverage.json"),
  };
}

export function coverageKey(build: string, osVersion: string): string {
  return `${build} | ${osVersion}`;
}

export function glyphBuild(glyphs: string): string {
  return fs.readFileSync(glyphs, "utf8").split("\n", 1)[0].replace(/^#build\t/, "");
}

export function readCoverage(cacheFile: string, key: string): Coverage | null {
  try {
    const cache = JSON.parse(fs.readFileSync(cacheFile, "utf8")) as { key: string; bundled: Record<string, string[]>; bare: string[]; codes: string[] };
    if (cache.key !== key) return null;
    const bare = new Set(cache.bare);
    return new Map<string, GlyphInk>([
      ...Object.entries(cache.bundled).flatMap(([font, ids]) => ids.map((id): [string, GlyphInk] => [id, { kind: "bundled", font, bare: bare.has(id) }])),
      ...cache.codes.map((id): [string, GlyphInk] => [id, { kind: "code" }]),
    ]);
  } catch {
    return null;
  }
}

export function inkOf(hexseq: string, coverage: Coverage): GlyphInk {
  return coverage.get(hexseq) ?? SYSTEM;
}

export function symbolID(symbol: string): string {
  return codePoints(symbol).map((cp) => cp.toString(16).toUpperCase().padStart(4, "0")).filter((hex) => hex !== "FE0F" && hex !== "FE0E").join(" ");
}

export function scanCoverage(paths: CoveragePaths, key: string): Promise<Coverage> {
  return new Promise((resolve, reject) => {
    execFile(paths.helper, ["scan", paths.glyphs, paths.fonts, paths.cache], (error) => {
      if (error) return reject(error);
      const found = readCoverage(paths.cache, key);
      if (found) resolve(found);
      else reject(new Error(`the scan finished but ${paths.cache} does not match ${key}`));
    });
  });
}

export function drawPictures(paths: CoveragePaths, symbols: string[]): Promise<Record<string, string>> {
  return new Promise((resolve, reject) => {
    execFile(paths.helper, ["picture", paths.fonts, ...symbols], { maxBuffer: 64 * 1024 * 1024 }, (error, output) => {
      if (error) return reject(error);
      const drawn = JSON.parse(output) as Record<string, string>;
      resolve(Object.fromEntries(Object.entries(drawn).map(([symbol, svg]) => [symbol, `data:image/svg+xml;base64,${Buffer.from(svg).toString("base64")}`])));
    });
  });
}
