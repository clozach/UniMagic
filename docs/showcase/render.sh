#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'TEXT'
Render the UniMagic showcase film from the footage in this folder.

  render.sh film                    builds the tools, renders build/showcase-master.mp4, encodes
                                    showcase.mp4 (the copy kept in the repo), showcase.jpg and
                                    showcase.webp (the loop a README shows), and puts them in
                                    place with census/census-summary.json: the census totals, the
                                    frame count, the render time, the tally of solids and a
                                    checksum of the master. When the film or the loop is over its
                                    size limit, the master changed during the encode, or no summary
                                    carries the master's checksum any more, none of those four
                                    files is replaced; the master is by then the new render
  render.sh publish                 writes showcase.mp4, showcase.jpg and showcase.webp again from
                                    the master that is already there, without rendering. It checks the master
                                    before encoding: it stops when there is none it can read, when
                                    its length is not the storyboard's, and when neither the saved
                                    summary nor one still waiting in the work folder carries its
                                    checksum; a waiting summary that does is saved with the film
  render.sh stage <out> [flags…]    builds the tools and runs the stage with its own flags, for
                                    previews: --stills t,t,…  --samples n, or for a part of the
                                    film: --from s  --to s  --samples n  --quality crf  --effort preset
                                    (with --stills, <out> is a folder; otherwise a .mp4 file)
  render.sh keep                    renders reference stills across the film from the code as it is
  render.sh same                    renders the same stills again and fails if any differs from the
                                    reference: the check for a change meant to leave the picture alone.
                                    Two renders of the same code can differ in a few pixels of one
                                    still, so a failed comparison is rendered and compared once more

The tools and work files are built under $TMPDIR/unimagic-showcase/render, and the master is
written to build/ in this folder. One run goes at a time: a run holds
$TMPDIR/unimagic-showcase/render.lock until it ends, and a run stopped by a signal first stops
the programs it started; when one of them is still going about five seconds later, the lock
stays and the run names that program's process. film, stage, keep and same take the census of
this Mac's fonts fresh, so the number a render counts is this Mac's on that day; publish keeps
the count of the render it publishes. The census reads the app's corpus, unimagic-corpus.json
at the top of the source (two folders up from this one), which `pnpm gen` there makes. The loop
needs `img2webp`, which Homebrew's `webp` installs.
TEXT
}

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source_root="$(cd "$here/../.." && pwd)"
temp="${TMPDIR:-/tmp}"
work="${temp%/}/unimagic-showcase/render"
corpus="$source_root/unimagic-corpus.json"
look="$here/stage/look.json"
board="$here/stage/storyboard.json"
master="$here/build/showcase-master.mp4"
published="$here/showcase.mp4"
poster="$here/showcase.jpg"
loop="$here/showcase.webp"
summary="$here/census/census-summary.json"
fresh_summary="$work/census-summary.json"
fresh_film="$work/published.mp4"
fresh_poster="$work/poster.jpg"
fresh_loop="$work/loop.webp"
loop_frames="$work/loop-frames"
lock="$work.lock"
lock_owner="$lock/pid"
stage_log="$work/stage.log"
published_width=1280
published_bytes=4600000
published_limit=5000000
published_effort="veryslow"
published_tuning="aq-mode=3:no-dct-decimate=1:no-fast-pskip=1"
poster_before_end="2.1"
loop_width=720
loop_rate=15
loop_quality=50
loop_effort=4
loop_repeats=0
loop_key_gap=1
loop_lead=8
loop_limit=6000000
loop_tool="img2webp"
length_slack="0.05"
stop_tries=50
stop_pause="0.1"
poster_quality=3
compare_stills=45
compare_samples=2
same_decibels=65
master_digest=256
master_key="master_sha$master_digest"
inherited=""

