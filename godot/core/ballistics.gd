class_name Ballistics
extends RefCounted
## Bouches de canon et trajectoires, d'après src/core/ballistics.ts.

const TIPS := {
	&"revolver": [10.0, -26.0], &"bandit": [-7.5, -16.0], &"robot": [-10.0, -14.0],
}


class Flight:
	var origin: Vec
	var point: Vec
	var velocity: Vec


static func muzzle(pos: Vec, radius: float, barrel: StringName) -> Vec:
	var k := radius / 12.0
	return Vec.new(pos.x + TIPS[barrel][0] * k, pos.y + TIPS[barrel][1] * k)


static func flight(origin: Vec, angle: float, speed: float) -> Flight:
	var ray := Flight.new()
	ray.origin = origin
	ray.point = origin.copy()
	ray.velocity = Vec.new(sin(angle) * speed * .62, cos(angle) * speed * .62)
	return ray


## Premier contact sur le trajet, en fraction du pas. INF sans contact.
static func impact_time(start: Vec, end: Vec, reach: float, target: Vec) -> float:
	var x := start.x - target.x
	var y := start.y - target.y
	var outside := x * x + y * y - reach * reach
	if outside <= 0.0:
		return 0.0
	var dx := end.x - start.x
	var dy := end.y - start.y
	var travel := dx * dx + dy * dy
	var projection := x * dx + y * dy
	if travel == 0.0 or projection >= 0.0:
		return INF
	var discriminant := projection * projection - travel * outside
	if discriminant < 0.0:
		return INF
	var time := (-projection - sqrt(discriminant)) / travel
	return time if time <= 1.0 else INF
