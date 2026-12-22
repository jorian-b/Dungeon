# Rogue Prototype Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Six playable rogue rooms with guards, patrols, chasing hunters and spikes, to find out whether the puzzle is fun.

**Architecture:** The rules are plain GDScript objects with no scene nodes: a state plus an action gives a new state. A solver uses those rules to check every room. The 3D scene only reads states and animates the change between them.

**Tech Stack:** Godot 4.8, GDScript, no plugins.

**Spec:** `docs/design.md` (build order step 1)

## Global Constraints

- GDScript only, no C#. Static types on all functions.
- The six rooms are 5 wide and 7 high. The parser accepts smaller ones, for tests. Portrait, 1080 x 1920 base size.
- No abilities, stealth, returning to a post, knight, mage, slime, sound, saving or final art.
- One hit kills. No randomness: the same moves always give the same result.
- Godot: `C:\Apps\Godot_v4.8-stable_mono_win64\Godot_v4.8-stable_mono_win64_console.exe`, written as `$godot` below.
- Run tests: `& $godot --headless --path . -s tests/run_tests.gd`. Success prints `0 failed` and exits 0.

## Exact rules

- Order of a turn: hero, exit check, enemies in list order, turn counter +1, spikes.
- Swiping into a wall, the room edge, or an enemy that is not facing away changes nothing and uses no turn.
- Backstab: the swipe direction equals the enemy's facing. The enemy dies and the hero moves onto its tile.
- Guard: attacks if the hero is on the tile in front. Otherwise does nothing.
- Patrol: attacks if the hero is on the tile in front. Otherwise moves forward. If blocked by a wall, edge, enemy or the exit, it turns around, which takes its turn.
- Hunter: sees in a straight line the way it faces, until a wall or another enemy blocks the view. Each turn, the first rule that applies:
  1. Hero on the tile in front: attack.
  2. Hero in view: remember the hero's tile, set mode CHASING, move one tile forward.
  3. CHASING or LOST and not yet on the remembered tile: set mode LOST, move one tile forward. If it saw the hero step sideways off the remembered tile, it turns that way on arrival, in the same turn.
  4. LOST and on the remembered tile: look up, right, down, left. If the hero is in view one way, face that way and set mode CHASING, otherwise set mode CALM. This takes its turn.
  5. CALM: do nothing.
  - If the tile it wants to enter is blocked by an enemy or the exit, it stays put. Hunters do not avoid spikes.
- Spikes start down and are up when the turn counter is odd. When up, they kill anything on them.
- After winning or dying, no action does anything. Undo still works.

Room files are text, one character per tile: `#` wall, `.` floor, `S` hero, `E` exit, `x` spikes, `U R D L` guard facing up/right/down/left, `u r d l` patrol, `^ > v <` hunter.

## Review Focus

- Swiping again while pieces are still moving: the swipe is ignored, never half-applied (Task 4).
- Pressing undo at the start of a room: nothing happens (Task 3).
- A slightly shaky tap: counts as a tap, not a swipe (Task 4).
- Pressing undo or restart: never also counts as a move or wait (Task 4).
- A badly written room file: a clear error naming the problem, not a crash (Task 1).

---

### Task 1: Project, test runner and room loading

**Files:**
- Create: `project.godot`, `.gitignore`, `tests/run_tests.gd`, `src/rules/enemy_state.gd`, `src/rules/room_state.gd`, `src/rules/room_parser.gd`
- Test: `tests/test_room_parser.gd`

**Interfaces:**
- Produces:
  - `EnemyState`: `enum Kind { GUARD, PATROL, HUNTER }`, `enum Mode { CALM, CHASING, LOST }`, `mode: Mode`, `target: Vector2i`, `id: int`, `kind: Kind`, `pos: Vector2i`, `facing: Vector2i`
  - `RoomState`: `enum Status { PLAYING, WON, DEAD }`, `size: Vector2i`, `walls: Dictionary`, `spikes: Dictionary` (both keyed by `Vector2i`), `exit: Vector2i`, `hero: Vector2i`, `enemies: Array[EnemyState]`, `turn: int`, `status: Status`, `spikes_up() -> bool`, `copy() -> RoomState`, `key() -> String` (hero, enemies with facing, mode and target, turn parity, status)
  - `RoomParser.parse(text: String) -> RoomState`; returns `null` on error and sets `RoomParser.last_error: String`
  - Up is `Vector2i(0, -1)`

- [ ] **Step 1:** Run `git init`. Create `project.godot` (name "Dungeon", portrait, 1080 x 1920, stretch mode `canvas_items`, mobile renderer) and a `.gitignore` containing `.godot/`, `build/` and `*.keystore`.
- [ ] **Step 2:** Write `run_tests.gd` (extends `SceneTree`). It loads every `tests/test_*.gd`, calls each `test_*` method with itself as the argument, offers `check(condition: bool, message: String) -> void`, prints failures and `N passed, M failed`, and exits 1 if any failed.
- [ ] **Step 3:** Write the failing tests:

```gdscript
func test_reads_room(t) -> void:
	var s := RoomParser.parse("S.#\nxRE")
	t.check(s.size == Vector2i(3, 2), "size")
	t.check(s.hero == Vector2i(0, 0), "hero")
	t.check(s.exit == Vector2i(2, 1), "exit")
	t.check(s.walls.has(Vector2i(2, 0)), "wall")
	t.check(s.spikes.has(Vector2i(0, 1)) and not s.spikes_up(), "spikes start down")
	t.check(s.enemies[0].kind == EnemyState.Kind.GUARD, "guard")
	t.check(s.enemies[0].facing == Vector2i(1, 0), "guard faces right")

func test_rejects_bad_rooms(t) -> void:
	for bad in ["", "..E", "S..", "SSE", "S.E\n..", "S?E", "S....E"]:
		t.check(RoomParser.parse(bad) == null, "rejects: " + bad)
		t.check(RoomParser.last_error != "", "explains: " + bad)
```

- [ ] **Step 4:** Run `& $godot --headless --path . --import`, then the tests. Expected: failures, because the parser is missing.
- [ ] **Step 5:** Implement the three rules files.
- [ ] **Step 6:** Run the tests. Expected: `0 failed`.
- [ ] **Step 7:** Commit: `add project, test runner and room loading`.

### Task 2: Turn rules

**Files:**
- Create: `src/rules/rules.gd`
- Test: `tests/test_rules.gd`

**Interfaces:**
- Consumes: `RoomParser.parse`, `RoomState`, `EnemyState`
- Produces: `Rules.WAIT := Vector2i.ZERO`; `Rules.step(state: RoomState, action: Vector2i) -> RoomState`. Returns a new state, or `null` if the action is not allowed. Never changes the input state.

- [ ] **Step 1:** Write the failing tests. `play(room, moves)` parses a room and applies a string of `u r d l w`, failing if any action returns `null`. `R` is `Vector2i(1, 0)`.

| Test | Room | Moves | Expect |
|---|---|---|---|
| `test_exit_wins` | `SE` | `r` | WON |
| `test_exit_beats_guard` | `SEL` | `r` | WON |
| `test_wall_refused` | `S#E` | step `R` | `null` |
| `test_edge_refused` | `S.E` | step up | `null` |
| `test_backstab` | `SR.E` | `r` | no enemies, hero (1, 0), PLAYING |
| `test_no_front_stab` | `SLE` | step `R` | `null` |
| `test_guard_kills` | `S.LE` | `r` | DEAD |
| `test_no_side_stab` | `SU.E` | step `R` | `null` |
| `test_patrol_walks` | `r..#` / `S..E` | `w` | patrol at (1, 0) |
| `test_patrol_turns` | `r#` / `SE` | `w` | patrol at (0, 0), facing left |
| `test_patrol_kills` | `S.l.E` | `w`, `w` | DEAD |
| `test_spikes_kill` | `Sx.E` | `r` | DEAD |
| `test_spikes_timed` | `Sx.E` | `w`, `r` | PLAYING, hero (1, 0) |
| `test_spikes_kill_enemy` | `rx..` / `S..E` | `w` | no enemies |
| `test_hunter_chases` | `S..<E` | `w` | hunter at (2, 0), CHASING |
| `test_hunter_catches` | `S.<E` | `w`, `w` | DEAD |
| `test_hunter_wall` | `S#<E` | `w` | hunter at (2, 0), CALM |
| `test_hunter_blind_behind` | `S.>.E` | `w` | hunter at (2, 0), CALM |
| `test_hunter_finds_again` | `S..<` / `.##E` | `w`, `d`, `w`, `w` | hunter at (0, 0), facing down, CHASING |
| `test_hunter_gives_up` | `S..<` / `.###` / `..E#` | `w`, `d`, `d`, `r` | hunter at (0, 0), CALM, PLAYING |
| `test_hunter_lured` | `Sx<E` | `w` | no enemies, PLAYING |
| `test_finished_room` | `SE` | `r`, then step `R` | `null` |

Also `test_input_unchanged`: after `Rules.step`, the original state's `key()` is the same as before.

- [ ] **Step 2:** Run the tests. Expected: the new tests fail.
- [ ] **Step 3:** Implement `Rules.step` following "Exact rules".
- [ ] **Step 4:** Run the tests. Expected: `0 failed`.
- [ ] **Step 5:** Commit: `add turn rules`.

### Task 3: Undo, solver and six rooms

**Files:**
- Create: `src/rules/room_session.gd`, `src/rules/solver.gd`, `rooms/01.txt` to `rooms/06.txt`
- Test: `tests/test_session.gd`, `tests/test_rooms.gd`

**Interfaces:**
- Consumes: `Rules.step`, `RoomParser.parse`
- Produces:
  - `RoomSession.new(start: RoomState)`, `state: RoomState`, `act(action: Vector2i) -> bool`, `undo() -> bool`, `restart() -> void`
  - `Solver.solve(start: RoomState) -> Array[Vector2i]`: shortest solution, empty if there is none. Breadth-first search, with visited states tracked by `key()`.
  - `Solver.can_get_stuck(start: RoomState) -> bool`: true if some reachable state is still PLAYING but has no solution

