class_name Hints
extends RefCounted
## A hint for every star of a room, for whoever is stuck there. You get the one for the next star you lack: first for
## getting out, then for the goals, then for the fewest turns. Each opens after a number of failed tries at that star,
## costs nothing and stays open. The game never shows one by itself.

## How many failed tries open a hint. Only one for whoever makes the game.
static var TRIES := 1 if OS.is_debug_build() else 5
## The first step of each room, solved. A room is mostly hard because there is so much to try at the start, so a hint
## settles that, and what it is for. The rest is up to the player. These are about getting out.
## Taken from the solver's way out. Look at it again after changing a room: it may no longer be true.
## A variable only so that the tests can bring hints of their own.
static var TEXT: Dictionary[int, String] = {
	# Floor 1.
	1: "The guard watches the short way. Go left halfway up: it can't see you there.",
	2: "Start by getting behind the guard: go around on the left. It only sees what is in front of it.",
	3: "Stay at the bottom until the patrol has come all the way down and turned around. Then follow it back up.",
	25: "Start with the guard: go along the bottom and come at it from the right. Then cross behind the patrol.",
	4: "There is never enough time to cross two spikes in a row. So the way straight up is out: go left.",
	26: "Go down behind the patrol and follow it to the right. Step aside below its path, and let it come back past you.",
	5: "Go up on the left until the hunter sees you, then turn back. Lead it around the wall and come up on the right.",
	6: "Go up on the right until the hunter sees you, then run back the way you came. It doesn't look out for spikes.",
	27: "Step into the hunter's sight and turn back at once. Lead it to the left, around behind the guard.",
	28: "Go down and around, but wait a turn before you let the lower hunter see you. Then it follows you onto the spikes just as they rise.",
	42: "Start at the bottom: go around below the hunter next to you, and stab it in the back.",
	45: "Start with the guard next to you: go down and stab it from below. Then the hunter comes to you and leaves the way open.",
	101: "Step into its line right away, and straight out again. It charges past you and gets stuck: time for the first hit.",
	# Floor 2.
	7: "Go and stand right below the near guard, and throw the pebble up. It turns its back to you.",
	8: "The left side leads nowhere. Go right along the bottom, up to just before the guard can see you, and throw the pebble up.",
	9: "Stand right below the hunter in the middle and throw the pebble up: it turns its back to you. Then go up on the right.",
	10: "Go left until the hunter sees you, then lead it around the walls below. Save the noise for the guard at the exit.",
	11: "Go down, and throw the pebble once the patrol is in the far corner: it stays there for a stab. The hunter will come down to you, and then there is room behind it.",
	12: "Start with the pebble: throw it up. The guard in the middle turns, and then there is room behind it.",
	43: "Go to the row with the spikes at both ends, and throw the pebble left. The hunter walks to it without looking out for spikes.",
	29: "Start with the guard next to you: stab it from below. You can land on the spikes behind the other one, if you pick the right turn.",
	13: "Go and stand below the guard and make a noise there. It turns to you, so that a shadow step takes you past the spikes.",
	14: "Take a step to the left and throw the pebble back to where you came in. The guard goes to look, and you can lure it on from there.",
	44: "Start with the pebble: throw it to the right. The nearest hunter turns around, so that you can step behind it.",
	35: "Take one step and throw the pebble along the row, onto the spikes. The guard will walk to it.",
	31: "Start with a shadow step behind the hunter, and leave it be. Keep the pebble for the guard at the exit.",
	15: "Start with a shadow step behind the patrol and go up from there. The pebble is for the hunter on the left: get it onto the spikes.",
	32: "Start with a shadow step behind the nearest hunter and go on up. The pebble is for the guard at the exit: get it onto the spikes.",
	51: "Go up on the right, to below the hunter in the middle. Throw the pebble up when the patrol is in that same column.",
	102: "Deal with the first guard before you touch him. Let him see you and step aside, then shadow step behind the guard that comes down.",
	# Floor 3.
	16: "Go and stand on the plate, and let the hunter come for you. Step back when it is in the gate.",
	17: "Go left and up over the plate, and keep going when the hunter comes. It ends up on the plate and holds the gate open.",
	18: "Start on the plate and stab the guard next to it. Then let the hunter follow you: it is the one to stand on the plate.",
	46: "Go through the gate right away, while the patrol is on the plate. The hunter comes after you, and the gate shuts on it.",
	33: "Start with the lower hunter next to you: let it see you, and lead it away to the left. Then lure the other one out as well, so that they block each other.",
	36: "Before you move, throw the pebble left. The guard comes to look, and steps on the plate.",
	47: "Start with the lower gate: go through it when the patrol steps on the plate. Then lead the hunter around, and go where it stood.",
	19: "Start with the hunter on the right: go to the top right, let it see you, and lead it back to the left. Then go down and lure the other one out.",
	37: "Go left until the hunter sees you, then run back the way you came and up. It ends up on the plate, and opens the gate behind the guard.",
	34: "Step on the plate first: the gate opens and the upper hunter sees you. Then get the other one as well, and come back up with both behind you.",
	20: "Let the hunter see you once, and hide until it goes home. Be on the plate when it gets there: it has to turn around first, and that is the turn you need.",
	38: "Take one step and throw the pebble up. The guard on the left comes after you: take it over the plate.",
	48: "Go along the bottom until the near hunter sees you, then turn back. Take it along behind the back of the other one.",
	40: "Before you move, throw the pebble to the right. When the guard has come to look, let it follow you over the plate.",
	49: "Go down so that the hunter sees you, then up again. When it is close, shadow step behind it, and go and wake the other one.",
	39: "Start with a shadow step behind the guard and go up onto the plate. Make a noise there, and run in a small circle with both of them behind you.",
	41: "Start with a shadow step behind the guard in your row, and stab it. Then throw the pebble up at the plate, to bring the other one down.",
	21: "Start with a shadow step behind the guard that looks up, and stab it. Go on up, and get the hunter to chase you over the spikes on the right.",
	50: "Start with a shadow step behind the lower patrol, and stab it. Then use the pebble to bring the other one down into that row, with the plate in it.",
	103: "Make a noise below the plate: he turns around and comes for you. Stand on the plate until he is in the gate, and step off.",
	# Floor 4.
	52: "Go right until the hunter sees you, then back and up over the cracked crust. It breaks behind you and cuts the hunter off.",
	57: "Let the hunter see you from below. Then lead it over the plate and go up over the crust: it can't get off the plate any more.",
	56: "Let the hunter on the left see you from below, and lead it around the bottom corner. The cracked crust there breaks behind you.",
	53: "Start with a shadow step behind the hunter in your row, and stab it. Another one comes after you: lead it back to where you came in, over the crust.",
	55: "Let the lower hunter see you, and go around in a small circle over the crust, back through where you came in. It gets locked up in that corner.",
	54: "Go down first and let the lowest hunter see you. Lead it around the corner at the bottom right: the crust there breaks behind you.",
}


