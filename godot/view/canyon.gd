class_name Canyon
extends Node2D
## Signaux propres à l'arc 3 : trajet des ricochets et parois utiles, cercles des drones, vapeur et
## chaleur de la mine, tirs de la Veuve. Lit le monde à chaque image ; ne le modifie jamais.

const RELAY := Color("76ffd8")    # trajet de Vesper
const WARN := Color("ff7a3c")     # drones et tirs de loin
const WIDOW := Color("b8ff4a")    # la Veuve : vert acide, jamais turquoise
const CIVIL := Color("fff3d6")

var _world: World
var _clock := 0.0
var _taught: World          # partie où un premier ricochet a été demandé : la leçon s’efface


func show_world(world: World, clock: float) -> void:
	_world = world
	_clock = clock
	queue_redraw()


static func _ground(at: Vector2) -> Vector2:
	return Yard.project(Skirmish.spot(at)).to_vector()


static func _oval(centre: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 33:
		points.append(_ground(centre + Vector2.from_angle(i / 32.0 * TAU) * radius))
	return points


static func _chest(world: World, foe: Body.Foe) -> Vector2:
	var at := Yard.project(foe.pos).to_vector()
	return at - Vector2(0.0, Yard.height(at.y, world._chest(foe)))


func _broken(points: PackedVector2Array, color: Color, width: float) -> void:
	for i in points.size() - 1:
		draw_dashed_line(points[i], points[i + 1], Color(color, .25), width * 2.6, 9.0)
		draw_dashed_line(points[i], points[i + 1], color, width, 9.0)


func _draw() -> void:
	var world := _world
	if not world or not world.tactic or world.hero.hp <= 0.0:
		return
	var pulse := .5 + .5 * sin(_clock * 6.0)
	_steam(world)
	if world.relay >= 0:
		_taught = world
	_beacon(world, pulse)
	_panes(world, pulse)
	_civils(world)
	_foes(world, pulse)
	if world.far_mark >= 0:
		for c in world.cover:
			if c.id == world.far_mark:
				var feet := Yard.project(c.pos).to_vector()
				var mid := feet - Vector2(0.0, Yard.height(feet.y, .6))
				_broken(PackedVector2Array([Vector2(mid.x * .5 + 100.0, Yard.HORIZON - 40.0), mid]), Color(WIDOW, .6 + .4 * pulse), 1.8)
				draw_arc(mid, Yard.height(feet.y, .5 + .4 * world.far_left), 0.0, TAU, 28, WIDOW, 2.0, true)
				_tag(mid - Vector2(0.0, Yard.height(feet.y, 1.1)), "ELLE VISE L’ABRI", WIDOW)
	if Heat.on(world) and world.heat > .15:
		var tip := world.hero_muzzle().to_vector() if not world.fitted else world.hero_tip(world.hero_goal() if world.hero_goal().is_finite() else Vector2(200.0, 0.0))
		var hot := smoothstep(.15, 1.0, world.heat)
		for i in 3:
			draw_circle(tip, (4.0 + 6.0 * i) * (.6 + hot), Color(1.0, .42, .08, .22 * hot / (i + 1.0) * (.8 + .2 * pulse)))
		for i in int(hot * 8.0):
			var rise := fmod(_clock * 1.6 + i * .37, 1.0)
			draw_circle(tip + Vector2(sin(i * 2.4 + _clock * 3.0) * 7.0, -rise * 34.0), 1.6 * (1.0 - rise) + .4, Color(1.0, .6, .2, 1.0 - rise))
		if world.heat > .75:
			_tag(tip - Vector2(0.0, 30.0), "SURCHAUFFE", WARN)


func _steam(world: World) -> void:
	for s: Vector3 in world.config.get("steam", []):
		var centre := Vector2(s.x, s.y)
		var foot := _ground(centre)
		draw_colored_polygon(_oval(centre, s.z), Color(.85, .82, .95, .10))
		for i in 7:
			var rise := fmod(_clock * .45 + i / 7.0, 1.0)
			var at := foot + Vector2(sin(i * 2.1 + _clock) * Yard.height(foot.y, .6), -Yard.height(foot.y, 2.0 * rise))
			draw_circle(at, Yard.height(foot.y, .18 + .34 * rise), Color(.9, .88, 1.0, .16 * (1.0 - rise)))


## La Veuve est loin et sombre : une flaque vert acide sous elle et un chevron au-dessus la désignent.
func _beacon(world: World, pulse: float) -> void:
	for foe in world.foes:
		if foe.type != Veuve.TYPE or foe.hp <= 0.0:
			continue
		var at := Footing.metres(foe.pos)
		var ring := _oval(at, .75 + .1 * pulse)
		draw_colored_polygon(ring, Color(WIDOW, .16))
		draw_polyline(ring, Color(WIDOW, .85), 1.6, true)
		var feet := Yard.project(foe.pos).to_vector()
		var tip := feet - Vector2(0.0, Yard.height(feet.y, Yard.TALL[&"veuve"]) + 34.0 - 3.0 * pulse)
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-7.0, -10.0), tip + Vector2(7.0, -10.0)]), WIDOW)


