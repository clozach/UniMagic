export interface EditorSlice {
  text: string;
  from: number;
  to: number;
}

export interface Insertion {
  from: number;
  to: number;
  insert: string;
}

export function computeInsertion(slice: EditorSlice, glyph: string): Insertion {
  const from = Math.min(slice.from, slice.to);
  const to = Math.max(slice.from, slice.to);
  return { from, to, insert: glyph };
}

export function applyInsertion(
  slice: EditorSlice,
  ins: Insertion,
): { text: string; cursor: number } {
  const text = slice.text.slice(0, ins.from) + ins.insert + slice.text.slice(ins.to);
  return { text, cursor: ins.from + ins.insert.length };
}

export function insert(
  slice: EditorSlice,
  glyph: string,
): { text: string; cursor: number } {
  return applyInsertion(slice, computeInsertion(slice, glyph));
}