## The same for the goals of a room.
static var GOALS: Dictionary[int, Dictionary] = {
	6: {
		RoomGoal.Kind.KILL_NONE: "Let the hunter chase you down as before. Then turn a small circle at the bottom, and go back up on the right ahead of it.",
	},
	27: {
		RoomGoal.Kind.KILL_ALL: "Take a step to the right first: the hunter comes all the way down, which gives you time for the guard. The hunter comes last, from above, once it is back home.",
	},
	42: {
		RoomGoal.Kind.KILL_ALL: "Start with the hunter next to you, then take the top one from above. From there go straight on down to the last one: it looks away from you.",
		RoomGoal.Kind.KILL_ONE: "Go around below the hunter next to you, but let it live. Go on to the left until the top hunter sees you, and lead it back over the spikes.",
	},
	45: {
		RoomGoal.Kind.KILL_ALL: "Stab the guard next to you from below. With the hunter after you, do the same to the other guard. The spikes above that one are for the hunter.",
		RoomGoal.Kind.ONLY_DAGGER: "Stab both guards from below, with the hunter after you. Then lose it on the left, and be above its post before it comes home.",
	},
	7: {
		RoomGoal.Kind.KILL_ALL: "Stab the near guard as before and pass the other one. Then hide at the left edge until it is back at its post, with its back to you.",
	},
	8: {
		RoomGoal.Kind.KILL_ALL: "The spikes at the bottom right can take both. Bring the patrol out of its row with the noise, so that it walks down there, and lead the guard after it.",
	},
	9: {
		RoomGoal.Kind.KILL_ONE: "Don't stab the hunter in the middle: go up on the left and lure it over to that side. Then cross over, with a noise to turn the guard's head.",
	},
	10: {
		RoomGoal.Kind.KILL_NONE: "Take the hunter around the walls as before. Then get the guard to chase you too, and run a small circle with both in the top left corner.",
	},
	11: {
		RoomGoal.Kind.KILL_NONE: "Wait until the patrol walks to the left, then shadow step behind it and leave it be. That puts you below the hunter, and it comes down.",
	},
	12: {
		RoomGoal.Kind.KILL_ALL: "Start with the pebble as before, but stab the guard above you before you use the shadow step on the one in the middle.",
	},
	43: {
		RoomGoal.Kind.KILL_ALL: "Start with the guard: go down to its row, get it to notice you, and let it follow you over the spikes next to it. The hunter comes after that.",
		RoomGoal.Kind.KILL_NONE: "Go to the middle and throw the pebble up instead of onto the spikes. The hunter comes out, and you can lead it around at the bottom.",
	},
	44: {
		RoomGoal.Kind.KILL_NONE: "The first hunter has to look left this time: throw the pebble up. Shadow step behind it and leave it be, then lead the others around to the left.",
		RoomGoal.Kind.KILL_ALL: "Take one step up and throw the pebble up, so that the first hunter looks left. Shadow step behind it and stab it at once. The spikes are for the others.",
	},
	35: {
		RoomGoal.Kind.KILL_NONE: "Take one step and throw the pebble up instead of onto the spikes. The guard comes out: lead it around at the bottom and get back up ahead of it.",
	},
	15: {
		RoomGoal.Kind.KILL_ONE: "The hunter goes onto the spikes as before, but the guard lives. Take it down into the middle, turn a small circle there, and go back up ahead of it.",
	},
	32: {
		RoomGoal.Kind.KILL_ALL: "Use the shadow step on the nearest hunter and stab it. Then lure the one on the left over the spikes at the bottom. Keep the pebble for the guard.",
	},
	51: {
		RoomGoal.Kind.NINJA: "Go up on the right as before, but on to the column to the left of the hunter. Throw the pebble right from there, and go up past them.",
	},
	46: {
		RoomGoal.Kind.NO_DAGGER: "The gate takes the hunter as before. Then leave the guard alone: go up on the right when the patrol gives you room, and around the top.",
	},
	37: {
		RoomGoal.Kind.KILL_ALL: "Get to the guard and stab it as before, but don't leave yet. Go back down on the right and lure the hunter up again, over the spikes.",
	},
	20: {
		RoomGoal.Kind.KILL_NONE: "Do as before until you are through the gate. Then don't stab the hunter there: go past it on the right, and run for it.",
	},
	49: {
		RoomGoal.Kind.KILL_NONE: "Save the shadow step. First lure the near hunter up into the top left corner. Then step back down behind it, and wake the other one.",
	},
	41: {
		RoomGoal.Kind.KILL_ALL: "Shadow step behind the guard in your row, but don't stab it: let it chase you. Take both guards up with you, over the spikes on the left.",
	},
	21: {
		RoomGoal.Kind.NO_DAGGER: "Use the shadow step on the guard at the top. From there, step into the hunter's sight and back up: the spikes in between take it.",
	},
	50: {
		RoomGoal.Kind.NINJA: "Wait until the lower patrol has walked to the bottom, then shadow step behind it and leave it be. The pebble brings the other one to the row with the plate.",
	},
}
## Only for rooms where the fewest turns take an idea that you can get out without. In the others the hint for getting
## out is about the fastest way already.
static var SHORTEST: Dictionary[int, String] = {
	42: "After the hunter next to you, go up on the right and take the top one from above. Going through it is shorter than going around.",
	8: "Don't wait until the way is clear. Throw the pebble with the patrol right above you, and stay just ahead of whoever comes after you.",
	10: "Don't lead the guard away. Once the noise has turned its back to you, stab it and go straight on along the top.",
	44: "Don't lead the other two around. Run over the spikes on the right with both behind you: they die there, and the way up is free.",
	31: "Get the pebble onto the spikes on the left. The guard that goes to look is out of the way for good.",
	15: "The spikes on the left are not only for the hunter. Get the guard at the exit to chase you, and lead it over them too.",
	32: "Once the pebble has landed, stay where you are, next to the spikes. The guard comes to you and dies there, and you walk straight on.",
	51: "Stab the hunter and the patrol above it right after each other, while the noise still keeps their backs to you.",
	46: "Once the gate has shut on the hunter, the guard on the left has its back to you. Stab it and go out that way.",
	20: "Behind the gate, don't go around the hunter: it has its back to you. Go straight through it.",
	49: "Don't shake the hunters off. Go through the gate with both right behind you, and it shuts on one of them.",
	21: "With the hunter gone, let the guard at the top see you, and run back over the plate. It steps on it for you.",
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
