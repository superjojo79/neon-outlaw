class_name Cart
extends Actor
## Chariot à gatling : pièces découpées par art/gatling.py, l'arme orientée vers ce qu'elle arrose.
## Un mètre vaut `m` pixels. Les repères sont en points de la planche.

const CHARIOT := preload("res://assets/gatling/chariot.webp")
const SUPPORT := preload("res://assets/gatling/support.webp")
const CANON := preload("res://assets/gatling/canon.webp")
const TIREUR := preload("res://assets/gatling/tireur.webp")
const EPAVE := preload("res://assets/gatling/epave.webp")
const UNIT := 2.5 / 360.0            # mètres par point de planche : le chariot fait 2,5 m
## Cadre de chaque pièce dans la planche, et le point qui sert d'attache.
const AT_CHARIOT := [Vector2(20, 280), Vector2(208, 505)]      # au sol, au milieu
const AT_EPAVE := [Vector2(950, 270), Vector2(1140, 505)]
const AT_ARME := [Vector2(395, 260), Vector2(510, 360)]        # pivot
const AT_TIREUR := [Vector2(700, 255), Vector2(905, 485)]      # sous les mains
const GUN := .75                     # arme réduite : elle faisait presque la longueur du chariot
const BUST := .9
const MUZZLE := Vector2(200, -20)    # bout des canons depuis le pivot, sur la planche

var m := 20.0
var foe: Body.Foe
var now := 0.0
var _rise := 0.0
var _seen := 0.0


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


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
	self_modulate = Color(.66 + hurt, .66 + hurt * .8, .80 + hurt * .6)
	queue_redraw()


## Épave laissée à la place du chariot abattu ; elle s'efface.
static func wreck(at: Vector2) -> Node2D:
	var sprite := Sprite2D.new()
	sprite.texture = EPAVE
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.offset = AT_EPAVE[0] - AT_EPAVE[1]
	var span := UNIT * Yard.height(at.y, 1.0)
	sprite.scale = Vector2(span, span)
	sprite.position = at
	sprite.self_modulate = Color(.66, .66, .80)
	return sprite


## Pose une pièce : `spot` en mètres depuis le sol, `turn` en radians, retournée si `left`.
func _piece(texture: Texture2D, mark: Array, spot: Vector2, size: float, left := false, turn := 0.0, squash := 1.0) -> void:
	var k := size * UNIT * m
	var flip := -1.0 if left else 1.0
	draw_set_transform_matrix(Transform2D(turn * flip, spot * m) * Transform2D(Vector2(flip * k * squash, 0), Vector2(0, k), Vector2.ZERO))
	draw_texture(texture, mark[0] - mark[1])


func _draw() -> void:
	if not foe:
		return
	var crew: Gatling.Crew = foe.mind
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, .22))
	draw_circle(Vector2.ZERO, 1.35 * m, Color(0, 0, 0, .55))
	# Arme : à l'horizontale dans le sens de la marche, sinon vers le point arrosé.
	var left := crew.way < 0.0
	var angle := 0.0
	var squash := 1.0
	if crew.state in [&"spin", &"burst"] and foe.goal:
		var a := Gatling.aim(position, foe.goal)
		angle = a[1]
		squash = a[2]
		left = a[3]
	var bob := Vector2(0, sin(now * 5.0) * .03 - .05)
	var pivot := Vector2(0, -Gatling.PIVOT) + bob
	var back := -1.0 if left else 1.0
	_piece(SUPPORT, AT_ARME, pivot, GUN, left)
	# Tireur baissé derrière son arme ; il se redresse pour recharger, à découvert.
	var rear := pivot.x - back * .39 * cos(angle) * squash
	_piece(TIREUR, AT_TIREUR, Vector2(rear - back * .22 * _rise, -1.12 - .24 * _rise + bob.y), BUST, left)
	_piece(CHARIOT, AT_CHARIOT, bob, 1.0, crew.way < 0.0)
	_piece(CANON, AT_ARME, pivot, GUN, left, angle, squash)
	# Canons qui tournent : reflets qui défilent, lueur qui monte au bout.
	var heat := clampf(crew.speed / 26.0, 0.0, 1.0)
	if heat > 0.0:
		var k := GUN * UNIT * m
		draw_set_transform_matrix(Transform2D(angle * back, pivot * m) * Transform2D(Vector2(back * k * squash, 0), Vector2(0, k), Vector2.ZERO))
		for i in 3:
			var y := -38.0 + fposmod(crew.spun * 14.0 + i * 24.0, 68.0)
			draw_line(Vector2(48, y), Vector2(196, y), Color(1.0, .75, .4, .75 * heat), 5.0)
		draw_circle(MUZZLE, 26.0 + 10.0 * sin(crew.spun * 3.0), Color(1.0, .45, .15, .45 * heat))
		if foe.fired_at > 0.0 and now - foe.fired_at < .06:
			draw_circle(MUZZLE + Vector2(20, 0), 40.0, Color(1.0, .9, .6, .9))
	draw_set_transform(Vector2.ZERO)
