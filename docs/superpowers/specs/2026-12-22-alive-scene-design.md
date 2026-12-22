# A scene that feels alive

## Why

Between turns only the torch flames move, so the room reads as a board and not a place. The room should feel inhabited while the player thinks, without making the puzzle harder to read.

## Goals

**Characters**
- Everyone bobs slightly, each at its own pace. The rogue sways and its scarf tail trails. Skeletons rattle a little and blink.
- The guard stands stiffest. The patrol's lantern swings and glows. The hunter's eyes pulse.
- A chasing hunter leans forward. One that lost you looks left and right (head only).
- A step ends in a small squash and a puff of dust.

**Air and light**
- Slow dust motes drift through the torchlight, and embers rise from the flames.
- Torch flicker is irregular instead of a steady pulse.
- The patrol's lantern casts a small warm pool that travels with it.
- The doorway fog drifts slowly.
- Red "caught" squares throb faintly.

**Environment** (asked for by Jorian: crevices with mouse eyes, bugs crawling around)
- Some walls get a small dark crevice at the foot of their front face. Now and then a pair of eyes appears in one, blinks, looks around and goes away. The eyes hide while a character stands on the tile in front.
- Small beetles crawl along the faces and tops of walls and along the outer rim. They pause, turn and carry on.
- A spider hangs on a thread from the back wall and slowly rises and sinks. *(my call)*
- A cobweb in a back corner or two, and a few loose stones and bones on wall tops. *(my call)*

## Not in this pass

Sound, rats or bats that run across the floor.

## What must not happen

- Facing becomes unclear: bodies never rotate while idle. Only heads look around, and only for a hunter that lost you.
- Something on the floor is taken for a game piece: critters stay off walkable tiles *(my call)*. They live on walls, wall tops, the rim and in crevices, are far smaller than a character, and use dull colours. Mouse eyes are small and pale, never the hunter's yellow glow.
- Floor markings get harder to read: the pulse changes brightness a little, never the pattern or colour.
- The rules or the solver change. Everything here is in the art and the view. Visual randomness is fine.
- The phone slows down: at most one extra light per patrol, particles in small numbers, critters are a handful per room.

## Approaches

1. **Motion in code, per frame (picked).** Each character, torch and critter moves itself in `_process`, like the torch does today. Fits how the project already builds everything in code, and is easy to tune per character.
2. **Shader motion.** Cheaper on the phone, but the models are a few merged meshes with flat colours, so parts such as a scarf or lantern can't be moved separately without reworking them.
3. **AnimationPlayer and scenes.** The project has no model scenes; this would be a rebuild.

Dust and embers use `CPUParticles3D`, which runs on every phone renderer.

## Left to the builder

- Idle motion must not fight the turn, strike and fall tweens, which move the same body node. Give idle its own node or add offsets on top.
- Undo and retry rebuild the pieces but keep the dungeon. Critters belong to the dungeon, so they survive undo; hiding the mouse eyes needs to know where characters stand.
- Where things are placed is fixed per room (seeded from the tile, as cracks and moss are), so a room looks the same each visit. Timing can be random.
- Amounts, speeds and sizes: tune by looking at the game.