- [ ] **Step 1:** Write the failing session tests: undo at the start returns `false` and changes nothing; undo after dying returns to the state before the fatal move; restart returns to the start state; a refused action returns `false` and adds nothing to undo.
- [ ] **Step 2:** Write the failing solver tests: `SE` gives one move; `S#E` gives an empty result. `can_get_stuck` is false for `S.E` and true for `S#E`.
- [ ] **Step 3:** Implement both and run the tests. Expected: `0 failed`.
- [ ] **Step 4:** Write the failing room tests. Every room parses, is solvable, and meets its row:

| Room | Teaches | Contains | Shortest solution |
|---|---|---|---|
| 01 | Moving, staying out of a guard's sight | 1 guard | 5 to 10 moves |
| 02 | Backstab | 1 guard; unsolvable if the guard is replaced by a wall | 6 to 14 |
| 03 | Timing a patrol | 1 patrol | 7 to 18 |
| 04 | Timing spikes | 2 or more spikes, no enemies | 7 to 18 |
| 05 | Escaping a hunter | 1 hunter | 7 to 16 |
| 06 | Everything | 1 hunter, 1 guard or patrol, 1 or more spikes | 10 to 22 |

For rooms 03 to 06, also check that the shortest solution is longer than it would be with all enemies and spikes removed, so the danger matters. For rooms 05 and 06, `can_get_stuck` must be true, so a bad plan can leave you doomed before you are caught, as in Snakebird.

- [ ] **Step 5:** Design the rooms until the tests pass.
- [ ] **Step 6:** Commit: `add undo, solver and six rooms`.

### Task 4: Playable scene

**Files:**
- Create: `scenes/main.tscn`, `src/game/main.gd`, `src/game/room_view.gd`, `src/game/swipe_input.gd`
- Modify: `project.godot` (main scene; mouse emulates touch)
- Test: `tests/test_swipe.gd`

**Interfaces:**
- Consumes: `RoomSession`, `RoomParser.parse`
- Produces:
  - `SwipeInput.classify(from: Vector2, to: Vector2) -> Vector2i`: under 40 px is `Vector2i.ZERO` (a tap), otherwise the direction of the longer axis
  - `RoomView.show_room(state: RoomState) -> void`, `RoomView.animate_to(state: RoomState) -> void`, `RoomView.busy: bool`

- [ ] **Step 1:** Write the failing swipe tests: (0, 0) to (100, 20) is right; (0, 0) to (10, -90) is up; (0, 0) to (12, 9) is a tap.
- [ ] **Step 2:** Implement `SwipeInput` and run the tests. Expected: `0 failed`.
- [ ] **Step 3:** Build `RoomView` from basic shapes with matte colours: capsule hero with two eyes, box enemies with two eyes and a clear nose on the facing side, cone spikes that rise and sink, a bright exit tile. The camera is orthographic, tilted 55 degrees down with no sideways rotation, so swiping up always moves up. It fits the whole room on screen. Moves take 0.12 seconds.
- [ ] **Step 4:** Build `main.gd`. Swipes move, tapping the hero waits, and tapping anywhere else does nothing. Large Undo and Retry buttons sit at the bottom, inside the phone's safe area. Handle touches in `_unhandled_input`, so buttons never count as moves. Ignore all input while `RoomView.busy`. Arrow keys, Space, Z and R also work on the PC.
- [ ] **Step 5:** When the hero is hit, its eyes turn into crosses, it stays on its tile, and a large "Retry" button appears that restarts the room. Undo still works. A chasing hunter shows "!" and a lost one shows "?" above its head. Beaten enemies also get crosses for eyes, then fade out. Winning loads the next room after 0.6 seconds. After room 06, show "All rooms done" and a "Play again" button.
- [ ] **Step 6:** Run the game with `& $godot --path .` and check: all six rooms can be finished, knockouts, Retry and undo work, fast repeated swipes never break the room, and the buttons never cause a move. Take a screenshot of each room.
- [ ] **Step 7:** Commit: `add playable scene`.

**Stop here: the user plays it on the PC.**

### Task 5: Android phone

**Files:**
- Create: `export_presets.cfg`

Needs the user's OK first, because it installs software: the Android SDK, a Java JDK and Godot's 4.8 export templates. The user also turns on USB debugging on the phone.

- [ ] **Step 1:** Check which of these are already present. Ask before downloading the rest, giving source and size.
- [ ] **Step 2:** Add an Android debug preset, package `com.example.dungeon`, arm64, no extra permissions, with `include_filter="rooms/*.txt"`. Without that filter the rooms are left out of the app.
- [ ] **Step 3:** Run `& $godot --headless --path . --export-debug "Android" build/dungeon.apk`. Expected: the file exists and there are no errors.
- [ ] **Step 4:** Install with `adb install -r build/dungeon.apk`. Check on the phone: swipes feel right, buttons are easy to reach, and nothing sits under the camera cutout.
- [ ] **Step 5:** Commit: `add android export`.

**Stop here: decide whether it is fun before adding abilities.**
