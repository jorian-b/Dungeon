# Level builder

## Why

Players should be able to make their own rooms, and later share them with each other. For now the
rooms only live on the device they were made on. It also lets whoever makes the game design and try
rooms on the phone instead of typing text files.

## Goals

- Make, change, test, save and delete rooms on the device.
- A built room is the same thing as a room of the game: the same text format, the same rules.

## Not now

- Sharing rooms between devices. Nothing in this design should make it harder later: a room is one
  small piece of text.
- Tutorials, the floor map and progress for built rooms.
- Characters other than the rogue.

## What the player sees

**Start screen.** The last of the six character squares shows a hammer instead of a question mark
and can be chosen. While it is chosen, the right side says what the builder is ("Builder", "Make
your own rooms and try them."), shows no abilities, and the Play button reads "Build". Pressing it
opens the builder. Choosing a character again turns the button back to "Play".

**Builder.** The room is shown in the normal 3D view. Around it:

```
┌──────────────────────┐
│ ‹ Back   My room 3   │
│                      │
│    [ 3D room view ]  │
│                      │
│ Can be won in 9 turns│
│ Wide 5 -+  High 7 -+ │
│ Shadow 1 -+ Noise 0-+│
│ . # x o = S E U u ^ B T │
│ [Test]       [Rooms] │
└──────────────────────┘
```

- Three tiles, each with a picture of a piece and an arrow above it. A touch on a tile makes it
  yellow and your painter: a touch on the room puts that piece there. The arrow opens a screen that
  covers everything, with every piece under the name of its kind (Floor, Doors, Enemies, Bosses);
  choosing one fills that tile and makes it your painter. More kinds of pieces can be added there.
- Tapping a guard, patrol or hunter with its own piece chosen turns it a quarter.
- There is always exactly one start and one exit: placing one moves it. Neither can be erased.
- Width 1 to 10 and height 1 to 14: twice the rooms of the game, which stay 5 by 7. Shrinking cuts tiles off the right and the bottom; a start or
  exit that would be cut off moves to the nearest free tile that is left.
- Shadow steps and noises from 0 to 9.
- A line that says "Can be won in N turns", "Can't be won", or "Too big to check" when the search
  passes its limit. It is worked out again after each change.
- **Test** plays the room with the real rules as the rogue. The game's usual buttons work. A room
  that is won, or the "Edit" button, returns to the builder with the room as it was.
- **Rooms** lists the saved rooms: open, rename, delete (asks first), and "New room".
- Every change is saved at once. There is no save button. A room that can't be won is saved too.
- **Back** returns to the start screen.

A new room is 5 by 7, empty, with the start at the bottom and the exit at the top.

## Approaches

1. **Edit in the 3D view (chosen).** The builder shows the room with RoomView and turns a tap into
   a tile. What you build looks exactly like what you play. Costs a rebuild of the view per change,
   which rooms of 35 tiles can afford.
2. A flat 2D grid of symbols. Simple, but it looks nothing like the game and players would have to
   learn the symbols.
3. A separate scene. Cleaner apart, but the game is one scene with screens laid over it, and Test
   needs that scene anyway.

## How it is built

- `RoomWriter` (rules): turns a RoomState back into room text. `RoomParser.parse(RoomWriter.write(room))`
  gives the same room.
- `BuiltRooms` (game): the saved rooms in `user://built_rooms.cfg`, each a name and its text. The
  tests point it at another file, like Progress.
- `Builder` (game): the screen, made in code like FloorMap. It keeps the room as a grid of symbols,
  which is what both the writer and the parser speak.
- `RoomView` gets a way to tell which tile is under a point on the screen.
- `HeroPicker` gets the hammer square and a `build` signal. `main.gd` opens the builder, and plays a
  built room without number, lessons or progress.
- The check for "can be won" runs with a limit on states so the phone does not freeze.

## Left to the builder

The look of the hammer icon and the piece strip, the exact limit of the check, and wording.
