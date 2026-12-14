# Glyph colours

`src/generator/data/glyph-colors.json` lists the dominant colours of every glyph Apple draws in colour, largest first. The generator reads that file, so building needs neither a Mac nor the font.

How the labels were made, December 14, 2026:

1. `measure.swift` drew every symbol with this Mac's fonts. 1,949 came out in colour. Their skin-tone versions aren't listed, so they claim no colour.
2. Each one was printed on a white sheet and labelled by eye with the colours that make up a real part of it.
3. The labels were checked against the pixels. The 219 that disagreed were looked at again, larger.
4. A second colour had to cover at least 15 % of the glyph. That removed 68, such as the red of Santa's hat.

After a macOS update, or when the generator gains emoji, see what changed:

```bash
swiftc -O tools/colors/measure.swift -o /tmp/measure-colors
node_modules/.bin/tsx tools/colors/check.ts /tmp/measure-colors
```

Label anything it reports as missing by looking at it, add the line to `glyph-colors.json`, then run `pnpm run gen` and `pnpm test`.

Print all labelled glyphs by colour, for checking by eye: `node_modules/.bin/tsx tools/colors/print.ts <page.html>`.