note_inherited() {
  local first second part
  first="$(parts "")" || return 1
  second="$(parts "")" || return 1
  inherited=""
  for part in $first; do
    case " $second " in *" $part "*) inherited="$inherited$part " ;; esac
  done
}

hold_work() {
  note_inherited || { echo "could not list this run's processes, and a run that is stopped needs that list to stop the programs it started: check that \`ps\` and \`awk\` run" >&2; exit 2; }
  mkdir -p "$work" || { echo "could not make the work folder $work, for the reason \`mkdir\` gives above: put that right, then run the same command again" >&2; exit 2; }
  if ! mkdir "$lock" 2>/dev/null; then
    local holder
    if [[ -d "$lock" && ! -L "$lock" ]]; then
      holder="$(cat "$lock_owner" 2>/dev/null || true)"
      echo "process ${holder:-unknown} (another render.sh run, or a program that a stopped run left going) is using $work, or a stopped run left $lock behind: wait for it, or remove $lock when no such process is running" >&2
    elif [[ -e "$lock" || -L "$lock" ]]; then
      echo "$lock is there and is not a folder: move it away, then run the same command again" >&2
    else
      echo "could not make $lock: check that ${work%/*} can be written" >&2
    fi
    exit 2
  fi
  if ! echo "$$" > "$lock_owner"; then
    rm -f "$lock_owner" 2>/dev/null || true
    rmdir "$lock" 2>/dev/null || echo "could not remove $lock either: remove it by hand" >&2
    echo "could not write this run's process number into $lock: check that the disk has room and that new folders under ${work%/*} can be written to, then run the same command again" >&2
    exit 2
  fi
  trap release_work EXIT
}

parts() {
  ps -Ao pid=,ppid= | awk -v top="$$" -v kept="$1" 'BEGIN { count = split(kept, held, " "); for (at = 1; at <= count; at++) skip[held[at]] = 1 } { parent[$1] = $2 } END { for (pid in parent) { at = pid; while (at != top && at > 1 && (at in parent) && !(at in skip)) at = parent[at]; if (at == top && pid != top) printf "%s ", pid } }'
}

stop_parts() {
  local tries
  [[ $# -gt 0 ]] || return 0
  kill "$@" 2>/dev/null || return 0
  for (( tries = 0; tries < stop_tries; tries++ )); do
    kill -0 "$@" 2>/dev/null || return 0
    sleep "$stop_pause"
  done
  return 1
}

going() {
  local part
  for part in "$@"; do
    if kill -0 "$part" 2>/dev/null; then printf '%s ' "$part"; fi
  done
}

owns_lock() {
  [[ "$(cat "$lock_owner" 2>/dev/null || true)" == "$$" ]]
}

release_work() {
  local status=$? running left=""
  set +e
  trap "" INT TERM HUP QUIT PIPE ALRM USR1 USR2
  exec 3>&2 2>/dev/null || exec 3>/dev/null 2>/dev/null
  if ! running="$(parts "$inherited")"; then
    echo "could not list the programs this run started, so none was stopped and $lock is left as it is: check that \`ps\` and \`awk\` run, and remove $lock when no program from this run is still going" >&3
    exit "$status"
  fi
  stop_parts $running || left="$(going $running)"
  left="${left% }"
  if ! owns_lock; then
    [[ -z "$left" ]] || echo "this run started programs that are still going (process numbers: $left), and $lock is no longer this run's: end them, for example with \`kill -9 $left\`" >&3
  elif [[ -n "$left" ]]; then
    echo "$left" > "$lock_owner"
    echo "this run started programs that are still going (process numbers: $left), so $lock stays: remove it when none of them is running" >&3
  else
    rm -rf "$loop_frames"
    rm -f "$lock_owner" && rmdir "$lock" || echo "could not remove $lock: remove it by hand" >&3
  fi
  exit "$status"
}

need_corpus() {
  [[ -f "$corpus" ]] || { echo "no corpus at $corpus: run \`pnpm gen\` in $source_root" >&2; exit 2; }
}

need_loop_tool() {
  command -v "$loop_tool" >/dev/null || { echo "\`$loop_tool\` is not installed, and it encodes the loop: install it with \`brew install webp\`, then run the same command again" >&2; exit 2; }
}

make_room() {
  local out="$1"; shift
  local flag
  for flag in "$@"; do
    if [[ "$flag" == "--stills" ]]; then mkdir -p "$out"; return; fi
  done
  mkdir -p "$(dirname "$out")"
}

check_length() {
  local seconds wanted
  seconds="$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$master")" || { echo "ffprobe could not read $master: check that \`ffprobe\` runs, and when it does, run \`render.sh film\` to render the master again" >&2; exit 1; }
  wanted="$(node -p 'const seconds = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8")).seconds; typeof seconds === "number" ? seconds : ""' "$board")" || { echo "the storyboard at $board could not be read: check that it is valid JSON and that \`node\` runs" >&2; exit 1; }
  node -e 'const [got, want, slack] = process.argv.slice(1, 4).map(Number); if (!(Number.isFinite(want) && want > 0)) { console.error(`the storyboard at ${process.argv[4]} gives no length: set its "seconds" to the length of the film in seconds, as a number`); process.exit(1) } if (!(Math.abs(got - want) <= slack)) { console.error(`the master runs ${process.argv[1]} s and the storyboard asks for ${process.argv[2]} s: run \`render.sh film\` to render a master of that length`); process.exit(1) }' \
    "$seconds" "$wanted" "$length_slack" "$board"
}

