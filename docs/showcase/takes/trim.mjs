#!/usr/bin/env node
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { probe, run } from './video.mjs'

const look = { lead: 0.5, tail: 0.5, quality: 18, effort: 'slow', pixels: 'yuv420p' }
const edges = { first: 'film starts', last: 'film ends' }
const decimals = 3

const [work, out] = process.argv.slice(2)
if (!work || !out) { console.error('usage: node trim.mjs <take folder> <footage folder>'); process.exit(2) }

const take = JSON.parse(readFileSync(join(work, 'take.json'), 'utf8'))
const fps = take.video.fps
const failed = (take.checks ?? []).filter(check => !check.passed)
if (failed.length) throw new Error(`take ${take.id} failed its checks: ${failed.map(check => check.what).join('; ')}`)
const mark = name => {
  const found = take.marks.find(entry => entry.name === name)
  if (!found) throw new Error(`take ${take.id} has no mark named ${name}`)
  return found.at
}
const lastRecorded = (take.video.frames - 1) / fps
for (const name of [edges.first, edges.last]) {
  if (mark(name) > lastRecorded) throw new Error(`take ${take.id}: mark "${name}" at ${mark(name)} s lies after the last recorded frame (${lastRecorded.toFixed(decimals)} s)`)
}
const first = Math.max(0, Math.floor((mark(edges.first) - look.lead) * fps))
const last = Math.min(take.video.frames, Math.ceil((mark(edges.last) + look.tail) * fps))
const start = first / fps
const shift = seconds => (seconds === null || seconds === undefined ? seconds : Number((seconds - start).toFixed(decimals)))

mkdirSync(out, { recursive: true })
const clip = join(out, 'take.mp4')
run('ffmpeg', ['-v', 'error', '-y', '-i', join(work, take.video.file),
  '-vf', `trim=start_frame=${first}:end_frame=${last},setpts=PTS-STARTPTS`, '-an', '-c:v', 'libx264',
  '-preset', look.effort, '-crf', String(look.quality), '-pix_fmt', look.pixels, '-r', String(fps),
  '-movflags', '+faststart', clip])
const shot = probe(clip)
if (shot.frames !== last - first) throw new Error(`the clip holds ${shot.frames} frames, not ${last - first}`)

const { offsetSeconds, setupTouches, ...sync } = take.sync
const footage = {
  ...take,
  video: { ...take.video, file: 'take.mp4', frames: shot.frames, lastWrittenAt: shift(take.video.lastWrittenAt) },
  touches: take.touches.map(touch => ({ ...touch, down: shift(touch.down), up: shift(touch.up), answered: shift(touch.answered) })),
  marks: take.marks.map(entry => ({ ...entry, at: shift(entry.at) })),
  frames: (take.frames ?? []).map(frame => ({ ...frame, at: shift(frame.at) })),
  appearance: (take.appearance ?? []).map(change => ({ ...change, at: shift(change.at) })),
  sync,
  cut: { firstFrame: first, frames: shot.frames },
}
writeFileSync(join(out, 'take.json'), JSON.stringify(footage, null, 2) + '\n')
console.log(`footage ${take.id}: frames ${first} to ${last} of the take, ${shot.frames} frames`)