## Un civil se reconnaît avant qu'on le touche : son nom au-dessus, et les coups qu'il encaisse encore.
func _civils(world: World) -> void:
	for c in world.cover:
		if c.sort == &"civil" and c.hp > 0.0:
			var feet := Yard.project(c.pos).to_vector()
			_tag(feet - Vector2(0.0, Yard.height(feet.y, 2.2)), "CIVIL %d" % ceili(c.hp), CIVIL)


func _panes(world: World, pulse: float) -> void:
	for pane in Ricochet.panes(world):
		var via := Ricochet.point(pane)
		var size := Yard.height(Yard.project(pane.pos).y, .55)
		if pane.id == world.relay:
			draw_arc(via, size, 0.0, TAU, 28, RELAY, 2.6, true)
		elif Ricochet.useful(world, pane):
			# Un ennemi caché est à portée de ricochet : la paroi appelle le doigt.
			draw_arc(via, size * (1.0 + .18 * pulse), 0.0, TAU, 28, Color(RELAY, .35 + .4 * pulse), 1.8, true)
			for side: float in [-1.0, 1.0]:
				draw_line(via + Vector2(side * size * 1.5, 0.0), via + Vector2(side * size * 1.15, 0.0), Color(RELAY, .8), 2.0, true)
			if _taught != world:
				_tag(via - Vector2(0.0, size + 10.0), "TOUCHE LE VERRE", RELAY)
	var chosen := Ricochet.find(world, world.relay)
	if not chosen:
		return
	var from := world.hero_tip(Ricochet.point(chosen))
	var way := PackedVector2Array([from, Ricochet.point(chosen)])
	for foe in world.foes:
		if foe.id == world.target_id:
			way.append(_chest(world, foe))
	_broken(way, Color(RELAY, .85), 1.8)
	if way.size() == 2 and world.weapon not in Ricochet.PELLETS:
		_tag(Ricochet.point(chosen) - Vector2(0.0, 26.0), "PERSONNE DERRIÈRE", Color(RELAY, .8))


func _foes(world: World, pulse: float) -> void:
	for foe in world.foes:
		if foe.hp <= 0.0 or not foe.mind:
			continue
		if foe.mind is Drone.Mind:
			var drone := foe.mind as Drone.Mind
			if drone.cool > 0.0 or not drone.mark.is_finite():
				continue
			var lock: float = drone.lock
			var ring := _oval(drone.mark, Drone.RADIUS)
			draw_colored_polygon(ring, Color(WARN, .07 + .25 * lock))
			draw_polyline(ring, Color(WARN, .55 + .45 * lock * pulse), 1.4 + 2.0 * lock, true)
			if lock > .02:
				draw_polyline(_oval(drone.mark, Drone.RADIUS * (1.0 - .85 * lock)), Color(1.0, .9, .7, .9), 1.4, true)
			var eye := Yard.project(foe.pos).to_vector()
			eye.y -= Yard.height(eye.y, Yard.lift(&"drone"))
			draw_line(eye, _ground(drone.mark), Color(WARN, .18 + .5 * lock), 1.0, true)
		elif foe.mind is Veuve.Mind:
			_widow(world, foe, foe.mind as Veuve.Mind, pulse)


func _widow(world: World, foe: Body.Foe, mind: Veuve.Mind, pulse: float) -> void:
	var feet := Yard.project(foe.pos).to_vector()
	var head := feet - Vector2(0.0, Yard.height(feet.y, 2.3))
	if mind.state != &"reload" and (mind.state != &"aim" or foe.telegraph <= 0.0) and world.target_id != foe.id:
		_tag(head, "LA VEUVE", WIDOW)
	if mind.state == &"reload":
		_tag(head, "RECHARGE !", Effects.GOLD)
		return
	if mind.state != &"aim" or foe.telegraph <= 0.0:
		return
	var way := PackedVector2Array([feet - Vector2(0.0, Yard.height(feet.y, 1.4))])
	var pane := Ricochet.find(world, mind.relay) if mind.relay >= 0 else null
	if pane:
		way.append(Ricochet.point(pane))
	if not mind.wreck:
		way.append(mind.aim)
	_broken(way, Color(WIDOW, .65 + .35 * pulse), 2.2)
	_tag(head, "ELLE BRISE LE VERRE" if mind.wreck else "RICOCHET" if pane else "TIR AJUSTÉ", WIDOW)


func _tag(at: Vector2, text: String, color: Color) -> void:
	var font := ThemeDB.fallback_font
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var left := Vector2(clampf(at.x - wide / 2.0, 4.0, 396.0 - wide), at.y)
	draw_string_outline(font, left, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 4, Color(.04, .02, .08, .9))
	draw_string(font, left, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, color)