poster_time() {
  node -e 'const seconds = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8")).seconds; const back = Number(process.argv[2]); if (!(back > 0 && back < seconds)) { console.error(`the poster frame ${back} s before the end lies outside the ${seconds} s film`); process.exit(1) }; console.log((seconds - back).toFixed(3))' \
    "$board" "$poster_before_end"
}

build() {
  need_corpus
  mkdir -p "$work/takes"
  swiftc -O "$here/census/census.swift" -o "$work/census"
  swiftc -O "$here"/stage/Kit/*.swift "$here"/stage/Shots/*.swift "$here/stage/main.swift" -o "$work/stage"
  "$work/census" "$corpus" "$work/takes/census.json"
  find "$work/takes" -maxdepth 1 -type l -delete
  local folder
  for folder in "$here"/footage/*/; do ln -sfn "${folder%/}" "$work/takes/$(basename "$folder")"; done
}

master_mark() {
  local mark
  mark="$(shasum -a "$master_digest" "$master" | cut -d " " -f 1)"
  [[ -n "$mark" ]] || { echo "could not take the checksum of $master: check that it is there and can be read" >&2; exit 2; }
  echo "$mark"
}

macos_version() {
  local version
  version="$(sw_vers -productVersion || true)"
  [[ -n "$version" ]] || { echo "sw_vers gave no macOS version, and the summary names the system whose fonts were counted: check that \`sw_vers -productVersion\` runs" >&2; exit 2; }
  echo "$version"
}

keep_summary() {
  rm -f "$fresh_summary" || { echo "could not remove the summary an earlier run left waiting at $fresh_summary: check that $work can be written, then run the same command again" >&2; exit 1; }
  node -e 'const fs = require("fs"); const [from, to, system, log, key, mark] = process.argv.slice(1); const census = JSON.parse(fs.readFileSync(from, "utf8")); const kinds = Object.fromEntries(["outline", "colour", "blank", "missing"].map(kind => [kind, census.kinds[kind] ?? 0])); const printed = fs.readFileSync(log, "utf8"); const timed = /^frames (\d+) seconds ([\d.]+)$/m.exec(printed); if (!timed) { console.error(`the stage printed no frame count and render time in ${log}`); process.exit(1) }; const solids = /^solids (\{.*\})$/m.exec(printed); if (!solids) { console.error(`the stage printed no tally of solids in ${log}`); process.exit(1) }; fs.writeFileSync(to, JSON.stringify({ corpus: census.build, records: census.records, kinds, fonts: Object.keys(census.fonts).length, macOS: system, render: { frames: Number(timed[1]), seconds: Math.round(Number(timed[2])), [key]: mark }, solids: JSON.parse(solids[1]) }, null, 2) + "\n")' \
    "$work/takes/census.json" "$fresh_summary" "$2" "$stage_log" "$master_key" "$1"
}

