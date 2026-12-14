export function normalizeSearchText(text: string): string {
  return text.toLowerCase().trim().replace(/(?<=[\p{L}\p{N}_])[-‐‑]+/gu, "");
}

export function wordTokenize(text: string): string[] {
  return normalizeSearchText(text).match(/[\p{L}\p{N}_]+/gu) ?? [];
}
