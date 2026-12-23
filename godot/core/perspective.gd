class_name Perspective
extends RefCounted
## Projection de la voie, identique à src/core/perspective.ts.

const HERO_SCALE := 1.3
const RAILS := [205.0, 273.0, 15.0, 133.0]
const ROUTES := [[204.0, 266.0, 24.0, 178.0], RAILS, [202.0, 265.0, 36.0, 173.0],
	[211.0, 286.0, 21.0, 166.0], [198.0, 268.0, 28.0, 163.0], [199.0, 251.0, 43.0, 176.0]]

var _cx: float
var _half: float
var _bend: float
var _far: float
const NEAR := 670.0


func _init(route: Array = RAILS) -> void:
	_cx = route[0]
	_far = route[1] - 14.0
	_half = route[2]
	_bend = (2.0 * route[3] - 200.0 - _half) / (200.0 - route[3])


func _width(t: float) -> float:
	return _half + (200.0 - _half) * t * (1.0 + _bend) / (1.0 + _bend * t)


func project(p: Vec) -> Vec:
	var d := maxf(0.0, p.y / 700.0)
	var t := d * (.69 + .31 * d)
	return Vec.new(_cx + (200.0 - _cx) * t + (p.x - 200.0) * _width(t) / 200.0, _far + (NEAR - _far) * t)


func inverse(p: Vec) -> Vec:
	var t := maxf(0.0, (p.y - _far) / (NEAR - _far))
	return Vec.new(200.0 + (p.x - _cx - (200.0 - _cx) * t) * 200.0 / _width(t),
		700.0 * (sqrt(.69 * .69 + 1.24 * t) - .69) / .62)


func constrain(point: Vec, radius: float) -> Vec:
	var p := inverse(point)
	return project(Vec.new(clampf(p.x, radius, 400.0 - radius), clampf(p.y, radius, 700.0 - radius)))


func object_scale(y: float) -> float:
	return minf(1.05, .39 + .65 * maxf(0.0, y / 700.0))


func scale(y: float) -> float:
	return .61 + .83 * clampf(y / 700.0, 0.0, 1.0)


func hero_scale(y: float) -> float:
	return scale(y) * HERO_SCALE