summary_mark() {
  [[ -f "$1" ]] || return 0
  node -e 'try { console.log(JSON.parse(require("fs").readFileSync(process.argv[1], "utf8")).render?.[process.argv[2]] ?? "") } catch { }' "$1" "$master_key" || { echo "node could not read $1, so nothing was replaced: check that \`node\` runs, then run the same command again" >&2; return 1; }
}

unsettled() {
  echo "the new summary, film, poster and loop are only partly in place: put right what stopped the move (\`mv\` says what, above), then run \`render.sh publish\` to finish" >&2
  exit 1
}

plain_targets() {
  local target
  for target in "$summary" "$published" "$poster" "$loop" "$fresh_summary"; do
    [[ ! -e "$target" || -f "$target" ]] || { echo "$target is not a file, so nothing was replaced: move it away, then run $1" >&2; exit 1; }
  done
  for target in "$summary" "$fresh_summary"; do
    [[ ! -e "$target" || -r "$target" ]] || { echo "$target cannot be read, so nothing was replaced: make it readable, then run $1" >&2; exit 1; }
  done
}

settle() {
  local now waiting saved
  plain_targets "\`render.sh publish\`"
  now="$(master_mark)"
  [[ "$now" == "$1" ]] || { echo "the master at $master changed while the film was being encoded, so nothing was replaced: run \`render.sh film\`" >&2; exit 1; }
  waiting="$(summary_mark "$fresh_summary")"
  saved="$(summary_mark "$summary")"
  if [[ "$waiting" == "$1" ]]; then
    mv "$fresh_summary" "$summary" || { echo "the summary could not be put in place at $summary, so nothing was replaced: check that folder, then run \`render.sh publish\`" >&2; exit 1; }
  elif [[ "$saved" != "$1" ]]; then
    echo "no summary carries the checksum of the master at $master any more, so nothing was replaced: run \`render.sh film\`" >&2
    exit 1
  fi
  mv "$fresh_film" "$published" || unsettled
  mv "$fresh_poster" "$poster" || unsettled
  mv "$fresh_loop" "$loop" || unsettled
}

still_times() {
  node -e 'const seconds = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8")).seconds; const count = Number(process.argv[2]); console.log(Array.from({ length: count }, (_, index) => (seconds * (index + 0.5) / count).toFixed(2)).join(","))' \
    "$board" "$compare_stills"
}

stills_into() {
  mkdir -p "$1"
  rm -f "$1"/still-*.png
  "$work/stage" "$look" "$board" "$work/takes" "$1" --stills "$(still_times)" --samples "$compare_samples"
}

