const reference = (touch, sent) => sent + (touch.answersAt === 'up' ? touch.seconds : 0)

function answerFrame(moves, frame, sense) {
  if (frame < sense.stillFrames || frame >= moves.length) return -1
  if (moves.slice(frame - sense.stillFrames, frame).some(share => share > sense.share)) return -1
  const found = moves.slice(frame, frame + sense.answerFrames + 1).findIndex(share => share > sense.share)
  return found < 0 ? -1 : frame + found
}

export function estimateOffset(touches, sent, moves, guess, sense) {
  const fps = sense.fps
  const candidates = touches.map((touch, index) => ({ touch, index, ref: reference(touch, sent[index]) }))
    .filter(entry => entry.touch.answersAt !== 'none')
  const fits = offset => candidates.map(entry => {
    const frame = Math.round((entry.ref + offset) * fps)
    const answer = answerFrame(moves[entry.index], frame, sense)
    return answer < 0 ? null : { ...entry, frame, answer, latency: answer - frame }
  }).filter(Boolean)
  const tried = Array.from({ length: 2 * sense.searchFrames + 1 }, (_, step) => guess + (step - sense.searchFrames) / fps)
  const scored = tried.map(offset => ({ offset, hits: fits(offset) }))
  const best = Math.max(...scored.map(entry => entry.hits.length))
  if (best < Math.min(sense.minimumTouches, candidates.length)) throw new Error(`only ${best} touches answer on screen at any offset`)
  const chosen = scored.filter(entry => entry.hits.length === best).at(-1)
  const earliest = Math.min(...chosen.hits.map(hit => hit.latency))
  const used = chosen.hits.map(hit => ({ name: hit.touch.name, film: hit.touch.film, lateFrames: hit.latency - earliest }))
  return {
    offset: chosen.offset + earliest / fps,
    agreeing: used.filter(touch => touch.lateFrames <= sense.agreeFrames).length,
    used,
    skipped: candidates.filter(entry => !chosen.hits.some(hit => hit.index === entry.index)).map(entry => entry.touch.name),
  }
}

export function firstAnswer(moves, fromFrame, toFrame, sense) {
  const found = moves.slice(Math.max(1, fromFrame), toFrame + 1).findIndex(share => share > sense.share)
  return found < 0 ? null : Math.max(1, fromFrame) + found
}
