import * as fs from "node:fs";
import * as path from "node:path";
import { emptyData, type UnimagicData } from "../../core/schema";
import { migrate } from "../../core/store-schema";

export type SharedData =
  | { kind: "ready"; data: UnimagicData }
  | { kind: "missing"; dir: string }
  | { kind: "unreadable"; file: string; reason: string };

const TEMP_NAME = ".data.json.unimagic";

function readRoot(file: string): Record<string, unknown> {
  if (!fs.existsSync(file)) return {};
  const parsed: unknown = JSON.parse(fs.readFileSync(file, "utf8"));
  if (parsed === null || typeof parsed !== "object" || Array.isArray(parsed)) {
    throw new Error("data.json is not a JSON object");
  }
  return parsed as Record<string, unknown>;
}

export function readShared(file: string): SharedData {
  const dir = path.dirname(file);
  if (!fs.existsSync(dir)) return { kind: "missing", dir };
  try {
    const root = readRoot(file);
    return { kind: "ready", data: fs.existsSync(file) ? migrate(root).data.learning : emptyData() };
  } catch (error) {
    return { kind: "unreadable", file, reason: (error as Error).message };
  }
}

export function mutateShared(file: string, change: (data: UnimagicData) => UnimagicData): SharedData {
  const dir = path.dirname(file);
  if (!fs.existsSync(dir)) return { kind: "missing", dir };
  const lock = file + ".lock";
  try { fs.mkdirSync(lock); } catch (error) { return { kind: "unreadable", file, reason: "Library busy; pick again after the other picker finishes. " + String(error) }; }
  try {
    let root: Record<string, unknown>;
    let migrated: ReturnType<typeof migrate>["data"];
    try {
      root = readRoot(file);
      migrated = migrate(root).data;
    } catch (error) {
      return { kind: "unreadable", file, reason: (error as Error).message };
    }
    const learning = change(migrated.learning);
    const next = { ...root, settings: root.settings ?? migrated.settings, learning };
    const temp = path.join(dir, TEMP_NAME + "-" + Date.now() + "-" + Math.random().toString(36).slice(2));
    fs.writeFileSync(temp, JSON.stringify(next, null, 2), "utf8");
    fs.renameSync(temp, file);
    return { kind: "ready", data: learning };
  } finally { fs.rmdirSync(lock); }
}
