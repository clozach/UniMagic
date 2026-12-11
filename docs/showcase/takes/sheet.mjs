import { mkdirSync, rmSync } from 'node:fs'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { frameAt, run } from './video.mjs'

const sheet = { cellWidth: 302, columns: 6, justAfterFrames: 4 }

export function contactSheet(work, take, touches, look) {
  const folder = join(work, 'sheet')
  rmSync(folder, { recursive: true, force: true })
  mkdirSync(folder, { recursive: true })
  const lastFrame = take.video.frames - 1
  const moments = [
    ...touches.map(touch => ({ label: `${touch.name} (${touch.kind})`, at: touch.up, frame: Math.round(touch.up * look.fps) + sheet.justAfterFrames })),
    ...take.marks.map(mark => ({ label: `mark: ${mark.name}`, at: mark.at, frame: Math.round(mark.at * look.fps) })),
  ].sort((a, b) => a.frame - b.frame)
  const cells = moments.flatMap((moment, index) => {
    const file = join(folder, `${String(index).padStart(3, '0')}.png`)
    const frame = Math.max(0, Math.min(lastFrame, moment.frame))
    frameAt(join(work, 'take.mp4'), frame, look.fps, sheet.cellWidth, file)
    return [`${moment.label} @ ${(frame / look.fps).toFixed(2)} s`, file]
  })
  run('swift', [fileURLToPath(new URL('./sheet.swift', import.meta.url)), join(work, 'sheet.png'), String(sheet.columns), ...cells])
}
