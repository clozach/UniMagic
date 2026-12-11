#!/usr/bin/env node
import { readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { box, changes, encode, frameTimes, probe } from './video.mjs'
import { estimateOffset, firstAnswer } from './sync.mjs'
import { contactSheet } from './sheet.mjs'
import { frameOf, look, need, recordedSpan, rounded, sense, spanCheck, stillTilesCheck } from './checks.mjs'

const [work] = process.argv.slice(2)
if (!work) { console.error('usage: node take.mjs <work folder>'); process.exit(2) }

const runner = JSON.parse(readFileSync(join(work, 'runner.json'), 'utf8'))
const recording = JSON.parse(readFileSync(join(work, 'recording.json'), 'utf8'))
need(runner.finished, 'the runner did not finish its script')
need(Number.isFinite(recording.recordingStarted) && Number.isFinite(recording.recordingStopped),
  'recording.json needs recordingStarted and recordingStopped (host seconds); record the take again with shoot.sh')
need(recording.recordingStopped > recording.recordingStarted, 'recording.json says the recorder stopped before it started')
const [screenWidth, screenHeight] = runner.screen
const raw = probe(join(work, 'raw.mov'))
need(raw.width === screenWidth * look.pixelsPerPoint && raw.height === screenHeight * look.pixelsPerPoint,
  `the recording is ${raw.width}x${raw.height}, not the full screen`)
const times = frameTimes(join(work, 'raw.mov'))
const strayFrames = times.written.length === times.read.length
  ? times.written.filter((at, index) => Math.abs(at - times.read[index]) > sense.frameTimeSlack).length
  : Math.abs(times.written.length - times.read.length)
const lastWritten = times.read.at(-1)
const recorderRan = recording.recordingStopped - recording.recordingStarted
const held = rounded(Math.max(0, recorderRan - lastWritten - 1 / look.fps))
const video = join(work, 'take.mp4')
encode(join(work, 'raw.mov'), video, look, held)
const shot = probe(video)
const size = { width: shot.width, height: shot.height }
const side = sense.boxPoints * look.pixelsPerPoint

const sent = runner.touches.map(touch => touch.called)
const cutShort = runner.touches.filter(touch => touch.returned < touch.called + touch.seconds)
const moves = runner.touches.map(touch => changes(video, box(touch, side, side, look.pixelsPerPoint, size), sense))
const sync = estimateOffset(runner.touches, sent, moves, -recording.recordingStarted, { ...sense, searchFrames: shot.frames })
const atVideo = host => rounded(host + sync.offset)

const touches = runner.touches.map((touch, index) => {
  const down = atVideo(sent[index]), up = rounded(down + touch.seconds)
  const answer = firstAnswer(moves[index], frameOf(down), frameOf(up) + sense.answerFrames, sense)
  return { name: touch.name, kind: touch.kind, x: touch.x, y: touch.y, x2: touch.x2, y2: touch.y2, down, up,
    answered: answer === null ? null : rounded(Math.max(down, answer / look.fps)), film: touch.film }
})
const marks = runner.marks.map(mark => ({ name: mark.name, at: atVideo(mark.at) }))
const filmed = touches.filter(touch => touch.film).map(({ film, ...touch }) => touch)

const take = {
  id: runner.id, device: recording.device, runtime: recording.runtime, app: recording.app,
  screen: { width: screenWidth, height: screenHeight },
  video: { file: 'take.mp4', width: shot.width, height: shot.height, fps: look.fps, frames: shot.frames, lastWrittenAt: rounded(lastWritten) },
  touches: filmed,
  marks,
  tiles: runner.tiles.map(entry => ({ mark: entry.mark, glyphs: entry.glyphs })),
  frames: (runner.frames ?? []).map(({ at, ...frame }) => ({ ...frame, at: atVideo(at) })),
  appearance: runner.appearance.map(change => ({ to: change.to, at: atVideo(change.at) })),
}
const checks = [
  ...runner.checks.map(check => ({ what: check.what, passed: check.passed })),
  { what: `${strayFrames} recorded frames lose their time in the take`, passed: strayFrames === 0 },
  { what: `${cutShort.length} touches were over before their scripted end`, passed: cutShort.length === 0 },
  { what: `${sync.agreeing} touches answer within ${sense.agreeFrames} frames of the earliest answer`, passed: sync.agreeing >= sense.minimumAgreeing },
  spanCheck(take, recordedSpan(shot.frames)),
  ...take.tiles.map(entry => stillTilesCheck(video, take, entry, size)),
]
const record = {
  ...take,
  checks,
  sync: { offsetSeconds: rounded(sync.offset), agreeing: sync.agreeing, used: sync.used, skipped: sync.skipped,
    setupTouches: touches.filter(touch => !touch.film).map(({ film, ...touch }) => touch) },
}
writeFileSync(join(work, 'take.json'), JSON.stringify(record, null, 2) + '\n')
contactSheet(work, record, filmed, look)
const failed = checks.filter(check => !check.passed)
if (failed.length) { console.error(`take failed: ${failed.map(check => check.what).join('; ')}`); process.exit(1) }
console.log(`take ${record.id}: ${record.video.frames} frames (the last ${held} s hold the last written picture), ${sync.agreeing} touches agree on the timing, ${checks.length} checks passed`)
