import { readdirSync } from 'node:fs'
import { join } from 'node:path'
import { spawnSync } from 'node:child_process'

const [reference, candidate, floorText] = process.argv.slice(2)
const floor = Number(floorText)
if (!reference || !candidate || !(floor > 0)) {
  console.error('usage: same-picture.mjs <reference stills folder> <candidate stills folder> <lowest PSNR in dB that still counts as the same picture>')
  process.exit(2)
}

const stills = folder => readdirSync(folder).filter(name => /^still-.*\.png$/.test(name)).sort()
const kept = stills(reference)
const fresh = stills(candidate)
const missing = fresh.filter(name => !kept.includes(name))
const extra = kept.filter(name => !fresh.includes(name))
if (!fresh.length || missing.length || extra.length) {
  console.error(`the two folders do not hold the same stills (candidate ${fresh.length}, reference ${kept.length}): keep a new reference with \`render.sh keep\` on the old code`)
  process.exit(2)
}

const decibels = name => {
  const run = spawnSync('ffmpeg', ['-hide_banner', '-i', join(reference, name), '-i', join(candidate, name), '-lavfi', 'psnr', '-f', 'null', '-'], { encoding: 'utf8' })
  const found = /average:(inf|[0-9.]+)/.exec(run.stderr ?? '')
  if (run.status !== 0 || !found) {
    console.error(`ffmpeg could not compare ${name}:\n${run.stderr}`)
    process.exit(2)
  }
  return found[1] === 'inf' ? Infinity : Number(found[1])
}

const rows = fresh.map(name => ({ name, db: decibels(name) }))
const below = rows.filter(row => row.db < floor)
const worst = rows.reduce((low, row) => (row.db < low.db ? row : low))
console.log(`${rows.length} stills compared; the closest to the floor is ${worst.name} at ${worst.db.toFixed(1)} dB (floor ${floor} dB)`)
if (below.length) {
  below.forEach(row => console.error(`changed: ${row.name} at ${row.db.toFixed(1)} dB`))
  process.exit(1)
}
console.log('same picture')
