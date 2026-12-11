# UniMagic showcase film

This folder holds UniMagic's 27-second showcase film and what makes it: the footage its screens play, the 3D stage that renders it and the recorder that made the footage. The film has one goal: **show that UniMagic's hat brings out wild characters already buried in fonts you own, and that a tap puts one where you type.** It shows the app on iPhone and on Mac, and the count at its end is measured on the Mac that renders it. Where this page gives a number for *this Mac*, it is the Mac that rendered the film kept here, on macOS 27.0.

[![The film's end card: the UniMagic name above the hat, characters fanned around it, and 27,377, the count of characters already in this Mac's fonts](showcase.jpg)](showcase.mp4)

GitHub shows a video file kept in a repository as a download, not a player: follow the picture or [showcase.mp4](showcase.mp4), choose *View raw*, and open the file your browser saves. [showcase.webp](showcase.webp), the loop, plays in the page.

The film sets in motion the icon the apps have had since 1.0.5: an upturned sorcerer's hat with characters pouring out of it. On iPhone the hat has been the app's category button since 1.0.8, and since 1.0.17 a tap on it opens the list of categories that the film shows. UniMagic 1.0.4 has no hat. One camera move, forward the whole way, no cuts. The last frame leads back into the first, so it loops.

The footage shows two builds. The iPhone takes show UniMagic 1.0.18. The Mac pictures show the Mac app as built at 1.0.13, the newest Mac build when they were made: versions 1.0.14 to 1.0.18 changed the iPhone app only. The recorder's scripts fit the 1.0.18 screens. The count read the app's character list as it was generated on 16 July 2026: 39,626 records. The source generates the same records at 1.0.4 and at 1.0.18; a list generated from either differs from that one only in the date at the end of its `build` field, which the source's manifest sets (`gen:2026-11-05` at both versions, where the summary kept here says `gen:2026-07-16`).

The source around this folder can be another version. On 10 December 2026 the film was rendered beside the 1.0.18 source and beside the 1.0.4 source, the second time with a freshly generated list, and counted the same 27,377 on the same Mac. A version that changes the character list can change the count, or stop the stage at a character the film names. The recorder is tied to the 1.0.18 iPhone screens: UniMagic 1.0.4 lacks a list one of its scripts waits for, so that take would stop there. No iPhone take has been tried against any version but 1.0.18, and the Mac pictures have been taken only of the Mac app built at 1.0.13.

| File | What it is |
|---|---|
| [showcase.mp4](showcase.mp4) | The film: 1280 × 720, 30 frames a second, 26.8 seconds, no sound, 4.8 MB. |
| [showcase.jpg](showcase.jpg) | The end card as a picture, for linking to the film. |
| [showcase.webp](showcase.webp) | The film as a loop that plays in a README: 720 × 405, 15 frames a second, no sound, 5.6 MB. It starts half a second into the film, on a lit frame, and plays the film's dark opening at its end. UniMagic's own README shows it. |
| [footage/](footage/) | What the film's screens play: three iPhone takes and six pictures of the Mac picker, each with its record. |
| [stage/](stage/) | The 3D stage (Swift and SceneKit), its look, and the [storyboard](stage/storyboard.json). |
| [takes/](takes/README.md) | The recorder that makes the iPhone takes and the Mac pictures. |
| [census/census.swift](census/census.swift) | Counts which of the app's characters this Mac's fonts can draw. |
| [census/census-summary.json](census/census-summary.json) | The totals of the count behind this film, how many frames its render drew in how many seconds, and the tally of character solids: how many the stage built at each bevel and which ones it mended. It also holds a checksum of the master this film was encoded from. `render.sh film` writes it, and `render.sh publish` saves one that an earlier run left waiting. |
| [render.sh](render.sh) | Builds the tools and renders the film. |
| [same-picture.mjs](same-picture.mjs) | Compares two sets of stills, for `render.sh same`. |

`render.sh` also writes the full-size master (1920 × 1080, 47.9 MB) to `build/showcase-master.mp4`. It is too large for git and is left out.

