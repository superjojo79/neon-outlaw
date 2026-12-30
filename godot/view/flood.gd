class_name Flood
extends Node2D
## Arc 5, sous les personnages : nappes d'eau, feux, cercles de frappe, Jonas sur son perchoir.
## `above` : la seconde couche, par-dessus : lien de l'aimant, poitrine ouverte, mire de Jonas,
## décharge. Lit le monde à chaque image ; ne le modifie jamais.
## Ni turquoise ni cyan : l'eau est sombre, à reflets violets et ambre.

const WATER := Color(.09, .06, .17)
const GLINT := Color("b98cff")
const AMBER := Color("ffb03a")
const DANGER := Color("ff4a3d")
const ARC := Color("fff1a8")
# Places des foyers dans un feu, en part de son rayon.
const FIRES: Array[Vector2] = [Vector2(.1, .6), Vector2(-.55, .15), Vector2(.55, -.05), Vector2(-.1, -.5)]
const JONAS := Vector2(4.3, 34.0)     # sa place au fond : mètres du milieu, profondeur

var above := false
var _world: World
var _clock := 0.0
var _jonas: Texture2D
var _flames: Array[Texture2D] = []
var _shots: Array[Array] = []         # [départ, arrivée, couleur, fin]


func _init(over := false) -> void:
	above = over
	light_mask = 0
	if not over and ResourceLoader.exists("res://assets/arc5/jonas.webp"):
		_jonas = load("res://assets/arc5/jonas.webp")
	if not over:
		for k in 4:
			_flames.append(load("res://assets/arc5/feu%d.webp" % k))


func show_world(world: World, clock: float) -> void:
	_world = world
	_clock = clock
	queue_redraw()


## Traînée brève : tir de Jonas, décharge dans la nappe.
func flash(from: Vector2, to: Vector2, color: Color) -> void:
	_shots.append([from, to, color, _clock + .35])


func clear() -> void:
	_shots.clear()


static func _screen(at: Vector2) -> Vector2:
	return Yard.project(Skirmish.spot(at)).to_vector()


static func perch(world: World) -> Vector2:
	return _screen(Vector2(Skirmish._middle(world) + JONAS.x, Footing.metres(Yard.inverse(Vec.new(0.0, Yard.HORIZON + Yard.SIGHT / JONAS.y))).y))


func _ring(centre: Vector2, radius: float, wobble := 0.0) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 32:
		var reach := radius * (1.0 + wobble * sin(i * 2.7) + wobble * .5 * sin(i * 5.1 + _clock * 2.0))
		points.append(_screen(centre + Vector2.from_angle(i / 32.0 * TAU) * reach))
	return points


func _draw() -> void:
	var world := _world
	if not world or not world.tactic:
		return
	if above:
		_over(world)
		return
	if world.flooded:
		draw_rect(Rect2(-200, Yard.BACK - 6.0, 800, 700), Color(WATER, .45))
		for i in 14:
			var y := Yard.BACK + 14.0 + i * 23.0
			var x := fposmod(i * 137.0 + _clock * (14.0 + i), 520.0) - 60.0
			draw_line(Vector2(x, y), Vector2(x + 26.0 + i, y), Color(GLINT if i % 2 == 0 else AMBER, .35), 1.6, true)
	for puddle: Water.Puddle in world.puddles:
		var grow := clampf((world.time - puddle.born) / .5, .15, 1.0)
		var fade := clampf(puddle.left / 2.0, 0.0, 1.0)
		var edge := _ring(puddle.at, Water.RADIUS * grow, .08)
		draw_colored_polygon(edge, Color(WATER, .72 * fade))
		edge.append(edge[0])
		draw_polyline(edge, Color(GLINT, .65 * fade), 1.4, true)
		for k in 3:
			var ripple := _ring(puddle.at + Vector2(sin(k * 2.1) * .9, cos(k * 1.7) * .7), fposmod(_clock * .55 + k * .33, 1.0) * grow)
			ripple.append(ripple[0])
			draw_polyline(ripple, Color(AMBER if k == 1 else GLINT, .4 * fade * (1.0 - fposmod(_clock * .55 + k * .33, 1.0))), 1.0, true)
	for fire: Baron.Fire in world.fires:
		var fade := clampf(fire.left, 0.0, 1.0)
		draw_colored_polygon(_ring(fire.at, Baron.FIRE.radius, .12), Color(.3, .06, .02, .4 * fade))
		# Du fond vers l'avant ; chaque foyer change de dessin et respire.
		for k in FIRES.size():
			var at := _screen(fire.at + FIRES[k] * Baron.FIRE.radius)
			var frame: Texture2D = _flames[(int(_clock * 8.0) + k) % _flames.size()]
			var tall := Yard.height(at.y, (1.0 + .14 * sin(_clock * 9.0 + k * 1.9)) * (1.0 if k else .8))
			var wide := tall * frame.get_width() / frame.get_height()
			draw_texture_rect(frame, Rect2(at.x - wide / 2.0, at.y - tall * .92, wide, tall), false, Color(1, 1, 1, fade))
	var chief := Baron.find(world)
	if chief and chief.mind is Baron.Mind:
		var mind: Baron.Mind = chief.mind
		for strike: Dictionary in mind.strikes:
			_target(strike.at, Baron.SLAM.radius, 1.0 - clampf(float(strike.left) / float(Baron.SLAM.lead), 0.0, 1.0))
		if mind.action == &"aim":
			_target(mind.punch_at, Baron.PUNCH.radius, 1.0 - clampf(chief.telegraph / float(Baron.PUNCH.lead), 0.0, 1.0))
	if world.config.get("ally", false) and _jonas:
		var feet := perch(world)
		var tall := Yard.height(feet.y, 2.4)
		var wide := tall * _jonas.get_width() / _jonas.get_height()
		draw_texture_rect(_jonas, Rect2(feet.x - wide / 2.0, feet.y - tall, wide, tall), false)


