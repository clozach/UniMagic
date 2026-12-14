import esbuild from "esbuild";
import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { cpSync, existsSync, mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { installFonts } from "./tools/fonts/fetch.mjs";

const out = "build-picker";
const host = "src/hosts/picker";

const corpusText = {
  name: "unimagic-corpus-text",
  setup(build) {
    build.onResolve({ filter: /^unimagic-corpus-text$/ }, () => ({
      path: new URL("./unimagic-corpus.json", import.meta.url).pathname,
      namespace: "corpus-text",
    }));
    build.onLoad({ filter: /.*/, namespace: "corpus-text" }, (args) => ({
      contents: readFileSync(args.path, "utf8"),
      loader: "text",
    }));
  },
};

rmSync(out, { recursive: true, force: true });
mkdirSync(out, { recursive: true });
await esbuild.build({
  entryPoints: { unimagic: `${host}/unimagic.tsx` },
  bundle: true,
  platform: "node",
  format: "cjs",
  target: "es2022",
  jsx: "automatic",
  external: ["react", "react/jsx-runtime", "@raycast/api"],
  plugins: [corpusText],
  outdir: out,
  logLevel: "info",
  minify: true,
});
cpSync(`${host}/package.json`, `${out}/package.json`);
cpSync(`${host}/assets`, `${out}/assets`, { recursive: true });
const seedRoot = existsSync("seeds") ? "seeds" : "../seeds";
for (const name of ["LICENSE", "THIRD_PARTY_NOTICES.md"]) cpSync(name, `${out}/${name}`);
cpSync("licenses", `${out}/licenses`, { recursive: true });
cpSync("ios/Resources/Notices.txt", `${out}/assets/Notices.txt`);
for (const name of ["GLYPHFINDER-NOTICE.md", "EMOTIF-NOTICE.md"]) cpSync(`${seedRoot}/${name}`, `${out}/assets/${name}`);
mkdirSync(`${out}/assets/categories`, { recursive: true });
execFileSync("swift", [`${host}/category-icons.swift`, "ios/Resources/BrowseInventory.json", "ios/Resources/CategoryArtwork.json", `${out}/assets/categories`], { stdio: "inherit" });

installFonts(`${out}/assets/fonts`);
const fontChoice = createHash("sha256").update(readFileSync("fonts/glyph-fonts.json")).update(readFileSync("fonts/manifest.json")).digest("hex").slice(0, 12);
const corpus = JSON.parse(readFileSync("unimagic-corpus.json", "utf8"));
const rows = corpus.records.map((r) => `${r.hexseq}\t${r.symbol}`);
const catalogue = JSON.parse(readFileSync("ios/Resources/BrowseInventory.json", "utf8"));
rows.push(...catalogue.supplements.map(s => `${s.glyphID}\t${s.symbol}`));
writeFileSync(`${out}/assets/glyphs.tsv`, [`#build\t${corpus.build} / browse:${catalogue.revision} / fonts:${fontChoice}`, ...rows].join("\n"));
execFileSync("swiftc", ["-O", "-parse-as-library", "-o", `${out}/assets/unimagic-coverage`, `${host}/coverage.swift`, "ios/Shared/FallbackFonts.swift"], {
  stdio: "inherit",
});