The commands on this page run from the top of the UniMagic source, the folder that holds `package.json`. To render the film again, run `pnpm gen` there and then `docs/showcase/render.sh film`; [Render it again](#render-it-again) says what that needs and which files it replaces.

## What the film shows

| Seconds | Where | What happens |
|---|---|---|
| 0 – 1.4 | Out of the hat | The camera flies out of the hat's mouth, and 32 characters shoot out with it as solids, among them hieroglyphs, cuneiform, runes, Linear B, and alchemical and musical signs. |
| 1.4 – 4.6 | iPhone, browsing | The category list is open. Typing *alch* narrows it to Alchemical Symbols, and the four letters lift off their keys to spell the word beside the phone. A tap on that row fills the screen with 60 symbols. A 3D hat pops out of the app's hat button, the word's letters drop down the outside of the phone and into it one after another, and the hat pours the same 60 as gold solids, which settle beside the phone into three rings, one inside another, each turning against the next. A tap on 🜂 copies it, and its solid turns red on its way into the rings. |
| 4.6 – 5.4 | Through the rings | The hat flies ahead through the middle of the rings, and the camera follows it: the rings widen until they pass the edges of the frame. |
| 5.4 – 10.6 | iPhone, teaching | A second phone springs out of the hat where it lands. A long press on ‽ opens its details, and a solid ‽ lifts off its tile to hover over the hat. Typing *huh* under *Teach a word* spells the word beside it. A tap on *Teach* makes the app learn it: ‽ and the word drop into the hat. Searching *huh* sends each letter straight into the hat as it is typed, and the search finds ‽: it comes back out of the hat and flies to its tile. |
| 10.6 – 14.2 | iPhone, Messages | The hat flies on, and a third phone springs out of it. The globe key brings up the UniMagic keyboard, and a tap opens its search. Typing *knight* spells the word beside the phone and finds ♞. A tap puts ♞ in the message: the word drops into the hat, and a solid ♞ leaps off the tile and stands on the message field like a chess piece. |
| 14.2 – 17.7 | Mac | The hat flies on, and eight keycaps tumble out of it. The keycaps press ⌃⌘Space and spell *hiero*. With each press the picker shows its picture for that search, until it holds 32 Meroitic hieroglyphs. Thirty-one lift out of the window as solids and build a doorway across the way ahead: a post on each side and a beam above. The one the picker has highlighted turns gold on its tile, lifts off, rolls once and dives into the hat while the picker closes. |
| 17.7 – 23.8 | The count | The hat flies ahead through the doorway, growing to almost six times its size, and the camera follows it through. Night falls as the hat comes in to land. Every character this Mac's fonts can draw pours out of it while a counter runs up, and the camera travels in through the pour. ꙮ comes out last and lands beside the count, which stops at 27,377. |
| 23.8 – 26.8 | The name | Light sweeps the field, and *UniMagic* rises above the hat. The count fades, the hat tips its mouth toward the camera, and the camera dives in. |

The film puts words on screen in five places: the count, *characters already in this Mac's fonts*, *UniMagic*, the legends on the Mac keycaps, and each word typed on a phone, lifted off its keys. Everything else is shown.

## What is real

- **Every screen is a recording or a captured picture.** The three phones play takes of the real app (UniMagic 1.0.18, built from the `ios` folder as it stood at that version) in an iPhone 17 Pro simulator. Each take plays one unbroken stretch at one steady speed. The Mac window shows six pictures of the real picker, from the Mac app built at 1.0.13.
- **Every touch is the take's own.** A test runner (Apple's XCUITest, which presses the screen the way a finger does) drove the app and logged each press. The disc and ring on a phone are drawn from that log, at the place and moment of the press. For most touches the video shows the screen change right where the press landed. For eight it shows no change near the press, so only the log places them: the tap on the *Teach a word* field, the tap on *Teach* and two *h* keys in the `huh` take, and the keys *k*, *n*, *i* and *t* in the `knight` take. [takes/README.md](takes/README.md) says how the log is tied to the video, and what the log proves.
- **Every typed word is the take's own.** The letters beside a phone are the keys the runner pressed, read from the same log. Each letter appears small on its key when the key is pressed, and lifts off as the press ends. The stage stops when the storyboard's word is not the word those keys spell. The takes also read the app's own search field for *alch* and for the second *huh*. The first *huh*, typed under *Teach a word*, is confirmed by the app's own *Learned “huh”*. For *knight* no check reads the search field; the take checked the result, *Your move ♞* in the message.
- **Every solid character is a character in the app, drawn by a font on this Mac** (four exceptions below). The stage builds each solid from the outline of the font the census names for that character, and stops if the census has no outline for it. Colour emoji have no outline: in the count they are flat cards.
- **Every character solid is checked against its outline.** SceneKit, the 3D library, bevels the edges of an outline it thickens, and that step breaks some outlines: it adds stray faces or drops part of the character. The stage measures the front and the back of every character, letter, digit and ornament it extrudes, and accepts one only when both match the outline's inked area within 1 %. It builds each one at two sizes and keeps the closer one. When neither passes it tries half the bevel, then a quarter, and then builds without one. The check compares areas, so a fault that adds and drops about the same area would pass. The same step can also leave a corner of a solid without a direction to face (its normal), and a face with such a corner draws black whatever the light: on ꙮ that showed as three black hairlines in its reflection on the floor. The stage gives each such corner the direction of the faces that meet there, weighted by their area. A corner whose faces all have no area takes the solid's forward direction; faces without area draw nothing. `render.sh film` saves the tally of character solids in [census/census-summary.json](census/census-summary.json); the tally table below is this Mac's. The letters, digits and name are checked and mended the same way; the tally leaves them out.
- **A solid that stands for something on a screen starts where the screen shows it.** The ‽ lifts off its own tile once the long press lands. The ♞ leaves its tile at the tap and stands on the message field once the message holds it. The hieroglyphs lift off the picker's tiles once the picture with those tiles is up.
- **The count is measured on every render.** `census.swift` asks Core Text (the part of macOS that draws text) which of the 39,626 characters in the app's character list this Mac's fonts can draw (the apps add 68 strings of their own to that list, and the count leaves them out), and `render.sh film` saves the totals as [census/census-summary.json](census/census-summary.json). The table below is this Mac on macOS 27.0, where 168 fonts each draw at least one of them.

| Kind | Characters | In the film's count |
|---|---|---|
| Drawn from an outline | 25,428 | yes |
| Drawn as colour emoji | 1,949 | yes |
| Blank, such as spaces | 70 | no |
| No font on this Mac | 12,179 | no |
| **Counted** | **27,377** | |

The counter shows how many characters have left the hat, so it reaches 27,376 as the stream ends and 27,377 when ꙮ lands beside it. The Mac picker agrees about what is missing: in two of its pictures (*hi* and *hie*, on screen for about a third of a second) its status line reads *Hid 12,179 glyphs this Mac can't draw*.

Five of the 25,428 are characters meant to be invisible: U+180B to U+180F, the Mongolian variation selectors and vowel separator. Noto Sans Mongolian draws a placeholder picture for each, so the census counts them as drawn.

| Character solids in the film, on this Mac | Count | Which |
|---|---|---|
| Built | 162 | |
| Kept the full bevel | 159 | |
| Kept a quarter of the bevel | 2 | U+1F739 and U+0F12 |
| Built without a bevel | 1 | U+1F010, a mahjong tile |
| Had corners mended | 2 | ꙮ (U+A66E), 204 corners; U+0F12, 48 corners |
| Refused: it loses a stroke however it is built, so the film shows the next sign in its place | 1 | the cuneiform sign U+12285 |

| Take | Plays at | Take seconds played | Shows |
|---|---|---|---|
| `alchemy` | 2.2 times real speed | 3.893 – 10.916 | browsing and copying |
| `huh` | 2.4 times | 3.895 – 13.78 | teaching a word and finding it |
| `knight` | 1.9 times | 2.183 – 7.511 | the keyboard in Messages |

Each solid character is set in the font the census names for it. On this Mac that is Apple Symbols for the 60 alchemical symbols, Noto Sans Meroitic for the hieroglyphs, Helvetica Neue for ‽, Menlo for ♞ and Bradley Hand for ꙮ. Four things are set by the film and not by the census: the ✦ stars (Zapf Dingbats, built without a bevel), the typed letters (the system font, like the legends on the keys they lift from), the legends on the Mac keycaps (the system font), and the film's other words (the count, its caption and the name, in Cochin).

