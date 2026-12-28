class_name Jolt
extends RefCounted
## Secousses de l'image, d'après Scene.shake dans src/render/canvas.ts.

const GUNS := {&"revolver": .85, &"dual": .52, &"shotgun": 2.6, &"carbine": 1.65}
const LAST := .16

var enabled := true
var _at := -INF
var _force := 0.0
var _shot := 0


func reset() -> void:
	_at = -INF
	_shot = 0


func consume(world: World, now: float) -> void:
	for event: Dictionary in world.events:
		match event.type:
			&"hero_hit", &"explosion": _kick(now, 3.0)
			&"critical": _kick(now, 2.4)
			&"graze": _kick(now, 1.2)
			&"showdown" when event.weapon == &"shotgun": _kick(now, 5.0)
			&"kill" when event.foe.type in [&"boss", &"marshal"]: _kick(now, 5.0)
	for shot in world.shots:
		if shot.id > _shot:
			_shot = shot.id
			_kick(now, GUNS[world.weapon])


func offset(world: World, now: float) -> Vector2:
	var age := now - _at
	if not enabled or world.duel_left > 0.0 or age < 0.0 or age >= LAST:
		return Vector2.ZERO
	var force := _force * pow(1.0 - age / LAST, 2.0)
	return Vector2(sin(age * 119.0) * force * .55, cos(age * 87.0) * force)


func _kick(now: float, force: float) -> void:
	if now - _at > .105 or force >= _force:
		_at = now
		_force = force
