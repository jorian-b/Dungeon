# Alive Scene Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The room moves while the player thinks: characters idle, air and light drift, and small creatures live in and on the walls.

**Architecture:** Everything moves itself in `_process`, as `Torch` does today. Idle motion gets its own node above the body so it never fights the turn, strike and fall tweens. Critter placement is decided by a pure, seeded function so it can be tested without drawing.

**Tech Stack:** Godot 4.8, GDScript, `CPUParticles3D`, the existing `MeshKit`.

**Spec:** `docs/superpowers/specs/2026-12-22-alive-scene-design.md`

## Global Constraints

- GDScript only, static types on all functions. Nothing in `src/rules` changes.
- Bodies never rotate while idle. Only heads look around, and only for a hunter in `Mode.LOST`.
- Critters stay off walkable tiles, are far smaller than a character, and use dull colours. Mouse eyes are never `CharacterArt.GLOW`.
- The marking pulse changes brightness only, never pattern or colour.
- At most one extra light per patrol.
- Placement is seeded per room (same room, same look). Timing may use `randf()`.
- Commit the `.uid` of every new script and shader. Run `--import` after adding a `class_name`.
- No commits unless Jorian asks. Run the tests after every task:
  `& $godot --headless --path . --import; & $godot --headless --path . -s tests/run_tests.gd` → `N passed, 0 failed`.

## Review Focus

1. Undo or retry mid-animation: pieces are rebuilt while the dungeon and its critters are kept. Expect no errors and mouse eyes that match the new positions. (Test in Task 5.)
2. A knocked-out or flying piece: idle motion must stop, or the body drifts off its pose. (Test in Task 1.)
3. Shadow step scales the hero to 0.05 and back: the landing squash must not leave the scale off `Vector3.ONE`. (Test in Task 2.)
4. Rooms smaller than 5 by 7, or with no wall that faces a floor tile: no crevices, no errors. (Test in Task 4.)
5. Exit not on the top row or in a corner: no torches there today, so embers and dust must not assume two torches. (Test in Task 3.)

---

### Task 1: Characters idle

**Files:**
- Modify: `src/art/character_art.gd`, `src/game/piece_view.gd`
- Test: `tests/test_characters.gd`

**Interfaces — produces:**
- `CharacterArt.dangle: ArrayMesh` — the part that swings (rogue: scarf tail, patrol: lantern; null for guard and hunter). Remove those shapes from `body`.
- `CharacterArt.dangle_at: Vector3` — its pivot in body space.
- `CharacterArt.glow: Color` — light of the dangling part; alpha 0 means none. Patrol: `Color("ffcf7a")`.
- `CharacterArt.sway: float` — idle amount. Rogue 1.0, patrol 0.8, hunter 0.7, guard 0.35.
- `CharacterArt.blinks: bool` — true for the skeletons without glowing eyes and for the rogue; false for the hunter, whose eyes pulse instead.
- `PieceView.idle(delta: float) -> void` — one frame of idle motion; `_process` calls it.
- `PieceView._idle: Node3D` — sits between the piece and `_body`. All idle motion goes here, on `_head`, `_dangle` and the eyes. Never on `rotation.y` of the piece, `_idle` or `_body`.

Behaviour: bob `_idle.position.y` by up to `0.015 * sway` and lean by up to `0.03 * sway` rad on x/z, with a per-piece random phase and speed (0.8 to 1.2). Dangle swings up to 0.25 rad. Blink: eyes scale y to 0.1 for 0.1 s every 2 to 6 s. Hunter eye colour pulses between `GLOW` and `GLOW.lightened(0.4)`. `set_mark` stores the mode: `CHASING` leans `_idle.rotation.x` to 0.18; `LOST` swings `_head.rotation.y` ±0.6. `_show_crosses` stops it all: `set_process(false)` and `_idle.transform = Transform3D.IDENTITY`. The patrol gets one `OmniLight3D` on the dangle: range 1.6, energy 0.6, no shadows.

- [ ] **Step 1: Write the failing tests** in `tests/test_characters.gd`

```gdscript
func test_only_the_rogue_and_patrol_have_a_dangling_part(t: Object) -> void:
	t.check(CharacterArt.hero().dangle != null, "rogue scarf")
	t.check(CharacterArt.enemy(EnemyState.Kind.PATROL).dangle != null, "patrol lantern")
	t.check(CharacterArt.enemy(EnemyState.Kind.GUARD).dangle == null, "guard")
	t.check(CharacterArt.enemy(EnemyState.Kind.HUNTER).dangle == null, "hunter")
	t.check(CharacterArt.enemy(EnemyState.Kind.GUARD).sway < CharacterArt.hero().sway, "guard is stiffest")

func test_idle_never_turns_a_body(t: Object) -> void:
	# For the hero and each enemy kind in each Mode: face(Vector2i.RIGHT), then idle(0.05) 400 times.
	# Check piece.rotation.y, piece._idle.rotation.y and piece._body.rotation.y never change,
	# and piece._idle.position.length() stays below 0.05.

func test_only_a_hunter_that_lost_you_looks_around(t: Object) -> void:
	# Over 400 frames, max abs(_head.rotation.y) > 0.3 for a LOST hunter, and == 0 for every other case.

func test_a_knocked_out_piece_holds_still(t: Object) -> void:
	# knock_out(), remember _idle.transform and _body.transform, idle(0.05) 100 times: both unchanged,
	# and is_processing() is false.

func test_only_a_patrol_carries_a_light(t: Object) -> void:
	# Count OmniLight3D descendants: 1 for a patrol, 0 for the others.
```

