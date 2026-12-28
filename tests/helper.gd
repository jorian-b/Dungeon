extends RefCounted
## What several test files need.

const MOVES: Dictionary[String, Vector2i] = {
	"u": Vector2i.UP, "r": Vector2i.RIGHT, "d": Vector2i.DOWN, "l": Vector2i.LEFT, "w": Vector2i.ZERO,
}


func load_room(number: int) -> RoomState:
	return RoomParser.parse(FileAccess.get_file_as_string(Floors.path_of(number)))


## Rooms for tests to play in. They were copied from the game once and belong to the tests now:
## changing a room of the game changes nothing here, so no test fails over it. A test loads a
## numbered room only when it is about that room, or about what the game keeps per room number.
const EXAMPLES: Dictionary[String, String] = {
	"patrol_without_a_purpose": "..E..\n.l.##\n#..#.\n#.>..\n#xx#.\n.#...\n..S.x",
	"both_abilities": "E#..#\n.....\n..L#.\n#.##.\n..#.#\nR....\nS.L..\n\nshadow_step 1\nnoise 1",
	"spikes": "...E.\n###x#\n...x.\n.#.L.\n.....\n.##.#\n.S...\n\nshadow_step 1\nnoise 1",
	"spikes_and_a_lure": "..E..\n##x##\n..x..\n.#..S\n....L\n.....\n#..#.\n\nshadow_step 1\nnoise 1",
	"hunter": "..E..\n#..#.\n.#...\n...<#\n#.#..\n#....\n#.S.#",
	"hard": "E....\n##..#\n..^.D\n#.=..\n...#.\n#...S\n>...o",
	"many_states": "E>...\n##.#x\n.x#..\n..x.L\n...<.\n.x..#\n#S...\n\nnoise 1",
	"bell_ringer": "##E##\n##=##\n....D\n.#.#.\n..T..\n.#.#.\nS....\n\nshadow_step 1\nnoise 1",
	"warden": "##E##\n..W..\n.#=#.\n...#.\n=.o.=\n.#...\n..S..\n\nshadow_step 1\nnoise 1",
	"two_hunters_and_a_gate": "#..E#\n.....\n.##=#\n#...S\n.....\n>..o#\n#.#^#",
	"guard_onto_spikes": ".E###\nxD###\nx...#\n###.#\n.<..#\n.####\n...S#\n\nshadow_step 1\nnoise 1",
	"guard": "E#...\n...#.\n.....\n###..\n..R..\n..#.#\n#..S.",
}


func example(name: String) -> RoomState:
	return RoomParser.parse(EXAMPLES[name])


## You are on the plate that holds the gate open, and the Warden stands in it: a step to the right shuts it on him.
static func warden_in_the_gate() -> RoomState:
	var state := Rules.step(RoomParser.parse("#.##E\n#W=oS\n#.##."), Vector2i.LEFT)
	state.enemies[0].pos = Vector2i(2, 1)
	state.enemies[0].facing = Vector2i.LEFT
	state.enemies[0].mode = EnemyState.Mode.CALM
	return state


## Null as soon as a move is refused.
func play(room: String, moves: String) -> RoomState:
	var state := RoomParser.parse(room)
	for move in moves:
		state = Rules.step(state, MOVES[move]) if state != null else null
	return state