## What is staged

The hat is the film's device. Most of these things come out of it or go into it, and no screen shows any of them.

| Staged | When | What it is made from |
|---|---|---|
| The opening burst | 0 – 2.8 s | 32 characters named in [stage/tokens/opening.json](stage/tokens/opening.json), each one in the census with an outline. The burst shows them before any screen does. Six come back among the count's large solids (U+13080, U+13153, U+1D11E, U+2766, U+A9C1 and U+2D63), and the other 26 come back in the count as flat cards. Five of those 26 are alchemical symbols that also come back earlier, in the rings (U+1F701, U+1F70D, U+1F714, U+1F720 and U+1F739). None of the 32 is ‽, ♞, one of the Mac picture's hieroglyphs or ꙮ. |
| The typed words | 2.5 – 13.9 s | The letters of *alch*, *huh* (typed twice) and *knight*. They rise off the keys the take pressed. *alch* waits beside the phone; after the tap on the category its letters drop one after another down the outside of the phone and swing in below the grid, into the 3D hat as it pops out of the app's hat button. The first *huh* and *knight* wait beside their phones and drop into the 3D hat at the tap that uses the word. The second *huh* goes into the 3D hat letter by letter. |
| The 3D hat | from 3.3 s | A model the stage builds after the app's icon ([stage/Kit/](stage/Kit/) `Hat*.swift`, [stage/tokens/hat.json](stage/tokens/hat.json)); it is not the icon's own art. It pops out of the app's hat button on the first phone and flies ahead of the camera for the rest of the film. Until it leaves that phone at 4.6 s it rests over the button it came from, so the app's own hat button is hidden; *Copied*, to its left, shows. |
| The pour and the rings | 3.7 – 5.7 s | The 60 symbols on the phone's screen. They leave the 3D hat, not their tiles, once the tiles are on screen, and settle by 4.7 s into three rings that lie in one plane and turn slowly, each against the next. The stage seats them so that no two symbols at rest overlap: neighbours sit at least a symbol's box, measured corner to corner, apart. That check leaves out each symbol's sway of 1 cm and the swell of the copied 🜂, which grows to 1.7 times its size as it turns red and settles at 1.15 times. The hat leaves the phone at 4.6 s and passes through their middle at about 5.0 s. The last symbols leave the frame at about 5.7 s, after the second phone has sprung up beyond them. |
| ‽ going in and coming back | 8.2 s and 9.8 s | The ‽ that lifted off its tile drops into the hat at the tap on *Teach*, and comes back out when the search finds it. |
| The second and third phones | 5.4 s and 11.2 s | Each springs out of the hat where it lands and folds back into it when it leaves. |
| The Mac keycaps and the picker | 14.8 – 17.7 s | The keycaps tumble out of the hat, in the film's own colours. The picker grows out of the keys at the shortcut. It closes back into them from 17.0 s to 17.3 s, while its hieroglyphs are in flight. The closing is the film's own: no picture shows the picker after a pick. |
| The gold hieroglyph | 16.5 – 17.7 s | The tile the picker has highlighted, 𐦀 (its bar reads *Paste MEROITIC HIEROGLYPHIC LETTER A*), flies into the hat. Its solid turns gold in its first tenth of a second, still on its tile, while the other 31 lift in terracotta. It rolls once on the way, in the plane of the picker's window, which stands turned 25° from the camera, so the sign is seen at a slant. Nobody clicked that tile or pressed Return: the pictures end at the search results. The storyboard names the tile by its number in the grid. That number was matched to the picture's highlight by eye: the Mac record does not say which tile is highlighted, so no check ties the two. |
| The hieroglyph doorway | 16.5 – 18.4 s | The other 31 tiles, as solids. They lift off their tiles and build a doorway across the way ahead: a post on each side, two tiles wide and four high, and a beam of 15 in two rows. It stands from 17.5 s, before the hat leaves at 17.7 s. Until then the hat rests in front of the foot of the left post: four of its tiles are behind the hat, two of them only in part, and the wider circle the check draws around the hat (1.3 times its brim) reaches the box of a fifth. The hat and then the camera pass through the doorway, and it is out of the frame by 18.4 s. Three of these Meroitic signs can read as a Latin G, an oval and a β; they are the picker's own tiles. |
| Night | 18.4 – 19.0 s | The scene turns dark as the hat comes in to land in its last place. |
| The counted stream | 19.1 – 23.1 s | Every character the census counts, one flight each. 50 are solids: 20 fan out above the hat and 30 stand along the camera's way in. The rest are flat cards. |
| ꙮ | 23.2 – 23.8 s | The last character of the count, in cream so it stands apart from the gold count. A burst of small ✦ stars marks where it lands. |
| The count fading | 25.4 – 25.7 s | The count, its caption and ꙮ fade where they stand before the hat tips. The shadows of the digits and of ꙮ fade with them: each frame is the average of 12 samples, and they cast a shadow in a smaller share of those samples as they fade. The name stays whole until the hat tips at 25.7 s; then the top of the frame crosses it as the camera goes in. |

Seven more things are staged, and matter for reading the film:

- **The Mac beat stands for typing; nobody typed.** The six pictures came from the Mac app's own fixture commands (test commands built into the app), which open the picker and set its search text. No shortcut was pressed, no letter key was sent and no tile was clicked. The keycaps show the app's real shortcut (⌃⌘Space) and the letters of the search, and each picture appears at its keycap's press. The five letter keycaps lie in a row once they land, so they read *HIERO* from 15.2 s, before the shortcut is pressed (15.3 s) and before the first letter is (15.6 s).
- **The 50 large solids in the count were chosen.** They come from 20 scripts and sets. Thirty-five are named one by one in [stage/tokens/field.json](stage/tokens/field.json): seven Egyptian hieroglyphs (among them an owl, a jackal, a scarab and an ankh), four alchemical signs, a Linear B deer and two vessels, an Aegean weight sign, a G clef and a fermata, a mahjong tile, a helm symbol, an angle with a zigzag arrow, a floral heart, two Javanese ornaments, and letters and marks from Bamum, Tifinagh, Balinese, Tibetan, Glagolitic and Vai. Fifteen are taken at even steps across a block: cuneiform, runes, Linear A, Ugaritic and Meroitic. The named ones were picked by eye from sheets of candidates, to leave out characters that look like a plain Latin letter or digit at a glance, and marks that a font draws on a dotted placeholder circle. An even step across a block had picked several of those, among them a Javanese sign that read as *ayu* beside the lens. Two named picks were swapped later for the same reason: a C clef (U+1D121) that read as *13*, for the fermata, and a Bamum letter (U+A6AA) that read as *P:*, for U+A6B7. The fifteen still taken at even steps were not picked by eye. One named letter, the Glagolitic Ⱙ (U+2C29), can read as *A€* at a glance.
- **Seven counted characters sit far from the lens.** Four Tibetan svasti signs (U+0FD5 to U+0FD8) and three Egyptian hieroglyphs (U+130B8 to U+130BA) are counted and drawn like every other character. Alone at full frame the svasti signs read as swastikas and the three hieroglyphs as phalluses, so `cards.away` in the same file seats them at the far sides of the field or behind the hat, where the colour emoji also sit.
- **Each recording starts part-way through its take.** On the first phone the category list is already open: in the take, a tap on the app's hat button opened it just before the played stretch. The 3D hat pops out of that same button later, at the tap on *Alchemical Symbols*, when the button is back on screen. On the second phone the search field already reads *interrobang*, and on the third the message already reads *Your move*; both were typed before the played stretch. The viewer sees each of these states briefly before the first input changes the screen: the open list from about 0.1 s, behind the burst, until the tap on the search field at 1.75 s; *interrobang* from about 5.4 s, when the second phone comes into the frame, until the long press on ‽ at 5.76 s; and *Your move* from about 11.2 s until the tap on the globe key at 11.61 s, after which the message stays in its field. The moments a phone comes into the frame were read from frames of the master a tenth of a second apart.
- **The solid ♞ stands beside the one in the message.** Its place is the message field's frame as the take recorded it, 62 % of the way across, so it does not cover the ♞ the app typed.
- **♞ is not a rare character.** The Messages beat shows where a character goes once you tap it. The rare ones are in the other beats.
- **Six places on the screens come from outside the played recordings.** Five are reads the takes made before or after the stretch the film plays. The sixth is the Mac picker's tile grid, which is written by hand in `takes/mac-stills.mjs` (8 columns, 4 rows, 92.5 points apart) and not read from the app. The film uses these places to aim its 3D objects; it takes no timing from them.

| Place | Read at take second | Used for |
|---|---|---|
| The app's hat button (`alchemy`) | 1.608 | where the 3D hat pops out |
| The 60 symbol tiles (`alchemy`) | 11.196 | which symbols pour, and in what order |
| ‽'s tile in the *interrobang* results (`huh`) | 1.639 | where ‽ lifts off |
| ‽'s tile in the *huh* results (`huh`) | 16.927 | where ‽ flies back to |
| The message field over the UniMagic keyboard (`knight`) | 7.798 | where ♞ stands |
| The Mac picker's tile grid | not read: written in the script | where the 32 hieroglyphs lift off |

## What the film leaves out, and why

- **A taught word in other apps.** The app and the keyboard keep separate learned words (the keyboard runs with Full Access off), so the keyboard does not know a word taught in the app. The film teaches and finds the word inside the app, and searches by name (*knight*) in the keyboard.
- **Turning a category on.** The take had *Alchemical Symbols* switched on beforehand. The film shows picking a category, not switching one on.
- **Selection transformers.** The iPhone keyboard also changes text you have selected (Upcase, Downcase and recipes of your own). That is a different goal from finding characters, and no take covers it.
- **Pasting from the Mac picker, and its details view.** Neither was captured.
- **Collections.** On iPhone, from 1.0.17, you can save characters as a named collection of your own (1.0.13 to 1.0.15 had an earlier, experimental form, which 1.0.16 retired). You can start one from a search (the *Create … collection* row) or from the stack-plus button in the app's header, and ask OpenRouter for suggestions if you like, with your own key and at your own cost. The film makes no collection, edits none and asks for no suggestions, and no collection made by a user appears in it. In passing it shows both ways in: a *Create … collection* row under the typed search on the first two phones, and the stack-plus button in the app's header. It also shows, for about a third of a second in all, the app's search listing the built-in categories whose names match, each with a stack icon. On the second phone these are the Unicode blocks *Hebrew* and *Hangul Jamo*, under a line that reads *21 collections · 100 glyphs*, while its second search reads *h*, and *Old Hungarian* while it reads *hu* (about 9.25 to 9.5 s). On the third phone's keyboard they are the Unicode blocks *Kannada* and *Khmer* while its search reads *k* (about 12.35 to 12.45 s). *Alchemical Symbols*, the row tapped on the first phone, is a Unicode block as well. Five built-in sets carry the app's label *Restored collection* in the first phone's list, in the film's first two seconds: *Emojis*, *Spaces*, *Quotes*, *Currencies* and *Fractions*. *Emojis* carries it again on the second phone's home screen at about 9.15 s. *Emojis* is also in the third phone's keyboard list at about 12.0 s, where its label is cut off.
- **Recents and Frequently used, search by code point (U+…) or by look-alike, Twins and Related.** The app has them; no take covers them.
- **Price and the App Store.** No take covers them.

## Render it again

```bash
docs/showcase/render.sh film
```

It compiles the census and the stage, counts this Mac's fonts, renders the master, and encodes the film (to fit under 5 MB), the poster and the loop (to fit under 6 MB) into the work folder. Then it puts four files in place, one after another: the summary (the count's totals with the render's frame count and time and the tally of solids), `showcase.mp4`, `showcase.jpg` and `showcase.webp`. The summary carries a checksum of the master. After encoding, just before it replaces anything, the script takes that checksum again and reads the summaries: when the master changed during the encode, or no summary carries its checksum any more, it replaces none of the four files and says which command to run. So the film and the summary in the repo come from one render. The master is another matter: a `film` run writes it first, so when the run stops after rendering, the master is already the new render, while each file the run did not replace still comes from the old one. A move that fails part-way says so and names the command to run. A run killed after its summary is written (during the encode, or between the four files) has no chance to. In both cases `render.sh publish` finishes the job, once the lock folder is gone (next paragraph) and the cause of a failed move is put right (`mv` prints it above the script's message). Each move is a rename, which happens whole or not at all while the work folder and the repo are on one volume, as they are with this Mac's own `$TMPDIR`; with a `$TMPDIR` on another volume a move is a copy, and a copy that fails part-way can leave part of a file. A run killed earlier, during the render, leaves a master that no summary describes, and `render.sh publish` then says to run `render.sh film`. When the encode stops at a size limit, the summary waits in the work folder; lower `published_bytes` (for the film) or `loop_quality` (for the loop) in `render.sh`, and `render.sh publish` saves it with an encode that fits.

