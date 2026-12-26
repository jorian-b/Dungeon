# Level Builder Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Players make, test and keep their own rooms on the device, from a hammer square on the start screen.

**Architecture:** A built room is room text, the same as the files in `rooms/`. `RoomDraft` holds the room being edited as a grid of symbols and always stays a valid room; `RoomWriter` and `RoomParser` turn it into text and back. `Builder` is a screen made in code (like `FloorMap`) that lies over the normal `RoomView` and turns taps into tiles. `main.gd` opens it and plays a draft with the real rules.

**Tech Stack:** Godot 4.8, GDScript, the existing `RoomView`, `RoomParser`, `Solver`.

**Spec:** `docs/superpowers/specs/2026-12-26-level-builder-design.md`

## Global Constraints

- GDScript only, static types on all functions. Comments in the plain style of the code around them.
- Width 1 to 5, height 1 to 7 (`RoomParser.MAX_SIZE`), at least 2 tiles. Shadow steps and noises 0 to 9.
- Always exactly one `S` and one `E`.
- Saved rooms live in `user://built_rooms.cfg`. The tests use another file per process, as with `Progress`.
- Built rooms are played as the rogue, with no number, lessons, floor map mark or progress.
- Buttons: `focus_mode = FOCUS_NONE`, theme of `menu`, sizes a thumb can hit (at least 104 high).
- Commit the `.uid` of every new script and the `.import` of the new icon. Run `--import` after adding a `class_name`.
- No commits unless Jorian asks. Run the tests after every task:
  `$godot --headless --path . --import; $godot --headless --path . -s tests/run_tests.gd` → `N passed, 0 failed`,
  with `godot=C:/Apps/Godot_v4.8-stable_mono_win64/Godot_v4.8-stable_mono_win64_console.exe`.

## Review Focus

1. Any run of taps and resizes must leave a room the parser accepts. (Task 3: random edits always parse.)
2. Shrinking with the start or exit in the part that is cut off, down to 1 by 2. (Task 3.)
3. After a test, choosing the rogue and Play goes to the rogue's own room, not back into the built one; the draft is as it was. (Task 6.)
4. A save file that is missing, or holds text the parser no longer accepts: no crash, that room is skipped. (Task 2.)
5. Quick edits while the check runs: the line only ever shows the answer for the room as it is now. (Task 5.)
6. Deleting the open room or the last room: another opens, or a new one is made. (Task 5.)
7. Renaming to nothing keeps the old name; a long name is cut at 24 characters. (Task 2.)

---

### Task 1: Room to text, and a search with a limit

**Files:**
- Create: `src/rules/room_writer.gd`, `tests/test_room_writer.gd`
- Modify: `src/rules/solver.gd`, `tests/test_tools.gd` (or where Solver is tested)

**Interfaces:**
- Produces: `RoomWriter.write(room: RoomState) -> String` (for a room at its start);
  `Solver.fewest_turns(start: RoomState, most_states: int) -> int` with `Solver.NO_WAY := -1`, `Solver.TOO_BIG := -2`.

- [ ] **Step 1: Failing tests**
  - `test_every_room_survives`: for every file in `res://rooms` and `res://rooms/two_tiles`, `write(parse(text))` parses, and writing that again gives the same text; size, walls, spikes, plates, gates, hero, exit, `key()` and `kit` equal the original's.
  - `test_text`: `write(parse("S.#\nxo=\nUd<\nBTE\n\nnoise 2\nshadow_step 1"))` is `"S.#\nxo=\nUd<\nBTE\n\nshadow_step 1\nnoise 2\n"`; a room without abilities has no empty line after the grid; a `two_tiles` room ends with `hero two_tiles`.
  - `test_fewest_turns`: `"S..E"` → 3; `"S#E"` → `NO_WAY`; room 09 with `most_states` 50 → `TOO_BIG`.
