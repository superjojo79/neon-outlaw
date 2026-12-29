class_name Ballistics
extends RefCounted
## Bouches de canon et trajectoires, d'après src/core/ballistics.ts.

const TIPS := {
	&"revolver": [10.0, -26.0], &"dual": [9.0, -26.0], &"left": [-7.0, -26.0],
	&"shotgun": [10.0, -24.0], &"carbine": [11.0, -26.0],
	&"bandit": [-7.5, -16.0], &"masked": [-7.5, -16.0], &"robot": [-10.0, -14.0], &"drone": [0.0, 1.0],
	&"enforcer": [-4.0, -10.0], &"sniper": [12.0, 5.0], &"rider": [0.0, -10.0],
	&"marshal": [14.0, 6.0], &"boss": [0.0, -5.0],
	&"port": [-15.0, -15.0], &"starboard": [15.0, -15.0],
	&"gatling": [0.0, -12.0], &"cavalier": [0.0, -10.0], &"vane": [14.0, 6.0], &"veuve": [12.0, 5.0], &"sloane": [0.0, -10.0], &"baron": [0.0, -10.0],
	# Contact seulement, jamais de tir.
	&"charger": [0.0, 0.0], &"explosive": [0.0, 0.0],
}


class Flight:
	var origin: Vec
	var point: Vec
	var velocity: Vec


static func muzzle(pos: Vec, radius: float, barrel: StringName) -> Vec:
	var k := radius / (16.0 if barrel in [&"boss", &"port", &"starboard"] else 12.0)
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
