class_name Stage
extends Node2D
## Affiche un World. Lit l'état après chaque pas et interpole entre deux pas.

const OUTLAW := preload("res://assets/outlaw.webp")
const OUTLAW_N := preload("res://assets/outlaw_n.webp")
const FOES := preload("res://assets/syndicate.webp")
const FOES_N := preload("res://assets/syndicate_n.webp")
const FALLS := preload("res://assets/falls.webp")
const CRATES := preload("res://assets/caisses.webp")
const CRATES_N := preload("res://assets/caisses_n.webp")
const FRAMES := {&"bandit": [0, .462, .471], &"robot": [1, .465, .471]}
const FALL_FLOOR := [.96, .95, .95, .92]
const FALL_HOLD := 1.94
const FALL_FADE := .42
## Lanternes hors champ ou peintes : place, portée et force sur les personnages.
const LANTERNS := [
	[-20, 292, 170, .95], [420, 292, 170, .95], [62, 268, 95, .8], [348, 268, 95, .8],
	[-50, 392, 230, .9], [450, 392, 230, .9], [-70, 540, 260, .8], [470, 540, 260, .8],
]
const AMBIENT := Vector3(.78, .92, .98)

var backdrop := Backdrop.new()
var effects := Effects.new()
var lit := true
var _actors := Node2D.new()
var _shown := {}
var _fallen: Array[Actor] = []
var _lanterns: Array[PointLight2D] = []
var _bursts: Array[PointLight2D] = []
var _burst_ends := PackedFloat64Array()
var _next_burst := 0
var _marks := {}
## Écart entre le canon dessiné et le départ calculé, résorbé avant la cible.
var _leads := {}
var _hero_from := Vector2.ZERO


func _ready() -> void:
	add_child(backdrop)
	_actors.y_sort_enabled = true
	add_child(_actors)
	for spot: Array in LANTERNS:
		_lanterns.append(_light(Vector2(spot[0], spot[1]), spot[2], Color(1, .60, .26), spot[3], 1, 46))
	for i in 4:
		_bursts.append(_light(Vector2.ZERO, 105, Color(1, .8, .5), 0, 1 | Backdrop.LIT_LAYER, 22))
		_burst_ends.append(-1.0)
		_bursts[i].enabled = false
	add_child(effects)


func _light(at: Vector2, reach: float, color: Color, energy: float, mask: int, height: float) -> PointLight2D:
	var light := PointLight2D.new()
	light.texture = Glow.lamp()
	light.texture_scale = reach / 64.0
	light.position = at
	light.color = color
	light.energy = energy
	light.height = height
	light.range_item_cull_mask = mask
	light.set_meta(&"energy", energy)
	add_child(light)
	return light


func set_lit(value: bool) -> void:
	lit = value
	for light in _lanterns:
		light.enabled = value
	for light in _bursts:
		light.enabled = false


func reset(world: World) -> void:
	for id: int in _shown:
		_shown[id].queue_free()
	for actor in _fallen:
		actor.queue_free()
	_shown.clear()
	_fallen.clear()
	_marks.clear()
	_leads.clear()
	effects.clear()
	effects.target = Vector3.ZERO
	capture(world)
	capture(world)


# ------------------------------------------------------------ après chaque pas

func capture(world: World) -> void:
	var alive := {}
	_track(world.hero, world, alive)
	for foe in world.foes:
		if foe.pos.y >= 0.0:
			_track(foe, world, alive)
	for crate in world.cover:
		_track(crate, world, alive)
	for id: int in _shown.keys():
		if not alive.has(id):
			_shown[id].queue_free()
			_shown.erase(id)
	var marks := {}
	for shot: Body.Shot in world.shots + world.foe_shots:
		if not _leads.has(shot.id):
			_leads[shot.id] = _lead(shot, world)
		var start: Vector2 = _marks[shot.id][1] if _marks.has(shot.id) else _place_shot(shot, shot.flight.origin, world)
		marks[shot.id] = [start, _place_shot(shot, shot.flight.point, world)]
	for item in world.loot:
		var now := _feet(item.pos)
		marks[item.id] = [_marks[item.id][1] if _marks.has(item.id) else now, now]
	_marks = marks
	for id: int in _leads.keys():
		if not marks.has(id):
			_leads.erase(id)


func _feet(pos: Vec) -> Vector2:
	return Yard.project(pos).to_vector()