- [ ] **Step 2: Run, see them fail.**
- [ ] **Step 3: Implement.** The writer uses the inverse of `RoomParser.ENEMIES` (bull `B` and ringer `T` whatever they face). Kit lines in the order `shadow_step`, `distract`, `noise`, only those above 0. `fewest_turns` reuses `_explore(start, true, most_states)`.
- [ ] **Step 4: Run all tests, pass.**

### Task 2: Saved rooms

**Files:**
- Create: `src/game/built_rooms.gd`, `tests/test_built_rooms.gd`
- Modify: `tests/run_tests.gd` (own `BuiltRooms.path` per process, removed afterwards, next to `Progress.path`)

**Interfaces:**
- Produces, all static on `BuiltRooms`:
  - `path := "user://built_rooms.cfg"`, `NAME_LENGTH := 24`
  - `NEW_ROOM := "....E\n.....\n.....\n.....\n.....\n.....\n..S..\n"`
  - `all() -> Array[Dictionary]`: `{id: int, name: String, text: String}`, oldest first, only rooms the parser accepts
  - `add(text := NEW_ROOM) -> int`: the new id; named "My room N" with the lowest N not in use
  - `save(id: int, text: String)`, `rename(id: int, name: String)`, `remove(id: int)`
  - `last() -> int` and `set_last(id: int)`: the room that was open; -1 if none or it is gone

- [ ] **Step 1: Failing tests:** add twice gives "My room 1" and "My room 2" and both come back from `all()` in a fresh call; save changes the text; rename to `"  "` keeps the name, to 40 characters keeps the first 24; remove then add reuses the free name; a stored text `"S"` is left out of `all()`; with no file `all()` is empty and `last()` is -1; `last()` of a removed room is -1.
- [ ] **Step 2: Run, fail.** **Step 3: Implement** with `ConfigFile`, one section per id. **Step 4: Run all, pass.**

### Task 3: The room being edited

**Files:**
- Create: `src/game/room_draft.gd`, `tests/test_room_draft.gd`

**Interfaces:**
- Consumes: `RoomParser.parse`, `RoomWriter.write`.
- Produces `RoomDraft` (RefCounted):
  - `const PIECES: Array[String] = [".", "#", "x", "o", "=", "S", "E", "D", "d", "v", "B", "T"]`
  - `const NAMES: Dictionary[String, String]`: Floor, Wall, Spikes, Plate, Gate, Start, Exit, Guard, Patrol, Hunter, Bull, Ringer
  - `var size: Vector2i`, `var shadow_steps: int`, `var noises: int`
  - `static func from_text(text: String) -> RoomDraft` (null if the parser refuses it)
  - `func to_text() -> String`, `func to_room() -> RoomState`
  - `func symbol_at(tile: Vector2i) -> String`
  - `func place(tile: Vector2i, piece: String) -> bool`: false if nothing changed
  - `func resize(to: Vector2i) -> void`
  - `func set_kit(shadow: int, noise: int) -> void` (clamped 0 to 9)

Rules of `place`:
- On the tile of `S` or `E`: nothing happens, whatever the piece.
- `S` or `E` elsewhere: the old one becomes floor.
- `D`, `d` or `v` on an enemy of the same kind: it turns a quarter clockwise (down, left, up, right). Otherwise it is placed facing down.
- The same piece on itself (wall on wall): nothing changes.

Rules of `resize`: clamp to 1..5 by 1..7 and to at least 2 tiles (1 by 1 becomes 1 by 2). New tiles are floor. A start or exit that is cut off goes to the nearest tile left (fewest steps, then reading order) that is floor; if no floor is left, to the nearest tile that is not the other one, replacing what is there.

- [ ] **Step 1: Failing tests,** one per rule above with exact rooms, plus: `from_text(text).to_text()` round-trips room 14 with its abilities; `"S....\n.....\n....E"` resized to (1, 1) is `"S\nE\n"`; `"##S\n##E"` resized to (2, 2) keeps one `S` and one `E`; 300 seeded random `place`/`resize`/`set_kit` calls, `RoomParser.parse(to_text())` never null.
- [ ] **Step 2: Run, fail.** **Step 3: Implement** on a `Dictionary[Vector2i, String]` of symbols. **Step 4: Run all, pass.**

