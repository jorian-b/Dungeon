class_name HeroAction
extends RefCounted
## One thing the hero can do.

## No room hands out DISTRACT any more: NOISE took its place. It still works.
enum Kind { MOVE, SHADOW_STEP, DISTRACT, NOISE }

var kind: Kind
## For MOVE (ZERO waits), DISTRACT and NOISE.
var direction: Vector2i
## For SHADOW_STEP.
var enemy_id: int = -1


static func move(to: Vector2i) -> HeroAction:
	var action := HeroAction.new()
	action.kind = Kind.MOVE
	action.direction = to
	return action


static func shadow_step(enemy: int) -> HeroAction:
	var action := HeroAction.new()
	action.kind = Kind.SHADOW_STEP
	action.enemy_id = enemy
	return action


static func noise(to: Vector2i) -> HeroAction:
	var action := HeroAction.new()
	action.kind = Kind.NOISE
	action.direction = to
	return action


static func distract(to: Vector2i) -> HeroAction:
	var action := HeroAction.new()
	action.kind = Kind.DISTRACT
	action.direction = to
	return action