func _lead(shot: Body.Shot, world: World) -> Array:
	var ours := shot.kind == &"bullet"
	var owner: Body = world.hero
	var targets: Array = world.foes if ours else [world.hero]
	if not ours:
		for foe in world.foes:
			if foe.fired_at == world.time and world.foe_muzzle(foe).to_vector().distance_to(shot.flight.origin.to_vector()) < .01:
				owner = foe
	var origin := shot.flight.origin.to_vector()
	var heading := shot.flight.velocity.to_vector().normalized()
	var reach := 260.0
	for body: Body in targets + world.cover:
		var gap := world.road.project(body.pos).to_vector() - origin
		if gap.dot(heading) > 0.0 and absf(gap.cross(heading)) < 26.0:
			reach = minf(reach, maxf(20.0, gap.dot(heading) - 20.0))
	var tip := Yard.muzzle(_feet(owner.pos), _type(owner))
	return [tip - Yard.chest(Yard.from_sim(shot.flight.origin, world.road)), reach, tip]


func _type(body: Body) -> StringName:
	return (body as Body.Foe).type if body is Body.Foe else body.kind


func _place_shot(shot: Body.Shot, point: Vec, world: World) -> Vector2:
	var lead: Array = _leads[shot.id]
	var flown := point.to_vector().distance_to(shot.flight.origin.to_vector())
	return Yard.chest(Yard.from_sim(point, world.road)) + lead[0] * maxf(0.0, 1.0 - flown / lead[1])


## Impact ramené sur la silhouette : la cible dessinée n'a pas la taille du cercle de contact.
func _struck(event: Dictionary, world: World) -> Vector2:
	var body: Body = event.target
	var feet := _feet(body.pos)
	var type := _type(body)
	var tall := Yard.height(feet.y, Yard.TALL[type])
	var middle := feet - Vector2(0, tall * .5)
	var at := Yard.chest(Yard.from_sim(event.point, world.road)) - middle
	return middle + Vector2(clampf(at.x, -tall * .2, tall * .2), clampf(at.y, -tall * .35, tall * .3))


func _track(body: Body, world: World, alive: Dictionary) -> void:
	alive[body.id] = true
	var at := _feet(body.pos)
	var actor: Actor = _shown.get(body.id)
	if not actor:
		if body.kind == &"cover":
			actor = Actor.new().setup(CRATES, CRATES_N, 3, 1)
		elif body.kind == &"hero":
			actor = Actor.new().setup(OUTLAW, OUTLAW_N)
			actor.paint.set_shader_parameter(&"rim", Color(Actor.TEAL, .8))
			actor.paint.set_shader_parameter(&"gain", 1.5)
		else:
			actor = Actor.new().setup(FOES, FOES_N)
			actor.paint.set_shader_parameter(&"rim", Color(Actor.EMBER, .55))
			actor.paint.set_shader_parameter(&"gain", 1.35)
		actor.paint.set_shader_parameter(&"ambient", Vector3(.62, .47, .44) if body.kind == &"cover" else AMBIENT)
		actor.to = at
		_actors.add_child(actor)
		_shown[body.id] = actor
	actor.from = actor.to
	actor.to = at
	var moved := at - actor.from
	actor.walked += moved.length()
	actor.lean = lerpf(actor.lean, clampf(moved.x / (3.5 * Yard.depth(at.y)), -1.0, 1.0), .18)


func consume(world: World) -> void:
	for event in world.events:
		match event.type:
			&"impact":
				var at := _struck(event, world)
				var k := maxf(.4, Yard.depth(_feet(event.target.pos).y))
				var color := Color("ffb060") if event.kind == &"cover" else Color("9fe8ff") if event.metal else Color("ff8f7a")
				effects.sparks(at, color, 7, 95.0 * k)
				effects.flash(at, 15.0 * k, color, .12)
			&"cover_break":
				var at := _feet(event.pos)
				at.y -= Yard.height(at.y, .6)
				effects.sparks(at, Color("d98d4e"), 26, 150.0)
				effects.flash(at, 42.0, Color("ffad5c"), .3)
			&"kill", &"contact":
				_fall(event.foe, world)
			&"pickup":
				effects.flash(Yard.chest(_feet(event.pos)), 26.0, Effects.LOOT[event.kind], .3)
	if world.hero.fired_at == world.time:
		_burst(world, world.hero, Color(.62, 1, .86), 22.0)
	for foe in world.foes:
		if foe.fired_at == world.time:
			_burst(world, foe, Color(1, .62, .4), 22.0)