### Task 4: Which tile is under a finger

**Files:**
- Modify: `src/game/room_view.gd`, `tests/test_main.gd`

**Interfaces:**
- Produces: `RoomView.tile_at(at: Vector2) -> Variant`: the `Vector2i` under this point of the screen, or null outside the room. `RoomView.room_below := 0.0`: extra tiles of space the camera leaves under the room, for a taller panel; `_fit_camera` uses it and shifts the room up by it.

- [ ] **Step 1: Failing test** `test_tile_under_a_point`: in a 3 by 4 room, for every tile `tile_at(tile_screen_position(tile)) == tile`; `tile_at(Vector2(2, 2))` is null; both still hold with `room_below = 3.0` after `show_room`.
- [ ] **Step 2: Run, fail.** **Step 3: Implement** with the same ray onto `Plane.PLANE_XZ` as `is_in_dungeon`. **Step 4: Run all, pass.**

### Task 5: The builder screen

**Files:**
- Create: `src/game/builder.gd`, `tests/test_builder.gd`

**Interfaces:**
- Consumes: `RoomDraft`, `BuiltRooms`, `RoomView.tile_at`, `RoomView.show_room`, `RoomView.room_below`, `Solver.fewest_turns`.
- Produces `Builder` (Control, full rect, made in `_init` like `FloorMap`):
  - `signal test_asked(room: RoomState, title: String)`, `signal closed`
  - `var view: RoomView`, `var screen: MarginContainer` (for the cutout margins)
  - `var draft: RoomDraft`, `var room_id: int`, `var piece := "#"`
  - `var piece_buttons: Dictionary[String, Button]`, `var verdict: Label`, `var test_button`, `back_button`, `rooms_button`, `copy_button`, `edit_button: Button`
  - `signal checked` (after the verdict line changed)
  - `func open() -> void`: shows the room of `BuiltRooms.last()`, else the newest, else a new one
  - `func resume() -> void`: back from a test, same draft
  - `func show_edit_only(on: bool) -> void`: during a test only the "Edit" button stays
  - `func tap(tile: Vector2i) -> void`: places `piece`, saves, shows, checks again
  - `const CHECK_LIMIT := 60000`, `const CHECK_DELAY := 0.3`

Behaviour:
- The control stops the mouse, so nothing under it moves the hero. A press on the room places a piece; moving on with the finger down paints the next tiles, but only a press turns an enemy.
- Top: Back, the room's name. Bottom panel as in the spec: verdict line, width and height with − and +, shadow steps and noises with − and +, the twelve pieces in two rows of six (the chosen one with the `CHOSEN` style), then Test, Rooms, Copy.
- After every change: `BuiltRooms.save`, `view.show_room(draft.to_room())`, and the check starts again after `CHECK_DELAY`. The check runs on `WorkerThreadPool` on a copy of the room; one at a time; an answer for an older room is thrown away and the check runs again. The line reads "Checking…", then "Can be won in N turns", "Can't be won" or "Too big to check".
- Rooms: a panel over the builder with one row per saved room (name opens it; Rename swaps the name for a `LineEdit`; Delete asks "Sure?" on the same button and deletes on the second tap), "New room" and "Close". Deleting the open room opens the newest that is left, or a new one.
- Copy: `DisplayServer.clipboard_set(draft.to_text())`, and the verdict line says "Copied" until the next change.
- Test emits `test_asked(draft.to_room(), name)`. Back emits `closed`.

