# Dungeon: game design

Working title, 22 December 2026. Status: approved with changes, which are included here. Nothing is built yet.

Items marked **Proposed** are suggestions or details filled in while writing, open to change. Everything else comes from the voice call.

## The game in short

A turn-based dungeon puzzle for phones. You swipe to move one tile, and enemies move only when you do. Each hand-made room is a puzzle: read what the enemies will do, find the safe route and reach the exit. A wrong route gets you killed.

Four heroes deal with enemies differently, so the same room reads differently depending on who you are.

## What it should be, and what it shouldn't

**Goals**
- Simple levels you work through one after another.
- Death comes from a wrong decision you can understand, never from luck.
- Each enemy follows one rule you can learn by watching it.

**Not this**
- A tower defense, or anything chaotic.
- A move counter. The room itself punishes a bad route.
- Pixel art, sharp realistic shapes or shiny plastic surfaces.

**Proposed: left out of the first version:** story, shop, ads, accounts, random levels, a level editor for players.

## How it plays

**Loop:** enter a room, read the enemies, plan a route, try it, maybe die, adjust, get through. The next room adds a twist. A handful of rooms makes a floor, and each floor introduces a new enemy or trap.

**Floors (decided):**

| Floor | Rooms | Brings |
|---|---|---|
| 1 | 1, 2, 3, 5, 25, 4, 26, 6, 27, 28, 42, 45 | The tutorial: moving, backstabs, spikes, luring |
| 2 | 7 to 12, 43, 29, 13, 14, 44, 35, 31, 15, 32, 51 | Noise and shadow step |
| 3 | 16, 17, 18, 33, 36, 58, 59, 37, 34, 20, 38, 60, 40, 49, 39, 41, 21, 50 | The pressure plate and its gate, later with the abilities |
| 4 (trial) | 52, 57, 56, 53, 55, 54 | Crust on lava. The last floor of the rogue for now; its boss is still to be made |

The title of a room names its floor too, small and faint: "F1 · Room 3". A boss has its floor over its skulls. Back to map in the menu opens the map of the floor you are on, a screen of its own where you choose the room. The map is a plan of the floor: a corridor that winds across the screen, differently on every floor, with the rooms along it as numbered chambers in the order you play them, a few dead ends, stairs coming in at the first room and stairs down after a boss. The stairs down are to the right of the boss, because its skulls are under it; only a floor with no room there has them elsewhere. (Decided) Stairs up get wider away from the room, stairs down narrower. (Decided) The boss is a skull instead of a number. Arrows turn to the other floors. All rooms of a floor lie next to each other, so only the boss has stairs: down, at its exit. No other room has stairs, in or out (decided). On screen, every floor starts again at room 1 (Decided). This document, the room files and the code use the number of the file instead: room 16 here is room 1 of floor 3 on screen. That number says nothing about the order, so a new room can go in between without renaming the others. The order is in `src/game/floors.gd`.

**Difficulty climbs in small steps (Decided):** the user played all floors and found that they got hard too fast. Practise a mechanic in an easy room before a hard room needs it, and before a boss needs it. Rooms 25 to 41 were added for that. On floor 1 the hunter comes in the fourth room (5), before the spikes: it is the first enemy that chases you, and it used to take six quiet rooms to get to it. (Decided) A practice room that plays like the rooms around it adds nothing (the user dropped two of those); a new room needs an idea of its own. On floor 3, 58, 59 and 60 build up to one trick: be the bait on the plate, and shadow step behind whoever chases you just before they step on it. 58 shows it, in 59 it also matters from which side the hunter comes, and in 60 you have to choose who it is for (the user played and chose them on 2026-12-28). They took the place of 47, 19 and 48. Rooms 46 to 48 had a patrol whose round crosses the plate: the user found that weak, because the timing goes by itself, so all three are gone. Rooms with several solutions are fine.

**Bosses (the user likes the idea):** each floor ends with a boss that takes several hits, by backstabs or by the terrain. A boss room has no room number: it has a skull instead of a number, above the room and on the map (Decided), and its file is `rooms/101.txt` for floor 1 `rooms/102.txt` for floor 2 and `rooms/103.txt` for floor 3. Nothing explains the boss before you start; you find out how to beat it. (Decided)

**How much a boss still takes (Decided):** over the room, where the room number would be, stands a skull for every hit the boss still takes. When a blow lands, the last skull swells, flares up gold, rattles and drops out of the row, and a faint mark of it stays behind. On the boss itself the piece of armour it loses flies off, bounces on the floor and off the edges of the room, rolls out, lies there a moment and is gone (`LoosePiece`: made-up physics for show, which knows only the outline of the room and not the walls inside it); before, it just vanished and the hit was easy to miss. When the boss makes its entrance the skulls are held back and slam down one by one as it lands and shows off: each comes in big, hits its place, squashes flat for a moment, throws off a ring of gold and springs back, drawn over the dark bar that lies over the top of the screen then; when the entrance is cut short they are simply there. Undo puts both back. A room somebody built with a boss in it has the skulls too.

**Coming into a boss room (Decided):** the boss makes an entrance. Dark bars close in above and below, over the buttons, and the camera goes in on the tile where the boss will stand while the rogue walks in. The tile is empty and no square is marked as watched. Grit trickles from the ceiling, the floor trembles more and more and a shadow grows on the tile. Then the boss drops in from above and lands hard: the room jumps, dust and a ring spread over the floor. The bull rears up and stamps, the Bell Ringer rings his bell, the Warden stamps like the bull. Then the camera comes back and the bars open. It takes about three and a half seconds. No name is shown: that was tried and dropped. The first touch only ends it and costs no turn. It plays when you arrive in the room, also from the map, and not when you retry or undo. The rings of a sound (a landing, a bell, a pebble) are drawn over the walls and the floor, never hidden behind them, but stay behind the characters.

