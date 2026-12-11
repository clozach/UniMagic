#!/usr/bin/env node
import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { probe } from './video.mjs'
import { need, recordedSpan, spanCheck, stillTilesCheck } from './checks.mjs'

const [folder] = process.argv.slice(2)
if (!folder) { console.error('usage: node recheck.mjs <take or footage folder>'); process.exit(2) }

const take = JSON.parse(readFileSync(join(folder, 'take.json'), 'utf8'))
const video = join(folder, take.video.file)
const shot = probe(video)
need(shot.frames === take.video.frames, `${video} holds ${shot.frames} frames, but take.json says ${take.video.frames}`)
const size = { width: shot.width, height: shot.height }

const early = take.touches.filter(touch => touch.answered !== null && touch.answered < touch.down)
const checks = [
  spanCheck(take, recordedSpan(shot.frames)),
  ...take.tiles.map(entry => stillTilesCheck(video, take, entry, size)),
  {
    what: early.length
      ? `${early.length} touches answer before they go down: ${early.map(touch => `"${touch.name}" ${touch.answered} < ${touch.down}`).join(', ')}`
      : 'no touch answers before it goes down',
    passed: early.length === 0,
  },
]
console.log(`${take.id} (${folder}): ${shot.frames} frames`)
checks.forEach(check => console.log(`  ${check.passed ? 'ok    ' : 'FAILED'} ${check.what}`))
console.log(`  not answered on screen, timed from the log alone: ${(take.sync.skipped ?? []).join(', ') || 'none'}`)
process.exit(checks.every(check => check.passed) ? 0 : 1)
