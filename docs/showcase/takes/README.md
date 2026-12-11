# Showcase takes

The recorder behind the showcase film's screens. It makes two kinds of footage:

| Footage | Made by | What it is |
|---|---|---|
| iPhone takes (`alchemy`, `huh`, `knight`) | `shoot.sh`, then `trim.mjs` | A screen recording of the real UniMagic iPhone app in a temporary simulator, driven by real XCUITest touches, with a timed record of every touch, mark and tile. |
| Mac pictures (`mac`) | `mac-stills.mjs` | Six pictures of the real UniMagic Mac picker, one per step of typing *hiero*, with a record of what the picker reported for each. No video and no key timing. |

The commands on this page run from the top of the UniMagic source, the folder that holds `package.json`.

## iPhone takes

### Build the app a take needs

`shoot.sh` installs a simulator build of `Unimagic.app`. It uses `SHOWCASE_APP` when set; otherwise the build at:

```text
$TMPDIR/unimagic-reel/build/DerivedData/Build/Products/Debug-iphonesimulator/Unimagic.app
```

This makes that build:

```bash
UNIMAGIC_BUILD_ROOT="$TMPDIR/unimagic-reel/build" bash ios/build.sh simulator
```

The build takes its version from `VERSION` at the top of the source. The take scripts fit UniMagic 1.0.18's screens, so a build of another version can fail a take's checks. The `alchemy` script waits for a list that UniMagic 1.0.4 does not have (`category-header-list`), so a take of 1.0.4 would stop there. No iPhone take has been tried against any version but 1.0.18. `shoot.sh` stops with these instructions when the build is missing. Each take records the version it ran in `take.json` (`app`); the saved takes ran UniMagic 1.0.18 (1).

### Record a take

```bash
docs/showcase/takes/shoot.sh alchemy
node docs/showcase/takes/trim.mjs "$TMPDIR/unimagic-showcase/alchemy" docs/showcase/footage/alchemy
```

`shoot.sh` writes into `$TMPDIR/unimagic-showcase/<take>/`. Runs for different takes can go at the same time: each has its own simulator, work folder and runner build.

| File | What it holds |
|---|---|
| `take.mp4` | The full screen: 1206 × 2622, constant 60 fps, H.264 CRF 12. |
| `take.json` | The record the film reads: touches, marks, tiles, control frames, checks, timing. |
| `sheet.png` | A labelled frame just after each film touch and at each mark. |
| `raw.mov`, `runner.json`, `recording.json` | The simulator's recording, the runner's log in host time, and the recorder's start and stop times. |

`trim.mjs` keeps the filmed stretch (0.5 s before `film starts` to 0.5 s after `film ends`) and shifts every time to the clip. It refuses a take that failed a check, or whose `film starts` or `film ends` lies after the last recorded frame.

| Needs | |
|---|---|
| Xcode | with the iOS 27 simulator runtime |
| Tools | `xcodegen`, `ffmpeg`, `ffprobe`, Node 22 |
| App | the simulator build above |

### What a run does

1. Builds the runner (`runner/`, an XcodeGen UI-test bundle) into the work folder.
2. Creates `UniMagic showcase <take> <pid> (temporary)` (iPhone 17 Pro), adds the UniMagic keyboard, sets light appearance, 9:41 and a full battery, installs the app. The simulator is deleted on exit, also on failure.
3. Waits for the new simulator to go quiet: its processes under 60 % of one core for five polls 2 s apart, or five minutes at most. A busy simulator draws the app in fits and starts.
4. Starts `simctl io recordVideo`, runs the script's `setup` steps, then its `film` steps, notes the host time and stops the recording.
5. `take.mjs` encodes `take.mp4`, ties touch times to video time, checks the take and writes `take.json` and `sheet.png`. The run exits non-zero if any check fails.

### Writing a take script

`scripts/<take>.json`:

```json
{
  "id": "knight",
  "pace": { "tap": 0.08, "poll": 0.05, "timeout": 10 },
  "apps": { "unimagic": "com.clozach.unimagic", "messages": "com.apple.MobileSMS" },
  "offsets": { "search rail": { "x": 22, "fromBottom": 313 }, "result 4": { "x": 251.95, "fromBottom": 319 } },
  "unimagicKeys": { "rows": ["qwertyuiop", "asdfghjkl", "zxcvbnm"], "keysFromLeft": 49, "keysSideSpace": 53, "firstRowFromBottom": 218, "rowPitch": 40, "gridFirst": true },
  "setup": [ ...steps not meant for the film... ],
  "film": [ ...steps... ]
}
```

`setup` puts the app in its starting state. It may also use a control once before filming: the `knight` take switches to the UniMagic keyboard and back, so the film does not show the keyboard's first load. Set-up touches also serve the timing check below.

