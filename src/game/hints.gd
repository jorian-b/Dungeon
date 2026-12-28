class_name Hints
extends RefCounted
## A hint for every star of a room, for whoever is stuck there. You get the one for the next star you lack: first for
## getting out, then for the goals, then for the fewest turns. Each opens after a number of failed tries at that star,
## costs nothing and stays open. The game never shows one by itself.

## How many failed tries open a hint. Only one for whoever makes the game.
static var TRIES := 1 if OS.is_debug_build() else 5
## The first step of each room, solved. A room is mostly hard because there is so much to try at the start, so a hint
## takes away one doubt there. It never says how to do the room. Keep it light: one short sentence, no explanation.
## These are about getting out.
## Taken from the solver's way out. Look at it again after changing a room: it may no longer be true.
## A variable only so that the tests can bring hints of their own.
static var TEXT: Dictionary[int, String] = {
	# Floor 1.
	1: "Go left, where the guard can't see you.",
	2: "Get behind the guard.",
	3: "Let the patrol come down first.",
	25: "Stab the guard from the right.",
	4: "You can't cross two spikes in a row.",
	26: "Step aside and let the patrol pass.",
	5: "Let the hunter see you on the left.",
	6: "Let the hunter chase you over the spikes.",
	27: "Lead the hunter around behind the guard.",
	28: "Wait a turn at the bottom, so that it lines up with the spikes.",
	42: "The first one to stab is the hunter next to you.",
	45: "You can get out without the hunter ever seeing you.",
	101: "Not every charge has to end in a hit: one is just to get it in the right place.",
	# Floor 2.
	7: "Tap the ability button to make the near guard turn its back to you.",
	8: "One noise can distract both the guard and the patrol.",
	9: "The middle hunter has to turn its back to you.",
	10: "Save the pebble for the guard.",
	11: "The hunter has to come down before you step behind it.",
	12: "Start with the pebble.",
	43: "The pebble belongs on the spikes on the left.",
	29: "Stab the guard next to you first.",
	13: "Make the guard look down.",
	14: "With a noise you can get the guard to chase you.",
	44: "The two hunters at the door can die on the spikes.",
	35: "The pebble belongs on the spikes.",
	31: "Save the noise for the guard.",
	15: "Start with a shadow step behind the patrol.",
	32: "Start with a shadow step behind the nearest hunter.",
	51: "One pebble can turn two backs to you.",
	102: "Deal with the guard before you touch him.",
	# Floor 3.
	16: "Stand on the plate and let the hunter come to you.",
	17: "The hunter can hold the spike gate open for you.",
	18: "The hunter is the one for the plate.",
	46: "Go through the spike gate right away.",
	33: "The two hunters can block each other on the way home.",
	36: "The pebble belongs on the plate.",
	47: "Go through the lower spike gate first.",
	19: "The two hunters can block each other on the way home.",
	37: "You can shadow step into an open spike gate.",
	34: "A hunter stays on the plate while another one blocks its way.",
	20: "Be on the plate when the hunter gets home.",
	38: "Get close to the lower guard before you make a noise.",
	48: "Start with the lower hunter.",
	40: "Start with the pebble, to the right.",
	49: "The shadow step is for waking the lower hunter.",
	39: "The guard is the one for the plate, not the hunter.",
	41: "Stab the guard in your row first.",
	21: "Start with a shadow step behind the guard that looks up.",
	50: "Start with a shadow step behind the lower patrol.",
	103: "On his way home, he walks through the spike gates at the sides.",
	# Floor 4.
	52: "Let the hunter follow you to the cracked crust.",
	57: "The hunter has to get stuck on the plate.",
	56: "Let the left hunter chase you in a clockwise circle at the bottom.",
	53: "Let the middle hunter follow you over the crust.",
	55: "Lock the lower hunter up where you came in.",
	54: "Get the lowest hunter stuck on the bottom row.",
}