func _burst(world: World, body: Body, color: Color, size: float) -> void:
	var feet := _feet(body.pos)
	var at := Yard.muzzle(feet, _type(body))
	var k := maxf(.35, Yard.depth(feet.y))
	size *= k
	effects.flash(at, size, color, .09)
	# Tache de lumière au sol, sous le tireur.
	effects.flash(Vector2(at.x, feet.y), size * 2.1, Color(color, 1) * .28, .10)
	if not lit:
		return
	var light := _bursts[_next_burst]
	_burst_ends[_next_burst] = world.time + .1
	_next_burst = (_next_burst + 1) % _bursts.size()
	light.position = at
	light.texture_scale = 125.0 * k / 64.0
	light.color = color
	light.enabled = true


func _fall(foe: Body.Foe, world: World) -> void:
	var drawn := foe.type == &"bandit"
	var actor := Actor.new().setup(FALLS if drawn else FOES, null)
	actor.position = _feet(foe.pos)
	actor.born = world.time
	actor.set_meta(&"size", Yard.width(actor.position.y, foe.type))
	actor.set_meta(&"side", 1.0 if foe.impact_side >= 0.0 else -1.0)
	actor.set_meta(&"drawn", drawn)
	actor.paint.set_shader_parameter(&"rim", Color(Actor.EMBER, .4))
	actor.paint.set_shader_parameter(&"gain", 1.25)
	actor.paint.set_shader_parameter(&"ambient", AMBIENT)
	_actors.add_child(actor)
	_fallen.append(actor)


# ------------------------------------------------------------- à chaque image

func render(world: World, alpha: float, clock: float) -> void:
	var now := world.time - World.STEP * (1.0 - alpha)
	backdrop.animate(clock)
	_draw_hero(world, alpha, now)
	for foe in world.foes:
		if _shown.has(foe.id):
			_draw_foe(foe, world, alpha, now)
	for crate in world.cover:
		_draw_crate(crate, now)
	_draw_fallen(now)
	_collect(world, alpha)
	for i in _bursts.size():
		if _bursts[i].enabled:
			var left := (_burst_ends[i] - now) / .1
			_bursts[i].energy = 1.5 * clampf(left, 0.0, 1.0)
			_bursts[i].enabled = left > 0.0
	for i in _lanterns.size():
		_lanterns[i].energy = float(_lanterns[i].get_meta(&"energy")) * (1.0 + .05 * sin(clock * (5.3 + i)) + .04 * sin(clock * 13.7 + i))
	effects.refresh(now)


func _walk(actor: Actor, s: float) -> float:
	return sin(actor.walked / (7.5 * s)) if actor.from.distance_squared_to(actor.to) > .01 else 0.0


func _draw_hero(world: World, alpha: float, now: float) -> void:
	var actor: Actor = _shown[world.hero.id]
	var s := Yard.width(actor.to.y, &"hero") / 49.0
	var beat := _walk(actor, s)
	var kick := maxf(0.0, 1.0 - (now - world.hero.fired_at) / .11)
	actor.position = actor.from.lerp(actor.to, alpha)
	actor.pose(0, 49.0 * s, .443)
	actor.squash(1.0 + .012 * absf(beat) - .012 * kick + .005 * sin(now * 2.4), -actor.lean * .035)
	actor.paint.set_shader_parameter(&"stride", beat * .05)
	actor.paint.set_shader_parameter(&"flash", .3 * maxf(0.0, 1.0 - (now - world.hero.impact_at) / .16))
	actor.ground(17.0 * s)