- [ ] **Step 1: Failing tests** (scene from `main.tscn`, a `Builder` added by hand with `view` set, own `BuiltRooms.path`):
  - `test_first_time`: `open()` with no saved rooms makes "My room 1", 5 by 7, and saves it.
  - `test_tap_places`: choose Wall, tap the screen position of tile (1, 1) with the mouse helpers → `draft.symbol_at` is `#`, the saved text has it, the hero in `view` did not move and `game.session` is untouched.
  - `test_paint_and_turn`: a drag over three tiles walls all three; a drag with Guard over a guard does not turn it, a second tap does.
  - `test_verdict`: after `await builder.checked`, a walled-off exit reads "Can't be won", opening it reads "Can be won in N turns" with N from `Solver.fewest_turns`; two changes in a row end on the answer for the second.
  - `test_rooms_list`: new room, rename, delete the open one → the other is open; delete that → a fresh "My room 1".
  - `test_copy`: the clipboard holds `draft.to_text()` (skip the check where `DisplayServer.has_feature(FEATURE_CLIPBOARD)` is false).
  - `test_fits`: at 1080 by 1920 the screen's combined minimum size fits, and no tile of a 5 by 7 room lies under the bottom panel or the top row.
- [ ] **Step 2: Run, fail.** **Step 3: Implement.** Pick `room_below` so `test_fits` holds. **Step 4: Run all, pass.**

### Task 6: The hammer square, and testing a room

**Files:**
- Create: `src/art/icons/hammer.svg` (128 by 128, `#fff5de`, same flat style as `cog.svg`)
- Modify: `src/game/hero_picker.gd`, `src/game/main.gd`, `scenes/main.tscn` (unique names for `StealthHeading`, `StealthText`, `AbilitiesHeading`), `tests/test_main.gd`

**Interfaces:**
- Consumes: everything `Builder` produces.
- Produces: `HeroPicker.build_square: Button`, `signal build`; `main.builder: Builder`, `main.play_built(room: RoomState, title: String)`.

Behaviour:
- The last of the six squares shows the hammer, is not disabled and joins the button group. `squares` still holds only characters. While it is chosen: the big picture shows the hammer, name "Builder", text "Make your own rooms and try them.", the stealth and abilities parts are hidden, and the play button reads "Build"; `pick()` hides the screen and emits `build`. Choosing a character, or `open(hero_id)`, turns everything back and the button reads "Play".
- `main`: the builder is added as a sibling of `floor_map` with the menu's theme and its `screen` in `_avoid_cutout`. `build` → the game's own buttons and title (`_screen`) hide, `view.stairs_down = false`, `builder.open()`. `closed` → `_open_heroes()`.
- `play_built`: `_screen` shows, `_room_number = 0`, `_testing = true`, title is the room's name, `%Floor` reads "Your room", no boss icon, no lesson cards, `start_room`, `view.enter`, `builder.show_edit_only(true)`. The Edit button sits where it covers no other button.
- Winning while testing: after the usual 0.6 s, back to the builder (`builder.resume()`), no "All rooms done". Edit does the same at once.
- `load_room` and `_open_heroes` end the test (`_testing = false`, builder hidden). `choose_hero` only keeps the current room when it is not a test. Keys do nothing while the builder is open.

- [ ] **Step 1: Failing tests** in `test_main.gd`:
  - `test_hammer_square`: tap `build_square` → button text "Build", `%HeroName` "Builder", abilities hidden; tap the rogue → "Play" and the abilities back; `test_start`'s "fits on a short phone" also holds with the hammer chosen.
  - `test_build_and_test`: hammer, Build → builder visible, `_screen` hidden, an arrow key moves nothing. Build `"S.E"` by `from_text`, press Test → `_title.text` is the room's name and `Progress.room("rogue")` is unchanged; two moves right → after settling the builder is back with the same `draft.to_text()` and no "All rooms done".
  - `test_edit_leaves_test`: Test, one move, Edit → builder back, draft unchanged.
  - `test_rogue_after_testing`: Test, settings, Main menu, choose the rogue, Play → `_title.text == "Room 1"`, builder and Edit button hidden.
- [ ] **Step 2: Run, fail.** **Step 3: Implement.** **Step 4: Run all, pass.**
- [ ] **Step 5: Look at it.** Run the game at 1080 by 1920, take screenshots of the start screen with the hammer chosen, the builder with a 5 by 7 and a 2 by 2 room, the rooms list, and a test. Fix what overlaps or is unreadable.