One run goes at a time: a run holds a lock folder, `$TMPDIR/unimagic-showcase/render.lock`, with its process number inside, until it ends, and a second run stops with a message that names that process. A run stopped by a signal (`kill`, or Ctrl-C) first stops the programs it started, waits up to about five seconds for them to end, and then gives up the lock. When one of them is still going after that, the lock folder stays, the run says so, and it writes that program's process number into the lock folder, so the next run names it. A program that was already running under the script's own process before the run began (one that a calling script started and then handed over with `exec`) is left alone. While it stops its programs and gives up the lock, the run ignores further interrupt, terminate and hang-up signals, so a second Ctrl-C does not cut that short. A run that is killed outright (`kill -9`) while it holds the lock stops at once and says nothing: the lock folder stays, and a program it had started can still be running. The lock folder names only the run's own process, so find such a program with `ps -ax` (an `ffmpeg`, a `swiftc`, an `img2webp`, or the stage or the census under the work folder). Remove the lock folder when the run's process and that program have ended. The quit signal (Ctrl-\\) does the same as `kill -9` when the bash that comes with macOS (3.2) runs the script; a newer bash ignores that signal. Three smaller gaps remain. A lock folder removed by hand while a run is going lets a second run start beside it. A signal that arrives in the instant between making the lock folder and arming its removal leaves the folder behind. And an interrupt (SIGINT) sent to the script's process alone while it waits for a program, which is nearly all of the time, does not stop the run: bash lets that program finish and carries on. Ctrl-C reaches the program too, and stops both.

