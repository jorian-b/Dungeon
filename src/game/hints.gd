class_name Hints
extends RefCounted
## The hint of every room, for whoever is stuck there. It opens after a number of failed tries, costs nothing and
## stays open. The game never shows one by itself.

## How many failed tries open the hint of a room.
const TRIES := 5
## The first step of each room, solved. A room is mostly hard because there is so much to try at the start, so a hint
## settles that, and what it is for. The rest is up to the player. It is about getting out, not about the goals.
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
	28: "Go down and around until you stand below the lower hunter. Once it sees you, run back the way you came.",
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


## How many more failed tries it takes to open the hint of a room.
static func left(hero_id: String, room: int) -> int:
	return maxi(0, TRIES - Progress.tries(hero_id, room))
