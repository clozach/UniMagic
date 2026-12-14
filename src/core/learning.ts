/**
 * Unimagic core — learning engine. Pure functions over the learned store
 * (data.json); the host owns persistence. Ported from Emotif's `Emoji.swift`
 * (upVote / SearchString) — see design.md § Tier 1. Isomorphic: no Node, no DOM.
 *
 * Model (Emotif, with one Unimagic addition):
 *  - On pick, a DUAL up-vote fires against the query that was picked:
 *      · the LAST query word  → `learned`     (start 1, +1 per repeat)
 *      · the PENULTIMATE word  → `provisional` (start 0, +1 per repeat) — a
 *        weaker co-occurrence signal that boosts RECALL (the glyph now matches
 *        that word) even at score 0.
 *  - Unimagic addition: a `provisional` alias GRADUATES to `learned` the next
 *    time that exact word is the picked (ultimate) word for that glyph. Emotif
 *    kept the two permanently separate; we reclassify for clarity.
 *  - Ranking blends by SCORE-SUM per glyph across all matching aliases.
 */

import {
  LearnedAlias,
  UnimagicData,
  UsageEntry,
  SCORE,
} from "./schema";
import { normalizeSearchText } from "./search-text";

export function endsWithEmoji(word: string): boolean {
  return /\p{Extended_Pictographic}$/u.test(word);
}

export function normQuery(q: string): string {
  return q.toLowerCase().trim();
}

export function toWords(q: string): string[] {
  return normQuery(q).split(/\s+/).filter(Boolean);
}

export function parseForVoting(q: string): {
  ultimate?: string;
  penultimate?: string;
} {
  const words = toWords(q).filter((w) => !endsWithEmoji(w));
  const ultimate = words.length >= 1 ? words[words.length - 1] : undefined;
  const penultimate = words.length >= 2 ? words[words.length - 2] : undefined;
  return { ultimate, penultimate };
}

function findAlias(
  data: UnimagicData,
  term: string,
  hexseq: string,
): LearnedAlias | undefined {
  return data.learned.find((a) => a.term === term && a.hexseq === hexseq);
}

export function aliasesFor(data: UnimagicData, hexseq: string): LearnedAlias[] {
  return data.learned.filter((a) => a.hexseq === hexseq);
}

export function learnedBoost(
  data: UnimagicData,
  q: string,
  hexseq: string,
): number {
  const nq = normalizeSearchText(q);
  if (!nq) return 0;
  let sum = 0;
  for (const a of data.learned) {
    if (a.hexseq !== hexseq) continue;
    if (normalizeSearchText(a.term).startsWith(nq)) sum += a.score;
  }
  return sum;
}

export function learnedMatches(
  data: UnimagicData,
  q: string,
): Map<string, number> {
  const nq = normalizeSearchText(q);
  const out = new Map<string, number>();
  if (!nq) return out;
  for (const a of data.learned) {
    if (normalizeSearchText(a.term).startsWith(nq)) {
      out.set(a.hexseq, (out.get(a.hexseq) ?? 0) + a.score);
    }
  }
  return out;
}

function cloneData(data: UnimagicData): UnimagicData {
  return {
    version: data.version,
    usage: data.usage.map((u) => ({ ...u })),
    learned: data.learned.map((a) => ({ ...a })),
  };
}

function voteAlias(
  next: UnimagicData,
  term: string,
  hexseq: string,
  type: "learned" | "provisional",
): void {
  const existing = findAlias(next, term, hexseq);
  if (existing) {
    if (type === "learned" && existing.type === "provisional") {
      existing.type = "learned";
    }
    existing.score += SCORE.upVoteIncrement;
    return;
  }
  next.learned.push({
    term,
    hexseq,
    type,
    score: type === "learned" ? SCORE.learnedStart : SCORE.provisionalStart,
  });
}

export function upVote(
  data: UnimagicData,
  query: string,
  hexseq: string,
): UnimagicData {
  const next = cloneData(data);
  const { ultimate, penultimate } = parseForVoting(query);
  if (ultimate) voteAlias(next, ultimate, hexseq, "learned");
  if (penultimate) {
    const learned = next.learned.find(
      (a) => a.term === penultimate && a.hexseq === hexseq && a.type === "learned",
    );
    if (learned) learned.score += SCORE.upVoteIncrement;
    else voteAlias(next, penultimate, hexseq, "provisional");
  }
  return next;
}

/**
 * Explicit "+ teach it a word" affordance: create-or-upvote a `provisional`
 * alias (design.md Tier 2 field 10). It graduates to `learned` on the next
 * pick where this word is the ultimate query word.
 */
export function teach(
  data: UnimagicData,
  term: string,
  hexseq: string,
): UnimagicData {
  const next = cloneData(data);
  const nt = normQuery(term);
  if (nt) voteAlias(next, nt, hexseq, "provisional");
  return next;
}

export function unlearn(
  data: UnimagicData,
  term: string,
  hexseq: string,
): UnimagicData {
  const next = cloneData(data);
  next.learned = next.learned.filter(
    (a) => !(a.term === term && a.hexseq === hexseq),
  );
  return next;
}

export function recordUsage(data: UnimagicData, hexseq: string): UnimagicData {
  const next = cloneData(data);
  const entry = next.usage.find((u) => u.hexseq === hexseq);
  if (entry) entry.count += 1;
  else next.usage.push({ hexseq, count: 1 });
  return next;
}

export function frequentlyUsed(data: UnimagicData, n = 25): string[] {
  return [...data.usage]
    .sort((a: UsageEntry, b: UsageEntry) => b.count - a.count)
    .slice(0, n)
    .map((u) => u.hexseq);
}