The script needs the Swift that comes with Xcode, `ffmpeg`, `img2webp` (Homebrew's `webp` installs it) and Node 22, the `ps` and `awk` that come with macOS (to list the programs a run started), and the app's character list, `unimagic-corpus.json` at the top of the source, which `pnpm gen` there makes once `pnpm install --frozen-lockfile` has run ([Build from source](../../README.md#build-from-source) in the README lists what that needs). The first `pnpm gen` downloads the Unicode data files the list is built from into `.cache`, so it needs a network connection; later runs read them from there. Rendering opens no window and uses no simulator.

| Measured on this Mac | |
|---|---|
| Rendering the master: 805 frames, each the average of 12 samples | 112 s ([census/census-summary.json](census/census-summary.json) keeps the frame count and time of the render the film in the repo came from) |
| The master | 47.9 MB |
| The film kept in the repo | 4.8 MB |
| The loop kept in the repo | 5.6 MB |

```bash
docs/showcase/render.sh publish
```

That encodes `showcase.mp4`, `showcase.jpg` and `showcase.webp` again from the master already there. Before encoding it checks the master three ways and stops when one fails: a readable master is there, its length is the storyboard's, and the saved summary or a waiting one carries its checksum. When no summary does, nothing describes that master, and `render.sh film` renders one together with its summary. The encode gives dark, flat areas a larger share of its bits, because coarse steps show there first. It writes the new film, poster and loop to the work folder first and replaces the three only when the film is under 5 MB, the loop is under 6 MB, the master still has the checksum it had before the encode, and a summary still carries it.

The loop is every second frame of the master at 720 px wide, as an animated WebP with each frame stored whole. It starts at the ninth of those frames, 0.53 s into the film (`loop_lead` in `render.sh` is the number of frames it skips), so the first picture a README shows is a lit scene and not the dark inside of the hat. The eight frames before it play at the loop's end. There the film's last picture meets its first, and the two are the same dark picture, so the encoder stores them as one frame shown twice as long: 402 frames for 403 pictures. Storing only the blocks that change between frames came out no smaller for this film (5.76 MB against 5.65 MB).

Two renders of the same files give nearly the same picture, not the same bytes. Stills taken straight from the stage differ in a few pixels; `render.sh same`, below, measures how close they are in PSNR, a score in decibels (dB) where higher means closer. The encoded masters differ more: of two rendered on 10 December 2026, the least-alike frame scored 40.5 dB and the median frame 53.4 dB.

```bash
docs/showcase/render.sh stage "$TMPDIR/unimagic-showcase/stills" --stills 3.6,13.4,22.5
```

```bash
docs/showcase/render.sh stage "$TMPDIR/unimagic-showcase/part.mp4" --from 17 --to 24 --samples 4
```

The first renders single frames and the second a quick stretch, for checking a change to [stage/storyboard.json](stage/storyboard.json), [stage/look.json](stage/look.json) or [stage/tokens/](stage/tokens/).

## Change the film

Times in the storyboard hang off their causes. A phone beat names its take and the stretch it plays; every touch and mark in that stretch becomes a named moment (`browse.row`, `teach.learned`, `typing.inserted`), and the 3D action names the moment it follows. The hat's flights are `journey.hops`, and each has a name:

| Hop | The hat flies |
|---|---|
| `button` | out of the app's hat button on the first phone |
| `teach` | through the middle of the rings to where the second phone springs out |
| `typing` | on to the third phone |
| `mac` | on to the Mac keycaps |
| `rise` | through the doorway and far ahead to its last place, growing as it goes |
| `tip` | over, to point its mouth at the camera |

Later beats name the hop they follow (`"lands": "rise"`). Moving one cause moves everything that depends on it.

| Set by hand | Where |
|---|---|
| The camera's stops, in film seconds | `rail.stops` |
| Each clip's fit: where it starts in the film, the take seconds it plays, its speed | `start` and `clip` in each phone beat |
| Gaps after a named cause | every `delay`, `after`, `over` and `stagger` |
| One moment found by eye: the take second at which the *huh* results first show ‽ | `seen` in the teach beat |
| Where each typed word waits | `spelling.words[].rest.waits.line`, in screen points and metres off the glass |
| The way a waiting word's letters go to the hat | `spelling.words[].rest.waits.fall.route`: `arc` lifts them up and over into the hat's mouth; `hook` drops them to a corner given in screen points, then across into the hat |
| The rings of symbols | `browse.ring`: where they hang (`centre`), each ring's `radius` and its `turn` in degrees a second (`circles`), each symbol's `size`, the angle at which each ring's first symbol sits (`start`), how far each symbol sways (`sway`), the hop that flies through them (`passes`), the room kept between the innermost ring and the hat and camera (`clear`), and the moment by which they are out of the frame (`gone`) |
| The doorway of hieroglyphs | `mac.door`: where it stands (`z`), its posts (`pillars`), the rows of its beam (`lintel`), each hieroglyph's `size`, the hop that flies through it (`passes`), and the room it keeps (`clear`): around the hat's path (`reach`, `below`), from the lens (`lens`), and how many tiles the resting hat may reach (`hidden`) |
| Which Mac tile turns gold | `mac.dive.tile`: the tile's number in the picker's grid, from 0 at the top left. The film uses 0, the tile the picker highlights (matched to the picture by eye) |
| How long the end card holds | `finale.exit.holds`: the least and most seconds between the name's rise and the count's fade |
| Which characters become the 50 large solids | `solids.pools` in [stage/tokens/field.json](stage/tokens/field.json): a pool with `each` names its characters; one with `from`, `to` and `count` takes that many at even steps across the range |
| The colours of the large solids | `solids.colours` and `solids.garden.palette` in the same file. The 20 above the hat take a colour from `solids.colours` by the font that draws them. Each of the 30 along the camera's way takes a colour from `solids.garden.palette` that none of the solids it overlaps in the frame has. The stage finds those pairs itself: it compares the solids' boxes, as they stand at rest, at every instant the film samples once both have landed, and it stops when the palette cannot give each of the 30 a colour that differs from every solid it overlaps. The palette has six colours |
| Which counted characters sit far from the lens | `cards.away` in the same file |
| The count's comma | `counter` in [stage/tokens/words.json](stage/tokens/words.json). `separatorScale` is its size against the font's own comma: the film draws it 1.3 times as large, standing on the line the digits stand on, so it reads as a comma at 720p. `separatorPad` is the gap beside it. `separatorTuck` is how much of the gap between a digit's own width and its slot the comma takes back. `separatorNest` is how far it tucks under the digit before it: the font has no kerning for that pair, so the stage measures how far each digit's ink stops short of its edge at the comma's height |

A hand-set time can drift away from the thing it was set for. The stage checks the cases listed here and stops with a message that says what to change. The list is not every hand-set time: the camera's stops are checked for order, and only the last three are tied to anything (two to a hop, the last to the film's end); a sprung phone's clip may not start before its hop lands, and the phone must be fully up before the clip's first touch, but the start is otherwise free. No check covers where a typed word waits, where the count, its caption and ꙮ stand on the end card (only the name is checked against the frame; the rest was placed by eye), or any `delay`, `after`, `over` or `stagger` the list does not mention. The stage stops when:

- a name does not exist: a moment, a place on a screen, a hop, a key or a picture;
- a moment names a touch or mark outside the stretch its take plays, or a clip's edge falls inside a press of its take or inside that press's ring on the screen;
- a take has no frame for a film frame, or ends before the frames its record counts (the stage needs a steady frame rate from every take);
- a clip plays faster than 2.5 times, or runs past the end of its recording;
- a typed word is not the word its keys spell, a station types letters in the stretch it plays and the storyboard spells no word there, a letter reaches its word after it has left for the hat, or a letter leaves for the hat before the hat is out;
- more touch rings are due on a screen at once than the stage has made (`cue.pool` in `look.json`);
- the camera's rail runs backwards, or a camera stop tied to a hop or to the film's end is not at that time;
- two of the rings of symbols, or two symbols on one ring, sit closer than a symbol's box measures corner to corner (a straight line between symbols at rest; the sway and the copied symbol's swell are left out); a symbol is outside the frame when the last one lands; a symbol is still in the frame at any instant the film samples from the moment named in `gone` until the camera is past the rings; the camera passes outside the free middle of the innermost ring, measured to the corners of its symbols' boxes; the hop named in `passes` does not carry the hat through the rings' plane, or carries it through outside that free middle; or the take poured no tile with the symbol the film copies;
- a hop starts before the one before it is over, the film's length is not the last hop's landing plus `ends.after`, or the veil's opening and closing do not fit in the film;
- a sprung phone's clip starts before its hop lands, the phone is not fully up before its first touch, or it folds away before its last touch is over;
- the teaching beat's steps are out of order (‽ lifts, hovers, drops and comes back), or ♞ lands before it leaves its tile;
- the gold hieroglyph reaches the hat after the hat has left, or the hat waits for it longer than the storyboard allows;
- the doorway is still landing when the hat leaves, or the camera is still in front of it when the hop through it lands; one of its hieroglyphs, measured to the corners of its box, stands in the hat's path or between the camera and the hat at any instant the film samples during that hop, or passes nearer the lens than `clear.lens`; one lands outside the frame; the resting hat reaches more of them than `clear.hidden`, when the doorway stands or when the hat leaves; two of its seats are so close that their boxes overlap; or the tiles do not fill its posts and leave at least two for each row of its beam;
- the picker starts to close before its last hieroglyph has lifted off it, or no key press in the Mac beat shows the picture its tiles were read from;
- the opening burst names fewer characters than `count.low` or more than `count.high` in [stage/tokens/opening.json](stage/tokens/opening.json) (24 and 48), names one twice, or names one that `reserved` lists as a later beat's star (a list typed by hand; on this cut 🜂, ‽, ♞, 𐦀 and ꙮ); an opening character is still in the frame when the burst is due to be clear; or one hits the lens, the floor or the hat's lining at any instant the film samples;
- a counted character flies too close to the lens;
- the end card holds for less or more than `finale.exit.holds` allows between the name's rise and the count's fade, the name is not whole inside the frame when the hat tips, or the field's pour ends at another time than the finale's clock gives;
- a character looked up in the census has no outline there (the ✦ stars, the typed letters and the keycap legends are not looked up); a character named in `solids.pools` is one this Mac draws in colour or not at all; two pools name the same character; a pool asks for more characters than this Mac draws in its block; a counted card draws nothing; or `cards.away` names a character that is not a counted card;
- a character, letter, digit or ornament the stage extrudes cannot be built without faults at any bevel; for a pool that takes even steps, only when every candidate in one step fails;
- the crown has more seats than the pools name solids, the garden has fewer places than its solids, `solids.colours` is empty, `solids.garden.palette` is empty or names a colour twice, or the solids on the floor overlap in the frame too often for the palette to give every overlapping pair two colours;
- a face the tokens name is not on this Mac: Core Text hands back another face in its place, and the stage compares the name it gets;
- a character is drawn by another font than the one named for it; the system font draws nothing for a typed letter; or ‽ is set to sway more than keeps its face to the camera;
- no check the Messages take passed names ♞, the character the film says the tap inserted;
- the Mac record names a picture twice, lists a tile twice or puts a tile outside its grid; the Mac beat presses no key, a press names no key or a key that is not in the row, or the key row names a key twice;
- the hat's journey names a hop twice, or a beat waits for the hat to leave after its last hop;
- a range in the tokens has its low end above its high end: spark counts, sizes, reach and life; the hat's hatching, mottle and star sizes; card and garden-solid sizes; flight times;
- one of these counts is less than 1: samples per frame, the touch-ring pool, a pool's `count`, the digits in a group of the count, the atlas page and cells, the picker's grid, the height of the doorway's posts, the checks along the hat's flight, the mesh sizes of the hat, the keycaps and the phone's corners, and `--samples`; the rings of symbols have no circle, or one with a radius of 0 or less; or `mac.door.clear.hidden` is less than 0;
- the count's comma is given a size of 0 or less.

The hat's and the field's token files have further checks of their own; each stops with the file's name and what is wrong.

Each frame is drawn from the film time alone. Four small classes keep something between frames to save work, and none of them changes the picture: `GlyphCache` keeps the outlines and solids already built, the bevel each solid kept and how many of its corners were mended (for the tally), `Footage` keeps a take's reader open, and `Shown` and `Showing` skip handing a screen the same picture twice.

A change meant to leave the picture alone (a tidy-up of the stage's code) has its own check:

```bash
docs/showcase/render.sh keep
```

```bash
docs/showcase/render.sh same
```

`keep` renders 45 stills across the film from the code as it is. `same` renders them again from the changed code and compares each with its reference. The score is PSNR, a standard measure of how alike two pictures are: higher is closer, and two identical pictures score infinitely high. `same` fails when any still scores under 65 dB, and it renders and compares a second time before it fails. That floor sits below what unchanged code scores against itself:

| Compared on 10 December 2026 | Runs | Lowest | Highest |
|---|---|---|---|
| Code whose picture had not changed, against its reference stills: the least-alike still of each run | 10 | 79.1 dB | 89.3 dB |
| The busiest still (21.18 s, thousands of cards in flight) rendered alone from one build: each render against the next | 8 | 71.0 dB | 104.8 dB |

A 71 dB pair differed in two pixels. A change to the picture itself scores far lower. These scores were read from the console; no file keeps them.

`keep` and `same` draw each still from 2 samples. In such a list the floor's reflection of the hat can be missing: the still at 21.18 s lacks it, though the film's own frame and the same still rendered alone both show it. Both sets of stills have the same gap, so the comparison holds; do not judge the floor from those stills. Why the reflection drops out there is not settled.

## Record the footage again

```bash
docs/showcase/takes/shoot.sh alchemy
```

```bash
node docs/showcase/takes/trim.mjs "$TMPDIR/unimagic-showcase/alchemy" docs/showcase/footage/alchemy
```

The same two steps record `huh` and `knight`. `shoot.sh` plays the take's script in a simulator it creates and deletes, and fails if the app did not do what the script checks for. `trim.mjs` keeps the filmed stretch.

| Take | Kept clip |
|---|---|
| `alchemy` | 2.8 MB |
| `huh` | 4.9 MB |
| `knight` | 0.5 MB |

A take ran about four minutes, part of it the wait for the new simulator to go quiet, and the full recordings were 11 to 27 MB each.

A new take has new touch times, so its `clip` entry in the storyboard needs refitting. A clip names the take, the take second shown at the beat's `start` (`from`), the `speed`, and the take second where it stops (`until`). Keep every speed at or under 2.5.

```bash
node docs/showcase/takes/mac-stills.mjs macos/build/UniMagic.app docs/showcase/footage/mac hiero light
```

That makes the Mac pictures. It shows the real picker on this Mac's screen for a few seconds.

## Limits

- A simulator, not a phone, and pictures of the Mac picker, not a recording of it.
- The screens play about twice as fast as real time, so the app looks quicker than it is. Typed words are the plainest case: the runner presses a key about every 0.3 s.
- The count is this Mac's. Another Mac, or another macOS, has other fonts and gets another number.
- The app's own confirmations are small at this size. *Copied* and *Learned "huh"* are 7 to 8 pixels tall in the 720p film, and the ♞ in the message about 8. The solids carry those results: the 🜂 turning red on its way into the rings, ‽ dropping into the hat, ♞ standing on the message field.
- For about two frames near 3.2 s the first phone shows two hats split by a seam. The take recorded it that way; whether the simulator's capture tore or the app drew it is not settled.
- After the second phone folds away, the hat is alone in the frame for about a third of a second before the third phone springs out. It is alone again for about 0.7 s while night falls (18.4 to 19.1 s), after the doorway has left the frame and before the count begins.
- The film opens inside the hat. For its first 0.4 s the frame is the hat's dark lining, opening like an iris, and the hat is not seen as an object until 3.3 s. A viewer who has seen the film's end knows why, because the film ends by diving into the hat; a first viewing does not show it. The README's loop, `showcase.webp`, starts after this opening and plays it last.
- From 1.4 s to 17.7 s a recorded screen is in the frame almost all the time, and most solids are small beside it. They are largest in the opening burst, the rings, the doorway and the count.
- The opening's 32 characters stay in the frame around the first phone until 2.8 s, while the first touch on its screen comes at 1.75 s.
- The teaching beat is the longest: 5.2 of the film's 26.8 seconds, for three steps (‽'s details, teaching the word, finding it again). Its second *huh* goes by fast: each letter takes under half a second from its key to the hat and shows as a blurred block on the way (9.3 to 9.9 s), and the last one goes in as ‽ starts to come out. From about 8.4 s to 9.1 s nothing moves in 3D: the hat stands still while the phone closes ‽'s details and clears the search. Near 9.0 s the phone shows the app's home screen, with empty *Recents*, for about a quarter of a second.
- On the first phone, the *alch* letters cross the screen's lower-left corner, below the grid, on their way into the hat (3.4 to 3.7 s), and blur into streaks for the last part of the drop (from about 3.5 s); the pour crosses the left third of the grid, in front of the screen, from 3.8 to about 4.2 s, through the tap on 🜂 at 4.11 s; and the right side of the outer ring runs behind the phone's edge.
- In the Messages beat the hat stands still beside the phone, and the right half of the frame is bare while the word is typed (11.2 to 13.6 s).
- From 17.0 s to 17.2 s the closing picker, blurred, is in front of the doorway as it gathers.
- The picker is a still picture, so its tiles stay drawn after their solids lift off: from 16.5 s until it closes, each hieroglyph shows twice, on its tile and as a solid.
- Along the camera's way in through the count, the large solids overlap one another in the lower corners of the frame, from about 20.2 s until the camera dives into the hat at about 25.9 s, the end card included. Solids that overlap differ in colour, so each can be told from the next, but they read as clusters more than as single characters. The colouring goes by each solid's box at rest, measured at the depth of its centre: it leaves out the solid's sway, its tilt and thickness, and the flight before it lands. The 20 above the hat take their colour by font and stand apart, except for two pairs in one colour whose boxes overlap by a few pixels; the first table after this list names them.
- A lifted letter covers its key from the moment the press ends.
- From 10.2 s to 10.6 s the second phone is taller than the frame: its status bar and its bottom edge are cut off while ‽ flies back to its tile. From about 14.1 s to 14.4 s the third phone is too: its left edge and bottom row are cut off as it starts to fold.
- The film closes its loop through the dark: the veil closes over the last 0.45 s, and the first 0.4 s brighten out of the hat. In `showcase.webp` this dark passage comes half a second before the file's own end. On the way the frame brightens for a moment, at about 26.6 s, as the camera meets the glow in the hat's mouth.
- For the first second of the count (19.2 to 20.2 s) its digits stand in front of the tip of the hat's foot, and the floor's reflection of the hat shows faintly behind the digits until they fade.
- From 20 s on the published film is softer than the master. The field of 27,377 characters, almost all of them small cards, is the hardest thing in the film to compress into 5 MB; the second table after this list has the scores.
- Flat cards whose census font is a hidden system font (its name starts with a dot) are drawn by Core Text's fallback from Helvetica Neue, not by naming that font.
- In the dark frames the background's soft falloff shows faint steps. Video with 8 bits a channel has few levels that dark.
- Two of the saved takes, `alchemy` and `huh`, fail one check the recorder gained after they were made (every read lies inside the recording) and one it later made stricter (tiles hold still across 25 recorded frames): each read its tile positions after the last frame of its recording, so the video cannot show the tiles holding still around that read. Nothing in the video shows the tiles moved, and nothing shows they held still. [takes/README.md](takes/README.md#check-a-saved-take-again) has the results.
- The first two Mac pictures (the empty picker and *h*) were saved while the picker was still checking which characters this Mac can draw; their status line says so. The record kept with the pictures runs one picture behind, so the film takes only three things from it: the pictures, the grid's measurements, and the 32 tiles read after the last picture.
- Some results show as code-point labels because the simulator has no font for those characters: three of the six *interrobang* results (U+1F679 to U+1F67B), and eight of the keyboard's twelve *knight* results (U+1CCCA to U+1CCCD and U+1CCD2 to U+1CCD5). The film shows the screens as recorded.
- No take has been recorded since the recorder gained its last checks, and `shoot.sh` has had a small tidy-up since (named values for the status bar, checked for syntax only). `recheck.mjs` runs the checks on the saved takes; a fresh recording is the untested part.
- The loop is softer than the film: its frames are 720 × 405 where the film's are 1280 × 720, and each frame is compressed on its own. The third table after this list has the scores.
- The Mac pictures show an older build than the iPhone takes: 1.0.13 against 1.0.18. No Mac build was made in between, because those versions changed the iPhone app only.

| Pair above the hat, both in one colour | Colour | Their boxes overlap by, at most |
|---|---|---|
| U+A565 with U+A9C2 | marigold | 7 px of the 1920 × 1080 master |
| U+1233D with U+12286 | glow | 5 px |

These two overlaps were measured once on this cut with a scratch copy of the stage; no file keeps them.

How close the published film is to its master, frame by frame. The master is scaled to 1280 × 720 for the comparison; the score is PSNR in dB, where higher is closer.

| Stretch of the film | Frames | Lowest | Median | Highest |
|---|---|---|---|---|
| The whole film | 805 | 30.5 | 45.3 | identical |
| 0 – 20 s: the opening, the three phones, the Mac, night falling and the count's first second | 600 | 35.0 | 46.8 | identical |
| 20 – 26.1 s: the count in full flow and the end card | 183 | 30.5 | 32.0 | 35.1 |
| 26.1 – 26.8 s: the dive into the hat | 22 | 35.1 | 40.8 | identical |

The frames scored *identical* are the dark ones where the veil covers the picture. The lowest-scoring frames are between about 20.8 and 22.8 s, when the most cards are in flight.

How close the loop is to the master, frame by frame, with the master scaled to the loop's 720 × 405:

| Stretch of the film | Pictures in the loop | Lowest | Median | Highest |
|---|---|---|---|---|
| The whole film | 403 | 28.7 | 39.0 | 50.2 |
| 0 – 20 s | 300 | 33.1 | 40.3 | 50.2 |
| 20 – 26.1 s: the count in full flow and the end card | 92 | 28.7 | 29.5 | 32.7 |
| 26.1 – 26.8 s: the dive into the hat | 11 | 34.2 | 39.1 | 50.2 |

The stretches are film seconds, whatever the order the loop plays them in. These loop scores were measured with a scratch script on 10 December 2026; no file keeps them.