## The same for the goals of a room.
static var GOALS: Dictionary[int, Dictionary] = {
	6: {
		RoomGoal.Kind.KILL_NONE: "Run a circle at the bottom.",
	},
	27: {
		RoomGoal.Kind.KILL_ALL: "The hunter dies last, at its post.",
	},
	42: {
		RoomGoal.Kind.KILL_ALL: "The hunter on the left dies last.",
		RoomGoal.Kind.KILL_ONE: "The one that dies is the middle one.",
	},
	45: {
		RoomGoal.Kind.KILL_ALL: "The hunter dies on the spikes.",
		RoomGoal.Kind.ONLY_DAGGER: "Get behind the hunter's post while it is still around the corner.",
	},
	7: {
		RoomGoal.Kind.KILL_ALL: "Let the second guard go home first.",
	},
	8: {
		RoomGoal.Kind.KILL_ALL: "They both die on the spikes at the bottom right.",
	},
	9: {
		RoomGoal.Kind.KILL_ONE: "Lure the hunter away, and get past the guard with noise.",
	},
	10: {
		RoomGoal.Kind.KILL_NONE: "Save the noise until you are in the top row, with the hunter close behind you.",
	},
	11: {
		RoomGoal.Kind.KILL_NONE: "A noise can make the hunter lose your scent.",
	},
	12: {
		RoomGoal.Kind.KILL_ALL: "Stab the guard above you first.",
	},
	43: {
		RoomGoal.Kind.KILL_ALL: "Start with the guard: it dies on the spikes.",
		RoomGoal.Kind.KILL_NONE: "With good timing, the hunter can step on the spikes and live.",
	},
	44: {
		RoomGoal.Kind.KILL_NONE: "Lead the left hunter at the door away to the left.",
		RoomGoal.Kind.KILL_ALL: "The bottom hunter dies by your dagger.",
	},
	35: {
		RoomGoal.Kind.KILL_NONE: "Throw the pebble up.",
	},
	15: {
		RoomGoal.Kind.KILL_ONE: "The one that dies is the hunter.",
	},
	32: {
		RoomGoal.Kind.KILL_ALL: "Let the left hunter chase you over the spikes.",
	},
	51: {
		RoomGoal.Kind.NINJA: "Throw the pebble to the right.",
	},
	46: {
		RoomGoal.Kind.NO_DAGGER: "Step aside and let the patrol walk down past you.",
	},
	37: {
		RoomGoal.Kind.KILL_ALL: "The hunter dies last, on the spikes.",
	},
	20: {
		RoomGoal.Kind.KILL_NONE: "Go around the hunter behind the spike gate.",
	},
	49: {
		RoomGoal.Kind.KILL_NONE: "The shadow step can wait: do it from the alcove at the top left.",
	},
	41: {
		RoomGoal.Kind.KILL_ALL: "They both die on the spikes.",
	},
	21: {
		RoomGoal.Kind.NO_DAGGER: "Shadow step behind the guard at the top.",
	},
	50: {
		RoomGoal.Kind.NINJA: "Wait until the lower patrol has walked down.",
	},
}
## Only for rooms where the fewest turns take an idea that you can get out without. In the others the hint for getting
## out is about the fastest way already.
static var SHORTEST: Dictionary[int, String] = {
	101: "The shorter its charge, the sooner you are behind it.",
	42: "Stab the middle one too, from above.",
	45: "The way past the hunter is one turn shorter.",
	8: "It's fine to be chased on the way out.",
	9: "Waiting a turn at the right moment lines up the spikes.",
	10: "Stab the guard.",
	11: "Don't let the hunter come all the way down before you shadow step.",
	44: "Take both hunters at the door over the spikes in one go.",
	31: "The pebble can pull the guard right onto the spikes.",
	15: "The guard dies on the spikes too.",
	32: "Wait next to the spikes for the guard.",
	51: "Stab the patrol too.",
	46: "Stab the guard.",
	34: "Step on the plate twice, and wait there the second time.",
	20: "The first time, you lure the bottom hunter faster by not standing on the plate.",
	48: "Don't wait on the way: you reach the spikes just in time.",
	49: "Shadow step as soon as the upper hunter is on the plate.",
	21: "The top guard is the one for the plate.",
}


## The next star to give a hint for, with the stars you `got` in this room. 0 if there is no hint to give.
static func star(room: int, got: int) -> int:
	if not got & Stars.FINISH:
		return Stars.FINISH if TEXT.has(room) else 0
	var goals: Array = Stars.GOALS.get(room, [])
	for i in goals.size():
		if not got & Stars.bit(room, i) and GOALS.get(room, {}).has(goals[i]):
			return Stars.bit(room, i)
	var can_be_faster := Stars.possible(room) & Stars.SHORTEST and not got & Stars.SHORTEST
	return Stars.SHORTEST if can_be_faster and (SHORTEST.has(room) or TEXT.has(room)) else 0


static func text(room: int, for_star: int) -> String:
	match _counted_as(room, for_star):
		Stars.FINISH:
			return TEXT[room]
		Stars.SHORTEST:
			return SHORTEST[room]
	var goals: Array = Stars.GOALS[room]
	for i in goals.size():
		if Stars.bit(room, i) == for_star:
			return GOALS[room][goals[i]]
	return ""


## How many more failed tries it takes to open the hint for a star.
static func left(hero_id: String, room: int, for_star := Stars.FINISH) -> int:
	return maxi(0, TRIES - Progress.tries(hero_id, room, _counted_as(room, for_star)))


## You tried for this star and did not get it.
static func fail(hero_id: String, room: int, for_star: int) -> void:
	if for_star != 0:
		Progress.add_try(hero_id, room, _counted_as(room, for_star))


## Without a hint of its own, the fewest turns share the one for getting out, and what opens it.
static func _counted_as(room: int, for_star: int) -> int:
	return Stars.FINISH if for_star == Stars.SHORTEST and not SHORTEST.has(room) else for_star
