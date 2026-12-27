class_name AbilityMoments
extends RefCounted
## When the tutorial points out a new ability: in every situation where all the shortest ways out
## start with it. Used too early it is wasted, and the room can no longer be won. Finding that out
## means solving the room, which is far too slow during play, so tools/count_turns.gd does it in
## advance and writes it here.

## Room number: the hashes of the keys of those situations.
## A variable only so that the tests can bring rooms of their own.
static var MOMENTS: Dictionary[int, Array] = {
	7: [1653738027],
	11: [182980850, 326953224, 531856777, 781155373, 1061415020, 1341674667, 1433277926, 1521923911, 1621934314, 1640672364, 1920932011, 2201191658, 2390130800, 2481451305, 2500189355, 2780449002, 3060708649, 3359706346, 3426949833, 3434039473, 3639965993, 4219223337],
}


static func is_now(room: int, state: RoomState) -> bool:
	return state.key().hash() in MOMENTS.get(room, [])
