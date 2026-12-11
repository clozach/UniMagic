import { execFileSync } from 'node:child_process'

export const run = (command, args) => execFileSync(command, args, { maxBuffer: 1 << 30, stdio: ['ignore', 'pipe', 'pipe'] })

export function probe(file) {
  const json = JSON.parse(run('ffprobe', ['-v', 'error', '-select_streams', 'v:0', '-count_packets',
    '-show_entries', 'stream=width,height,nb_read_packets,r_frame_rate', '-of', 'json', file]))
  const stream = json.streams[0]
  return { width: stream.width, height: stream.height, frames: Number(stream.nb_read_packets), rate: stream.r_frame_rate }
}

const presentationTimesOnly = ['-fflags', '+igndts']

const entries = (file, wanted, flags = []) => JSON.parse(run('ffprobe', ['-v', 'error', ...flags, '-select_streams', 'v:0',
  '-show_entries', wanted, '-of', 'json', file]))
const ascending = values => values.map(Number).sort((first, second) => first - second)

export function frameTimes(raw) {
  return {
    written: ascending(entries(raw, 'packet=pts_time').packets.map(packet => packet.pts_time)),
    read: ascending(entries(raw, 'frame=best_effort_timestamp_time', presentationTimesOnly).frames.map(frame => frame.best_effort_timestamp_time)),
  }
}

const holdLast = seconds => (seconds > 0 ? `,tpad=stop_mode=clone:stop_duration=${seconds.toFixed(3)}` : '')

export function encode(raw, out, look, heldSeconds = 0) {
  run('ffmpeg', ['-v', 'error', '-y', ...presentationTimesOnly, '-i', raw, '-vf', `fps=${look.fps}:start_time=0${holdLast(heldSeconds)}`, '-an', '-c:v', 'libx264',
    '-preset', look.effort, '-crf', String(look.quality), '-pix_fmt', look.pixels, '-r', String(look.fps),
    '-movflags', '+faststart', out])
}

export function box(centre, sideLeft, sideTop, scale, size) {
  const clamp = (value, limit) => Math.max(0, Math.min(limit, value))
  const left = clamp(Math.round(centre.x * scale - sideLeft / 2), size.width - sideLeft)
  const top = clamp(Math.round(centre.y * scale - sideTop / 2), size.height - sideTop)
  return { left, top, width: Math.min(sideLeft, size.width), height: Math.min(sideTop, size.height) }
}

export function changes(file, area, sense, frames = null) {
  const span = frames ? `trim=start_frame=${frames.from}:end_frame=${frames.to},` : ''
  const crop = `${span}crop=${area.width}:${area.height}:${area.left}:${area.top},format=gray`
  const bytes = run('ffmpeg', ['-v', 'error', '-i', file, '-vf', crop, '-f', 'rawvideo', '-'])
  const size = area.width * area.height
  return Array.from({ length: Math.floor(bytes.length / size) }, (_, index) => {
    if (index === 0) return 0
    let changed = 0
    for (let offset = index * size; offset < (index + 1) * size; offset += 1) {
      if (Math.abs(bytes[offset] - bytes[offset - size]) > sense.level) changed += 1
    }
    return changed / size
  })
}

export function frameAt(file, frame, fps, width, out) {
  run('ffmpeg', ['-v', 'error', '-y', '-i', file, '-vf', `select=eq(n\\,${frame}),scale=${width}:-2:flags=lanczos`,
    '-frames:v', '1', '-fps_mode', 'passthrough', out])
}
