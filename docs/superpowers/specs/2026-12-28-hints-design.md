# Hints: design

28 December 2026. Approved by the user in conversation ("go with your whole design").

**Why:** someone who can't beat a room on the main path is stuck there for good. A hint gives them a way on, without holding the hand of anyone else.

- **Unlocking:** a hint opens after 5 failed tries in that room (1 in a debug build, for testing). Being caught is a failed try. So is going back to the start after a move, by Reset or by undoing everything. Getting caught and then resetting is one failed try, not two. Restarting after getting out is none. The count is kept per character, room and star. An opened hint stays open; only Wipe progress shuts it.
- **Where:** a button in the menu of the room. Shut, it is grey and says "Hint after 3 more tries". Open, it says "Hint", and is also on the screen you get when you are caught. The game never shows a hint by itself.
- **What it says:** it solves an early step (the user's idea). A room is mostly difficult because of the many options at the start, so the hint settles the opening and lets you work out the rest with more confidence. It does not give the whole way, or the number of turns.
- **What it covers (changed on the user's word):** the next star you lack: getting out, then each goal, then the fewest turns. Each has its own count of failed tries, and getting out without the star is one too. The fewest turns have their own hint only where they take an idea that you can get out without. Elsewhere they share the hint for getting out.
- **Cost:** nothing. Every star can still be earned.
- **Rooms:** all of the game's, the bosses too. That fits "nothing explains the boss before you start", because you have failed five times by then. Not rooms from the builder.

## Approaches

- **Failed tries (chosen):** helps exactly those who are stuck, and there is nothing to manage. You can fail on purpose.
- **Tokens from bosses:** a hint is worth more, but you can spend one on the wrong room, which the design avoids for stars.
- **Time in the room:** simple, but it also counts when the phone lies on the table.
