class_name Effects
extends Node2D
## Tirs, éclairs, étincelles et butin. Un seul nœud additif : tous les halos
## partagent une texture et partent en un même lot de rendu.

const TEAL := Color("76ffd8")
const PINK := Color("ff5f86")
const GOLD := Color("ffc287")
const LOOT := {&"health": Color("ff6b7d"), &"xp": Color("6fe3ff"), &"credits": Color("ffd166")}

var streaks: Array = []
var gems: Array = []
var dots: Array = []
var target := Vector3.ZERO
var clock := 0.0
var _flashes: Array = []
var _sparks: Array = []
var _puffs: Array = []


func _ready() -> void:
	material = Glow.additive()


func flash(at: Vector2, size: float, color: Color, life: float) -> void:
	_flashes.append([at, size, color, clock, life])


func sparks(at: Vector2, color: Color, count: int, force: float) -> void:
	for i in count:
		var angle := randf() * TAU
		_sparks.append([at, Vector2.from_angle(angle) * force * randf_range(.3, 1.0) - Vector2(0, force * .3), color, clock, randf_range(.18, .5)])


## Poussière soulevée par un pas lourd.
func dust(at: Vector2, k: float) -> void:
	_puffs.append([at, k, clock])


func clear() -> void:
	_flashes.clear()
	_sparks.clear()
	_puffs.clear()
	streaks.clear()
	gems.clear()
	dots.clear()


func refresh(now: float) -> void:
	clock = now
	_flashes = _flashes.filter(func(f: Array) -> bool: return now - f[3] < f[4])
	_sparks = _sparks.filter(func(s: Array) -> bool: return now - s[3] < s[4])
	_puffs = _puffs.filter(func(p: Array) -> bool: return now - p[2] < .45)
	queue_redraw()


func _halo(at: Vector2, size: Vector2, color: Color, angle := 0.0) -> void:
	draw_set_transform(at, angle)
	draw_texture_rect(Glow.spot(2.0), Rect2(-size, size * 2.0), false, color)


func _draw() -> void:
	for p: Array in _puffs:
		var age: float = (clock - p[2]) / .45
		_halo(p[0] - Vector2(0, 5.0 * age * p[1]), Vector2(16.0 + 26.0 * age, 5.0 + 9.0 * age) * p[1], Color(.55, .42, .42, .22 * (1.0 - age)))
	for f: Array in _flashes:
		var fade: float = 1.0 - (clock - f[3]) / f[4]
		_halo(f[0], Vector2.ONE * f[1], Color(f[2], fade * .75))
		_halo(f[0], Vector2.ONE * f[1] * .36, Color(1, .95, .82, fade))
	for s: Array in streaks:
		# [point, direction, longueur de traînée, rayon, couleur, profondeur, hauteur]
		var angle: float = s[1].angle()
		# Lueur portée au sol, sous la balle.
		_halo(s[0] + Vector2(0, s[6]), Vector2(30, 10) * s[5], Color(s[4], .20))
		_halo(s[0], Vector2.ONE * s[3] * 3.6, Color(s[4], .42))
		_halo(s[0] - s[1] * s[2] * .5, Vector2(s[2] * .5 + s[3], s[3] * .95), Color(s[4], .85), angle)
		_halo(s[0], Vector2(s[3] * 1.5, s[3] * .85), Color(1, 1, .94, 1), angle)
	for s: Array in _sparks:
		var age: float = clock - s[3]
		var fade: float = 1.0 - age / s[4]
		var at: Vector2 = s[0] + s[1] * age + Vector2(0, 150.0 * age * age)
		_halo(at, Vector2(3.4, 1.3) * (.4 + fade), Color(s[2], fade), (s[1] + Vector2(0, 300.0 * age)).angle())
	for d: Array in dots:
		_halo(d[0], Vector2.ONE * d[1] * 3.2, Color(1, .15, .25, .8))
		_halo(d[0], Vector2.ONE * d[1], Color(1, .9, .7, 1))
	for g: Array in gems:
		var color: Color = LOOT[g[1]]
		var r: float = g[2]
		_halo(g[0], Vector2.ONE * r * 2.6, Color(color, .5))
		draw_set_transform(g[0], 0.0, Vector2(absf(cos(clock * 3.0)) * .55 + .45, 1.0))
		if g[1] == &"health":
			draw_rect(Rect2(-r * .24, -r * .7, r * .48, r * 1.4), color)
			draw_rect(Rect2(-r * .7, -r * .24, r * 1.4, r * .48), color)
		else:
			draw_colored_polygon(PackedVector2Array([Vector2(0, -r * .8), Vector2(r * .6, 0), Vector2(0, r * .8), Vector2(-r * .6, 0)]), color)
	draw_set_transform(Vector2.ZERO)
	if target.z > 0.0:
		var r := target.z + sin(clock * 7.0) * 1.3
		for sx: float in [-1.0, 1.0]:
			for sy: float in [-1.0, 1.0]:
				var corner := Vector2(target.x + sx * r, target.y + sy * r)
				draw_polyline(PackedVector2Array([corner - Vector2(sx * r * .42, 0), corner, corner - Vector2(0, sy * r * .42)]), TEAL, 2.0, true)