- [ ] **Step 2:** Run the tests; expect the new ones to fail on missing members.
- [ ] **Step 3:** Implement the interfaces above.
- [ ] **Step 4:** Run import and tests; expect `0 failed`.

### Task 2: Steps have weight

**Files:**
- Create: `src/art/air_art.gd` (`class_name AirArt`)
- Modify: `src/game/piece_view.gd`, `src/game/room_view.gd`
- Test: `tests/test_characters.gd`

**Interfaces — produces:**
- `PieceView.land(tween: Tween, delay: float) -> void` — squash `_body.scale` to `Vector3(1.1, 0.86, 1.1)` in 0.04 s and back to `Vector3.ONE` in 0.1 s.
- `AirArt.puff() -> CPUParticles3D` — one-shot, 6 soft grey-blue specks (`DungeonArt.FLOOR.lightened(0.2)`, alpha 0.5), spread outward at floor height, lifetime 0.35 s, frees itself when done.
- `RoomView.animate_to`: every piece whose tile changed calls `land` at the end of its step and gets a puff at its target. Not for shadow step, the fall or the walk down the stairs.

- [ ] **Step 1: Failing test**

```gdscript
func test_landing_ends_at_full_size(t: Object) -> void:
	# Add a hero to the tree, land(create_tween(), 0.0), await 0.3 s: _body.scale == Vector3.ONE.
```

- [ ] **Step 2:** Run; expect fail on `land`.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run import and tests; expect `0 failed`.

### Task 3: Air and light

**Files:**
- Create: `src/art/door_fog.gd` (`class_name DoorFog`)
- Modify: `src/art/air_art.gd`, `src/art/torch.gd`, `src/art/dungeon_art.gd`, `src/art/marker.gdshader`, `src/game/room_view.gd`
- Test: `tests/test_art.gd` (new)

**Interfaces — produces:**
- `AirArt.dust(size: Vector2i) -> CPUParticles3D` — 24 motes over the whole room, between y 0.3 and 1.4, drifting at about 0.05 per second, lifetime 8 s, warm white at alpha 0.35, unshaded, preprocessed so the room never starts empty.
- `AirArt.embers() -> CPUParticles3D` — 5 at a time, rising 0.5 from the flame, lifetime 1.2 s, `Color("ffb45e")` fading out.
- `Torch.energy_at(time: float) -> float` (static) — irregular flicker: three sines at unrelated speeds plus a short dip every few seconds. Always within 0.8 to 1.3. The flame scale follows it.
- `DoorFog extends Node3D` — owns the nine fog layers that `DungeonArt._add_fog` makes today and slides each sideways by up to 0.03 with its own phase.
- `marker.gdshader`: `uniform float throb = 0.0;` and `ALBEDO = color.rgb * (1.0 + throb * sin(TIME * 3.0))`. `RoomView._mark_material` sets `throb` to 0.12 for `Mark.CAUGHT` only.
- `DungeonArt.build` adds one `AirArt.dust` to the root, and each `Torch` adds its own embers.

- [ ] **Step 1: Failing tests** in `tests/test_art.gd`

```gdscript
func test_torchlight_stays_within_bounds(t: Object) -> void:
	# For time in 0..60 s in steps of 0.01: 0.8 <= Torch.energy_at(time) <= 1.3. Also check it is
	# not periodic over 2 s: energy_at(x) != energy_at(x + 2.0) for most x.

func test_a_room_builds_with_any_exit(t: Object) -> void:
	# Parse three rooms: exit top middle, exit top left corner, a 3 by 3 room.
	# DungeonArt.build(room) returns a node with exactly one dust emitter and one DoorFog,
	# and as many ember emitters as torches (2, 1, and whatever fits).
```

- [ ] **Step 2:** Run; expect fail.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run import and tests; expect `0 failed`.

### Task 4: Where the critters live

**Files:**
- Create: `src/art/critter_plan.gd` (`class_name CritterPlan`)
- Test: `tests/test_critters.gd` (new)

**Interfaces — produces:**

```gdscript
class_name CritterPlan
extends RefCounted
## Decides where the small creatures of a room live. No nodes, so it can be tested.

## Wall tiles with a crevice at the foot of their front face.
var crevices: Array[Vector2i]
## Closed loops for beetles, as points in room space (the space DungeonArt builds in).
var beetle_routes: Array[PackedVector3Array]
## Where the spider's thread hangs from the back wall, or Vector3.INF if there is no room for it.
var spider: Vector3

static func make(room: RoomState) -> CritterPlan
```