func _target(centre: Vector2, radius: float, part: float) -> void:
	var outer := _ring(centre, radius)
	draw_colored_polygon(_ring(centre, radius * maxf(.05, part)), Color(DANGER, .3))
	outer.append(outer[0])
	draw_polyline(outer, Color(DANGER, .9), 1.6, true)


func _over(world: World) -> void:
	var hero := _screen(Footing.metres(world.hero.pos))
	var chest := hero - Vector2(0.0, Yard.height(hero.y, 1.15))
	var chief := Baron.find(world)
	if chief and chief.mind is Baron.Mind:
		var mind: Baron.Mind = chief.mind
		var feet := Yard.project(chief.pos).to_vector()
		var heart := feet - Vector2(0.0, Yard.height(feet.y, 2.0))
		var metre := Yard.height(feet.y, 1.0)
		if mind.action in [&"reach", &"pull"]:
			# La poitrine ouverte : c'est là qu'il faut frapper.
			var beat := .5 + .5 * sin(_clock * 12.0)
			draw_circle(heart, metre * (.5 + .12 * beat), Color(AMBER, .22))
			draw_arc(heart, metre * (.26 + .05 * beat), 0.0, TAU, 24, AMBER, 2.4, true)
		if mind.action == &"reach":
			draw_dashed_line(heart, chest, Color(AMBER, .6), 1.2, 6.0, true)
		if mind.action == &"pull":
			for k in 2:
				var points := PackedVector2Array()
				for i in 17:
					var part := i / 16.0
					var sway := sin(part * 19.0 - _clock * 22.0 + k * PI) * 7.0 * sin(part * PI)
					points.append(heart.lerp(chest, part) + (chest - heart).orthogonal().normalized() * sway)
				draw_polyline(points, Color(AMBER, .85) if k == 0 else Color(GLINT, .7), 2.2, true)
			_words("ROULADE !", chest - Vector2(0.0, Yard.height(hero.y, 1.1)), AMBER)
	if world.ally.mark >= 0:
		for foe in world.foes:
			if foe.id == world.ally.mark:
				var at := Yard.project(foe.pos).to_vector()
				var mid := at - Vector2(0.0, Yard.height(at.y, 1.1))
				var reach := Yard.height(at.y, .5) * (1.0 + world.ally.wait / Ally.LEAD)
				draw_arc(mid, reach, 0.0, TAU, 28, ARC, 1.4, true)
				for k in 4:
					var way := Vector2.from_angle(k * PI / 2.0)
					draw_line(mid + way * reach * .6, mid + way * reach * 1.35, ARC, 1.4, true)
	for shot: Array in _shots.duplicate():
		var left: float = shot[3] - _clock
		if left <= 0.0 or left > 1.0:
			_shots.erase(shot)
			continue
		var from: Vector2 = shot[0]
		var to: Vector2 = shot[1]
		var points := PackedVector2Array([from])
		for i in range(1, 8):
			points.append(from.lerp(to, i / 8.0) + (to - from).orthogonal().normalized() * sin(i * 12.9 + _clock * 60.0) * 6.0)
		points.append(to)
		draw_polyline(points, Color(shot[2], left / .35), 2.6, true)


func _words(words: String, at: Vector2, color: Color) -> void:
	var size := ThemeDB.fallback_font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
	draw_string(ThemeDB.fallback_font, at - Vector2(size.x / 2.0, 0.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, color)