encode_loop() {
  local shown bytes count place index
  local frames=(-loop "$loop_repeats" -kmax "$loop_key_gap") files
  rm -rf "$loop_frames"
  mkdir -p "$loop_frames"
  ffmpeg -v error -y -i "$master" -vf "fps=$loop_rate,scale=$loop_width:-1:flags=lanczos" "$loop_frames/%05d.png"
  files=("$loop_frames"/*.png)
  count=${#files[@]}
  for (( place = 0; place < count; place++ )); do
    index=$(( (place + loop_lead) % count ))
    shown=$(( (index + 1) * 1000 / loop_rate - index * 1000 / loop_rate ))
    frames+=(-d "$shown" -lossy -q "$loop_quality" -m "$loop_effort" "${files[index]}")
  done
  "$loop_tool" "${frames[@]}" -o "$fresh_loop"
  rm -rf "$loop_frames"
  bytes="$(stat -f %z "$fresh_loop")"
  if (( bytes >= loop_limit )); then
    echo "the loop came out at $bytes bytes; render.sh keeps it under $loop_limit (loop_limit), so nothing was replaced. Lower loop_quality in render.sh, then run \`render.sh publish\`" >&2
    exit 1
  fi
}

encode() {
  local seconds rate poster_at
  poster_at="$(poster_time)"
  seconds="$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$master")"
  rate="$(node -p "Math.floor($published_bytes * 8 / $seconds / 1000)")"
  local pass into
  for pass in 1 2; do
    into=("$fresh_film")
    [[ "$pass" == 2 ]] || into=(-f mp4 /dev/null)
    ffmpeg -v error -y -i "$master" -vf "scale=$published_width:-2:flags=lanczos" -an -c:v libx264 -preset "$published_effort" \
      -x264-params "$published_tuning" -b:v "${rate}k" -pass "$pass" -passlogfile "$work/pass" -pix_fmt yuv420p -movflags +faststart \
      "${into[@]}"
  done
  local bytes
  bytes="$(stat -f %z "$fresh_film")"
  if (( bytes >= published_limit )); then
    echo "the film came out at $bytes bytes; the repo keeps films under $published_limit, so $published is left as it was. Lower published_bytes in render.sh, then run \`render.sh publish\`" >&2
    exit 1
  fi
  ffmpeg -v error -y -ss "$poster_at" -i "$master" -frames:v 1 -vf "scale=$published_width:-2:flags=lanczos" -q:v "$poster_quality" "$fresh_poster"
  encode_loop
}

case "${1:-}" in
  film)
    need_loop_tool
    hold_work
    plain_targets "the same command again"
    system="$(macos_version)"
    build
    mkdir -p "$(dirname "$master")"
    "$work/stage" "$look" "$board" "$work/takes" "$master" | tee "$stage_log"
    check_length
    mark="$(master_mark)"
    keep_summary "$mark" "$system"
    encode
    settle "$mark"
    ls -l "$master" "$published" "$poster" "$loop" "$summary"
    ;;
  publish)
    [[ -f "$master" && -r "$master" ]] || { echo "no readable master at $master: run \`render.sh film\` first" >&2; exit 2; }
    need_loop_tool
    hold_work
    plain_targets "the same command again"
    check_length
    mark="$(master_mark)"
    waiting="$(summary_mark "$fresh_summary")"
    saved="$(summary_mark "$summary")"
    if [[ "$waiting" != "$mark" && "$saved" != "$mark" ]]; then
      echo "neither $summary nor a summary waiting at $fresh_summary carries the checksum of the master at $master, so the film and the summary would come from different renders: run \`render.sh film\`" >&2
      exit 2
    fi
    encode
    settle "$mark"
    ls -l "$master" "$published" "$poster" "$loop" "$summary"
    ;;
  stage)
    [[ $# -ge 2 ]] || { usage; exit 2; }
    hold_work
    build
    make_room "${@:2}"
    "$work/stage" "$look" "$board" "$work/takes" "${@:2}"
    ;;
  keep)
    hold_work
    build
    stills_into "$work/reference"
    ;;
  same)
    [[ -d "$work/reference" ]] || { echo "no reference stills: run \`render.sh keep\` on the code to compare against first" >&2; exit 2; }
    hold_work
    build
    stills_into "$work/candidate"
    if ! node "$here/same-picture.mjs" "$work/reference" "$work/candidate" "$same_decibels"; then
      echo "rendering the stills once more: a changed picture differs both times" >&2
      stills_into "$work/candidate"
      node "$here/same-picture.mjs" "$work/reference" "$work/candidate" "$same_decibels"
    fi
    ;;
  *) usage ;;
esac
