import { spawn } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { createInterface } from 'node:readline';
import { setTimeout as delay } from 'node:timers/promises';

const pace = {
  pollMs: 100, betweenRoundsMs: 500, sameRounds: 3, firstStillMs: 60000, laterStillMs: 12000,
  stateMs: 25000, tileStepMs: 2500, exitMs: 3000,
};
const millisecondsPerSecond = 1000, decimals = 3;
const grid = { columns: 8, rows: 4, x: 8, y: 86, pitch: 92.5, tile: 86, pixelsPerPoint: 2 };
const [app, out, typed = 'hiero', appearance = 'light'] = process.argv.slice(2);
if (!app || !out) throw Error('usage: node mac-stills.mjs <UniMagic.app> <out folder> [query] [light|dark]');
const folder = resolve(out);
mkdirSync(folder, { recursive: true });

const home = mkdtempSync(join(tmpdir(), 'unimagic-showcase-mac-'));
const helper = spawn(join(resolve(app), 'Contents/Helpers/PickerHost.app/Contents/MacOS/PickerHost'), [], {
  env: { ...process.env, CFFIXED_USER_HOME: home, HOME: home, TINYCAST_PALETTE_NONKEY: '1', UNIMAGIC_FIXTURE: '1', UNIMAGIC_FIXTURE_HOME: home, UNIMAGIC_APPEARANCE: appearance },
  stdio: ['pipe', 'pipe', 'inherit'],
});
let ready = false, report, failure, captured = false, invokedAt = 0;
const exited = new Promise(done => helper.once('exit', done));
helper.once('error', error => { failure = error; });
createInterface({ input: helper.stdout }).on('line', line => {
  if (line === 'ready') ready = true;
  if (line === 'captured') captured = true;
  if (line.startsWith('{')) report = JSON.parse(line);
  if (line.startsWith('error ')) failure = Error(line);
});
const send = line => helper.stdin.write(line + '\n');

async function until(name, met, limit = pace.stateMs) {
  const deadline = Date.now() + limit;
  while (Date.now() < deadline) {
    if (failure) throw failure;
    if (helper.exitCode !== null || helper.signalCode) throw Error('the picker exited during ' + name);
    if (met()) return true;
    await delay(pace.pollMs);
  }
  return false;
}

async function state(name, matches, limit = pace.stateMs) {
  report = undefined;
  const found = await until(name, () => {
    if (report?.error) throw Error(report.error);
    if (report && matches(report)) return true;
    send('state');
    return false;
  }, limit);
  const matched = report;
  report = undefined;
  if (!found) return null;
  return matched;
}

async function capture(file) {
  const path = join(folder, file);
  rmSync(path, { force: true });
  captured = false;
  send('capture ' + path);
  if (!await until('capture ' + file, () => captured && existsSync(path))) throw Error('no capture for ' + file);
  return createHash('sha256').update(readFileSync(path)).digest('hex');
}

const sinceInvoked = () => Number(((performance.now() - invokedAt) / millisecondsPerSecond).toFixed(decimals));
const reading = seen => JSON.stringify({ query: seen.query, count: seen.count, selected: seen.selected, items: seen.items, actions: seen.actions });

async function round(name, file, matches) {
  const picture = await capture(file);
  const capturedAt = sinceInvoked();
  const seen = await state(name + ' after its capture', matches);
  if (!seen) throw Error(name + ' no longer matches after its capture');
  return { picture, report: reading(seen), seen, capturedAt };
}

async function still(name, query, matches, limit) {
  if (!await state(name, matches)) throw Error(name + ' never showed');
  const file = name + '.png', deadline = Date.now() + limit;
  let last = await round(name, file, matches), same = 1;
  while (same < pace.sameRounds && Date.now() < deadline) {
    await delay(pace.betweenRoundsMs);
    const next = await round(name, file, matches);
    same = next.picture === last.picture && next.report === last.report ? same + 1 : 1;
    last = next;
  }
  if (same < pace.sameRounds) {
    rmSync(join(folder, file), { force: true });
    throw Error(`${name}: the picker was still changing after ${limit / millisecondsPerSecond} s, so no picture was saved`);
  }
  const { seen, capturedAt } = last;
  return { name, file, query, capturedAt, count: seen.count, selected: seen.selected, items: seen.items, actions: seen.actions };
}

const codeOf = actions => (actions ?? []).map(title => /^Copy Code Point (U\+[0-9A-F +U]+)$/.exec(title)?.[1]).find(Boolean) ?? null;
const nameOf = actions => (actions ?? []).map(title => /^Paste (.+)$/.exec(title)?.[1]).find(Boolean) ?? null;

async function selectedTile(index) {
  const seen = await state('tile ' + index, r => r.selected === index && r.actions?.length > 0, pace.tileStepMs);
  return seen ? { index, code: codeOf(seen.actions), name: nameOf(seen.actions) } : null;
}

async function walk(count) {
  const tiles = [await selectedTile(0)].filter(Boolean);
  send('key right');
  const steps = await selectedTile(1) ? 'right' : null;
  if (steps) {
    tiles.push(await selectedTile(1));
    for (let index = 2; index < count; index += 1) {
      send('key right');
      const tile = await selectedTile(index);
      if (!tile) break;
      tiles.push(tile);
    }
    return { by: 'right', tiles };
  }
  for (let index = grid.columns; index < count; index += grid.columns) {
    send('key down');
    const tile = await selectedTile(index);
    if (!tile) break;
    tiles.push(tile);
  }
  return { by: 'down', tiles };
}

try {
  if (!await until('picker start', () => ready)) throw Error('the picker never started');
  const invokedOn = new Date().toISOString();
  invokedAt = performance.now();
  send('invoke');
  const stills = [await still('summon', '', r => r.visible && r.count > 8, pace.firstStillMs)];
  for (let length = 1; length <= typed.length; length += 1) {
    const query = typed.slice(0, length);
    send('query ' + query);
    stills.push(await still('typed-' + query, query, r => r.query === query && r.count !== undefined, pace.laterStillMs));
  }
  const walked = await walk(grid.columns * grid.rows);
  writeFileSync(join(folder, 'take.json'), JSON.stringify({ id: 'mac', appearance, invokedOn, pace, grid, stills, tiles: { still: 'typed-' + typed, ...walked } }, null, 2) + '\n');
  console.log(stills.map(s => `${s.name}: ${s.count} results, captured ${s.capturedAt} s after the picker was summoned`).join('\n'));
  console.log(`tiles read by ${walked.by}: ${walked.tiles.length}`);
} finally {
  helper.stdin.end();
  const timer = setTimeout(() => helper.kill(), pace.exitMs);
  await exited;
  clearTimeout(timer);
  rmSync(home, { recursive: true, force: true });
}