`pace.tap` is how long a tap holds the screen, `poll` how often waits look again, `timeout` the default wait, all in seconds. `offsets` are named screen points (from the left, from the bottom) for controls the accessibility tree does not show. `unimagicKeys` is only needed when the UniMagic keyboard's letter keys are missing from the tree. With `"gridFirst": true` the take presses the grid's points without looking the keys up: on a busy Mac each lookup costs a fraction of a second, which shows on film as a pause before the first letter.

A wait on a large list is slow. `waitFor` on the hat's category list returns about 1.3 s after the list is on screen (it appears within 0.15 s of the tap), and the script taps the search field after that. In the `alchemy` take just under 2 s pass between the tap on the hat (2.71 s) and the tap on the search field (4.66 s), and the list is open for most of that time. The film's clip starts inside that hold, at 3.89 s of the take. The first phone shows the clip's first frame, the open list, from the film's first frames. It then plays the end of the hold for 0.35 s, until the tap on the search field at 1.75 s of the film: the open list is on screen for about 1.6 s.

A **target** is one of:

- `{ "id": "glyph-search" }` or `{ "label": "Continue" }` (an empty text field also matches its placeholder, e.g. `"Word or phrase"`), with optional `"type"`, `"app"` (an alias from `apps`; default the last launched app) and `"or"` (an offset name used when the element is not found). The touch goes to the centre of the element's frame. `type` is one of `button`, `textField`, `staticText`, `table`, `cell`, `key`, `image`, `other`, `scrollView`, `collectionView`, `any`; any other word stops the runner before the first step.
- `{ "key": "a" }`: a system keyboard key by its label (`"search"` is the return key in a search field).
- `{ "offset": "search rail" }` or `{ "x": 120, "y": 300 }`.

**Steps** (`"do"` names the kind):

| Step | Fields | Example |
|---|---|---|
| launch | `app`, optional `terminate` | `{ "do": "launch", "app": "unimagic" }` |
| terminate | `app` | `{ "do": "terminate", "app": "unimagic" }` |
| messages | `conversation` | `{ "do": "messages", "conversation": "+1 (888) 555-1212" }` opens Messages and its stock conversation, taps the field if no keyboard shows |
| tap | `name`, `target`, optional `seconds`, `optional` (seconds to wait; skip if absent), `answersAt` | `{ "do": "tap", "name": "tile", "target": { "x": 168.5, "y": 244 }, "answersAt": "up" }` |
| hold | `name`, `target`, `seconds` | `{ "do": "hold", "name": "hold", "target": { "id": "glyph-203D", "type": "button" }, "seconds": 0.8 }` |
| drag, flick | `name`, `target`, `to` (a target or `{ "dx", "dy" }`), `hold`, `velocity` (points a second, required), optional `thenHold` | `{ "do": "flick", "name": "scroll", "target": { "x": 200, "y": 700 }, "to": { "dx": 0, "dy": -500 }, "hold": 0.02, "velocity": 2500 }` |
| type | `text`, `gap` | `{ "do": "type", "text": "alch", "gap": 0.12 }` one system-keyboard key press per letter; a space presses the space bar. `gap` is the least time from one key to the next; sending a key takes about 0.3 s, so a smaller gap changes nothing |
| typeUnimagic | `text`, `gap` | `{ "do": "typeUnimagic", "text": "knight", "gap": 0.16 }` the UniMagic keyboard's own Search keys |
| searchKey | `name` | `{ "do": "searchKey", "name": "search key" }` |
| wait | `seconds` | `{ "do": "wait", "seconds": 1 }` |
| waitFor | `target`, optional `timeout`, `gone` | `{ "do": "waitFor", "target": { "key": "a" }, "gone": true }` |
| settle | `target`, `still`, optional `timeout` | `{ "do": "settle", "target": { "id": "glyph-results", "type": "table" }, "still": 0.4 }` waits until the glyph tiles' frames stop changing |
| appearance | `to` (`light` or `dark`; any other word stops the runner), `wait` | `{ "do": "appearance", "to": "dark", "wait": 1.2 }` |
| mark | `name` | `{ "do": "mark", "name": "grid read" }` |
| tiles | `mark`, `within`, optional `above` | `{ "do": "tiles", "mark": "grid read", "within": { "id": "glyph-results" }, "above": 740 }` reads the visible `glyph-*` tiles and their frames; `above` (points from the top) leaves out tiles less than half above that line, such as those under the hat's stage |
| frame | `name`, `target` | `{ "do": "frame", "name": "hat", "target": { "id": "browse-category", "type": "button" } }` records where a control sits (points) so the film can aim at it |
| check | `what`, `target`, one or more of `exists`, `label`, `value`, optional `timeout` | `{ "do": "check", "what": "status reads Copied 🜂", "target": { "id": "glyph-status" }, "label": "Copied 🜂" }` |

