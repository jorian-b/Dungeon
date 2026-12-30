# Dungeon

Turn-based stealth puzzle game for phones. Godot 4.8, GDScript, no plugins.

[docs/design.md](docs/design.md) is the source of truth for how the game should work. Items marked **Proposed** there are still open: ask before treating them as settled. The plans in `docs/superpowers/plans/` describe finished steps, and their scope limits no longer apply.

## Commands

Godot is not on PATH. In PowerShell:

```powershell
$godot = "C:\Apps\Godot_v4.8-stable_mono_win64\Godot_v4.8-stable_mono_win64_console.exe"
& $godot --headless --path . --import                       # needed after adding a class_name or an asset
& $godot --headless --path . -s tests/run_tests.gd          # the quick tests, 15 to 45 seconds, by how busy the computer is: while you work and before a merge
& $godot --headless --path . -s tests/run_tests.gd -- all   # the slow tests too, about a minute: part of the release check
& $godot --headless --path . -s tests/run_tests.gd -- test_rules.gd:test_backstab   # one file or one test, whichever it is
& $godot --headless --path . -s tests/run_tests.gd -- rooms # solves every room, about a minute: after changing a room, a goal or a rule
& $godot --headless --path . -s tools/release_check.gd      # everything, about six minutes: before a release, or when asked
& $godot --path .                                           # play the game
```

The quick run leaves out the tests in `SLOW` at the top of `tests/run_tests.gd`. They are part of the release check, not of a merge. When you change what one of them covers, which is noted there, run that one by name. Neither the quick run nor `-- all` runs the `ROOM_CHECKS` in that file, which ask of every room of the game whether it is valid and solve each one: they can only start to fail when a room, a rule or the solver changes, so run them (`-- rooms`) after such a change.

The release check updates the turn counter, runs all tests and room checks, and lists what could be better about the rooms and goals. It is not for every commit or merge. With `TEST_TIMES` set in the environment the runner prints how long each test took. It exits 1 if a check fails, a script crashes, or a test makes no checks. The number it prints counts checks, not tests.

A Stop hook (`.claude/hooks/run-tests.sh`) runs the import and the quick tests when game files changed since the last passing run.

The tools, each run with `& $godot --headless --path . -s tools/<name>.gd`:

| Tool | What it does |
|---|---|
| `count_turns.gd` | Works out the fewest turns for every room and character, and writes `src/rules/best_turns.gd` and `src/game/ability_moments.gd`. Run it after changing a room, a character or a rule. |
| `check_rooms.gd` | Tells what every numbered room and boss asks of the player, which level rules it breaks, whether it needs its abilities and whether it is forgiving. Room numbers after `--` check only those. |
| `check_goals.gd` | Tells for every goal whether it is worth a star, or whether you get it without trying. Run it after changing a goal, or a room that has one. |
| `explain_room.gd` | Maps out how to get each star of a room, action by action, and what matters in it: how much longer it takes when you do one thing differently. Run it before writing or changing a hint. Rooms after `--`, such as `2-11`. With `table` as well, a table with a column for every star, for reading. |
| `make_rooms.gd` | Looks for new rooms that keep to the level rules in the design. Its arguments are at the top of the file. |
| `make_skull_rooms.gd` | Looks for side rooms with two goals that each take another plan than getting out. Its arguments are at the top of the file. |
| `find_hard_rooms.gd` | Looks for rooms that are hard to get out of, with a goal that needs another idea, and judges one room with `judge=`. The skill `generate-room` uses it. Its arguments are at the top of the file. |
| `play_room.gd` | Plays a room that `make_rooms.gd` found: add its file after `--`. Not headless. |
| `make_sounds.py` | Makes the sounds in `src/audio/`, partly from the recordings in `tools/recordings/`. Run it with Python, which needs numpy, and ffmpeg; then import. How loud each is stands in `src/game/sounds.gd`. |
| `make_stone_patches.gd` | Makes `src/art/stone_patches.png`, the lighter and darker patches on the walls. |
| `make_rogue.py`, `make_guard.py`, `make_patrol.py`, `make_hunter.py`, `make_bull.py`, `make_ringer.py`, `make_warden.py` | Model the rogue and the enemies, and each writes its own `src/art/<name>.glb`. What they share is in `blender_kit.py`. They run in Blender, not Godot: the command is at the top of each file. Run `--import` and `make_piece_pictures.gd` after it. |
| `make_piece_pictures.gd` | Makes the pictures in `src/art/pieces/` that the builder shows. Run it after changing how a piece looks. Not headless. |

## Phone build

```powershell
& $godot --headless --path . --export-debug Android build/dungeon.apk
& C:\Dev\Utilities\platform-tools\adb.exe install -r build/dungeon.apk
& C:\Dev\Utilities\platform-tools\adb.exe shell am start -n com.dungeon.prototype/com.godot.game.GodotAppLauncher
```

One export at a time: two at once break each other. `build/` is not in git. adb cannot send touches to the test phone, so what needs a finger there is for the user to try. A search that takes a second on this computer takes about three on the phone. The stone shader (`src/art/stone.gdshader`) fills the screen, so every sum in it counts, also in a branch that is not taken: soot and scorch worked out there took F4 from 55 to 15 frames a second. What does not move belongs in a picture that is drawn once (`scorch.gdshader`), or in the vertex shader. Measure on the phone after changing it.

## Git workflow

