import { box, changes } from './video.mjs'

export const look = { fps: 60, quality: 12, effort: 'slow', pixels: 'yuv420p', pixelsPerPoint: 3 }
export const sense = {
  fps: look.fps, boxPoints: 64, level: 12, share: 0.01, stillFrames: 3, answerFrames: 12,
  minimumTouches: 3, agreeFrames: 2, minimumAgreeing: 3, stillAroundMarkFrames: 12, frameTimeSlack: 0.5 / look.fps,
}
export const decimals = 3

export const rounded = seconds => Number(seconds.toFixed(decimals))
export const frameOf = seconds => Math.round(seconds * look.fps)

export function need(holds, message) {
  if (!holds) throw new Error(message)
}

export const recordedSpan = frames => ({ first: 0, last: rounded((frames - 1) / look.fps) })

const moments = take => [
  ...take.marks.map(mark => ({ what: `mark "${mark.name}"`, at: mark.at })),
  ...(take.frames ?? []).map(frame => ({ what: `frame "${frame.name}"`, at: frame.at })),
  ...(take.appearance ?? []).map(change => ({ what: `appearance ${change.to}`, at: change.at })),
  ...take.touches.flatMap(touch => [
    { what: `touch "${touch.name}" down`, at: touch.down },
    { what: `touch "${touch.name}" up`, at: touch.up },
  ]),
]

export function spanCheck(take, span) {
  const outside = moments(take).filter(moment => moment.at < span.first || moment.at > span.last)
  const listed = outside.map(moment => `${moment.what} at ${moment.at} s`).join(', ')
  return {
    what: outside.length
      ? `${outside.length} marks, frames and touches lie outside the recorded frames (${span.first} to ${span.last} s): ${listed}`
      : `every mark, frame and touch lies inside the recorded frames (${span.first} to ${span.last} s)`,
    passed: outside.length === 0,
  }
}

const tileArea = (glyphs, size) => {
  const left = Math.min(...glyphs.map(g => g.x)), top = Math.min(...glyphs.map(g => g.y))
  const right = Math.max(...glyphs.map(g => g.x + g.width)), bottom = Math.max(...glyphs.map(g => g.y + g.height))
  return box({ x: (left + right) / 2, y: (top + bottom) / 2 }, Math.round((right - left) * look.pixelsPerPoint),
    Math.round((bottom - top) * look.pixelsPerPoint), look.pixelsPerPoint, size)
}

export function stillTilesCheck(video, take, entry, size) {
  const mark = take.marks.find(found => found.name === entry.mark)
  if (!mark) return { what: `tiles read at "${entry.mark}" have no mark of that name`, passed: false }
  const reach = sense.stillAroundMarkFrames, wanted = 2 * reach + 1
  const at = frameOf(mark.at)
  const window = { from: at - reach - 1, to: at + reach + 1 }
  const inside = window.from >= 0 && window.to <= take.video.frames
  const around = inside ? changes(video, tileArea(entry.glyphs, size), sense, window).slice(1) : []
  const moving = around.filter(share => share > sense.share).length
  if (around.length < wanted) {
    return { what: `tiles read at "${entry.mark}" (${mark.at} s): the video holds ${around.length} of the ${wanted} frames around the mark`, passed: false }
  }
  return { what: `tiles hold still around "${entry.mark}" (${moving} of ${wanted} frames change)`, passed: moving === 0 }
}