func _draw_foe(foe: Body.Foe, world: World, alpha: float, now: float) -> void:
	var actor: Actor = _shown[foe.id]
	var frame: Array = FRAMES[foe.type]
	var s := Yard.width(actor.to.y, foe.type) / 40.0
	var firing := foe.telegraph > 0.0 or now - foe.fired_at < .2
	var beat := _walk(actor, s)
	var crouch := foe.crouch * foe.crouch * (3.0 - 2.0 * foe.crouch)
	var hurt := maxf(0.0, 1.0 - (now - foe.hurt_at) / .15)
	actor.position = actor.from.lerp(actor.to, alpha)
	# Les arrivants sortent de la nuit au lieu de surgir au milieu des voies.
	actor.modulate.a = clampf(foe.pos.y / 30.0, 0.0, 1.0)
	actor.pose(frame[0] + (8 if firing else 0), 40.0 * s, frame[2] if firing else frame[1])
	actor.squash(1.0 + .02 * absf(beat) - .26 * crouch + .02 * hurt, -actor.lean * .07 + foe.impact_side * hurt * .10 - foe.cover_side * crouch * .06)
	actor.paint.set_shader_parameter(&"stride", beat * .055 * (1.0 - crouch))
	actor.paint.set_shader_parameter(&"flash", .32 * hurt)
	actor.ground(15.0 * s)


func _draw_crate(crate: Body, now: float) -> void:
	var actor: Actor = _shown[crate.id]
	var size := Yard.width(actor.to.y, &"cover")
	var hurt := maxf(0.0, 1.0 - (now - crate.impact_at) / .14)
	actor.position = actor.to + Vector2(sin(now * 90.0) * hurt * 1.2, 0)
	actor.pose(0 if crate.hp > 30.0 else 1 if crate.hp > 15.0 else 2, size, .485)
	actor.paint.set_shader_parameter(&"flash", .3 * hurt)
	actor.ground(size * .55, .28)


func _draw_fallen(now: float) -> void:
	for i in range(_fallen.size() - 1, -1, -1):
		var actor := _fallen[i]
		var age := now - actor.born
		if age > FALL_HOLD + FALL_FADE:
			actor.queue_free()
			_fallen.remove_at(i)
			continue
		var size: float = actor.get_meta(&"size")
		var side: float = actor.get_meta(&"side")
		var t := clampf(age / (.39 if actor.get_meta(&"drawn") else .31), 0.0, 1.0)
		var down := t * t * (2.0 - t)
		if actor.get_meta(&"drawn"):
			var column := 0 if t < .24 else 1 if t < .52 else 2 if t < .85 else 3
			actor.pose(column, size, FALL_FLOOR[column] - .5)
			actor.body.scale.x *= side
			actor.body.position.x = side * size * .12 * down
		else:
			actor.pose(1, size, .465)
			actor.body.rotation = side * 1.42 * down
			actor.body.position = Vector2(side * size * .43 * down, -size * lerpf(.465, .17, down))
			actor.body.scale.y *= 1.0 - .25 * down
		actor.modulate.a = minf(1.0, 1.0 - (age - FALL_HOLD) / FALL_FADE)
		actor.ground(size * lerpf(.34, .57, down), .25)


func _collect(world: World, alpha: float) -> void:
	effects.streaks.clear()
	effects.gems.clear()
	effects.dots.clear()
	for list: Array in [world.shots, world.foe_shots]:
		for shot: Body.Shot in list:
			var mark: Array = _marks[shot.id]
			var at: Vector2 = mark[0].lerp(mark[1], alpha)
			var heading: Vector2 = (mark[1] - mark[0]).normalized()
			var ground := Yard.from_sim(shot.flight.point, world.road).y
			var ours := shot.kind == &"bullet"
			var k := Yard.depth(ground)
			var length := minf(at.distance_to(_leads[shot.id][2]), (34.0 if ours else 17.0) * k)
			effects.streaks.append([at, heading, length, shot.radius * maxf(.45, k), Effects.TEAL if ours else Effects.PINK, k, maxf(0.0, ground - at.y)])
	for item in world.loot:
		var mark: Array = _marks[item.id]
		var at: Vector2 = mark[0].lerp(mark[1], alpha)
		effects.gems.append([at - Vector2(0, Yard.height(at.y, .35)), item.kind, item.radius * maxf(.5, Yard.depth(at.y))])
	effects.target = Vector3.ZERO
	for foe in world.foes:
		if not _shown.has(foe.id):
			continue
		var actor: Actor = _shown[foe.id]
		var at := actor.from.lerp(actor.to, alpha)
		var tall := Yard.height(at.y, Yard.TALL[foe.type])
		at.y -= tall * .5
		if foe.telegraph > 0.0:
			effects.dots.append([at, maxf(1.6, tall * .05)])
		if foe.id == world.target_id:
			effects.target = Vector3(at.x, at.y, maxf(13.0, tall * .5))