`answersAt` says when the screen answers a touch: `down` (default; keys, most buttons), `up` (controls that act on release, such as glyph tiles), or `none` (leave it out of the timing).

Inside the runner a press is one of three gestures: a tap or a hold (a place and how long), or a drag (start, end, velocity, the hold before moving and after). In `runner.json` and `take.json` a touch carries `kind` (`tap`, `hold` or `drag`); only a drag carries `x2` and `y2`, its end point. Drags run on film: the `huh` take's `scroll` is a flick.

Read tiles before the film's last touch. The simulator writes no frame while the screen stands still, so a read after the last change falls in the held stretch at the end of the recording (see below). There the stillness check compares repeated copies of one picture: it passes, and proves only that no new picture came.

### How touch times are tied to the video

Touches are sent through XCTest's own event synthesizer (`XCSynthesizedEventRecord`, declared in `runner/EventRecord.h`), one record per touch, and one per key of a typed word. The runner logs the host time each record starts. A record that holds several touches is not used: the synthesizer plays them back to back and drops the gaps between them (ten keys scripted 0.25 s apart arrived within 1.05 s), so every key after the first was logged later than it happened.

`take.mjs` first converts the recording to a constant 60 fps, with each frame kept at the time the recorder wrote for it (`-fflags +igndts`). Left to itself, ffmpeg switches to decode times once a recording holds two frames with the same time, and then drops the frames that follow; one take lost its last 3.7 s that way.

The simulator writes a frame only when the screen changes: the saved takes hold gaps of up to 7.6 s with no frame. The constant-rate conversion repeats the last picture across each gap, and after the last written frame it repeats that picture until the host time `shoot.sh` noted just before stopping the recorder (`recordingStopped` in `recording.json`). `take.json` gives the time of the last written frame as `video.lastWrittenAt`; every frame after it is that same picture, repeated. The three saved takes were recorded before this field existed and do not have it.

It then watches a 64-point box around every touch in `take.mp4` and searches for the one offset between host time and video time at which the most touches show a change within 12 frames of their moment, with the box still for 3 frames before. A screen answers a touch at its moment or after it, so the offset then moves to the earliest answer: `down` is the touch, and every slower answer follows it.

| Field in `take.json` | Meaning |
|---|---|
| `sync.offsetSeconds` | Host time plus this is video time. |
| `sync.agreeing` | Touches whose answer comes within 2 frames of the earliest answer. At least 3, or the take fails. |
| `sync.used` | Each touch that answered at the chosen offset, with how many frames its answer came after the earliest. |
| `sync.skipped` | Touches that showed no change in their box within 12 frames at the chosen offset (or were not still for 3 frames before). Their `down` and `up` come from the log and the offset alone; nothing in the video confirms them. |
| `touches[].answered` | The first frame, from the touch's own frame to 12 frames after `up`, whose box changes; `null` when none does. Measured in whole frames, so the frame holding the touch can start up to half a frame before `down`: `take.mjs` clamps `answered` to `down`, on purpose. Records written before this clamp hold `answered` up to 0.008 s before `down`. |

### What the cue log proves, and what it does not

The film draws a disc and ring for every film touch, at the logged place and at `down`.

- It proves the runner sent that touch, at that point on the screen, for that long, and places it in video time by the one offset the touches in `sync.used` agree on.
- It proves the app answered the touch with a visible change near that place only for touches in `sync.used` and with a non-null `answered`.
- It does not prove a touch in `sync.skipped` caused anything on screen. The saved takes skip `word field`, two `key h` presses and `teach` (`huh`) and the keys `k`, `n`, `i`, `t` (`knight`): the keys change only a small part of the screen, often outside the 64-point box.
- It does not prove what the screen showed after `video.lastWrittenAt`: only that the simulator delivered no new picture until the recorder stopped.

### Checks a take must pass

| Check | Fails when |
|---|---|
| The script's own `check` steps | A label, value or element is not as scripted. |
| Recorded frames keep their time | A frame's written time differs from its read time by more than half a frame. |
| Touches last as scripted | The synthesizer returns before a touch's scripted length. |
| Timing agrees | Fewer than 3 touches answer within 2 frames of the earliest answer. |
| Everything lies inside the recording | A mark, frame record, appearance change, or film touch's `down` or `up` lies outside the recorded frames (0 to the last frame of `take.mp4`). |
| Tiles hold still around their mark | The tile area changes in any of the 25 frames centred on the mark (12 each side), or the video holds fewer than those 25 frames there, or the mark does not exist. |

### Check a saved take again

```bash
node docs/showcase/takes/recheck.mjs docs/showcase/footage/alchemy
```

`recheck.mjs` reads a work or footage folder's `take.json` and `take.mp4` and runs the frame-span and tile checks, and lists touches that answer before `down`. It changes nothing. Results for the saved takes on 9 December 2026, against both the trimmed footage and the full work-folder recordings:

| Take | Inside the recording | Tiles still | `answered` before `down` | Skipped by the sync |
|---|---|---|---|---|
| `alchemy` | **fails**: `grid read` (11.196 s) and `film ends` (12.588 s) lie after the last frame (10.917 s) | **fails**: 0 of 25 frames around `grid read` | 1 (`hat`) | none |
| `huh` | **fails**: `huh grid` (16.927 s) and `film ends` (18.3 s) lie after the last frame (16.483 s) | `interrobang grid` passes; `huh grid` **fails**: 0 of 25 frames | 4 (`return key`, `clear`, `key u`, `key h`) | `word field`, `key h`, `teach`, `key h` |
| `knight` | passes | no tiles read | none | `key k`, `key n`, `key i`, `key t` |

The two failures share one cause: each script reads its tiles after the film's last touch, when the screen had stopped changing, and the recording's last written frame comes before that read. The saved footage stays as it is. The film's `alchemy` and `huh` tile positions come from reads the video does not contain; nothing in the video shows the tiles moved after the last frame, and nothing shows they held still. Takes recorded from now on carry `recordingStopped`, so the recorded span reaches the recorder's stop, and `take.mjs` refuses a take without it.

## Mac pictures

```bash
node docs/showcase/takes/mac-stills.mjs macos/build/UniMagic.app docs/showcase/footage/mac hiero light
```

The app is the Mac build that `node macos/build.mjs` makes at the top of the source. The script starts the app's own picker helper (`Contents/Helpers/PickerHost.app`) with a throwaway home folder and fixture data, so it reads and writes nothing of the Mac's own UniMagic settings. The picker panel shows on screen while the script runs.

1. It summons the picker and saves `summon.png`.
2. For each prefix of the query (`h`, `hi`, `hie`, `hier`, `hiero`) it sets the search text with a fixture command and saves `typed-<prefix>.png`. The letters are set, not typed.
3. After the last picture it sends arrow keys to the picker to select each result tile in turn and read its code point and name from the tile's menu.

A picture is saved only once the picker has stopped changing: the script captures the panel, then asks the picker for its state, and repeats until three rounds in a row give the same picture and the same state. The record keeps the state read after the last capture, so its `items` belong to the picture's own query. When the picker is still changing at the limit, the script deletes that picture and stops.

| Wait (`pace` in the script) | Value |
|---|---|
| `pollMs`: between state requests | 100 ms |
| `betweenRoundsMs`: between capture rounds | 500 ms |
| `sameRounds`: identical rounds needed | 3 |
| `firstStillMs`: limit for `summon` to settle | 60 s |
| `laterStillMs`: limit for each later picture | 12 s |
| `stateMs`: limit for a matching state reply | 25 s |
| `tileStepMs`: limit for each tile selection | 2.5 s |
| `exitMs`: grace before the helper is killed | 3 s |

`take.json` holds `invokedOn` (wall clock), the `pace` used, the `grid`, and for each picture its `query`, `capturedAt` (seconds after the summon), `count`, `selected`, `items` and `actions`. `tiles` lists the tiles read in step 3.

The `grid` is the panel's tile grid. It is written in the script, not measured from the app.

| `grid` | Value |
|---|---|
| Columns × rows | 8 × 4 |
| First tile's corner | 8 points from the left, 86 from the top |
| Pitch | 92.5 points |
| Tile | 86 points |
| Scale | 2 pixels a point |

The saved `mac` take predates these rules. Its pictures show the Mac app built at 1.0.13, the newest Mac build when they were taken. Its record has no `invokedOn`, `pace` or `capturedAt`, and it does not name the app: the pictures were taken of the source's own Mac build, `macos/build/UniMagic.app`, whose `Info.plist` gave version 1.0.13. From `typed-h` on, it runs one picture behind: each picture's `items`, `count`, `actions` and `settled` describe the picker one input earlier. By the pictures themselves, the first two (`summon` and `typed-h`) were saved while the picker was still checking which characters this Mac can draw. Use its pictures, and the tiles of `typed-hiero` after checking them against that picture.

## Limits

- `simctl io recordVideo` stamps frames as the simulator delivers them. On a heavily loaded Mac the simulator renders in bursts and the app answers some touches late, up to the 12 frames (0.2 s) the search allows. The touch times stay tied to the earliest answers, so a cue drawn from them leads a slow answer and does not trail it. Record when few other simulators run.
- Sending one touch takes about 0.3 s on this Mac (0.08 s of press, the rest is the synthesizer), so typed keys land about 0.3 s apart.
- No take has used `appearance` yet.
- The Mac grid is written in `mac-stills.mjs`, not read from the app; the picker's state reply has no tile frames.