**The Bone Bull, floor 1 (first version, Proposed):** a big horned skeleton, beaten without abilities. It looks the way pictures the user brought show it: a round red bag with a gold belt round its middle, grey shoulder plates with a gold rim, and a big round skull with wide glowing eyes, ears, and grey horns tipped with gold. Its short muzzle has no mouth (the user dropped it): only the two holes of its nose, with a gold ring that goes in at one and out at the other. A cage of ribs in red straps was the first version of the body and did not fit the rest; a collar of spikes was dropped too. (Decided; a real bull's skull with a long snout was tried and read as an anteater from above.) The numbers and the ways to hurt it can still change after playing.

- It stands still and looks down all four straight lines, as far as the wall. If you are in one of them at the end of a turn, it turns to you and lowers its head. Its line gets the orange skull.
- The turn after, it charges down that line until something stops it, whether or not you are still there. If you are in the way, you are caught.
- Then it is stuck for three of your moves, with stars circling over its hanging head: three, two, one. Not the marks of a distracted enemy, because it is stunned and not alarmed. (Decided) It sees nothing. After that it looks around again from where it is.
- It takes three hits. After each hit but the last it loses a shoulder plate, stays where it is, turns to you and lowers its head at once. You stay where you are too, so the next turn you have to step out of its way. It never leaps to another tile: that felt odd. (Decided)
- Spikes that rise under it also take a hit, but the room of floor 1 has none: they added nothing there. (Decided)
- The gate to the exit opens with the last hit. It is a row of three iron spears with wide steel blades (the user's pick; gold bands and bone tips looked like flames next to the lights of the exit), across the edge of its tile that you come from: not the block of nine that a plate opens, so nobody looks for a plate. (Decided)
- In a room file, `B` is the bull. A gate in a room without a plate opens when it is beaten.
- You steer it with where you stand. The room asks for three hits from three different sides, each on another tile, and one of them takes two charges to line up.
- After the boss you walk down the stairs into room 7, without a screen in between. (Decided)

**The Bell Ringer, floor 2 (third version; the user's idea. Decided: played and kept, with its room. The user finds the room very hard and the many ways to start it a bit confusing, but workable):** a hooded hunchback that carries a great bell in a wooden frame on its back. The bull comes for you himself; this one calls others in. It looks the way a picture the user brought shows it: a small plum egg that leans forward (a hump on its back was tried twice and dropped as a lump that added nothing), with a short cape with a gold hem, a gold seam down its front and leather straps with gold buckles; a round skull with wide glowing eyes in a pointed hood whose edge stands out round its face and overhangs its brow, with a plain jaw like the other skeletons have (an open mouth was tried and dropped); and on its back two leaning posts with gold points, which stand in a bar across his back and are held to his shoulders by a strut each, so that they don't float behind him. A bronze bell nearly as big as he is hangs between them, close over his back, held on a pin where the posts have their gold bands and not hung from their tops, with a ring on top, a studded band and a stepped rim. A lantern hangs from a curled iron hook on one post. The small bells of the picture are left out. (Decided, after the user's notes on the model) The bell was bigger and lay further back at first, but then it stuck into the rogue on the tile behind him, where you stand to stab him.

- He stands with his back to a wall and never leaves his place. He looks down the whole line in front of him and catches you only on the tile right in front of him.
- If he sees you down his line he rings, and every other enemy comes to the tile you stood on, like for a noise.
- He takes three hits, each a stab in the back like any other enemy. A hit makes him spin round to you on the spot and ring. He can't catch you in that turn, but you stand right in front of him, so you have to step out of his line. In that turn the tile in front of him shows the yellow warning, and red only a turn later: an enemy's tile never turns red at once, so you never find yourself on a red tile. That is a rule about the enemy, not about the tile under the hero. (Decided)
- Plain yellow, without a skull, means: something will notice you there. That is every tile an enemy watches now, the tile it is about to walk onto, and every tile it will watch after its coming turn, once it has walked on, turned round, looked back from a noise or arrived where it was called. An enemy that gets to where it was called, or to where it lost you, looks to all sides there: a turn before, all four lines from that tile are yellow, up to the first wall or enemy. Only one that chases you is left out, since where it goes depends on you. (Decided)
- With every hit but the last, a guard comes in on the tile by the door you came in through (or the nearest free tile), which is its post from then on. The bell calls it to you at once. So the room starts empty and gets harder with every hit: once a guard chases you, you can't stab him any more, because it would catch you in the next turn.
- A quarter of the thick lip round the mouth of his bell breaks off with each of the first two hits, and the plain bell shows behind it. Pieces that left a black hole were tried and dropped. The skulls at the top count his hits, so the model needn't be loud about it. (Decided)
- A noise makes him look at the pebble like everyone else.
- You get nothing back for a hit. The first version gave your abilities back after each one, the only place in the game that did. (Decided)
- The gate opens with the last hit, like the bull's. In a room file, `T` is the Bell Ringer.
- His room has him in the middle between four pillars and one guard at the start, and gives you one noise and one shadow step, the ability this floor taught. It needs both. A room with only him in it and a noise was too easy for the second floor. A fourth hit was tried and dropped: with three guards after you, no pillared room could be won. (Decided)
- Dropped before this: a first version where you hid behind a guard to get close and a stab sent him stumbling to the next wall (hiding behind a guard that ignores you made no sense), and a second where his bell tolled by itself every few turns and everyone looked round (too many rules, and guards you could ignore). (Decided)

**The Warden, floor 3 (second version, Proposed; the user asked for simpler rules and a plainer look, not played yet):** a brute in layers of heavy armour. The bull is beaten with walls and the Bell Ringer while his guards are away; this one is beaten with the gates of floor 3. He is no jailer: there is no prison near, so he has no keys, no cell-window helmet and no mace, and like everyone else no arms. (Decided)

- He sees and chases like a hunter: a whole line, at once, and back to his post when he loses you. He walks to a noise that lands close, like a guard.
- He takes three hits, and every one of them is a gate that shuts on him. Each breaks that gate, which stays open for good, so the room needs three. He stays where he is, looks round for you and loses his turn.
- Nothing else touches him. A stab in his back only turns him round, and he is after you; that takes him his turn, so you have one turn to get away. Spikes do nothing to him. The first version let a stab or spikes finish him once his armour was off: that was a second and a third rule to find out by failing. (Decided)
- The first two hits each take plating off him: first the band of steel round his foot, because the gate comes from below, then the shell over his chest and shoulders. Under it he is a plain bag with a belt, like the others, hardly narrower than the steel, and his shoulder pads stay on. Quilting, straps and a buckle were too much detail for this game. So he is as big at the last hit as at the first, because he is still as dangerous. (Decided) A lump of dark iron looked like a stone. A skinny body in armour far too big for it was a neat idea that felt wrong: he looked weakest when the fight should be tensest. His head is a skull like everyone's here, with a red glow in its eyes, under a plain round iron helmet with a bar over its nose. A head that was one more lump of iron with a slit and a brow looked like a black bear in goggles. (Decided)
- Bars shut the way out until he falls. They stand at the edge of the exit tile and need no gate in the room file, because the gates there belong to the plates. In a room file, `W` is the Warden.
- His room (103) has him alone in it, one plate in the middle and three gates round it. You are the bait: you stand on the plate, he comes for you through a gate, and you step off. It gives one shadow step and one noise and needs both. The shortest way is 39 moves.
- No plate lies next to a gate. Plates work for anyone, so he would shut a gate on himself by walking off a plate into it, and beat himself on his way home while you watch. A room like that was tried and dropped.
- The first room had two guards to work the plates for you, and a lot of waiting for them.

**Decisions:** wait or go now, short way or safe way, avoid an enemy or get into position to kill it, lure it into a trap.

### How rooms should feel

The reference is **Snakebird**: small hand-made rooms where you plan every move, or get stuck. In Snakebird your own body gets in the way; here the enemies close in on you. You can be doomed a few moves before you are caught, so undo matters.

### Turn rules (Proposed)

1. The hero acts: move one tile, attack, or wait.
2. Reaching the exit wins at once, before enemies act.
3. Enemies act one at a time, in a fixed order for each room.
4. Traps trigger last, and hurt enemies as well as the hero.

- One hit kills, for heroes and enemies alike. There is no health. The knight's front block is the only exception. (Decided)
- Nobody visibly dies: a hero who is hit gets crosses for eyes, and the game fades behind an Undo and a Restart button in the middle of the screen. Tapping next to them, or the space bar, is also an undo. "Kill" and "die" in this document mean this knockout. (Decided; doing the same for enemies is proposed)
- Swiping into a wall does nothing and does not use a turn.
- Everything is predictable: the same moves always give the same result.
- Restart is instant, and undo steps back one turn at a time, including after death.

### Controls (Proposed)

| Action | Input |
|---|---|
| Move, or attack the next tile | Swipe |
| Wait a turn | Tap inside the dungeon. A tap next to it does nothing, so missing a button never costs a turn. Undo and settings also answer to a touch just next to them. (Decided) |
| Shadow step (later) | Press its button, then tap an enemy |
| Noise | Press its button, then tap one of the marked tiles or swipe the direction. Until you lift the finger you see where it lands and who would come (Decided) |
| Fireball (later) | Press its button, then tap a tile |
| Undo, restart | Buttons at the bottom |

A move starts as soon as the swipe is clear, before you lift the finger, and one touch makes one move. A swipe that is still slanted, or that begins at the edge of the screen, where it may be the back gesture of the phone, waits until you lift. So does an ability. (Decided, tried on the phone)

Input is never blocked by an animation (decided): a swipe during a move is remembered and played right after it, and only the last one counts. The current move then finishes faster, so the two flow together. Undo and restart work at once.

The phone is held upright. Rooms are 5 tiles wide and 7 high to start with (decided), so tiles stay easy to read.

## Heroes

Each level gives you one hero. Later levels add shrine tiles where you swap to another.

**Fixed kit:** each room decides which hero and abilities you have. Unlocking an ability opens new rooms built around it, and never changes the old ones. So old rooms can be replayed without becoming easier.

**Decided:** each character has its own floors. Everything there is now belongs to the rogue: rooms 1 to 18, 20, 21, 25 to 29, 31 to 45, 49 to 51, 58 to 60 and the bosses. Each room decides which of the character's abilities you have there: none on floor 1, in rooms 16 to 18, 20, 33 and 34 and against the bull, noise in 7 to 10, 43, 35, 36, 38, 40 and 51, shadow step in 29, 37, 49, 58 and 59, and both in 11 to 15, 21, 31, 32, 39, 41, 44, 50, 60 and against the Bell Ringer and the Warden. In room 11 the path along the bottom and up the right side is a trap: a patrol walks the first part and a hunter looks down the second. So you lure the hunter away from its post with a noise and shadow step to it. Without shadow step the rogue can't win it. Room 10 is about luring a hunter away from its post, around a pillar, and running past. Room 29 introduces the shadow step onto spikes, and in room 13 you have to turn the guard with a noise first. In room 14 you have to lure the guard there first, and the finale in room 15 turns it around: you shadow step first to get across, throw the noise onto the spikes so the hunter dies checking it, and let the guard at the exit chase you over the same spikes. Rooms 30 and 31 practise that: in 30 a noise and a chase each bring a hunter onto the spikes, in 31 you shadow step first and save the noise. Three rooms build up to beating an enemy with a noise on the spikes (Decided): in room 35 nothing else works, because the spikes lie in a dead end where you can't lead the guard yourself; in room 31 it is only the fastest way; in room 15 you need it again, together with the rest. Four rooms practise the abilities with the plate and the gate, because room 21 was the first to combine them (first version, Proposed): in room 36 a noise puts a guard on the plate, in room 37 you shadow step into the gate while a hunter holds it, in room 38 a guard that chases you holds it while another one dies in it, and room 39 is room 21 in small: shadow step first, then a noise, then a guard on the plate. Room 40 practises the trick with the guard in room 21, without the hunter that is a red herring there (Decided; this layout is a first version, Proposed): a noise draws the guard from its post, you step into its sight, and it chases you over the plate. Room 41 is the step between that and room 21 (Decided; layout Proposed): the same challenge with both abilities, but without a red herring. You shadow step past the first guard, and then draw the second one out. Room 32 comes right before the Bell Ringer and leaves the start wide open (Decided): the first shadow step can take you to nine places, and one noise both calls the guard from the exit and sets the hunter behind you after you, so each dies on other spikes. You never start a room on a square an enemy is watching.

| Hero | Basic rule | Abilities |
|---|---|---|
| Rogue | Backstab: kills by swiping into an enemy from directly behind. Never from the side or front. | Shadow step, noise |
| Two-tile character (set aside) | Moves two tiles at once | None |
| Knight | Blocks attacks from the front, then strikes | None for now |
| Mage | Fights from a distance, fragile up close | Fireball |

### Abilities (second step, not in the first version)

| Ability | What it does | Details (Proposed) |
|---|---|---|
| Shadow step | Puts the rogue right behind an enemy | Works on any enemy in the room if the tile behind it is free. Raised spikes there are allowed, but they knock you out, and so does a red square: red always means dead. (Decided) Does not use a turn, so the rogue can backstab straight away. |
| Distract | Makes every enemy look in one direction | **Set aside: noise took its place (decided).** The code still works, but no room has it. You choose the direction. Uses a turn. The rogue turns that way and throws a pebble: it arcs through the room and clatters against the first wall, where two pale rings spread over the floor. That is what everyone turns to. (Decided) **Decided:** a distraction does not shorten anyone's sight: a hunter still sees the whole row it is turned to, and starts a chase if it spots you there. **Decided:** enemies stand still and count down: "!!!", "!", "...", one turn each. Then they look back the way they did before, and a hunter has forgotten you. While the mark shows they can't knock you out, and their square is orange. If you stand where one looks back to, it strikes at once, so one turn ahead that square turns dashed orange with a skull. Stepping on the orange square doesn't catch you, but it spots you and starts chasing. It is too slow to follow at first, but it keeps watching which way you go. On the red square of an enemy that isn't distracted, you lose at once. |
| Noise | Makes every enemy look at one place, and draws those close to it | **Decided.** You choose the direction. Uses a turn, and only works from stealth. A pebble lands against the first wall that way. Everyone looks straight at that tile, even through a wall, and the rest works like distract: the same countdown, and then they look back. If the pebble lands on an enemy's own tile, it turns to the wall that was hit. But an enemy one or two steps from the pebble gets a "?". It stands still during your next move, then walks there, looks to all sides and goes back to its post. You see it turn all the way round on the spot, a quarter at a time, or until it spots you. (Decided) The nearby ones show a "?" at once, so you can tell who will come. |
| Fireball | Explodes over 3 by 3 tiles | Aimed at a tile in a clear straight line. Uses a turn. Kills everything in the blast, including the mage if too close. |

**Proposed:** each room gives a fixed number of uses per ability. So far that is always one, so nothing counts them. Without a limit, shadow step and fireball would solve every room.

Shadow step and noise also solve a problem with backstabs: a patrol moves away every turn, so a rogue walking behind it never catches up. Until abilities are added, guards are for backstabbing and patrols are for avoiding.

Ideas for later movement abilities: a **blink** for the mage and a **dash** for the knight.

### A quirk for each character (later)

**Decided as a direction:** every character has its own quirk that changes how a room plays. The same room then needs a different solution with another character.

**Decided:** the characters, in this order:

1. The rogue, who moves one tile, with noise and shadow step.
2. To be decided. Moving two tiles at once may become a quirk; how is still open. That character is set aside for now: the code and its three rooms are kept, but it cannot be chosen. (Decided)
3. The knight.
4. The mage.

Variations on these may follow later.

**The start menu (decided):** the game opens with its name, a column of squares with the rogue chosen, two question marks for the characters to come and, under a line, the hammer of the builder, and next to it what the rogue can do, with what stealth is. Every few seconds the rogue in the picture slips into stealth and comes out of it with a stab. All its abilities are listed there, also those you do not have yet; tapping one opens a pop-up with what it does. Play goes on in the room you were in last, which the game remembers for each character. A new player starts in room 1. The settings lead back to this menu, and Play then returns to your room as you left it.

**How the two-tile character moves** (built as a test, set aside for now):

- He moves two tiles in one turn. If a wall is in the way he moves one, so walls let him turn into corridors he would otherwise run past. (Decided)
- He can't pass an enemy from the front or side. From behind he dashes straight through it and knocks it out. (Decided)
- The tile he runs over counts too. (Decided) So raised spikes and the red square of an enemy stop him there, and a hunter whose line he crosses spots him. (Proposed)
- He can pass spikes with the tips showing, because he is off them before they rise. (Proposed)

Of the first 15 rooms he can win 1 to 5, 11, 14 and 15. Rooms 14 and 15 fall apart, because he jumps their double spikes in one move. So he has three rooms of his own in `rooms/two_tiles`, found by the generator. Room 1 comes first because it needs what only he can do: running through an enemy and over spikes. Room 2 uses a hunter as a brake, and in room 3 one of two hunters has to die on the spikes. Without abilities, the rogue can't win room 1 of these.

Still open:

- The name and the look of the two-tile character.
- The quirks of the knight and the mage. The knight's front block could be his.

### Knight details

Decided: he can block a single hit from the front. If he is attacked from more than one direction, he dies. He can block and counterattack at most once per turn.

His levels are about holding the line: a set number of enemies would overwhelm him unless he takes up the right position, and the puzzle is getting out alive. No escort missions, because taking a prisoner down into a dungeon makes no sense.

Proposed:

- He faces the way he last swiped.
- A blocked enemy is stunned for a turn.
- Swiping into a stunned enemy kills it. Swiping into any other enemy only turns him to face it.

### Mage details

Decided: the mage changes the room instead of fighting through it. The goal in mage rooms is to **break the wards**, using these spells:

- **Push and pull:** move obstacles.
- **Rotate bolt:** turns what it hits.

Not wanted: lighting braziers, or rooms where you must beat every enemy before one reaches you.

Proposed:

- Wards are magic crystals. The exit opens when all of them are broken.
- Pushed blocks can give cover or close off a corridor.
- The rotate bolt turns statues, mirrors and even guards, so they face another way.

Still open: whether fireball stays next to these spells, and what breaks a ward.

## Enemies and traps

| Name | Rule (Proposed) |
|---|---|
| Skeleton guard | Stands still, facing one way. Attacks if you are on the tile in front of it. |
| Skeleton patrol | Walks straight, and turns around when blocked. Turning takes its turn. If you are on the tile in front of it, before or after it walks or turns, it attacks at once. It only chases you if you step in front of it while it is distracted. |
| Slime | Moves opposite to you: you go left, it goes right. Attacks if that move takes it into you. |
| Spikes | **Decided:** three steps that repeat: flat, tips showing, up. Only step on them while they are flat, and move on straight away. Raised spikes always knock you out, whether they rise under you or you walk onto them. The same goes for enemies. |
| Pressure plate and gate | **Decided:** the gate is open while anyone stands on the plate, you or an enemy. When the last one steps off, the gate comes up and knocks you out if you are in it. The details below are proposed. |

**What you see of it (Decided):** two enemies that are in each other's way on the walk back squabble: they belly bump, every turn it lasts: both duck, jump at each other belly first at the same moment, meet in the middle and bounce back, twice, each with a small red anger mark (four hooks around a gap, with a white edge) throbbing on its head. It is a detail, not a sign to read. A gate that knocks someone out and is open again by the end of the same turn, because one enemy stepped off the plate and another onto it, still shows what it did: its spikes stab up and sink back.

**Lava (tried out on floor 4. The user has decided to keep the mechanic and the look, but maybe for another character than the rogue. That an enemy stops at the edge and that there are two stages is settled too; the rest is proposed):**

- Lava with a crust on it. When someone steps off whole crust, you or an enemy, it cracks: the plates come apart and the lava shows between them. When someone steps off cracked crust, the plates go under and only flowing lava is left. The look follows a picture from the user: whole crust is a dark tile, as large and as rounded as any other, with the lava in the joints around it and red glowing cracks where it is going to break (finer, duller ones hardly showed on a phone), so that it looks as if it will; at up to four places at its edges they are brighter (six bright, wide ones were far too much for the user). When it breaks, the pieces come apart, the middle gives way a little, and the ones around it are pushed up, tilt and drop into place, not all at once, while those that fall in go down (all of them bobbing together looked unnatural to the user); cracked crust is rough, thick chunks with lava between them, the larger ones with a fine, cold crack, and open lava has a rock or two afloat and bubbles. It breaks in one of four patterns, after a second picture: falling in at two sides, splitting off a large piece, coming loose around the middle, or splitting right through next to the middle. There is always one firm piece in the middle, because that is where you stand. The lava is plain: one deep orange, not yellow (that is far too hot for a dungeon, and it drew the eye from the signs on the floor), with a few large, flat shapes drifting on it and now and then a bubble (the busy swirls it had did not match the rest of the game). Two tiles side by side never have the same one, and each can lie in four directions. So you can cross whole crust twice, and crust that starts cracked once. You can stand on either for as long as you like. (Broken tiles over a hole looked as if nothing held them, and wooden planks came after that; the user then chose lava.)
- That second crossing gives you time to set something up: go in over it with an enemy behind you, and leave it on an island.
- Open lava stops everyone, but nobody walks into it: an enemy that chases you stops at the edge. It is not a wall, so everyone sees across it, and a pebble flies over it.
- An enemy that broke the way back to its post stays where it is.
- Shadow step goes over lava. The crust you vanish from counts it as a step.
- Enemies don't mind the crust: they walk over it as over any floor.
- The builder does not have it yet.
- The boss of floor 4 will be some sort of dragon or lizard that spews fire (the user's idea, for later). How it fights is still open. An earlier idea that could go with it: crust breaks right under a heavy boss, so you lure it onto that.
- The rooms, as played: a dog stops at the edge (52), one strands itself on the plate (57), you leave one on a corner with whole crust (56), the same after a shadow step (53), a long way around with one left behind and one on your heels (55), and the short way breaks if you use it to lure (54).

**The heat (the user's idea):** every floor is built from the same stones and models; the heat is one number from 0 to 1 (`Floors.heat`) that changes how they look. Floors 1 and 2 are cool. Floor 3 has only a hint of floor 4, a little soot and glow, and the same in every room (0.1, the user's idea). It used to get hotter with every room, up to 0.7 at its boss, but that read as walking towards the source of the fire, and the boss there is the Warden. Its stone is darker and warmer than that of floors 1 and 2 all the same (the user liked that). Floor 4 burns. The hotter, the warmer and darker the stone, the less moss, and the more fire shines up through the joints between the tiles, in some places more than in others. Around it lies soot in wisps that run on from tile to tile: a light brown haze that turns grey and a little darker where it lies thicker. It stays light: heavier soot was too much for the user. Floor 4 has scorched tiles instead of soot (after a picture from the user): dark brown at the joints that glow, with a plain, soft fade towards the middle of the tile (it came apart in fine specks before, which did not match the clean shapes of the game), with much of the floor left clean. Its tiles are of the same dark rock as the crust, so that the floor is all of one kind (the user's idea): on floors 1 to 3 you walk on cut stone, on floor 4 on lava that has hardened. The stone is not baked darker, it is another material, so a tile is always one or the other. The first room of floor 4 is where one gives way to the other: the tiles within three steps of the entrance are still of stone, and the lava has run over their edges and set there. What stands in the rooms belongs to it too (the user's idea): spikes are a single vent in a ring of rocks, which smoulders, then bubbles, then bursts out in a small spurt. It is small on purpose: a step on lava is deadly anyway, and whoever stands on the vent hides it. The big geyser is the gate: one thick straight column out of a wide crater, yellow at its foot and red at its top. Its plate is a cracked slab of volcanic stone, which stays above the lava when you stand on it while the lava it pushes out wells up round it in a puddle, and that shuts off the pressure: the vent goes dark. The lava takes about half a second to come to the boil or to cool (a second felt slow), and nobody waits for it. Nothing there is cut or stacked: the walls are one rough rock with a calm, flat surface, darker than the floor as everywhere else, so that you see at once where you can walk, which grows out of the rock round the room and runs on off the sides of the screen, and the way out is a wide, round cave mouth with a few small stalactites and without a step (the user's pick; a jagged split in the rock and standing stones with one across were turned down). No mouse has a hole there. There are no cobwebs, spiders or moss. A salamander, beetles and a slug live on the walls instead, all in one plain, dull brown, a little lighter than the rock so that you can find them (with orange spots and glowing shells they drew the eye too much for the user). The lava lies under all of the floor and shows in every joint, cooler under solid tiles than round those that can break, so that these still stand out. What a boss keeps shut is a heap of molten rock that cools and crumbles when it is beaten. The exit is built of the same dark rock. The rules do not change, and neither do the enemies: a new look there would promise new behaviour. Tried and dropped: thin swaying jets (they looked like eels) and a splash that opens like a crown (too much). Around crust and lava the scorch is thickest, always on the side of the lava. Crust itself has only a hint of it. The fire lights the foot of the walls. (Separate dark spots and rusty and ashen patches on top of the soot were too much for the user: the variation belongs in the soot itself.) Where it is hottest, a thin crack runs into a tile from the glowing joint and cools down to an ordinary crack, with thin smoke and sparks over it. (Loose scorch marks and fiery cracks with a black outline came before this: the user found that they looked stamped on.) What tells crust from any other tile on floor 4 is the net of glowing cracks in it and the lava in the joints around it: an ordinary hot tile has one crack at most.

**Plate and gate, details (Proposed):**

- A closed gate is a wall in every way: nobody can walk or look through it.
- The gate is a block of nine tall spikes that sink into the floor, higher and closer together than the timed spikes. The plate is a plain stone panel that stands a little above the floor. Pressed, it lies below its rim and is darker. (Decided) A red or orange square on a plate looks the same as on any other tile. A smaller one of its own was tried and dropped; instead the red square is slightly see-through everywhere, so the plate shows through. (Decided)
- It knocks out enemies too. So with a hunter in the gate, stepping off the plate beats it.
- Your move comes first: if you leave the gate in the same turn that an enemy leaves the plate, you are safe.
- When an enemy is about to step off, the gate gets the dashed orange square with a skull, like other dangers one turn ahead. Next to the plate you stand on, the gate has it as well: stepping from one into the other is deadly.
- You can open it yourself, but then you are on the plate and not at the gate. So you need an enemy to stand on the plate: lure one there, or follow the rhythm of a patrol.
- A patrol turns around at a closed gate. A hunter that loses you behind one gives up. An enemy that can't get back to its post waits where it is.
- With more than one plate or gate in a room, any plate opens every gate.

It is in the game's rules, but not in a numbered room yet. The first test rooms are in `build/rooms/gate-*.txt`.

The call described a slime that copies your moves. One that copies them exactly always keeps the same distance in open space, so it is hardly a threat. Moving opposite keeps the idea and makes it dangerous.

### Chasing and stealth

**Stealth (decided):** enemies detect the rogue only on the tinted squares they are looking at. As soon as you are off those squares, you are in stealth. The rogue is a ghost whenever nobody is chasing it or looking at it: still green, but cooler and clearly see-through, with narrowed eyes that glow mint green, floating well clear of the floor, its robe ending in long uneven tatters that thin out to nothing, with wisps drifting from them. It raises no dust when it moves. A dark shadow form was tried and dropped. (Decided) After you turn a corner the hunter still knows which way you went, so this usually lasts one turn. Shadow step and distract only work from stealth. So neither works while an enemy looks straight at the rogue, even if it has not noticed anything yet.

The enemy that chases is the **hunter**:

1. An enemy that sees the hero chases. This is a fixed rule, with no randomness.
2. When it loses sight of the hero, it gets a question mark and walks to where it last saw the hero.
3. If it saw which way the hero went, it turns that way as soon as it gets there, without losing a turn. If it didn't see, it spends a turn looking around.
4. If it still doesn't see the hero, it walks back to its post. There it looks the way it did at the start, also if it lost the hero on the post itself: then it turns back a turn later. It walks around an enemy that stands at its own post, and only waits behind it if there is no other way. Two that are both on their way back do block each other. (Decided) Any enemy on its way back that ends its step right in front of the hero starts chasing: you have one move to get away, and it comes after you. (Decided)

This lets the player lure a guard away from a door. The rogue has some form of stealth, and how an enemy reacts can depend on the hero.

**Proposed:** enemies see in a straight line in the direction they face, and walls block their view. 

**The start is on an edge (Decided):** every room starts on its left, right or bottom edge, so the rogue always comes in through an opening in that side, as it leaves through one. Never in the middle, and not on the top row, where the way out is. A test checks it.

**No walled-in starts (Decided):** don't close off the start with walls so that only one ability is left. Let an enemy stand in the way instead. You may still have to begin with that ability, but the room leaves you other ideas to try.

### Placing enemies

**Decided.** Every enemy has to make sense where it stands:

1. **It guards something:** the exit, a corridor or crossing you have to pass, or the tile another enemy has to be beaten from. No enemies in a corner you never need to visit.
2. **It matters:** without it the room gets shorter or has more solutions. If removing it changes nothing, move it or leave it out.
3. **It doesn't stare at a wall,** and a guard doesn't watch a corner you never need. With the guard gone, you should want to walk on the square it was watching.
4. **It doesn't walk into spikes by itself.** Luring it there is up to you.
5. **It doesn't see you at the start.**
6. **It doesn't block the start.** You can always take a step or use a skill right away; having to wait first because an enemy stands in the only way out adds nothing.

The tests check 3, 4 and 5 for every room. Check 1 and 2 when you add or change a room. `tools/check_rooms.gd` checks all six.

Checked on 2026-12-22, rooms 12, 21 and 25 to 34 on 2026-12-26 ("moves" is the shortest solution):

| Room | Moves | Enemy (column, row, counted from 1 at the top left) | What it does | Without it |
|---|---|---|---|---|
| 1 | 10 | Guard (4, 3) | Watches the straight way up | 6 moves |
| 2 | 13 | Guard (3, 5) | Watches the only way through, so you have to go around and backstab it | 9 moves |
| 3 | 17 | Patrol (4, 2) | Walks the corridor to the exit | 9 moves |
| 5 | 14 | Hunter (4, 4) | Watches the middle row | 8 moves |
| 6 | 14 | Hunter (3, 4) | Watches the crossing on the right | 8 moves |
| 6 | 14 | Patrol (2, 2) | Walks the row before the exit | 14 moves: its timing leaves the shortest way alone on purpose |
| 7 | 13 | Guard (2, 3) | Watches the crossing in the middle | Twenty shortest solutions instead of five |
| 7 | 13 | Guard (4, 4) | Watches the way up on the right | 12 moves |
| 8 | 19 | Patrol (2, 2) | Walks the row before the exit | 18 moves |
| 8 | 19 | Guard (4, 4) | Watches the way up on the right | 18 moves |
| 9 | 21 | Hunter (2, 1) | Stands before the exit and watches its corridor | 15 moves |
| 9 | 21 | Guard (5, 4) | Watches the way up on the right | Many more solutions |
| 9 | 21 | Hunter (4, 5) | Watches the row above the start | Many more solutions |
| 10 | 20 | Hunter (1, 1) | Watches the whole left corridor | 12 moves |
| 10 | 20 | Guard (4, 1) | Watches the corridor to the exit | 14 moves |
| 11 | 9 | Hunter (5, 1) | Stands in the corner and watches the whole path up the right side | The path is free once you are past the patrol |
| 11 | 9 | Patrol (4, 7) | Walks the bottom row, so you can't follow the path |  |
| 12 | 5 | Guard (3, 3) | Watches the way along the left, with a wall behind it: turn it with a noise, then shadow step behind it | 9 moves |
| 12 | 5 | Guard (1, 6) | Watches the way right. You never need that square, but the guard stays on purpose: it blocks the way up | As long, three solutions instead of one |
| 12 | 5 | Guard (3, 7) | Watches the way right from the start | The same solution, but you can take a step first |
| 13 | 6 | Guard (4, 4) | The way over the double spikes | Can't be solved |
| 14 | 12 | Guard (5, 5) | The way over the double spikes, once lured | Can't be solved |
| 15 | 16 | Guard (3, 1) | Blocks the exit until it chases you onto the spikes. It watches nothing you need, on purpose | 7 moves |
| 15 | 16 | Hunter (1, 2) | Watches the way to that guard, until a noise lures it onto the spikes | 10 moves |
| 15 | 16 | Patrol (4, 6) | The way across: shadow step behind it | Can't be solved |
| 16 | 14 | Hunter (5, 5) | Watches the crossing; the gate comes up while it is in it | 9 moves |
| 17 | 10 | Hunter (4, 5) | Has to hold the gate open for you | Can't be solved |
| 18 | 11 | Guard (1, 1) | Watches the way to the exit | 7 moves |
| 18 | 11 | Guard (2, 3) | Watches the way to the gate | Four shortest solutions instead of one |
| 18 | 11 | Hunter (3, 6) | Has to hold the gate open for you | Can't be solved |
| 20 | 18 | Hunter (3, 3) | Stands behind the gate | 11 moves |
| 20 | 18 | Guard (5, 3) | Watches the way up on the right | 9 moves |
| 20 | 18 | Hunter (1, 7) | Has to hold the gate open for you | Can't be solved |
| 21 | 17 | Guard (4, 2) | Watches the way to the gate | 18 moves |
| 21 | 17 | Hunter (2, 4) | Watches the plate and later blocks the guard on it | 10 moves |
| 21 | 17 | Guard (2, 6) | Stands in the way out of the start, where a wall used to be | 12 moves |
| 21 | 17 | Guard (4, 6) | The way out of the start: shadow step behind it | As long, with many more solutions |
| 22 | 11 | Guard (3, 3) | You run through him, from the spikes to the left side | Two shortest solutions instead of one |
| 22 | 11 | Guard (5, 3) | Blocks the straight way to the exit | 3 moves |
| 22 | 11 | Hunter (1, 4) | Looks down the left edge | Two shortest solutions instead of one |
| 23 | 15 | Hunter (3, 4) | You need it as a brake, to stop where you can turn | Can't be solved |
| 24 | 17 | Hunter (3, 4) | Watches the way along the left | 10 moves |
| 24 | 17 | Hunter (2, 6) | Watches the way right from the start | 11 moves |
| 25 | 16 | Patrol (2, 3) | Walks the corridor to the exit | 12 moves |
| 25 | 16 | Guard (4, 5) | Watches the way up on the right, so you have to backstab it | As long, with many more solutions |
| 26 | 18 | Guard (3, 4) | Watches the short way in | As long, with many more solutions |
| 26 | 18 | Patrol (2, 5) | Walks the row you have to cross | As long, 12 solutions |
| 27 | 12 | Hunter (4, 3) | Watches the only way up, until you lure it away | 10 moves |
| 27 | 12 | Guard (3, 4) | Watches the square below the hunter | 10 moves |
| 28 | 16 | Hunter (3, 2) | Watches the exit, until it chases you onto the spikes | 14 moves |
| 28 | 16 | Hunter (3, 5) | Watches the way down from the start | 10 moves |
| 29 | 9 | Guard (3, 3) | The way over the spikes: shadow step behind it | 6 moves |
| 29 | 9 | Guard (2, 4) | Watches the square before the first guard, so you have to backstab it | 6 moves |
| 31 | 12 | Guard (2, 2) | Watches the way to the exit, until a noise brings it onto the spikes | 8 moves |
| 31 | 12 | Hunter (2, 5) | Watches the only way up from the start: shadow step behind it | As long, two solutions instead of 34 |
| 32 | 11 | Guard (2, 1) | Blocks the way to the exit, until a noise brings it onto the spikes | 8 moves |
| 32 | 11 | Hunter (3, 6) | Watches the way next to the start: shadow step behind it, and later it chases you onto the spikes | As long, 24 solutions instead of 5 |
| 32 | 11 | Hunter (1, 5) | Guards the corner on the left: a red herring, and only matters if you kill everyone | As long |
| 33 | 15 | Hunter (1, 6) | One of the two that block each other | Can't be solved |
| 33 | 15 | Hunter (4, 7) | One of the two that block each other | Can't be solved |
| 34 | 14 | Hunter (2, 2) | Looks out through the gate when it opens | Can't be solved |
| 34 | 14 | Hunter (5, 7) | Has to hold the gate open for you | Can't be solved |
| 35 | 9 | Guard (3, 3) | Stands in the doorway to the exit | Walk straight out |
| 36 | 8 | Guard (3, 7) | Watches the plate, and has to hold the gate open for you | Can't be solved |
| 37 | 10 | Guard (3, 2) | Stands with its back to the gate: shadow step behind it | 5 moves |
| 37 | 10 | Hunter (2, 7) | Has to hold the gate open for you | Can't be solved |
| 38 | 10 | Guard (3, 2) | Watches the way to the exit, until it follows you into the gate | 8 moves |
| 38 | 10 | Guard (2, 5) | Watches the plate, then chases you onto it | 8 moves |
| 39 | 11 | Hunter (3, 3) | Watches the way to the gate | Can't be solved |
| 39 | 11 | Guard (3, 4) | Watches the way along the left, then holds the gate open | 10 moves |
| 40 | 9 | Guard (3, 5) | Has to be drawn from its post, chase you and hold the gate open | Can't be solved |
| 41 | 12 | Guard (2, 3) | Has to be drawn from its post, chase you and hold the gate open | 10 moves |
| 41 | 12 | Guard (4, 6) | Watches the way in: shadow step behind it | 11 moves |
| 42 | 16 | Hunter (3, 3) | Has to be led onto the spikes, or stabbed on the way back | As long, 55 solutions instead of 1 |
| 42 | 16 | Hunter (3, 5) | Watches the way out of the start | As long, two solutions instead of 1 |
| 42 | 16 | Hunter (4, 6) | Watches the other side of the start | 13 moves |
| 43 | 10 | Hunter (2, 3) | Watches the way to the exit, until a noise draws it off | 7 moves |
| 43 | 10 | Guard (1, 6) | Only matters to whoever kills everyone, or lets everyone live | As long |
| 44 | 10 | Hunter (4, 2) | Watches the way below the exit | 6 moves |
| 44 | 10 | Hunter (5, 2) | Looks at the hunter by the exit | 8 moves |
| 44 | 10 | Hunter (3, 5) | The way in: shadow step behind it, after a noise turned it | Can't be solved |
| 45 | 13 | Hunter (2, 3) | Watches the way to the exit | 7 moves |
| 45 | 13 | Guard (2, 6) | Has to be stabbed on the way | 9 moves |
| 45 | 13 | Guard (5, 5) | Only matters if you kill everyone | As long |
| 50 | 13 | Hunter (1, 5) | Watches the left of the start. Only matters for Ninja, which gets many more solutions without it | As long |
| 50 | 13 | Patrol (4, 5) | Has to be on the plate when you reach the gate | 19 moves |
| 50 | 13 | Patrol (4, 6) | The way out of the start: shadow step behind it. It stands in the way, so you stab it, but not for Ninja | As long, and Ninja no longer needs another way |
| 50 | 13 | Guard (5, 7) | Watches the plate from below | As long, with more solutions |
| 51 | 12 | Patrol (4, 2) | Walks in front of the exit | 10 moves |
| 51 | 12 | Hunter (4, 4) | Watches the row you come in by, and stands in the way up | 9 moves |
| 51 | 12 | Guard (2, 6) | Watches the short way in from the start | 9 moves |
| 58 | 17 | Hunter (5, 2) | Stands in the way out, and has to hold the gate open for you: shadow step behind it | Can't be solved |
| 58 | 17 | Hunter (1, 5) | Watches the row of the plate, until it chases you over the spikes | 9 moves |
| 59 | 28 | Hunter (5, 6) | Has to hold the gate open for you, and to come to the plate from the gate's side | Can't be solved |
| 60 | 16 | Guard (1, 5) | Stands in the way down. For Pacifist it has to hold the gate open | As long, 39 solutions instead of 9 |
| 60 | 16 | Hunter (4, 5) | Has to hold the gate open for you: shadow step behind it | 17 moves |

Room 4 has only spikes.

### What a room teaches

**Decided.** Every room teaches something new, or makes you use a principle from an earlier room. There is a ceiling to how hard a room with the current abilities can get, so after that the game needs new abilities, not harder rooms.

A room needs a principle if you can't win without it. New principles so far:

| Principle | First needed in |
|---|---|
| Backstab | Room 2 |
| Wait a turn | Room 3, in the tutorial |
| Cross spikes | Room 4 |
| Lure an enemy away | Room 5 |
| Let an enemy walk into spikes | Room 6 shows it, room 28 is the first that needs it |
| Noise | Room 7 |
| Shadow step | Room 11 |
| Shadow step while they are distracted | Room 12 shows it |
| Shadow step onto spikes | Room 29 |
| Shadow step to an enemy you lured | Room 14 |
| Let an enemy hold the gate open | Room 17 |
| Beat an enemy with the gate | Room 16 shows it |
| Make two enemies block each other's way back | Room 33 |
| Hide behind an enemy | Room 45 |
| Send an enemy onto spikes with a noise | Room 35 |
| Send an enemy onto the plate with a noise | Room 36 |
| Shadow step into a gate that is held open | Room 37 |
| Shadow step behind whoever is about to open the gate | Room 58 |
| Draw a guard from its post with a noise, so that it chases you | Room 40 |

Room 1 teaches moving and staying off the red squares. Rooms 6, 8, 10, 15, 18, 20, 25, 27, 31, 32, 34, 38, 39, 41 to 45, 50, 51, 59 and 60 combine earlier principles. In room 20 the obvious way is exactly one turn too slow.

Rooms with both abilities also need their own trick: what you do with the abilities, in order. "Noise, then shadow step onto the spikes" is the trick of rooms 13 and 14. Room 15 had it too, and the user called it the same level again: a third room with it feels like the same room, whatever it looks like.

Floor 1 is the tutorial and may be easier than the generator allows.

### Finding new rooms

`tools/` has these scripts for this. They are not part of the game.

- `check_rooms.gd` tells for every room what it needs, and which rules it breaks.
- `check_goals.gd` tells for every goal whether it is worth a star, or whether you get it without trying. It is no test, because it is slow: run it after changing a goal, or a room that has one.
- `release_check.gd` does all of these checks and every test in one go, and updates the turn counter. Only before a release or when asked, not for every change.
- `make_rooms.gd` looks for new rooms that keep to all the rules, for a place in the order and with the principles you ask for.
- `make_skull_rooms.gd` looks for side rooms with two goals, where the way out and the way to each goal are different plans: they go over other tiles. The way out may be easy there, for the goals are what is hard. It goes on from the rooms that came close, so a second run with those does better.
- `find_hard_rooms.gd` looks for rooms that are hard to get out of by themselves, with a goal that needs another idea. With `judge=` it tells everything about one room, with both solutions turn by turn. The skill `generate-room` uses it.
- `play_room.gd` plays one of the rooms it found.

The generator only changes tiles and enemies; the abilities follow from the place. It mixes the walls of two rooms, or random tiles, puts everything else in new places, and then improves the room bit by bit. Give it at least five minutes. It never overwrites rooms it found earlier. With `hard=1` it looks for difficult rooms without abilities, and with `gate=1` for rooms where an enemy has to hold a gate open, or has to be beaten with the gate if you add `needs="gate trap"`.

**Other characters:** `hero=two_tiles` makes rooms for that character, and tells how the rogue would do in them. Every character is listed once, in `src/rules/heroes.gd`; the game, the start menu, the room files (`hero two_tiles`) and the generator all read that list. The limits of the generator come from the rogue's rooms, so for others they are set wider. What a character can do that no one else can also needs a line in `PRINCIPLES`.

**What makes a room good:** unless it teaches something, a room needs a click: a solution that is hard to figure out. A goal must put a twist on the room, so that you tackle it with another idea, not with 20 extra moves. (Decided)

**How hard a room is:** first, how much there is to go wrong. Four rooms with only 117 to 407 different situations were all too easy for the user, though two of them had a chance by luck below 1 in 900. The great rooms have more than 1,500, or mostly dead ends (F3-14). `find_hard_rooms.gd` turns down rooms with hardly a choice. Then the chance that someone who wanders about without dying, leaning towards the exit, gets out within 60 moves. The number of moves says little: rooms of 20 and 28 moves turned out to be easy. Those had a chance above 1 in 100. The rooms that felt hard are below 1 in 10,000.

The generator finds rooms that are fair and need the right principles. It can't tell whether they are fun, so play a room before it goes in the game. A new ability needs a line in `PRINCIPLES` and in `TAUGHT_IN` in `tools/room_check.gd`.

**Later, for the rogue levels:** keys and guards. The exact rule is still to be settled, for example a guard who carries the key to a locked exit.

**Later:** an enemy that charges in a straight line and pushable blocks.

## Stars and paths

Decided on 2026-12-27, except what is marked Proposed.

**Why:** a room you finish should give you something, a perfect run should be worth going back for, and nobody should be stuck for good behind one room.

Every room has two to four stars, but the first two have one:

1. **Solved:** you got out. (Decided)
2. **Fastest:** you did it in the fewest turns there are, without any margin. `BestTurns` knows them. Only the shortest way of all earns it: a goal that takes longer does not count as fastest. The ribbon does not say "Fastest" but the number itself: "12 turns". The menu says "? turns" until you solved the room once. (Decided)
3. **The goal of the room**, only where there is a good one. A room without one has two stars. Some side rooms have a second goal, and so a fourth star: an easy goal and a harder one next to it. Never a room on the main path, because four stars mean a harder room. (Decided)

- You may need several runs to get all stars of a room: a goal can take longer than the shortest way, and two goals can shut each other out. (Decided, after it was one run at first) A goal is only worth a star if you can also finish without meeting it. No treasure off to the side: it was turned down.
- The first two rooms of floor 1, where you learn to play, only have the star for finishing. (Decided)
- Using undo never costs a star. The best of all your runs counts, and stars can come from different runs.
- The turns are shown only after you finish, next to the fewest: "24 turns, shortest is 21". With the stars, over the room while the rogue walks out. It goes away by itself, and sooner if you tap.
- A tap next to the menu in a room closes it, like Resume. (Decided)
- The menu in a room shows its stars on a curved ribbon that the menu panel hangs from, in the colours of the UI, with what each is for in small text above it. The stars are drawn as skulls, leaning with the ribbon. Those you have are golden, the others only cut out of the ribbon. The same ribbon shows at the end of a room, where new skulls fall onto it one by one: the ribbon dips and dust flies up. That screen stays until you choose: **Reset** to play the room again, or **Continue**. A tap anywhere else continues too. You keep the skulls either way. (Decided)
- A tap on a skull in the menu, or on the screen you get when you are out, tells how to get it, at the top of the screen for a few seconds: "Solve the room in 12 turns." or "Kill all the enemies by backstabbing them." Before you solved the room, the one for the turns says "Solve the room to reveal the fewest turns." (Decided)
- Bosses have the first two stars. (Proposed)

Goals that fit now, checked with the solver. Rooms as on screen, with the number of the file in brackets, and the turns where the goal takes longer than the shortest way:

| Goal | Rooms |
|---|---|
| Massacre | F1-9 (27, 18 turns instead of 12), F1-11 (42, 22 instead of 16), F2-1 (7, 15 instead of 13), F2-2 (8, 36 instead of 19), F2-6 (12, 19 instead of 4), F2-7 (43, 19 instead of 10), F2-11 (44, 16 instead of 9), F2-15 (32, 22 instead of 10), F1-12 (45, 17 instead of 13), F3-8 (37, 22 instead of 9), F3-16 (41, 15 instead of 11) |
| Pacifist (no kills) | F1-8 (6, 20 instead of 14), F3-12 (60, 16 instead of 15), F3-14 (49, 25 instead of 14), F2-4 (10, 26 instead of 20), F2-5 (11, 24 instead of 14), F2-7 (43, 17 instead of 10), F2-11 (44, 13 instead of 9), F2-12 (35, 18 instead of 9) |
| Undetected | None now: where it was, you got it nearly for free |
| Clean hands (no kill with the dagger) | F3-17 (21, 18 instead of 16) |
| Assassin (kill everyone, each with the dagger; Decided) | F1-12 (45, 27 instead of 13) |
| Mercy (at most one enemy dies; Decided, the name is Proposed) | F1-11 (42, 22 instead of 16), F2-3 (9, 24 instead of 21), F2-14 (15, 21 instead of 15) |
| Ninja (nobody dies and nobody notices you; Decided) | F3-18 (50, 15 turns instead of 12), F2-16 (51, 13 instead of 12). In the other rooms it is impossible or free, so it needs a room made for it. An enemy that comes to look at a noise has not noticed you |
| Tactician (everyone dies in the same turn; the user's idea) | None yet, waiting for new rooms. Only possible in F2-13 (31), where it is a mediocre goal, and F3-8 (37) |
| Puppeteer (everyone dies, none by your dagger; Decided) | None yet, waiting for new rooms. Only in a room where the shortest Massacre does use the dagger, or it is the same goal |
| Most wanted (everyone the room began with chases you at the same time; Decided) | None yet, waiting for new rooms. Only in a room where it is another plan than Pacifist |

Assassin only goes in a room where something else can kill too. With only the dagger it is the same as Massacre, so there it is called Massacre. (Decided)

"Never wait" fits most other rooms, but you get it by walking back and forth, so it is no goal.

**Hints (Decided):** every room and boss has a hint for whoever is stuck. It opens after 5 failed tries in that room: being caught, or going back to the start after a move. The menu says how many it still takes. Once open it stays open, also on the screen you get when you are caught. It costs nothing, and the game never shows it by itself. A room is mostly difficult because of the many options at the start, so a hint takes away a doubt about an early step. It does not say how to do the room (the user's idea). It is light: one short sentence, such as "The one that dies is the middle one." Two sentences that told the opening were too much for the user. Rooms from the builder have none.

The hint is for the next star you lack (the user's idea): first for getting out, then for each goal, then for the fewest turns. Each opens by itself, after 5 failed tries at that star; getting out without the star counts as one too. The fewest turns only have a hint of their own in rooms where they take an idea that you can get out without. In the others they share the hint for getting out, which is about the fastest way already. A hint of their own comes with the one for getting out under it, since you may have got out before that one opened (the user's idea). For testing, one failed try is enough. That is not so in the released game.

**Paths:** each floor has a main path to its boss, and side rooms that you can leave out.

- Finishing a room on the main path opens the next one, and the side rooms that branch off there. The rooms that teach something are always on it. Someone who can't beat a main room is stuck there: it is what it is.
- Most side rooms need nothing else. A few need a number of stars in all, and so does every boss. You never spend stars, so you can't choose wrong.
- A boss also wants a number of stars in all, counted over all floors: 12 for floor 1, 28 for floor 2 and 46 for floor 3. Whoever solves every room gets there without a single other star (12, 28 and 47 by then), so the stars for the fewest turns and the goals are never needed, but they make up for rooms you leave out. Only solving the main path is not enough (7 for floor 1). The map shows the number under a shut boss. A boss you beat stays open. If a boss is still shut when every room is done, the map points at no room: which stars you go back for is up to you. (Decided on 2026-12-29; it was 20, 55 and 90 before, where solving every room was not enough for the first boss)
- Side rooms look different on the map. They keep their number, and you enter them from there. After every room the map opens. A golden ball rolls along the corridor from that room to each room it opened, which pops up in its own colour with its empty skulls under it, in a small burst of dust and golden sparks. After a boss the ball goes down the stairs and the map turns to the next floor. Then the next room turns golden and moves a little, and a button Play at the bottom goes there; you can also tap any other room (the user's idea: the room you had just finished was the golden one before). If the run opened nothing new, such as when you play a finished room again, no ball rolls and the map stays on its floor. The game still remembers how far you had got. A room you finished always stays open. **Resume** is only there when a room is still being played. Under it is Quit to main menu, as quiet as in the menu of a room. (Decided)
- At the top the map shows on one line all your skulls, golden, and how many this floor still has for you, grey, down to 0. (Decided)
- A tap on the stairs turns to the floor they lead to, if there is one. The rooms come first: the stairs only take a tap where they are drawn. (Decided)
- For testing, the frames per second are tiny at the bottom right of every screen. While nothing happens the game itself goes down to 30, to save the battery. Not in the released game.
- For testing, the start screen has two buttons under the hero: Unlock all opens every room, Wipe progress takes all stars and shuts them again. Both look as quiet as Quit to main menu. They are not in the released game. (Decided)

| Side room (Proposed) | Why | Stars needed |
|---|---|---|
| F1-5 (25), F1-7 (26), F1-9 (27) | combine what came before | |
| F1-11 (42) | killing everyone and killing at most one each take another plan than getting out (Decided) | |
| F2-3 (9), F2-4 (10) | long, 21 and 20 turns, and nothing later needs them | |
| F2-7 (43), F2-11 (44) | getting out, killing everyone and letting everyone live each take another plan | |
| F1-12 (45) | getting out, killing everyone, and doing that with only the dagger each take another plan (Decided) | |
| F2-14 (15) | the hardest of the floor | 30 |
| F2-16 (51) | the way out stabs the two in the middle column, and Ninja lures one out and takes the column next to it (Decided) | |
| F3-7 (59) | long, 27 turns: a lap with one hunter behind you (Decided) | |
| F3-10 (20) | the obvious way is one turn short | |
| F3-12 (60) | the hard room of the shadow step behind whoever is about to open the gate, and Pacifist needs the other enemy for it (Decided) | |
| F3-14 (49) | shadow step to a lured dog, then hide behind it | |
| F3-17 (21) | the hardest of the floor | 50 |
| F3-18 (50) | the way out kills the patrol that stands in it, and Ninja needs another way past (Decided) | |

You get to the map after every room, and with Back to map in the menu. (Decided)

### Approaches

- **A main path with side branches (chosen):** rooms that teach something can't be missed, hard ones can.
- **Any room can be skipped, with the next two or three always open:** less work, but then you can miss the room that teaches an ability, and the paths don't really differ.

Later: stars may also open a new hero with abilities and floors of its own.

## Look

The style reference is **Tunic**: soft, rounded 3D shapes with matte colours, seen from an angle above. The Link's Awakening remake was close but too plastic, and Lara Croft GO was too sharp.

**Proposed**
- Every enemy clearly shows which way it is facing, because the rules depend on it.
- Heroes and enemies stand out from the floor by colour and shape.
- The camera is fixed and shows the whole room.

## How it gets built

### Approaches

| Approach | For | Against |
|---|---|---|
| **A. Simple 3D models (Proposed)** | Matches Tunic, facing is easy to show, one model covers every direction | Needs lighting and shading work to look soft |
| B. 2D pictures drawn at an angle | Light on phones | Every character needs separate art for each direction |
| C. 3D models turned into 2D pictures | Tunic-like look, light on phones | Extra step for each art change |

**Proposed: A.** It fits the style best, and rooms this small should be manageable for a phone.

### Technical choices

- Decided: Godot 4.8 with GDScript, no C#. The installed .NET version runs GDScript too.

Proposed:

- Android first. An iPhone version needs a Mac.
- It has to run at 60 frames per second on a mid-range phone from 2019 (Mi 9T), with smooth edges. So: the OpenGL renderer (Compatibility), no shadow map, light worked out per corner point, and rooms leave out what faces away from the camera. The stone, which fills the screen, works out its own light per pixel in its shader (`StoneLight` tells it where the torches are), because the engine's own way took half of the time for a frame. The edges are smoothed with two samples on a phone and four elsewhere. Every effect is drawn once, unseen, when the first room opens (`WarmUp`), and the next room is built bit by bit while nothing moves, so that a first strike and a change of room don't stutter.
- The puzzle rules are kept separate from the graphics, so they can be tested on their own.
- Each level is a small data file. An automatic check confirms that every level can be solved.

## Build order (Proposed)

1. **Prove the fun:** six rogue rooms with guards, patrols, hunters that chase, and spikes, using plain shapes. No abilities. Includes undo and restart, playable on the PC and then on an Android phone. Stop here and decide whether it is fun.
2. **Add stealth and abilities** (built, with rooms 7 to 15)**:** hunters that return to their post, the rogue's stealth, shadow step and distract, with rooms built around them.
3. **Add variety:** the two-tile character, the knight, the mage with fireball, and the slime, with a few rooms each.
4. **Add the look:** Tunic-style models, colours, animation and sound.
5. **Add swapping:** shrine tiles, and rooms that need more than one hero.

## Still open

1. What do you earn between levels? Direction: new heroes and abilities, never stronger stats, because those would break hand-made puzzles. The fixed kit keeps new abilities from breaking old rooms. Optional treasure for bonus rooms or outfits is a possible extra. Nothing in the first version.
2. How long should a room take? **Proposed:** under a minute once you know the solution.
3. What is the final name? "Dungeon" is a placeholder.

## Look

**Decided:** the torchlit crypt (mood B in `docs/art/concept.png`): soft, rounded shapes, cool stone and warm torches. The exit is a stone arch with a black doorway that the hero walks into.

- Enemies are skeletons, told apart by shape as well as colour: guard with helmet, shield and a short sword with a slight point (it had a spear, and the patrol the sword: the user swapped them); hunter in red with the bare skull of a mastiff and nothing in its hands, because it bites (it had an axe, which the user dropped): wide and heavy, with a jaw that sticks out, fangs pointing up from it, small ears and a spiked collar (the user's pick, as the one that runs you down; a red hood over a hound's skull came before it, and whole dogs on four legs were tried and did not fit the hopping bags). The patrol walks its round with a candle stuck on its skull in its own wax, whose flame wavers and gives light, and a pike held upright (the user's pick; a night watchman with a wide hat and a lantern on a pole came before it, and the hat made no sense). (A shield-bearer for the guard and a bone hound on four legs for the hunter were tried and turned down by the user.)
- At the bottom of the title stand the turns used so far, "Turn 0", also in the released game. Between the title and the turns stand the goals of the room that you do not have yet, each with a small skull and its name; a tap tells how to get it, and nothing warns you when it is lost. Once you solved the room, the fewest turns stand there too, "12 turns", until you have that skull, but not next to two goals. (Decided) The fewest turns stand over their skull in the menu. (Decided) Those numbers come from `tools/count_turns.gd`: run it again after changing a room, a character or a rule.
- Floor markings differ in pattern as well as colour: red with a skull is caught, dashed orange is spotted, dashed orange with a skull is caught at the end of this turn (an enemy looks back there, or a patrol turns around or walks up to it, or it is right in front of an enemy that chases you or walks back to its post: move away and you are fine), plain green is where shadow step lands (red with a skull if that is deadly). On a pressure plate the middle of a marking is nearly clear, so that you still see the plate; the edge and the skull stay. (Proposed)
- **Sound (Decided):** the game is silent, except for the skulls that drop onto the ribbon after a room: each comes down like a boulder, with air that rushes in, a hard and very low hit, and grit and dust that settle, deeper with every skull of the room you have. The user picked it over a stone slab and a heavy lid, after softer thuds without weight. A sound for every turn (steps, spikes, spotted, stab and so on) was tried and dropped: it added nothing and was slightly annoying (the user). Sound belongs where something lands, not where you think. Something before the skulls (a shiinng, a jingle, a door, a rumble) or a deep bell with the last one was tried and did not fit. More sound is shelved for now (the user). It has to be subtle, never bombastic or repetitive, and nothing can only be heard.
- Undo is a return arrow at the top left, as in Snakebird. Reset is behind the settings cog at the top right. That menu has no title: Resume, Reset room and Sound: on or off, then under a line what leaves the room: Back to map and Quit to main menu, which is quieter than the others: lower, on a dark ground with a thinner outline, but its outline and text as bright as theirs, or it looks as if it can't be pressed. (Decided)
- The back button of the phone, or its back gesture, closes what lies on top, one thing at a time, the way its own button or a tap next to it does: an explanation, the menu, the map. In a room it lets go of the ability you aim, or else opens the menu. When you are caught it undoes, and after a room it goes on. From the map after a room it goes to the start screen, and only there it leaves the game. The builder works the same, and back from trying a room out goes back to building it. On a computer, Escape does all this. (Decided)
- A finger that rests on an ability in a room opens its explanation, the same as on the start screen, also when the ability is used up. Lifting the finger then does not use it. A tap next to the explanation closes it. (Decided)
- The room is alive while you think: everyone breathes and blinks, the patrol's candle flame wavers, dust drifts and the torches flicker. Standing still never turns a body, because facing is part of the puzzle. Only a hunter that lost you looks around, and only with its head.
- Small creatures live in the walls: mice peek out of crevices and hide when someone stands in front, beetles walk the walls, a spider hangs from the back wall. They never come onto the floor, so nothing there can be taken for a piece.
- The rogue keeps facing the way it came in. It does not turn to the camera. (Decided)
- Where the hero starts at the bottom or a side edge, a way in leads to that tile from outside the room and fades away. Between the rooms of a floor it is a level, plain path with nothing that looks like a step. Only the first room of a floor has stairs there, which come down to the hero's tile: you came from outside, or from the floor above. They stay low near the room, so they never hide the hero. The way in is the floor of the room running on, in its colour and under its light. It has no walls of its own: the outer wall ends right beside it. Either way in fades to nothing well before halfway along, so it does not reach far out of the room: it becomes see-through, not dark, so whatever lies around the room shows through it. (Decided)
- The exit is a level passage through the arch into the dark. You can't shadow step onto the exit, so its whole tile looks different from the floor: paler stone, a low post with a small flame in each front corner, and two low half-round steps, the lower one as wide as the arch and the upper one as wide as its opening, before the arch. The front, the left and the right stay open, because a room can lead to any of them. Where bars shut the exit, the posts stand a little further in. (Decided, the user's pick; a plain tile, a trapdoor, a glowing hole, a fan of stones, a carpet, dark flagstones and creeping darkness were turned down.) Only behind the arch does the floor darken, evenly, with nothing that looks like a ramp. Only a boss room has stairs going down there: it has the pale stone and the posts too, but no doorstep.
- The rogue is modelled in Blender (**Decided**, also tried on the phone): the same figure as when it was built from simple shapes, with a rolled rim round its face, a hood tip that curls over, folds in its robe and a scarf wound twice round its neck with two tails down its back (the user's pick from sketches; a shoulder cape, and a belt with a pouch and a patch, were not chosen). Its cloth moves: the hem, the tails and the hood tip breathe while it stands still, stay behind when it moves and swing on when it stops. As the main character it may cost a little more than the rest, about 4,500 triangles.
- What someone wears decides how they move (the user liked this): all keep the simple outline down to the floor, without legs, but not all are the same bag. The rogue's robe flows. The guard is a heavy chess piece (**Decided**): a stiff bell of leather without folds on an iron foot, one seam down the front, and a cap with a nose guard and a gold ridge from brow to back, which shows the line he looks along. He stands dead still, tips onto the edge of his foot as he goes, comes down flat, rocks back once, and his shield and sword jolt a moment later. He turns by leaning back on that edge, without a hop. The settling comes after the step, so nobody waits for it.
- **Everyone is chibi: a bit cute, also the enemies (Decided).** A big round head on a small round body, big eyes and a short muzzle or jaw. The first Blender models lost that here and there, the hunter most of all: a long snout, half-hidden eyes and rows of spikes made it a wolf instead of a small mastiff. No skull shows a row of teeth, also not the guard's: he has the same face as the patrol. The hunter keeps the shapes of the very first one, built from simple shapes: a wide jaw with two fangs, and pointed ears. Only its collar is new: dark leather with spikes, that stands out from the red. Rounder ears, bigger eyes and a stripe made it worse. (Decided) **As little detail as possible:** a body is a plain bag with one belt or one stripe at most. Buttons, seams, studs, rivets, buckles and clasps were taken off again. (Decided)
- The other enemies are modelled in Blender too (**Decided**, also tried on the phone). They keep everything the user decided about them. The patrol wears a long, heavy watch coat, which swings to the other side with every step and which it does not hop in. The hunter leaps in a tight hide. The bull's bag stretches as it goes and squashes as it lands. The Warden rocks like the guard, but he is heavier and tips less. The Bell Ringer never leaves his place, so only his bell moves. It swings out behind him and hardly to the front, or it cuts into his hood.
- **You can see from every side which way someone looks (Decided).** From behind, the patrol and the hunter were the same pale ball in another colour. Now nearly everyone has something along the line it looks: the rogue the tip of its hood, the guard his gold ridge, the patrol a stand-up collar that is open in front, the hunter only its ears and the tops of its eyes (a stripe over its skull was tried and taken off), the bull a strip of red hide over its skull, and the Warden the bar over his nose, which runs on over his helmet. The Warden's steel is darker than the floor.
- **The stone gives way to who stands on it (Decided).** On floors 1 to 3 the stone gets a little less light than the characters, so that they and the marked squares stand out. Floor 4 was dark enough. Nobody has a shadow: one that falls to a side took more than it gave, and a faint round one under everyone looked wrong. A floor of worn, split stones was turned down (the user heavily disliked it). (Decided)
- The rogue holds its dagger in a reverse grip: the fist in front of the body, the blade lying along the arm with its point out to the side. A backstab is a lunge: the rogue takes a small step back while it draws the dagger, then dashes onto the enemy with the blade held out in front, point first, leaving a thin white streak. The enemy is thrown only when the blade is in, far enough to land clear of the rogue, with one white star where it went in and no sparks. The streak and the star are drawn over everything. Tried and dropped: a small stab (too hard to see), a swipe across the front (wrong for this grip), and a stab down from over the head, which from above was hidden under the enemy standing on the same tile. A hit on a boss uses the same thrust. (Decided)
- See-through things are drawn in a fixed order: floor markings first, then the shape of each see-through piece, then its colours, then dust. That keeps the parts of a piece from showing through each other. Dithering was tried for the rogue in stealth and looked worse.
- Noise: while aiming, the tile where the pebble would land is faintly marked in cream for each direction, but not the tile you stand on. Pointing in a direction or at a marked tile, with the finger still down, lights up that tile, and every enemy that would walk to it gets a pale, see-through "?" over its head that gently pulses: the ghost of the mark it gets once you throw. (The user's idea: a solid one was too loud, and an outline in walking dashes didn't work that well either.) Lifting the finger throws, by a swipe or, as with shadow step, by a tap on a marked tile. (The user's idea.) (Decided, after three versions. The first had rings for all four directions at once and a green frame round who would come. The second also drew the throw, with a dotted line, the pebble and pulsing rings: decent, but the user was no fan of it, and it only repeated what you see when you throw.)
- Shadow step: while aiming, every enemy you can step behind is marked the way the floor marks everything else: the four corners of a pale green frame on its tile, and faintly the square you would land on behind it, in green, or in red with a skull if raised spikes or an enemy would knock you out there. Hovering one (a mouse over it, or a finger held on it) opens the frame up and lights that square in full. Lifting the finger there takes the step. The rogue vanishes in a puff of dark smoke and grows out of a second puff behind the enemy.
- Where the exit has stairs, the tile in front of it is shut and only one side is open, the exit stairs start at that side and turn a quarter to go down through the arch: three wedge-shaped steps round the corner, then straight on.
- Cracks, moss, litter and the shades of the stones are scattered from the room's layout: every room is dressed differently, and a room looks the same each time you come back to it.

## Tutorial

**Decided:** rooms teach by showing, inside the room, in the room where an idea first matters. The room stays fully lit and nothing lies over it: no dark screen, no pop-ups. A few words are cut into the tops of the walls, and a hand shows what to do until the player has done it.

- The words are Roman capitals (Cinzel, thin) cut into the stone with a flat bottom. The word that matters has gold laid in, the rest is bare stone. They belong to the room and stay after the lesson. No moss, pebbles, bones or beetles on a wall with words. They are real text (`Tutorial.ENGRAVINGS`), so they can be translated: the game writes and carves them when a room opens, and a longer text is made to fit the stone.
- The hand is a real model in the room, drawn as a sign over it: flat, see-through bone-white with an even, solid outline, no light or shadow on it, and a wrist that fades out (lit skin did not fit the rest of the game). The finger hangs in a loose curve and presses from the wrist, and leaves a golden dot, ring or trail where it touches. It shows its move next to the hero, so that it hides nothing. It is our own model, made by `tools/make_hand.gd`.
- Room 1: "Swipe to move". The hand swipes up until the player moves. Red squares and the exit are not explained: the skull and the arch speak for themselves.
- Room 2: "Strike from behind". A golden dagger is cut into the tile behind the guard and points at its back. Standing there, the hand swipes into the guard's back.
- Room 3: "Tap to wait". The hand taps next to the hero and goes along with the hero until the player has tapped once. You can move right away: being made to tap first felt wrong. Moves are refused only while a new ability is pointed out.
- **Licences**, a small button under Play on the start screen, shows what the game is made with: Godot with the libraries in it, the two fonts and the Android parts. Each is a button that opens its licence, because those texts have to come with the game. The engine knows its own. Whatever else comes from someone else has to be added in `src/game/licences.gd`.
- Two fonts. Cinzel, which has capitals only, is for titles, headings, buttons, numbers and the words cut in stone. Alegreya is for whatever is a sentence: the description of a character, a hint, what an ability or a skull means, the text of a licence. A sentence in capitals alone was hard to read. A label gets it with the theme type `Prose`.
- The look of the UI is that of a crest (the user's pick, after rounds of mock-ups): buttons are oxblood red with cut corners, a bone-white outline and a hard dark shadow under them; panels (settings, the cards, the builder's) are a very dark wine red with a bone-white edge (a light parchment panel was built and turned down); text on the dark of the room is bone-white. The font is Cinzel, engraved Roman capitals with small capitals for small letters, under the SIL Open Font License (`src/art/fonts/`, with its licence text). In the icons hard things are cut like the buttons, with straight edges and sharp corners (the arrow, the cog, the stone, the exclamation mark, the skull), and soft things stay round (smoke, sound waves, eyes). A small button that stands in a row with text (the minus and plus of a number, the switch between tiles and dividers in the builder) is only a thin outline with no fill and no shadow, so it does not weigh as much as the buttons that do something big. The shadow step icon shows the rogue as in the game (round hood, face, scarf) with the ragged tail of the stealth form, between banks of smoke; where smoke lies over the rogue it is cut away, so nothing shows through the smoke.
- In the level builder the first tile you paint with is an eraser, in both rows: on tiles it makes a tile floor again, between tiles it takes the wall or gate away. Floor is therefore not among the pieces to choose from, and the eraser cannot be filled with anything else. You start with the wall in your hand. The exit can only stand in the back row, where its arch is in the back wall: anywhere else it is refused, and a room that has it somewhere else gets it moved there. The tiles you paint with are not buttons to look at: only the picture, as large as it fits. The one in your hand has a golden edge and the others are a little faint. (Decided)
- Every button stands over its shadow. Under a mouse pointer it gets a little lighter, and while it is pressed its face sinks onto the base, with what is on it. Whatever is chosen stays down and turns golden: an ability while you aim it, the room you are in on the map, or after a room the one you go to next, a floor, a hero. (Decided)
- The icon of shadow step is the rogue itself, hood and eyes, rising out of a puff of smoke: the same thing its animation shows. Not a skull, which means danger everywhere else.
- The icon of noise is a thrown stone that has landed, with two rings spreading on the floor around it: the rings go all the way round and pass behind the stone, like the ring the sound makes in the room.
- Ability icons have two tones: what the ability is about (the rogue, the exclamation mark, the stone and its throw) in full cream, and what surrounds it (smoke, sound waves, rings) in the same cream at about half strength. See-through, not a gray of its own, so it also fits the golden pressed button.
- The button of an ability is only its icon, bigger than undo and settings. It is dim when the ability is used up, and half lit when you can't use it right now. (Decided)
- A new ability is taught in the first room that has it, with words on a wall, the icon of its button cut into the wall tile above or below them, and the hand tapping its button: "Noise distracts" in room 7, "Shadow step behind an enemy" in room 11, where the hand then taps the enemies in reach. The full explanation is in the main menu, behind the ability's icon. The hand only comes at a moment when the shortest way out starts with the ability: used earlier it is wasted and the room can no longer be won. While it points at the button, nothing else works, not even undo, until you use the ability; only the settings still open. (Decided)
- The tutorial plays every time one of these rooms is loaded. Undo and reset do not bring a finished step back.
- Wall tiles that lie next to each other are one wall: the body, the capstone and the lighter slab on top run through from tile to tile, also round corners and across a block of four, and so do the bricks of their fronts. Tiles that only touch at a corner stay apart. The outer wall at the sides and the front is as high as the wall tiles and has the same capstone, so a wall tile at the edge of the room is one with it: they share the capstone, and the outer wall has the same lighter slab on top, which the tile's slab runs on into (the user's call). The walls frame the room: the back wall has that slab too, a side wall ends inside the front one so they don't cross at the corner. The slab lies out to the outer edge all the way round, with a dark rim only towards the room. The outer wall at the front is low. A side wall is as high as the back wall where it meets it and slopes down to the height of the front wall where it meets that, so that from above the walls round the room are one smooth frame under one slab. Next to high wall tiles in the first or last column it stays as high as they are and slopes down from the last of them, so that it is one with them. Past either end of the slope its slab lies flat in the slab of the back or the front wall, so that no dark rim crosses the frame at a corner (the user's call: high side walls did not meet a low front wall well, and low ones looked loose from the back wall). Inside the room, as high as the back wall is only a wall tile that hangs from the back wall in one line of wall tiles, as it hides nothing but wall. Every other wall tile and the low walls between tiles keep the low height, so that you see over them (the user's call, after every wall as high as the back wall hid too much; fading the inner walls out towards their top was tried and turned down too). The front wall shows its bricks and hides nothing of the last row (a high one that faded out towards its top in a pattern of dots was tried and turned down). (Low inner walls that climb to the outer wall in broken courses of bricks were tried and turned down.) The low walls between tiles have the same top as the low wall tiles, and their slab runs on into the slab of a wall they end at. A low wall that ends at the corner of a wall tile stands inside that tile's row or column, its edge flush with the tile's, so that it runs straight into the tile; a low wall across it reaches as far as where it stands. The stone is lit at every pixel instead of at the corners, so that pieces lying in each other show no seam near a torch. A room has a few torches (two to five by its size) at places picked by its look, on the back wall or on the face of a wall tile, never within 2.6 tiles of each other and none inside a wall tile. One to three cobwebs hang in upper corners picked the same way, each of its own size and number of threads, away from the doorway and the torches. The spider and the beetle on the back wall keep clear of the torches too, the outer wall's ends are the posts of the way in. In the first row a wall tile runs into the back wall. The outer wall leaves a gap where the hero came in. All wall tops have one colour in the mesh, so there is no seam; a shader on the room's stone then makes whatever stands up from the floor a little lighter or darker and a little warmer or cooler by where it stands, in soft patches that lie differently in every room. The floor is left as it is. The low walls between tiles are of the same stone, so the patches run on from a wall tile into them. A low wall that ends against the corner of a wall tile stands a little aside from the line between the tiles, so that its edge runs on from the tile's edge in one line (the user's choice). With a wall tile on either side, one at each end, it stays on the line.
- The low walls between tiles are as high as the wall tiles and built the same way. A straight row of them is one wall, two that meet close the corner, and one that ends at a wall tile or the edge of the room runs into it. One along a wall tile is not drawn: the tile already stands there.
- A patch of moss is one flat cushion with a scalloped edge and a lighter one on top, not a heap of loose blobs. On a wall it hangs over the front edge in a few short tongues.
- No two bricks in a course are as long, and where the joints lie goes by the course and the place in the room, not by where a stretch of wall starts. Every room, and every wall in it that stands further to the front or the back, has its own. So the faces of wall tiles next to each other, and the back wall on both sides of the arch, are one wall with courses that run on. Bricks that were all as long, starting anew at every stretch, read as a stamped pattern. (Decided)
- Wall bricks have square corners: at game size the rounding did not show, and it was a quarter of a room's triangles.
- All three enemies are plainly skeletons, and all are hopping bags like the rogue: no arms, ribs or feet. The guard's bag is worn leather, not bone-coloured, and reaches the floor (it showed two stumps of bone under it, and so did the patrol's: the user had both taken off), under a cap that sits straight and snug on the skull with its rim just above the eyes (it sat pushed back, which read as off-centre). Standing still, a skeleton tips its skull to one side now and then with a short rattle; it never turns it, so where it looks stays plain. The guard weighs its spear.
