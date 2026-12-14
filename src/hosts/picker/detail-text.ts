import type { CorpusRecord, IndexBundle } from "../../core";
import { codePoints } from "../../core/encodings";
import { COLOR_WORDS } from "../../core/colors";
import { componentName } from "../../core/glyphs";
import { tileText } from "./browse";

export function escapeMarkdown(text: string): string {
  return text.replace(/[\\`*_{}[\]()#+\-.!|<>~]/g, (ch) => `\\${ch}`);
}

export function classLine(record: CorpusRecord): string {
  return [record.block, record.set, record.script, record.age ? `Unicode ${record.age}` : null]
    .filter(Boolean)
    .join(" · ");
}

/** A coloured glyph's Colors row speaks for its colours, so official names such as HEAVY BLACK HEART don't contradict it here. */
export function builtInWords(record: CorpusRecord): string[] {
  return record.keywords.map((k) => k.token).filter((token) => !record.colors || !(token in COLOR_WORDS));
}

export function colorLine(colors: readonly string[]): string {
  const line = colors.join(", ");
  return line.charAt(0).toUpperCase() + line.slice(1);
}

export function componentLines(record: CorpusRecord, index: IndexBundle): string[] {
  return codePoints(record.symbol).map((cp) => {
    const hex = `U+${cp.toString(16).toUpperCase().padStart(4, "0")}`;
    const name = componentName(cp, index);
    return name ? `\`${hex}\` ${escapeMarkdown(name)}` : `\`${hex}\``;
  });
}

function records(hexseqs: string[], index: IndexBundle): CorpusRecord[] {
  return hexseqs.map((h) => index.byId.get(h)).filter((r): r is CorpusRecord => !!r);
}

export function detailMarkdown(record: CorpusRecord, index: IndexBundle, picture?: string, inline: (symbol: string) => string = (symbol) => symbol): string {
  const shown = (r: CorpusRecord) => (inline(r.symbol) === r.symbol ? tileText(r) : inline(r.symbol));
  const lines = [picture ? `![${inline(record.symbol)}](${picture}?raycast-height=72)` : `# ${escapeMarkdown(shown(record))}`, "", `## ${escapeMarkdown(record.name)}`];
  const klass = classLine(record);
  if (klass) lines.push("", escapeMarkdown(klass));
  lines.push("", "### Code points", "", ...componentLines(record, index).map((line) => `- ${line}`));
  const twins = records(record.twins, index);
  if (twins.length) {
    lines.push("", "### Twins — could be mistaken for it", "");
    lines.push(...twins.map((r) => `- ${escapeMarkdown(shown(r))}  ${escapeMarkdown(r.name)}`));
  }
  const related = records(record.related, index);
  if (related.length) {
    lines.push("", "### Related", "", related.map(shown).map(escapeMarkdown).join("  "));
  }
  if (record.annotations?.length) {
    lines.push("", "### Notes", "", ...record.annotations.map((note) => `- ${escapeMarkdown(note)}`));
  }
  return lines.join("\n");
}