- Start every piece of work (a feature, fix, set of rooms or art pass) on its own new branch from `main`, with a short name such as `slime-enemy`. Don't commit directly to `main`.
- When the work is done and the quick tests pass, and any slow test or room check that covers what you changed, commit it and merge the branch into `main`. If `main` has moved on, merge it into the branch first and test that.
- Don't merge unfinished work or failing tests. If the merge conflicts and the right answer isn't clear, ask.
- The remote is `origin` on GitHub. Push `main` only when asked.
- Before switching branches, check `git status`. If there are changes you didn't make, another session may be using this folder: leave them alone and work in a separate git worktree.

## Structure

- `src/rules/`: the game logic and the solver. No nodes, scenes or drawing here.
- `src/game/`: input, animation, moving between rooms, and the level builder. Asks `RoomSession` what happens and never decides a rule itself.
- `src/art/`: models built in code with `MeshKit`. The rogue and all enemies are real models, `rogue.glb`, `guard.glb` and so on, made in Blender by `tools/make_<name>.py`: change those scripts, not the files. `src/game/flow.gd` moves the cloth of the rogue, `src/game/heft.gd` rocks the guard and the Warden, and `src/game/gait.gd` makes the patrol sway, the hunter leap and the bull squash.
- `rooms/NN.txt`: the rooms of the rogue. `rooms/two_tiles/` holds those of the second character.
- `tools/`: scripts for making and checking rooms. Not part of the game.
- `tests/test_*.gd`: every `test_*(t)` method runs automatically and reports with `t.check(condition, message)`.
  No test knows the game's rooms, their numbers, their order or what is in them, and none judges a room: tests are about how the code behaves. A test plays in a room it writes itself, in one of the `EXAMPLES` in `tests/helper.gd`, or in the tests' own floors and rooms (`tests/campaign.gd` and `tests/rooms/`), which the runner puts in place of the game's before every test. Only the room checks look at the game's rooms, and they ask the same of every room without knowing any of them.
  Use the smallest room that shows what the test is about, a few tiles written in the test itself: `"S..E\n.R.."` proves the same as a room of 5 by 7 in milliseconds instead of seconds. Solving a full room, or searching it for a way with a goal, is what makes a test slow. To get to a moment late in a room, set up that state (`state.enemies[0].hits = 1`) instead of playing up to it. A test that needs many different rooms or states, because it holds two ways to work something out against each other, is the exception. `TEST_TIMES` shows what each test costs.

Two things in `src/rules/` look alike and are not:

- `Solver` finds a way to win and is what the room tests and tools use.
- `TurnSearch` (through `Solver.fewest_turns`) finds only in how few turns a room can be won, much faster. The builder uses it for its verdict and `count_turns.gd` for the turn counter.

## Rules for the code

- GDScript only, no C#. Static types on all functions.
- No randomness in `src/rules`: the same moves always give the same result. Visual effects may use it.
- `Rules` never changes the state it is given. It returns a new one, or null if the action is not allowed.
- A new field in `RoomState` or `EnemyState` must also go in `copy()`. If it affects what happens next, it must go in `RoomState.key()` and in `RoomState.code()` too, or the solver and the search give wrong answers. `tests/test_rules.gd` checks both.
- In an enemy's turn, ask where the hero is through `Rules._hero_at`, never by reading `room.hero`. `Rules.turn_without_hero` relies on that to tell on which tiles the hero would have changed the turn, and `TurnSearch` relies on that in turn.
- Commit the `.uid` file that Godot creates next to each script and shader.

## Rooms

The numbered rooms are all exactly 5 wide and 7 high. A room that a player built can be up to 10 by 14. One character per tile:

| Tile | Meaning |
|---|---|
| `#` `.` `x` | wall, floor, spikes |
| `o` `=` | pressure plate, gate (open while someone stands on a plate; without a plate, once the boss is beaten) |
| `C` `c` | crust on lava: whole, cracked. Whole crust cracks once someone steps off it, cracked crust melts away, and then nobody can go there |
| `S` `E` | hero, exit (exactly one of each) |
| `U R D L` | guard facing up, right, down, left |
| `u r d l` | patrol |
| `^ > v <` | hunter |
| `B` `T` | the bosses: bull, Bell Ringer |

After an empty line, a room can list:

- ability uses: `shadow_step 1`, `noise 1`, `distract 1`. The rogue has the first two.
- what stands between two tiles: `divider 2 3 right wall` or `divider 2 3 down gate`.
- another character than the rogue: `hero two_tiles`.

Enemies act in reading order: left to right, top to bottom.

To add a room, create the file with the next free number and put that number in `ROOMS` in `src/game/floors.gd`, at the place where it is played. A room keeps the number of its file, so the order of play is not the order of the numbers. The bosses are rooms 101 and up. Write its hint in `src/game/hints.gd`: the opening of the way out, for whoever is stuck, and one for each of its goals. Map the room out with `tools/explain_room.gd` first: a hint is about something that matters there, never about a choice that costs nothing. After changing a room or a goal, check that its hints are still true: no test can tell. A hint opens after one failed try in a debug build and after five in a released one. Then run `tools/count_turns.gd`, which updates the turn counter, and `-- rooms`, which checks that every room file is valid: it reads, it can be won, it has a hint, and the game gets to it. What a room asks of the player (the tricks it needs, whether each ability is needed, whether a bad plan can doom you) is not a test: `tools/check_rooms.gd` tells it, and the release check lists it.

## The level builder

The hammer on the start screen opens it (`src/game/builder.gd`). A player's rooms are kept as the same text as the game's rooms, in `user://built_rooms.cfg` (`BuiltRooms`), and are only on that device. `RoomDraft` is the room being edited and writes that text.
