class_name Cart
extends Actor
## Forme provisoire du chariot à gatling, tracée en code : plateau, roues, bouclier, canons, servant.
## Un mètre vaut `m` pixels. À remplacer par un dessin peint si le prototype est gardé.

const IRON := Color("3b3f52")
const DARK := Color("1b1c28")
const BRASS := Color("b9853f")
const WOOD := Color("5a3b2c")

var m := 20.0
var foe: Body.Foe
var now := 0.0
var _rise := 0.0
var _seen := 0.0


func roll(which: Body.Foe, alpha: float, clock: float) -> void:
	foe = which
	_rise = move_toward(_rise, 1.0 if Gatling.bare(foe) else 0.0, maxf(0.0, clock - _seen) * 5.0)
	_seen = clock
	now = clock
	position = from.lerp(to, alpha)
	m = Yard.height(position.y, 1.0)
	var out: Gatling.Crew = foe.mind
	modulate.a = clampf(foe.age / .5, 0.0, 1.0) * (clampf((Gatling.DOOR - absf(Footing.metres(foe.pos).x - 200.0 * Footing.X)) / .8, 0.0, 1.0) if out.state == &"leave" else 1.0)
	var hurt := maxf(0.0, 1.0 - (now - foe.hurt_at) / .15)
	self_modulate = Color(.78 + hurt, .72 + hurt * .8, .80 + hurt * .6)
	queue_redraw()


func _box(x: float, y: float, w: float, h: float, color: Color) -> void:
	draw_rect(Rect2(x * m, y * m, w * m, h * m), color)


func _draw() -> void:
	if not foe:
		return
	var crew: Gatling.Crew = foe.mind
	var turn := foe.pos.x * Footing.X / .5
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, .22))
	draw_circle(Vector2.ZERO, 1.35 * m, Color(0, 0, 0, .55))
	draw_set_transform(Vector2.ZERO)
	# Servant : il ne montre que son chapeau, puis se lève pour recharger.
	var up := lerpf(-2.02, -2.38, _rise)
	_box(-.24, up + .1, .48, .75, Color("4a4460"))
	draw_circle(Vector2(0, (up - .02) * m), .14 * m, Color("8d6450"))
	_box(-.32, up - .14, .64, .07, DARK)
	_box(-.18, up - .32, .36, .2, DARK)
	_box(-.18, up - .18, .36, .04, Color("ff8a3c"))
	if _rise > 0.0:
		draw_line(Vector2(.2, up + .25) * m, Vector2(.52, -1.6) * m, Color("4a4460"), .13 * m)
	# Plateau et roues.
	_box(-1.15, -1.0, 2.3, .26, WOOD)
	_box(-1.15, -1.0, 2.3, .05, Color("8a5f42"))
	for x: float in [-.78, .78]:
		var hub := Vector2(x, -.5) * m
		draw_circle(hub, .5 * m, DARK)
		draw_arc(hub, .47 * m, 0.0, TAU, 24, BRASS, .06 * m, true)
		for i in 4:
			var way := Vector2.from_angle(turn + i * PI / 4.0) * .44 * m
			draw_line(hub - way, hub + way, BRASS, .04 * m, true)
	# Bouclier d'acier, fendu au milieu.
	draw_colored_polygon(PackedVector2Array([Vector2(-.72, -1.0) * m, Vector2(-.62, -2.0) * m, Vector2(.62, -2.0) * m, Vector2(.72, -1.0) * m]), IRON)
	draw_polyline(PackedVector2Array([Vector2(-.72, -1.0) * m, Vector2(-.62, -2.0) * m, Vector2(.62, -2.0) * m, Vector2(.72, -1.0) * m]), Color("7d86a8"), .04 * m, true)
	# Canons, vus de face : ils tournent, puis rougissent.
	var axis := Vector2(0, -1.65) * m
	var heat := clampf(crew.speed / 26.0, 0.0, 1.0)
	draw_circle(axis, .34 * m, DARK)
	draw_arc(axis, .34 * m, 0.0, TAU, 28, BRASS.lerp(Color("ff5a2a"), heat), .06 * m, true)
	for i in 6:
		var at := axis + Vector2.from_angle(crew.spun + i * TAU / 6.0) * .2 * m
		draw_circle(at, .085 * m, Color("8b93ad").lerp(Color("ff7a3a"), heat * .8))
		draw_circle(at, .045 * m, Color.BLACK)