Rules:
- A wall can have a crevice only if the tile below it is inside the room and is floor: not a wall, not the exit. Of those, pick about one in three, seeded from the room's walls and size; at most 3 per room.
- Beetle routes, at most 3 per room: around the top of a wall tile (y = `DungeonArt.WALL_TOP + 0.07`, inset 0.3), or along the front face of the back wall above y 0.5. Every point is over a wall tile or outside the room.
- The spider hangs at least one tile away from the exit column and from both torches.

- [ ] **Step 1: Failing tests**

```gdscript
func test_the_same_room_gets_the_same_plan(t: Object) -> void
	# Two plans from the same room text have equal crevices, beetle_routes and spider.

func test_crevices_are_in_walls_that_face_a_floor_tile(t: Object) -> void
	# For every room file 1..ROOM_COUNT: each crevice is in room.walls, crevice + DOWN is in bounds,
	# not a wall and not the exit. At most 3. At least one numbered room has a crevice.

func test_beetles_never_walk_on_the_floor(t: Object) -> void
	# For every room: each route point, mapped back to a tile, is a wall or lies outside the room.

func test_a_room_without_walls_has_no_crevices(t: Object) -> void
	# A 3 by 3 room of floor, S and E: crevices is empty, and make() does not error.
```

- [ ] **Step 2:** Run; expect fail on missing class.
- [ ] **Step 3:** Implement `CritterPlan.make`.
- [ ] **Step 4:** Run import and tests; expect `0 failed`.

### Task 5: Mice, beetles and the spider

**Files:**
- Create: `src/art/critters.gd` (`class_name Critters`)
- Modify: `src/art/dungeon_art.gd`, `src/game/room_view.gd`
- Test: `tests/test_critters.gd`

**Interfaces — consumes:** `CritterPlan` from Task 4.

**Interfaces — produces:**
- `Critters extends Node3D`, `Critters.new(plan: CritterPlan, size: Vector2i)`.
- `Critters.set_occupied(tiles: Array[Vector2i]) -> void` — the tiles characters stand on. Eyes in a crevice above an occupied tile hide at once and stay hidden.
- `Critters.eyes_showing(crevice: Vector2i) -> bool` — for tests.
- `Critters.advance(delta: float) -> void` — one frame; `_process` calls it.
- `DungeonArt.build` carves each crevice into the merged mesh (a dark rounded notch, 0.22 wide and 0.13 high, colour `PIT.darkened(0.6)`, on the wall's front face at floor level, replacing the bricks behind it) and adds one `Critters` node named `"Critters"`.
- `RoomView` calls `set_occupied` with the hero and enemy tiles in `show_room` and at the end of `animate_to`.

Behaviour:
- Mouse: two unshaded dots (radius 0.014, 0.05 apart, `Color("d8d2c0")`) inside the crevice. Hidden most of the time; every 4 to 12 s they fade in over 0.2 s, stay 1.5 to 4 s, blink once or twice, shift up to 0.03 sideways as if looking around, and fade out.
- Beetle: a dark oval 0.045 long with a lighter back (`Color("2b2438")`, `Color("4a4060")`), walking its route at 0.12 per second, facing along it, pausing 0.5 to 2 s at random.
- Spider: a 0.035 ball with a 1-pixel-thin thread (a stretched box), rising and sinking between 0.15 and 0.45 below the top of the back wall over about 9 s.

- [ ] **Step 1: Failing tests**

```gdscript
func test_mice_hide_from_whoever_stands_in_front(t: Object) -> void
	# Build Critters for a room with a crevice. advance(0.1) until eyes_showing(crevice) (give up
	# after 300 steps). set_occupied([crevice + Vector2i.DOWN]): eyes_showing is false at once, and
	# stays false through 300 more steps. set_occupied([]): they show again within 300 steps.

func test_critters_survive_undo(t: Object) -> void
	# Make a RoomView from scenes/main.tscn's RoomView node (as tests/test_main.gd does), show_room
	# a state twice with the hero on different tiles: the "Critters" node is the same instance, and
	# no script errors.

func test_beetles_stay_on_their_route(t: Object) -> void
	# After 500 steps of advance(0.05), every beetle is within 0.01 of a segment of its route.
```

- [ ] **Step 2:** Run; expect fail on missing class.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run import and tests; expect `0 failed`.

### Task 6: Dressing, and a look at the real thing

**Files:**
- Modify: `src/art/dungeon_art.gd`, `docs/design.md`

- [ ] **Step 1:** In `DungeonArt`, seeded per tile like moss: a cobweb (a few thin pale boxes fanning out, alpha-free, `STONE.lightened(0.2)`) in back corners that have no torch; on about one wall top in five, two or three loose stones or a small bone (`CharacterArt.BONE.darkened(0.15)`), no bigger than 0.08.
- [ ] **Step 2:** Run the tests; expect `0 failed`.
- [ ] **Step 3:** Play rooms 1, 9 and 13 and tune amounts, speeds and sizes by eye. Check against the spec's "What must not happen": facing is still clear at a glance, nothing on a wall reads as a piece, markings read as before.
- [ ] **Step 4:** Add the decided points to the second "Look" section of `docs/design.md`: idle motion never turns a body; critters live on walls and in crevices, never on the floor.
