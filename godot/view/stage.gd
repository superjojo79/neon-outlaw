class_name Stage
extends Node2D
## Affiche un World. Lit l'état après chaque pas et interpole entre deux pas.

const FOES := preload("res://assets/syndicate.webp")
const FOES_N := preload("res://assets/syndicate_n.webp")
const FALLS := preload("res://assets/falls.webp")
const CAVALIER := preload("res://personnages/cavalier/cavalier.webp")
const CAVALIER_N := preload("res://personnages/cavalier/cavalier_n.webp")
const DRONE := preload("res://kits/canyon/drone.png")
const SLOANE := preload("res://personnages/sloane/sloane.webp")
const CRATES := preload("res://assets/caisses.webp")
const CRATES_N := preload("res://assets/caisses_n.webp")
## Rangée de la planche des chutes, et point le plus bas de chaque pose.
## Armes de poing qui échappent à leur porteur quand il tombe.
const SIDEARMS := [^"Bandit/Dessin/Pieces/gun", ^"Enforcer/Dessin/Pieces/gun"]
const FALL_ROWS := {&"bandit": 0, &"sniper": 1, &"enforcer": 2}
const FALL_FLOOR := [.96, .95, .95, .92, .96, .94, .94, .92, .96, .92, .92, .89, .96, .94, .94, .91]
## Case de repos, pieds dans la case, longueur du pas en mètres et ampleur.
const POSES := {
	&"drone": [2, .709, 0.0, 0.0], &"enforcer": [3, .965, .8, .035], &"sniper": [4, .968, .75, .045], &"charger": [5, .958, .9, .05],
	&"explosive": [6, .840, 0.0, 0.0], &"rider": [7, .968, 1.1, .04], &"marshal": [12, .984, .85, .035], &"boss": [13, .987, .9, .035],
	&"robot": [1, .965, 0.0, 0.0], &"bandit": [0, .962, 0.0, 0.0],
	&"masked": [0, .962, 0.0, 0.0],
	# Vane a son propre dessin : ces cases ne servent qu'aux mesures de contact.
	&"cavalier": [7, .968, 0.0, 0.0], &"vane": [12, .984, .85, .035], &"veuve": [4, .968, .75, .045],
	&"baron": [13, .97, 0.0, 0.0],
}
## Case de tir, pour ceux qui en ont une, et ses pieds.
const ACTIONS := {&"drone": [10, .601]}
## Bascule à la chute, en radians, pour ceux que la planche des chutes ne montre pas.
const TILTS := {&"drone": .5, &"rider": 1.13, &"charger": 1.5, &"boss": 1.36}
const FALL_HOLD := 1.94
## Un corps articulé cède la place à la pose dessinée en touchant le sol, entre ces
## deux instants ; LAID : milieu du corps couché, en part de la largeur.
const LANDING := Vector2(.47, .58)
const LAID := .155
## Ramène les bruns de la pose à terre vers ceux du bandit debout.
const LAID_TINT := Vector3(.93, .80, .80)
const FALL_FADE := .42
const LANTERNS := 8        # lampes du décor qui éclairent les personnages
const CAVALIER_SKIDS := 600.0      # dessous des patins, dans le dessin (art/monture.py)
const VEIL := .15          # secondes pour poser ou lever le voile du Duel
const AMBIENT := Vector3(.78, .92, .98)

var backdrop := Backdrop.new()
var effects := Effects.new()
var showtime := Showtime.new()   # gestuelle et fumée des attaques spéciales
var dread := Dread.new()      # vie basse
var canyon := Canyon.new()    # ricochets, drones, mine et Veuve
var blackout := Blackout.new()   # arc 4 : secteur sans courant
var flood := Flood.new()         # arc 5 : eau, feux, Jonas
var spray := Flood.new(true)     # arc 5 : par-dessus les personnages
var lit := true
var _wrecks := Node2D.new()      # débris, sous les personnages
var _actors := Node2D.new()
var _shown := {}
var _fallen: Array[Actor] = []
var _hulks: Array[Node2D] = []      # épaves de chariot, effacées d'elles-mêmes
var _leaving := {}               # articulés retirés du jeu à ce pas, au cas où ils tombent
var _down := 0.0                 # temps d'horloge depuis la défaite
var _clock := 0.0
var _lanterns: Array[PointLight2D] = []
var _bursts: Array[PointLight2D] = []
var _burst_ends := PackedFloat64Array()
var _next_burst := 0
var _marks := {}
var _shell_at := INF
## De profil, le bras part de sa propre épaule : le bout du canon dessiné n'est pas celui
## de la simulation. Par balle : son tireur, puis l'écart et la distance au but.
var _lifts := {}
var _dusk := Polygon2D.new()      # voile du Duel, derrière les personnages
var _veiled := false
var _fade: Tween
var _tone := AMBIENT
var _props: Array[Dictionary] = []   # couverts assemblés, dans l'ordre du niveau


## Habille la scène avec un niveau lu dans un fichier, ou l'image `plate` si null.
func dress(blueprint: Blueprint, detail := 2.7, plate := 0) -> void:
	for prop in _props:
		for view in _views(prop):
			view.queue_free()
		if is_instance_valid(prop.shade) and not prop.shade.get_parent():
			prop.shade.free()
	_props.clear()
	var spots := []
	_tone = AMBIENT
	if blueprint:
		var kit := Kit.new(blueprint, detail)
		var moving := kit.moving()
		backdrop.build(kit.scenery(), moving)
		for p in blueprint.pieces:
			if p.cover:
				var prop := kit.states(p)
				for view in _views(prop):
					add_child(view)
				_props.append(prop)
		spots = _lamp_spots(blueprint)
		# Les personnages prennent un peu de la teinte du décor.
		var mood: Dictionary = blueprint.kit.ambiances[blueprint.plan.ambiance]
		_tone *= Vector3.ONE.lerp(Vector3(mood.teinte[0], mood.teinte[1], mood.teinte[2]), .4 * mood.force)
		var views: Array[SubViewport] = [backdrop.built]
		views.append_array(moving.views)
		for prop in _props:
			views.append_array(_views(prop))
		_strip(views)
	else:
		backdrop.index = plate
		backdrop.build(null)
		_tone = Vector3(.95, .9, .92)
	for i in _lanterns.size():
		var spot: Array = spots[i] if i < spots.size() else [0, 0, 1, 0]
		_lanterns[i].position = Vector2(spot[0], spot[1])
		_lanterns[i].texture_scale = spot[2] / 64.0
		_lanterns[i].set_meta(&"energy", spot[3])


func _views(prop: Dictionary) -> Array[SubViewport]:
	var views: Array[SubViewport] = [prop.view]
	if prop.has("hurt"):
		views.append(prop.hurt)
	if prop.has("debris"):
		views.append(prop.debris.view)
	return views


## Une fois l'image rendue, libère les éléments et leurs textures.
func _strip(views: Array) -> void:
	for i in 2:
		await RenderingServer.frame_post_draw
	for view: Variant in views:
		if is_instance_valid(view):
			for child: Node in view.get_children():
				child.queue_free()


## Les lampes du décor éclairent les personnages : la plus proche de chaque
## tranche de profondeur, de chaque côté, avec 8 m de portée.
func _lamp_spots(blueprint: Blueprint) -> Array:
	var spots := []
	# Un foyer éclaire large et passe avant les lampes : il est toujours retenu.
	for p in blueprint.pieces:
		if p.look.has("foyer"):
			var k: float = Kit.FOCAL / p.z0
			spots.append([205.0 + (p.x - Yard.DRIFT) * k, Yard.HORIZON + (Kit.EYE - .6) * k, float(p.look.foyer[0]) * k, float(p.look.foyer[1])])
	for side: float in [-1.0, 1.0]:
		var depth := 0.0
		var found: Array[Dictionary] = []
		for p in blueprint.pieces:
			found.append_array(Kit.lamps(p).filter(func(l: Dictionary) -> bool: return l.x * side > 0.0 and l.z < 60.0))
		found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.z < b.z)
		var count := 0
		for lamp in found:
			if lamp.z < depth or count == 4:
				continue
			depth = lamp.z * 1.35
			count += 1
			var k: float = Kit.FOCAL / lamp.z
			spots.append([205.0 + (lamp.x - Yard.DRIFT) * k, Yard.HORIZON + (Kit.EYE - lamp.y) * k, 8.0 * k, .9])
	return spots


func _ready() -> void:
	add_child(backdrop)
	add_child(dread)
	add_child(_wrecks)
	_dusk.polygon = [Vector2(0, -900), Vector2(400, -900), Vector2(400, 1300), Vector2(0, 1300)]
	_dusk.color = Color(.09, .0, .16, .55)
	_dusk.light_mask = 0
	_dusk.modulate.a = 0.0
	add_child(_dusk)
	add_child(flood)
	_actors.y_sort_enabled = true
	add_child(_actors)
	for i in LANTERNS:
		_lanterns.append(_light(Vector2.ZERO, 1.0, Color(1, .60, .26), 0.0, 1, 46))
	for i in 4:
		_bursts.append(_light(Vector2.ZERO, 105, Color(1, .8, .5), 0, 1 | Backdrop.LIT_LAYER, 22))
		_burst_ends.append(-1.0)
		_bursts[i].enabled = false
	add_child(canyon)
	add_child(blackout)
	add_child(spray)
	add_child(effects)
	add_child(showtime)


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
	dread.reset()
	for hulk in _hulks:
		hulk.queue_free()
	_hulks.clear()
	for id: int in _shown:
		_shown[id].queue_free()
	for actor in _fallen:
		_drop(actor)
	for wreck in _wrecks.get_children():
		wreck.queue_free()
	_shown.clear()
	_fallen.clear()
	_dismiss()
	_down = 0.0
	_marks.clear()
	_lifts.clear()
	_veil(false, true)
	effects.clear()
	_shell_at = INF
	showtime.clear()
	effects.target = Vector3.ZERO
	capture(world)
	capture(world)


# ------------------------------------------------------------ après chaque pas

func capture(world: World) -> void:
	var alive := {}
	_dismiss()
	_track(world.hero, world, alive)
	for foe in world.foes:
		if foe.pos.y >= 0.0:
			_track(foe, world, alive)
	for crate in world.cover:
		_track(crate, world, alive)
	for id: int in _shown.keys():
		if not alive.has(id):
			if _shown[id].has_meta(&"prop"):
				_wreck(_shown[id])
			if _shown[id] is Gunman:
				_leaving[id] = _shown[id]
			elif _shown[id] is BaronRig and world.phase != &"lost":
				(_shown[id] as BaronRig).collapse()
				_hulks.append(_shown[id])
			else:
				_shown[id].queue_free()
			_shown.erase(id)
	var marks := {}
	for shot: Body.Shot in world.shots + world.foe_shots:
		if shot.kind == &"enemyBullet" and not _marks.has(shot.id):
			_claim(world, shot)
		marks[shot.id] = [_marks[shot.id][1] if _marks.has(shot.id) else shot.flight.origin.to_vector(), shot.flight.point.to_vector()]
	for item in world.loot:
		var now := _feet(item.pos)
		marks[item.id] = [_marks[item.id][1] if _marks.has(item.id) else now, now]
	_marks = marks
	for id: int in _lifts.keys():
		if not marks.has(id):
			_lifts.erase(id)


func _drop(actor: Actor) -> void:
	if actor.has_meta(&"laid"):
		(actor.get_meta(&"laid") as Actor).queue_free()
	actor.queue_free()


func _dismiss() -> void:
	for id: int in _leaving:
		_leaving[id].queue_free()
	_leaving.clear()


func _feet(pos: Vec) -> Vector2:
	return Yard.project(pos).to_vector()


func _type(body: Body) -> StringName:
	return (body as Body.Foe).type if body is Body.Foe else body.kind


func _track(body: Body, world: World, alive: Dictionary) -> void:
	alive[body.id] = true
	var at := _feet(body.pos)
	var actor: Actor = _shown.get(body.id)
	# Le réglage a changé pendant la pause : Vesper change de dessin.
	if actor and body.kind == &"hero" and (actor as Gunman).fresh != Gunman.chosen:
		actor.queue_free()
		actor = null
	if actor and actor.has_meta(&"type") and actor.get_meta(&"type") != _type(body):
		actor.queue_free()
		actor = null
	if not actor:
		if body.kind == &"cover" and not body.boxes.is_empty():
			actor = _prop(world.cover.find(body))
		elif body.kind == &"cover":
			actor = Actor.new().setup(CRATES, CRATES_N, 3, 1)
		elif body.kind == &"hero":
			actor = Gunman.new(&"hero")
			var own: Variant = (actor as Gunman).paint.get_shader_parameter(&"rim")
			actor.set_meta(&"rim", own if own != null else Color(0, 0, 0, 0))
		elif Gunman.SCENES.has(_type(body)):
			actor = Gunman.new(_type(body))
			if _type(body) == &"vane":
				# À pied elle est petite et sombre : liseré jaune électrique, sans la grandir.
				actor.paint.set_shader_parameter(&"rim", Color(Effects.VOLT, .85))
				actor.paint.set_shader_parameter(&"gain", 1.7)
		elif _type(body) == &"gatling":
			actor = Cart.new()
		elif _type(body) == &"sloane":
			actor = Actor.new().setup(SLOANE, null, 1, 1)
		elif _type(body) == Baron.TYPE:
			actor = BaronRig.new().raise(Baron.TYPE)
		elif _type(body) == &"drone" and world.tactic:
			actor = Actor.new().setup(DRONE, null, 1, 1)
		elif _type(body) == &"cavalier":
			actor = Actor.new().setup(CAVALIER, CAVALIER_N, 1, 1)
			actor.paint.set_shader_parameter(&"gain", 1.1)
			actor.paint.set_shader_parameter(&"rim", Color(Effects.VOLT, .5))
		else:
			actor = Walker.new().raise((body as Body.Foe).type) if Walker.GAITS.has(_type(body)) else Actor.new().setup(FOES, FOES_N)
			actor.paint.set_shader_parameter(&"gain", 1.35)
		actor.paint.set_shader_parameter(&"ambient", Vector3.ONE if not body.boxes.is_empty() else Vector3(.62, .47, .44) if body.kind == &"cover" else _tone)
		if body is Body.Foe and Vane.is_vane((body as Body.Foe).type):
			actor.set_meta(&"type", _type(body))
		actor.to = at
		_actors.add_child(actor)
		_shown[body.id] = actor
	actor.from = actor.to
	actor.to = at
	var moved := at - actor.from
	if actor is Walker:
		var walker := actor as Walker
		walker.advance(body.pos)
		if walker.landed >= 0:
			var foot: Vector3 = walker.feet_to[walker.landed]
			effects.dust(walker.position + walker._see(foot.x, foot.y, 0.0), Yard.depth(at.y))
		return
	if actor is Gunman:
		actor.motion.step(body.pos)
		return
	var strolled := Yard.stroll(actor.place, body.pos) if actor.place else 0.0
	actor.place = body.pos.copy()
	actor.walked += strolled
	actor.pace = move_toward(actor.pace, 1.0 if strolled > .3 * World.STEP else 0.0, World.STEP / .12)
	actor.lean = lerpf(actor.lean, clampf(moved.x / (3.5 * Yard.depth(at.y)), -1.0, 1.0), .18)


func consume(world: World) -> void:
	for event in world.events:
		match event.type:
			&"pump_eject":
				_shell_at = event.at
			&"impact":
				var at: Vector2 = event.point.to_vector()
				var k := maxf(.4, Yard.depth(_feet(event.target.pos).y))
				var color := Color("ffb060") if event.kind == &"cover" else Color("9fe8ff") if event.metal else Color("ff8f7a")
				effects.sparks(at, color, 7, 95.0 * k)
				effects.flash(at, 15.0 * k, color, .12)
			&"freed":
				effects.flash(_feet(event.foe.pos) - Vector2(0.0, Yard.height(_feet(event.foe.pos).y, 1.2)), 70.0, Blackout.FREED, .3)
				effects.ring(_feet(event.foe.pos), 34.0, Blackout.FREED, .5)
			&"ally_shot":
				var from := _feet(event.foe.pos)
				var to := _feet(event.target.pos)
				effects.beam(from - Vector2(0.0, Yard.height(from.y, 1.2)), to - Vector2(0.0, Yard.height(to.y, 1.1)), Blackout.FREED, .14)
			&"glass_break":
				var pane: Vector2 = _feet(event.pos) - Vector2(0.0, Yard.height(_feet(event.pos).y, 1.4))
				effects.sparks(pane, Blackout.GLASS, 70, 220.0)
				effects.flash(pane, 140.0, Blackout.GLASS, .3)
			&"rearm":
				var back: Vector2 = _feet(event.pos) - Vector2(0.0, Yard.height(_feet(event.pos).y, 1.2))
				effects.sparks(back, Blackout.SPARK, 14, 90.0)
			&"arm_hit":
				effects.sparks(_feet(Skirmish.spot(event.at)), Blackout.DANGER, 24, 140.0)
			&"flood":
				var tank := _feet(event.pos)
				effects.sparks(tank - Vector2(0.0, Yard.height(tank.y, 1.8)), Flood.GLINT, 60, 160.0)
				effects.ring(_feet(Skirmish.spot(event.at)), Yard.height(tank.y, Water.RADIUS), Flood.GLINT, .5)
			&"shock":
				var box := _feet(event.from) - Vector2(0.0, Yard.height(_feet(event.from).y, Power.HEIGHT))
				var pool := _feet(Skirmish.spot(event.at))
				spray.flash(box, pool, Flood.ARC)
				for k in 5:
					spray.flash(pool, _feet(Skirmish.spot(event.at + Vector2.from_angle(k * 1.26) * Water.RADIUS * .9)), Flood.ARC)
				effects.flash(pool, 140.0, Flood.ARC, .3)
			&"doused":
				effects.dust(_feet(Skirmish.spot(event.at)), 1.5)
			&"jonas_shot":
				var hit := _feet(event.pos)
				spray.flash(Flood.perch(world) - Vector2(0.0, 40.0), hit - Vector2(0.0, Yard.height(hit.y, 1.1)), Flood.AMBER)
				effects.flash(hit - Vector2(0.0, Yard.height(hit.y, 1.1)), 50.0, Flood.AMBER, .25)
			&"slam":
				var soil := _feet(Skirmish.spot(event.at))
				var chief := Baron.find(world)
				if chief:
					_gesture(chief, &"slammed")
				effects.dust(soil, 2.5)
				effects.flash(soil, Yard.height(soil.y, 2.4), Color("ff9a4a"), .35)
				effects.ring(soil, Yard.height(soil.y, Baron.SLAM.radius), Color("ff9a4a"), .4)
				effects.sparks(soil, Color("ffc070"), 34, 170.0)
			&"foe_fire":
				if event.foe.type == Baron.TYPE:
					_gesture(event.foe, &"shot")
					var muzzle := _feet(event.foe.pos)
					effects.flash(muzzle - Vector2(0.0, Yard.height(muzzle.y, 1.7)), 70.0, Flood.AMBER, .25)
			&"punch":
				if event.foe.type == Baron.TYPE:
					_gesture(event.foe, &"punched", _feet(Skirmish.spot(event.at)))
					effects.sparks(_feet(Skirmish.spot(event.at)), Flood.DANGER, 24, 140.0)
			&"armor_open":
				var chest := _feet(event.pos) - Vector2(0.0, Yard.height(_feet(event.pos).y, 2.0))
				effects.flash(chest, 130.0, Flood.AMBER, .4)
				effects.sparks(chest, Color("cfd6e0"), 60, 220.0)
				effects.denied.assign([[chest - Vector2(0.0, 40.0), "L’ARMURE S’OUVRE", effects.clock + 2.0]])
			&"released":
				effects.denied.assign([[_middle(event.foe) - Vector2(0.0, 60.0), "LIEN ROMPU", effects.clock + 1.0]])
			&"grab":
				effects.flash(Yard.chest(_feet(world.hero.pos)), 90.0, Flood.DANGER, .35)
			&"valve_closed":
				_gesture(event.foe, &"closing")
				effects.denied.assign([[_middle(event.foe) - Vector2(0.0, 60.0), "IL FERME LA VANNE", effects.clock + 2.4]])
			&"roof_flood":
				var wheel := _feet(event.pos) - Vector2(0.0, Yard.height(_feet(event.pos).y, 1.4))
				effects.flash(wheel, 150.0, Flood.GLINT, .5)
				effects.sparks(wheel, Flood.GLINT, 90, 260.0)
				effects.denied.assign([[wheel - Vector2(0.0, 30.0), "L’EAU REVIENT", effects.clock + 2.4]])
			&"grave_hit":
				var soil := _feet(event.pos)
				effects.denied.assign([[soil - Vector2(0.0, Yard.height(soil.y, 1.8)), "LA TOMBE EST PERDUE" if event.fallen else "PAS LA TOMBE !", effects.clock + 1.8]])
				effects.flash(soil, 60.0, Flood.DANGER, .3)
			&"lifeline":
				var soil := _feet(world.hero.pos)
				effects.denied.assign([[soil - Vector2(0.0, Yard.height(soil.y, 2.3)), "LE MÉDAILLON DE JUNE", effects.clock + 2.2]])
				effects.ring(soil, Yard.height(soil.y, .9), Flood.AMBER, .6)
			&"blackout":
				var box: Vector2 = _feet(event.pos) - Vector2(0.0, Yard.height(_feet(event.pos).y, 1.2))
				effects.sparks(box, Blackout.SPARK, 40, 190.0 * maxf(.4, Yard.depth(_feet(event.pos).y)))
				effects.flash(box, 120.0, Blackout.SPARK, .25)
			&"vane":
				var foe: Body.Foe = event.foe
				if event.what == &"lash":
					var soil := _feet(foe.pos)
					var end := _feet(Skirmish.spot((foe.mind as Vane.Mind).lash))
					effects.crack(soil - Vector2(0.0, Yard.height(soil.y, 1.1)), end, world.time)
					effects.sparks(end, Effects.VOLT, 18, 120.0 * maxf(.4, Yard.depth(end.y)))
				elif event.what == &"fall":
					# La monture s'effondre : un éclat, et elle continue à pied.
					effects.flash(_middle(foe), Yard.height(_feet(foe.pos).y, 2.6), Effects.VOLT, .4)
					effects.sparks(_middle(foe), Color("d9d2c0"), 34, 190.0)
			&"glass_hit":
				effects.flash(event.point.to_vector(), 26.0, Color("ffd9a0"), .18)
				effects.sparks(event.point.to_vector(), Color("e8c8ff"), 9, 110.0)
			&"glass_strike":
				var chest := _middle(event.foe)
				effects.flash(chest, 46.0, Color("fff1c9"), .25)
				effects.ring(_feet(event.foe.pos), 30.0, Canyon.RELAY, .3)
				effects.denied.assign([[chest - Vector2(0.0, 30.0), "PAR LE VERRE !", effects.clock + .7]])
			&"veuve_shaken":
				effects.denied.assign([[_middle(event.foe) - Vector2(0.0, 44.0), "SON TIR EST PERDU", effects.clock + 1.3]])
			&"shards":
				var at := _feet(event.pos) - Vector2(0.0, Yard.height(_feet(event.pos).y, 1.1))
				effects.flash(at, 90.0, Color("ffd9a0"), .35)
				effects.sparks(at, Color("f0d0ff"), 70, 260.0)
				effects.ring(_feet(event.pos), event.radius * Yard.width(at.y, &"hero") / 90.0, Color("ffd9a0"), .45)
			&"civil_hit":
				var soil := _feet(event.pos)
				effects.denied.assign([[soil - Vector2(0.0, Yard.height(soil.y, 2.2)), "UN MINEUR EST TOMBÉ" if event.fallen else "PAS LES CIVILS ! -20 CR", effects.clock + 1.8]])
				effects.flash(Yard.chest(soil), 40.0, Color("ff5f4a"), .3)
			&"drone_strike":
				var hit := _feet(event.pos)
				effects.beam(_middle(event.foe), hit, Color("ffb060"), .25)
				effects.flash(hit, Yard.height(hit.y, 2.2), Color("ff9a4a"), .35)
				effects.sparks(hit, Color("ffc070"), 24, 150.0)
			&"distant_hit":
				var hit := _feet(event.pos) - Vector2(0.0, Yard.height(_feet(event.pos).y, .6))
				effects.beam(Vector2(hit.x * .5 + 100.0, Yard.HORIZON - 40.0), hit, Canyon.WIDOW, .35)
				effects.flash(hit, 60.0, Canyon.WIDOW, .3)
			&"heat_call":
				var me := _feet(world.hero.pos)
				effects.denied.assign([[me - Vector2(0.0, Yard.height(me.y, 2.4)), "TA CHALEUR ATTIRE UN DRONE", effects.clock + 2.0]])
			&"veuve_rage":
				var me := _feet(world.hero.pos)
				effects.denied.assign([[me - Vector2(0.0, Yard.height(me.y, 2.4)), "ELLE APPELLE SES DRONES", effects.clock + 2.2]])
			&"graze":
				var chest := Yard.chest(_feet(event.pos))
				var side := -1.0 if event.x < chest.x else 1.0
				effects.sparks(chest + Vector2(side * 22.0, -8.0), Color("fff1c9"), 7, 90.0)
			&"assault":
				var place := _feet(world.hero.pos)
				effects.denied.assign([[place - Vector2(0.0, Yard.height(place.y, 2.5)), "DERNIER ASSAUT : LES ABRIS CÈDENT", effects.clock + 2.4]])
			&"dodge":
				effects.sparks(_feet(world.hero.pos), Color("c9a27a"), 14, 90.0)
			&"arrival":
				if event.kind == &"teleport":
					effects.flash(_middle(event.foe), Yard.height(_feet(event.pos).y, 2.6), Color("c58bff"), .35)
					effects.sparks(_middle(event.foe), Color("d9b3ff"), 26, 170.0)
				elif event.kind == &"cover":
					effects.sparks(_middle(event.foe), Color("c9a27a"), 10, 80.0)
			&"guard":
				var foot := _feet(world.hero.pos)
				effects.ring(foot, Yard.height(foot.y, .8), Color("76ffd8"), .5)
				effects.flash(Yard.chest(foot), 46.0, Color("76ffd8"), .3)
			&"cover_break":
				var at := _feet(event.pos)
				at.y -= Yard.height(at.y, .6)
				effects.sparks(at, Color("d98d4e"), 26, 150.0)
				effects.flash(at, 42.0, Color("ffad5c"), .3)
			&"kill", &"contact":
				if event.foe.type == &"gatling":
					var hulk := Cart.wreck(_feet(event.foe.pos))
					_actors.add_child(hulk)
					_hulks.append(hulk)
					var fade := hulk.create_tween()
					fade.tween_property(hulk, "modulate:a", 0.0, .8).set_delay(2.2)
					var wreck := _middle(event.foe)
					effects.flash(wreck, 90.0, Color("ff9a4a"), .5)
					effects.sparks(wreck, Color("ffc070"), 60, 190.0)
					effects.ring(_feet(event.foe.pos), 60.0, Color("ff9a4a"), .5)
				elif event.foe.type == &"explosive":
					effects.sparks(_middle(event.foe), Color("ffb060"), 12, 120.0)
				elif event.foe.type in [&"drone", &"veuve"] and world.tactic:
					var at := _middle(event.foe)
					effects.flash(at, 60.0, Color("ffad5c"), .4)
					effects.sparks(at, Color("ffc070") if event.foe.type == &"drone" else Canyon.WIDOW, 34, 170.0)
				elif event.foe.type in [&"sloane", Baron.TYPE]:
					# Sans pose à terre : des étincelles, et la scène montre la chute. Le Baron, lui,
					# s'affaisse : pas d'éblouissement qui le cacherait.
					var at := _middle(event.foe)
					if event.foe.type == &"sloane":
						effects.flash(at, 110.0, Color("ffd27a"), .5)
					effects.sparks(at, Color("ffc070"), 60, 200.0)
				else:
					_fall(event.foe, world)
			&"explosion":
				var barrel: bool = event.get("barrel", false)
				var at := _feet(event.pos)
				var reach := Yard.height(at.y, 3.0 if barrel else 1.6)
				if barrel:
					at.y -= Yard.height(at.y, .6)
				else:
					at = _middle(event.foe)
				effects.flash(at, reach * 2.4, Color("ff9a4a"), .4)
				effects.sparks(at, Color("ffc070"), 60 if barrel else 34, 210.0)
				effects.ring(_feet(event.pos), reach * 1.6, Color("ff9a4a"), .45)
			&"special":
				var from := _feet(event.pos)
				effects.ring(from, event.radius * Yard.width(from.y, &"hero") / 90.0, Color("76ffd8"), .55)
				effects.flash(Yard.chest(from), 90.0, Color("76ffd8"), .35)
			&"boss_phase":
				effects.flash(_middle(event.foe), 120.0, Color("ec93ff"), .5)
				effects.ring(_feet(event.foe.pos), 120.0, Color("ec93ff"), .6)
			&"mark_denied":
				effects.ring(_middle(event.foe), 26.0, Color("ff8f7a"), .3)
			&"verdict_denied", &"dry":
				var place := _feet(world.hero.pos)
				effects.denied.assign([[place - Vector2(0.0, Yard.height(place.y, 2.1)), "TOUS ABRITÉS" if event.type == &"verdict_denied" else "PLUS DE CARTOUCHES", effects.clock + 1.4]])
			&"verdict_stopped":
				effects.beam(_tip(world), event.at.to_vector(), Color("ffd884"), .22)
			&"critical":
				if world.finish.kind == &"verdict":
					showtime.smoke(_tip(world), 13.0, world.time)
					showtime.kick(&"verdict", signf(event.foe.pos.x - world.hero.pos.x), world.time)
				effects.beam(_tip(world), _middle(event.foe), Color("ffd884"), .22)
				effects.flash(_middle(event.foe), 40.0, Color("ffd884"), .3)
			&"showdown":
				var from := _feet(event.pos)
				var chest := Yard.chest(from)
				match event.weapon:
					&"shotgun":
						if not world.tactic:
							effects.ring(from, Yard.height(from.y, Showdown.EFFECTS[&"shotgun"].reach * .5), Color("ffad5c"), .6)
						effects.flash(chest, 130.0, Color("ffb060"), .35)
						effects.sparks(_tip(world), Color("ffc070"), 40, 330.0)
						if world.tactic:
							var span := Yard.height(from.y, event.reach * .75)
							showtime.blast(from, Vector2(span, span * .42), world.time)
							showtime.smoke(_tip(world), 30.0, world.time)
							showtime.kick(&"breath", 0.0, world.time)
					&"dual": effects.flash(chest, 80.0, Color("ffd884"), .3)
			&"duel_ray":
				# Il continue derrière la cible, jusqu'au bord de l'image.
				var tip := _tip(world)
				effects.beam(tip, tip + (_middle(event.foe) - tip).normalized() * 900.0, Color("76ffd8"), .4)
			&"scope_shot":
				showtime.kick(&"scope", 0.0, world.time)
				effects.beam(_tip(world), event.at, Color("76ffd8"), .9)
				effects.flash(event.at, 46.0 if event.head else 22.0, Color("ff5f4a") if event.head else Color("9fe8ff"), .35)
				effects.sparks(event.at, Color("cfe0f0") if event.steel else Color("ff8a6a"), 26 if event.head or event.steel else 10, 160.0)
			&"ricochet":
				effects.beam(_middle(event.from), _middle(event.foe), Color("9fe8ff"), .25)
			&"hero_hit":
				if event.absorbed > 0.0:
					effects.flash(Yard.chest(_feet(world.hero.pos)), 60.0, Color("6fb8ff"), .25)
			&"pickup":
				effects.flash(Yard.chest(_feet(event.pos)), 26.0, Effects.LOOT[event.kind], .3)
	if world.hero.fired_at == world.time:
		_burst(world, world.hero, Color(.62, 1, .86), 22.0)
		if world.finish.kind == &"volley":
			# Rafale : chaque coup laisse sa fumée et une lueur plus large que d'habitude.
			effects.flash(_tip(world), 34.0, CutIn.TEAL, .12)
			showtime.puff(_tip(world), Vector2(randf_range(-14, 14), -26), 9.0, Showtime.SMOKE, world.time, .4)
	for foe in world.foes:
		if foe.fired_at == world.time:
			_burst(world, foe, Color(1, .62, .4), 22.0)


## Couvert assemblé : déjà éclairé par le décor, seuls les tirs l'éclairent encore.
func _prop(index: int) -> Actor:
	var prop: Dictionary = _props[index]
	var actor := Actor.new().setup(prop.view.get_texture(), null, 1, 1)
	actor.shadow.queue_free()
	var shade: Node2D = prop.shade.duplicate()
	shade.light_mask = 0
	actor.add_child(shade)
	actor.move_child(shade, 0)
	var box: Rect2 = prop.box
	actor.body.region_rect = Rect2(Vector2.ZERO, prop.view.size)
	actor.body.scale = box.size / Vector2(prop.view.size)
	actor.body.position = box.get_center()
	actor.body.light_mask = Backdrop.LIT_LAYER
	actor.paint.set_shader_parameter(&"premultiplied", true)
	actor.set_meta(&"prop", prop)
	return actor


## Les débris restent au sol jusqu'à la fin du niveau.
func _wreck(actor: Actor) -> void:
	var prop: Dictionary = actor.get_meta(&"prop")
	if not prop.has("debris"):
		return
	var left := Sprite2D.new()
	left.texture = prop.debris.view.get_texture()
	left.material = Kit.premultiplied()
	left.light_mask = Backdrop.LIT_LAYER
	var box: Rect2 = prop.debris.box
	left.position = actor.to + box.get_center()
	left.scale = box.size / Vector2(prop.debris.view.size)
	_wrecks.add_child(left)


func _middle(foe: Body.Foe) -> Vector2:
	var feet := _feet(foe.pos)
	return feet - Vector2(0, Yard.height(feet.y, Yard.middle(foe.type)))


func _tip(world: World) -> Vector2:
	if world.finish.busy():
		# Attaque spéciale : la pose est dessinée seulement, le coup part de l'arme montrée.
		return _actors.get_global_transform().affine_inverse() * (_shown[world.hero.id] as Gunman).motion.barrel()
	return world.hero_tip(world.hero.goal if world.hero.fired_at == world.time else world.hero_goal())


func _burst(world: World, body: Body, color: Color, size: float) -> void:
	# De profil, l'éclair attend que le bras soit posé, voir `_lift`.
	if body != world.hero and _sideways(body.id):
		return
	var feet := _feet(body.pos)
	if body.muzzle_at == world.time:
		for muzzle in body.muzzles:
			_flare(world, muzzle, feet, color, size)
		return
	var at := _tip(world) if body == world.hero else Yard.aimed_muzzle(feet, _type(body), body.goal)
	if body == world.hero and world.weapon == &"dual":
		effects.flash(Yard.muzzle(feet, &"hero", &"left"), size, color, .09)
	_flare(world, at, feet, color, size)


func _flare(world: World, at: Vector2, feet: Vector2, color: Color, size: float) -> void:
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


## Dessine une fois, presque transparent, tout ce qui n'apparaît qu'en combat :
## sans cela, le premier tir et la première chute figent l'image.
func warm() -> void:
	var trial := Effects.new()
	trial.modulate.a = .01
	add_child(trial)
	trial.refresh(0.0)
	var at := Vector2(200, 560)
	trial.flash(at, 20.0, Color.WHITE, 9.0)
	trial.sparks(at, Color.WHITE, 2, 9.0)
	trial.dust(at, 1.0)
	trial.ring(at, 30.0, Color.WHITE, 9.0)
	trial.beam(at, at + Vector2(30, 30), Color.WHITE, 9.0)
	trial.streaks.append([at, Vector2.UP, 20.0, 5.0, Color.WHITE, 1.0, 20.0])
	trial.dots.append([at, 4.0])
	for kind: StringName in Effects.LOOT:
		trial.gems.append([at, kind, 8.0])
	trial.sights.append([at, at + Vector2(40, 40), 1.0])
	trial.arrows.append([at, 20.0])
	trial.marks.append([at, 20.0])
	trial.shield = Vector4(at.x, at.y, 40.0, 1.0)
	trial.target = Vector3(at.x, at.y, 20.0)
	trial.queue_redraw()
	var ghosts: Array[Node2D] = []
	for sheet: Array in [[FALLS, null], [FOES, null], [FOES, FOES_N]]:
		var actor := Actor.new().setup(sheet[0], sheet[1])
		actor.position = at
		actor.modulate.a = .01
		_actors.add_child(actor)
		actor.pose(0, 60.0, .46)
		ghosts.append(actor)
	for type: StringName in [&"boss"]:
		var walker := Walker.new().raise(type)
		walker.position = at
		walker.modulate.a = .01
		_actors.add_child(walker)
		ghosts.append(walker)
	for type: StringName in [&"bandit", &"sniper", &"marshal", &"enforcer", &"robot", &"masked", &"veuve"]:
		var gunman := Gunman.new(type)
		gunman.position = at
		gunman.modulate.a = .01
		_actors.add_child(gunman)
		ghosts.append(gunman)
	for prop in _props:
		for view: SubViewport in [prop.get("hurt"), prop.debris.view if prop.has("debris") else null]:
			if view:
				var piece := Sprite2D.new()
				piece.texture = view.get_texture()
				piece.material = Kit.premultiplied()
				piece.light_mask = Backdrop.LIT_LAYER
				piece.position = at
				piece.scale = Vector2.ONE * .2
				# Couleurs prémultipliées : les quatre composantes, sinon la pièce brille.
				piece.modulate = Color(.01, .01, .01, .01)
				_wrecks.add_child(piece)
				ghosts.append(piece)
	var glow := _dusk.modulate.a
	_dusk.modulate.a = maxf(glow, .01)
	var spark := _light(at, 60.0, Color.WHITE, .01, _bursts[0].range_item_cull_mask, _bursts[0].height)
	for i in 3:
		await get_tree().process_frame
	if not _veiled:
		_dusk.modulate.a = 0.0
	spark.queue_free()
	trial.queue_free()
	for actor: Variant in ghosts:
		# Un nouveau départ entre-temps a pu les retirer.
		if is_instance_valid(actor):
			actor.queue_free()


func _fall(foe: Body.Foe, world: World) -> void:
	if _leaving.has(foe.id):
		var gunman: Gunman = _leaving[foe.id]
		_leaving.erase(foe.id)
		gunman.born = world.time
		gunman.set_meta(&"foe", foe)
		gunman.motion.side = 1.0 if foe.impact_side >= 0.0 else -1.0
		if FALL_ROWS.has(foe.type):
			gunman.set_meta(&"laid", _lay(foe, gunman.motion.side))
		_fallen.append(gunman)
		return
	var drawn := FALL_ROWS.has(foe.type)
	var actor := Actor.new().setup(FALLS if drawn else FOES, null)
	actor.position = _feet(foe.pos)
	actor.born = world.time
	actor.set_meta(&"size", Yard.width(actor.position.y, foe.type))
	actor.set_meta(&"side", 1.0 if foe.impact_side >= 0.0 else -1.0)
	actor.set_meta(&"drawn", drawn)
	actor.set_meta(&"row", FALL_ROWS.get(foe.type, 0) * 4)
	actor.set_meta(&"rest", [_frame(foe, false), POSES[foe.type][1] - .5])
	actor.set_meta(&"tilt", TILTS.get(foe.type, 1.42))
	actor.set_meta(&"lift", Yard.height(actor.position.y, Yard.lift(foe.type)))
	actor.paint.set_shader_parameter(&"rim", Color(Actor.EMBER, .4))
	actor.paint.set_shader_parameter(&"gain", 1.25)
	actor.paint.set_shader_parameter(&"ambient", _tone)
	_actors.add_child(actor)
	_fallen.append(actor)


## Son revolver lui échappe et finit à plat devant lui.
func _slip_gun(gunman: Gunman, t: float) -> void:
	var laid: Actor = gunman.get_meta(&"laid")
	var gun: Sprite2D = laid.get_meta(&"gun") if laid.has_meta(&"gun") else null
	if not gun:
		var held: Sprite2D = null
		for path: NodePath in SIDEARMS:
			held = held if held else gunman.get_node_or_null(path) as Sprite2D
		if not held:
			return
		gun = held.duplicate()
		gun.visible = true
		laid.add_child(gun)
		gun.global_transform = held.global_transform
		held.self_modulate.a = 0.0
		laid.set_meta(&"gun", gun)
		laid.set_meta(&"from", gun.transform)
	var from: Transform2D = laid.get_meta(&"from")
	var half := gun.region_rect.size / 2.0
	var size: float = laid.get_meta(&"size")
	# Le canon est dessiné vers le bas : couché, il pointe du côté le plus proche.
	var flat := -1.35 if angle_difference(from.get_rotation(), -1.35) < 1.57 and angle_difference(from.get_rotation(), -1.35) > -1.57 else 1.70
	var middle := (from * half).lerp(Vector2((from * half).x, size * .035), t)
	var made := Transform2D(lerp_angle(from.get_rotation(), flat, t), from.get_scale(), 0.0, Vector2.ZERO)
	made.origin = middle - made * half
	gun.transform = made


## Pose à terre dessinée, qui remplace le corps articulé quand il touche le sol.
func _lay(foe: Body.Foe, side: float) -> Actor:
	var laid := Actor.new().setup(FALLS, null)
	laid.position = _feet(foe.pos)
	laid.modulate.a = 0.0
	laid.paint.set_shader_parameter(&"rim", Color(Actor.EMBER, .4))
	laid.paint.set_shader_parameter(&"gain", 1.25)
	laid.paint.set_shader_parameter(&"ambient", _tone * LAID_TINT)
	var size := Yard.width(laid.position.y, foe.type)
	var frame: int = FALL_ROWS[foe.type] * 4 + 3
	laid.pose(frame, size, FALL_FLOOR[frame] - .5)
	laid.body.scale.x *= side
	laid.body.position.x = side * size * LAID
	laid.set_meta(&"size", size)
	laid.shadow.position.x = laid.body.position.x
	laid.ground(size * .57, .25)
	_actors.add_child(laid)
	return laid


# ------------------------------------------------------------- à chaque image

func render(world: World, alpha: float, clock: float) -> void:
	var now := world.time - World.STEP * (1.0 - alpha)
	backdrop.animate(clock)
	dread.still = backdrop.still
	dread.show_danger(Skirmish.danger(world), clock)
	_veil(world.duel_left > 0.0 and world.finish.kind != &"scope")
	_draw_hero(world, alpha, now, clock)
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
	canyon.show_world(world, now)
	blackout.show_world(world, now)
	flood.show_world(world, now)
	spray.show_world(world, now)
	if showtime.lens_closed(world):
		showtime.smoke(_tip(world), 18.0, now)
	showtime.refresh(now)
	effects.refresh(now)


## Voile du Duel, en temps réel quel que soit le nombre d'images par seconde.
func _veil(on: bool, at_once := false) -> void:
	if on == _veiled and not at_once:
		return
	_veiled = on
	if _fade:
		_fade.kill()
	if at_once or backdrop.still:
		_dusk.modulate.a = float(on)
		return
	_fade = _dusk.create_tween()
	_fade.tween_property(_dusk, ^"modulate:a", float(on), VEIL)


## Pause du jeu : une animation liée à un nœud désactivé attend avec lui.
func hold(on: bool) -> void:
	_dusk.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT


## Balancement du pas, -1 à 1. La phase suit la distance au sol, l'ampleur
## retombe dès l'arrêt.
func _walk(actor: Actor, step: float) -> float:
	return sin(actor.walked / step * PI) * actor.pace


func _draw_hero(world: World, alpha: float, now: float, clock: float) -> void:
	var hero: Gunman = _shown[world.hero.id]
	# Après la défaite, la simulation s'arrête : la chute suit l'horloge.
	var down := world.hero.hp <= 0.0
	_down = _down + clampf(clock - _clock, 0.0, .1) if down else 0.0
	_clock = clock
	hero.motion.weapon = world.weapon
	hero.motion.pump_start = world.pump_start
	hero.motion.pump_span = world.pump_span
	hero.motion.bearing = world.free_bearing()
	hero.motion.side_to = world.hero.side
	var low := Skirmish.low(world)
	hero.motion.heel = low.x
	hero.motion.rears = world.tactic and low.x == 0.0
	hero.motion.crouch = .5 if world.dodge_kind == &"roll" else low.y
	hero.motion.fanning = world.tactic and (world.finish.kind == &"verdict" or world.duel_left > 0.0)
	hero.motion.loading = world.finish.loading()
	hero.motion.second = world.finish.second
	if world.finish.loading() > 0.0 and world.finish.loading() < 1.0:
		# La charge monte au bout du canon.
		effects.flash(_tip(world), 14.0 + 46.0 * world.finish.loading(), Color("ffb060"), .06)
	var stance := showtime.stance(world, now)
	if (stance[2] as Color).a > 0.0:
		# Lueur au sol de la couleur du liseré.
		effects.flash(_feet(world.hero.pos), 30.0, Color(stance[2], 1.0) * Color(1, 1, 1, (stance[2] as Color).a), .05)
	hero.motion.crouch = maxf(hero.motion.crouch, stance[1])
	hero.play(world.hero, alpha, now + _down, now, down, not world.foes.is_empty() and world.ducked < .5, world.hero_goal())
	hero.position += stance[0]
	hero.scale *= float(stance[3])      # l’appui vient de poser sa taille de base
	hero.paint.set_shader_parameter(&"rim", stance[2] if (stance[2] as Color).a > 0.0 else hero.get_meta(&"rim"))
	hero.flare(.3, now + _down - world.hero.impact_at, .16)
	hero.rotation = low.x
	if world.dodge_kind == &"roll":
		# Un tour complet autour du corps ramassé, du côté du geste.
		var turn := (1.0 - world.dodge_left / world.dodge_time) * TAU * world.dodge_way
		var heart := Vector2(0, -Yard.height(hero.position.y, .62))
		hero.position += heart - heart.rotated(turn)
		hero.rotation = turn
	if now >= _shell_at:
		var turned := hero.motion.turned
		if turned.on and world.weapon == &"shotgun":
			var port := to_local(hero.motion.skeleton.to_global(turned.port))
			var side := -1.0 if turned.side > 0.0 else 1.0
			effects.eject(port, side, Yard.height(hero.position.y, 1.0), _shell_at)
		_shell_at = INF


func _draw_foe(foe: Body.Foe, world: World, alpha: float, now: float) -> void:
	var figure: Actor = _shown[foe.id]
	if foe.type == &"cavalier":
		_draw_cavalier(figure, foe, alpha, now)
		return
	if foe.type == &"sloane" or foe.type == &"drone" and foe.mind is Drone.Mind:
		_draw_single(figure, foe, alpha, now)
		return
	if foe.type == Baron.TYPE:
		var rig := figure as BaronRig
		rig.draw(foe, alpha, now, _clock)
		var soil := _feet(foe.pos)
		if rig.thud:
			rig.thud = false
			effects.dust(soil, 3.0)
			effects.ring(soil, Yard.height(soil.y, 2.0), Color("cfd6e0"), .45)
		if rig.burst:
			rig.burst = false
			var chest := soil - Vector2(0.0, Yard.height(soil.y, 1.9))
			effects.flash(chest, 150.0, Flood.AMBER, .35)
			effects.sparks(chest, Color("cfd6e0"), 90, 260.0)
		return
	if figure is Cart:
		(figure as Cart).roll(foe, alpha, now)
		return
	if figure is Gunman:
		var gunman := figure as Gunman
		gunman.modulate.a = clampf(foe.age / .15, 0.0, 1.0) if world.tactic else clampf(foe.pos.y / 30.0, 0.0, 1.0)
		gunman.motion.crouch = smoothstep(0.0, 1.0, foe.crouch) * .26 * float(Yard.TALL[foe.type])
		gunman.watch = ProceduralMotion.ground(Skirmish.spot(world.dark_mark) if Power.dark(world) else world.hero.pos)
		gunman.play(foe, alpha, now, now, false, foe.telegraph > 0.0 or foe.halted,
			foe.aim_point.to_vector() if foe.type == &"sniper" and foe.telegraph > 0.0 and foe.aim_point else Yard.chest(_feet(world.hero.pos)) - Fumes.raise(foe))
		gunman.flare(.32 * (.35 if foe.type == &"marshal" and world.tactic and not Cole.reloading(foe) else 1.0), now - foe.hurt_at, .15)
		return
	if not figure is Walker:
		_draw_plain(foe, alpha, now)
		return
	var actor: Walker = _shown[foe.id]
	var firing := foe.telegraph > 0.0 or now - foe.fired_at < .2
	var hurt := maxf(0.0, 1.0 - (now - foe.hurt_at) / .15)
	# Les arrivants sortent de la nuit au lieu de surgir au milieu des voies.
	actor.modulate.a = clampf(foe.pos.y / 30.0, 0.0, 1.0)
	if foe.type == &"boss":
		actor.wear(StringName("boss%d" % foe.phase))
	actor.draw_walk(alpha, now, smoothstep(0.0, 1.0, foe.crouch), hurt, foe.impact_side, firing)
	actor.paint.set_shader_parameter(&"flash", .32 * hurt)
	actor.ground(Yard.width(actor.position.y, foe.type) * .4)


## Vane en selle : un seul dessin, qui lévite et se retourne avec la course.
func _draw_cavalier(actor: Actor, foe: Body.Foe, alpha: float, now: float) -> void:
	actor.position = actor.from.lerp(actor.to, alpha)
	actor.modulate.a = clampf(foe.age / .15, 0.0, 1.0)
	var width := Yard.width(actor.position.y, &"cavalier")
	var size := CAVALIER.get_size()
	var way: float = (foe.mind as Vane.Mind).way if foe.mind is Vane.Mind else 1.0
	var hover := Yard.height(actor.position.y, Yard.lift(&"cavalier") + .04 * sin(now * 3.4))
	actor.pose(0, width, (CAVALIER_SKIDS - size.y * .5) / size.x)
	actor.body.position.y -= hover
	actor.body.scale.x *= way
	actor.paint.set_shader_parameter(&"flash", .32 * maxf(0.0, 1.0 - (now - foe.hurt_at) / .15))
	actor.ground(width * .42)


## Le moment d'un geste du Baron, noté sur son dessin.
func _gesture(foe: Body.Foe, what: StringName, toward := Vector2.ZERO) -> void:
	var figure: Actor = _shown.get(foe.id)
	if figure is BaronRig:
		figure.set(what, _clock)
		(figure as BaronRig).toward = toward


## Sloane et le drone : une seule image, posée ou qui flotte.
func _draw_single(actor: Actor, foe: Body.Foe, alpha: float, now: float) -> void:
	actor.position = actor.from.lerp(actor.to, alpha)
	actor.modulate.a = clampf(foe.age / .3, 0.0, 1.0)
	var sloane := foe.type == &"sloane"
	var size := (SLOANE if sloane else DRONE).get_size()
	var tall := Yard.height(actor.position.y, Yard.TALL[foe.type] if sloane else .8)
	var width := tall * size.x / size.y
	actor.pose(0, width, .5)
	if not sloane:
		actor.body.position.y -= Yard.height(actor.position.y, Yard.lift(&"drone") + .1 * sin(now * 5.0 + foe.id))
		actor.body.rotation = clampf(foe.vel.x * .004, -.2, .2)
	actor.paint.set_shader_parameter(&"flash", .32 * maxf(0.0, 1.0 - (now - foe.hurt_at) / .15))
	actor.ground(width * (.5 if sloane else .3))


func _frame(foe: Body.Foe, firing: bool) -> int:
	if foe.type == &"boss":
		return 12 + foe.phase
	return ACTIONS[foe.type][0] if firing and ACTIONS.has(foe.type) else POSES[foe.type][0]


## Ennemis d'une seule pièce : pas alterné, galop, ou vol.
func _draw_plain(foe: Body.Foe, alpha: float, now: float) -> void:
	var actor: Actor = _shown[foe.id]
	var pose: Array = POSES[foe.type]
	var firing := foe.telegraph > 0.0 or now - foe.fired_at < .2
	var hurt := maxf(0.0, 1.0 - (now - foe.hurt_at) / .15)
	var kick := maxf(0.0, 1.0 - (now - foe.fired_at) / .12)
	actor.position = actor.from.lerp(actor.to, alpha)
	actor.modulate.a = clampf(foe.pos.y / 30.0, 0.0, 1.0)
	var size := Yard.width(actor.position.y, foe.type)
	var feet: float = ACTIONS[foe.type][1] if firing and ACTIONS.has(foe.type) else pose[1]
	actor.pose(_frame(foe, firing), size, feet - .5)
	var beat := _walk(actor, pose[2]) if pose[2] > 0.0 else 0.0
	var tall := 1.0 + .012 * absf(beat) - .02 * kick - .26 * smoothstep(0.0, 1.0, foe.crouch)
	actor.squash(tall, -actor.lean * .05 + foe.impact_side * hurt * .05)
	if foe.type in [&"charger", &"rider"]:
		actor.body.position.y -= absf(beat) * size * (.05 if foe.charging else .025)
	if Yard.LIFT.has(foe.type):
		actor.body.position.y -= Yard.height(actor.position.y, Yard.lift(foe.type) + .08 * sin(now * 5.0 + foe.id))
		actor.body.rotation = actor.lean * .16
	actor.paint.set_shader_parameter(&"stride", beat * pose[3])
	actor.paint.set_shader_parameter(&"flash", .32 * hurt)
	actor.ground(size * (.28 if Yard.LIFT.has(foe.type) else .42))


func _draw_crate(crate: Body, now: float) -> void:
	var actor: Actor = _shown[crate.id]
	var size := Yard.width(actor.to.y, &"cover")
	var hurt := maxf(0.0, 1.0 - (now - crate.impact_at) / .14)
	actor.position = actor.to + Vector2(sin(now * 90.0) * hurt * 1.2, 0)
	if not crate.boxes.is_empty():
		actor.paint.set_shader_parameter(&"flash", .3 * hurt)
		var prop: Dictionary = actor.get_meta(&"prop")
		if prop.has("hurt") and crate.hp < crate.max_hp / 2.0:
			(actor.body.texture as CanvasTexture).diffuse_texture = prop.hurt.get_texture()
		return
	actor.pose(0 if crate.hp > 30.0 else 1 if crate.hp > 15.0 else 2, size, .485)
	actor.paint.set_shader_parameter(&"flash", .3 * hurt)
	actor.ground(size * .55, .28)


func _sideways(id: int) -> bool:
	return _shown.get(id) is Gunman and (_shown[id] as Gunman)._view == &"side"


## Une balle neuve : quel ennemi de profil l'a tirée.
func _claim(world: World, shot: Body.Shot) -> void:
	for foe in world.foes:
		if foe.fired_at == world.time and Yard.aimed_muzzle(_feet(foe.pos), foe.type, foe.goal).distance_to(shot.flight.origin.to_vector()) < 1.0:
			_lifts[shot.id] = {foe = foe.id, goal = foe.goal}
			return


## Écart (x, y) entre le canon montré et le départ simulé, et distance au but (z). Fixé
## à la première image de la balle, le bras étant alors posé sur son but.
func _lift(world: World, shot: Body.Shot, origin: Vector2) -> Vector3:
	var claim: Dictionary = _lifts.get(shot.id, {})
	if claim.is_empty():
		return Vector3.ZERO
	if not claim.has("lift"):
		claim.lift = Vector3.ZERO
		if _sideways(claim.foe):
			var actor := _shown[claim.foe] as Gunman
			var tip := _actors.get_global_transform().affine_inverse() * actor.motion.barrel()
			if tip.is_finite():
				claim.lift = Vector3(tip.x - origin.x, tip.y - origin.y, maxf(1.0, origin.distance_to(claim.goal)))
				_flare(world, tip, Vector2(actor.position.x, actor.position.y), Color(1, .62, .4), 22.0)
	return claim.lift


## Bout du canon tel qu'il est montré, même pendant que l'arme se lève.
func _shown_tip(actor: Actor, soil: Vector2, foe: Body.Foe, goal: Vector2) -> Vector2:
	if foe.type == &"cavalier":
		return Vane.muzzle(foe, soil, goal)
	if actor is Gunman:
		return _actors.get_global_transform().affine_inverse() * (actor as Gunman).motion.barrel()
	return Yard.aimed_muzzle(soil, foe.type, goal)


func _draw_fallen(now: float) -> void:
	for i in range(_fallen.size() - 1, -1, -1):
		var actor := _fallen[i]
		var age := now - actor.born
		if age > FALL_HOLD + FALL_FADE:
			_drop(actor)
			_fallen.remove_at(i)
			continue
		if actor is Gunman:
			var gunman := actor as Gunman
			gunman.play(actor.get_meta(&"foe"), 1.0, now, now, true, false)
			gunman.flare(.32, age, .15)
			var left := minf(1.0, 1.0 - (age - FALL_HOLD) / FALL_FADE)
			var landed := smoothstep(LANDING.x, LANDING.y, age) if actor.has_meta(&"laid") else 0.0
			actor.modulate.a = left * (1.0 - landed * landed)
			if landed > 0.0:
				(actor.get_meta(&"laid") as Actor).modulate.a = left * sqrt(landed)
				_slip_gun(gunman, smoothstep(LANDING.x, LANDING.y + .16, age))
			continue
		var size: float = actor.get_meta(&"size")
		var side: float = actor.get_meta(&"side")
		var t := clampf(age / (.39 if actor.get_meta(&"drawn") else .31), 0.0, 1.0)
		var down := t * t * (2.0 - t)
		if actor.get_meta(&"drawn"):
			var column := 0 if t < .24 else 1 if t < .52 else 2 if t < .85 else 3
			actor.pose(actor.get_meta(&"row") + column, size, FALL_FLOOR[actor.get_meta(&"row") + column] - .5)
			actor.body.scale.x *= side
			actor.body.position.x = side * size * .12 * down
		else:
			var rest: Array = actor.get_meta(&"rest")
			actor.pose(rest[0], size, rest[1])
			actor.body.rotation = side * actor.get_meta(&"tilt") * down
			actor.body.position = Vector2(side * size * .43 * down, -size * lerpf(rest[1], .17, down) - actor.get_meta(&"lift") * (1.0 - down))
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
			var heading := shot.flight.velocity.to_vector().normalized()
			var ground := shot.line
			var ours := shot.kind == &"bullet"
			var k := Yard.depth(ground)
			var origin := shot.flight.origin.to_vector()
			if not ours:
				var lift := _lift(world, shot, origin)
				if lift.x != 0.0 or lift.y != 0.0:
					# Du canon dessiné, en ligne droite, jusqu'au but de la balle.
					var left := maxf(0.0, 1.0 - at.distance_to(origin) / lift.z)
					if left > 0.0:
						heading = (heading - Vector2(lift.x, lift.y) / lift.z).normalized()
					at += Vector2(lift.x, lift.y) * left
					origin += Vector2(lift.x, lift.y)
			var length := minf(at.distance_to(origin), (34.0 if ours else 17.0) * k)
			effects.streaks.append([at, heading, length, shot.radius * maxf(.45, k), Effects.TEAL if ours else Effects.PINK, k, maxf(0.0, ground - at.y)])
	for item in world.loot:
		var mark: Array = _marks[item.id]
		var at: Vector2 = mark[0].lerp(mark[1], alpha)
		effects.gems.append([at - Vector2(0, Yard.height(at.y, .35)), item.kind, item.radius * maxf(.5, Yard.depth(at.y))])
	effects.target = Vector3.ZERO
	effects.sights.clear()
	effects.lashes.clear()
	effects.charges.clear()
	effects.arrivals.clear()
	effects.refused = ""
	effects.lamps.clear()
	if world.tactic:
		for c in world.cover:
			if c.sort == &"barrel" and c.hp > 0.0:
				var soil := _feet(c.pos)
				effects.lamps.append([soil, Yard.height(soil.y, 1.0)])
	for a: Dictionary in world.arrivals:
		var soil := _feet(Skirmish.spot(a.at))
		effects.arrivals.append([a.kind, soil, Yard.height(soil.y, 1.0), 1.0 - clampf(a.left / a.span, 0.0, 1.0)])
	effects.warnings.clear()
	effects.tags.clear()
	effects.bands.clear()
	effects.fumes.clear()
	if world.tactic:
		Fumes.gather(effects.fumes, world)
	for foe in world.foes:
		if foe.type == &"gatling" and Gatling.band(foe):
			var band := Gatling.band(foe)
			var deep := Footing.metres(world.hero.pos).y
			var one := _feet(Skirmish.spot(Vector2(band[0], deep)))
			effects.bands.append([one, _feet(Skirmish.spot(Vector2(band[1], deep))), band[2], foe.mind.state == &"burst", Yard.height(one.y, 1.0)])
	var barrel := world.aimed_barrel()
	if barrel:
		var foot := _feet(barrel.pos)
		effects.target = Vector3(foot.x, foot.y - Yard.height(foot.y, .5), maxf(13.0, Yard.height(foot.y, .75)))
	effects.arrows.clear()
	effects.marks.clear()
	effects.sheltered.clear()
	effects.hunted.clear()
	effects.shield = Vector4.ZERO
	effects.guard = Vector4.ZERO
	if world.guard_left > 0.0:
		var actor: Actor = _shown[world.hero.id]
		var soil := actor.from.lerp(actor.to, alpha)
		effects.guard = Vector4(soil.x, soil.y, Yard.height(soil.y, .6), world.guard_left / float(Skirmish.ROLL.guard))
	if world.shield > 0.0:
		var self_actor: Actor = _shown[world.hero.id]
		var spot := self_actor.from.lerp(self_actor.to, alpha)
		var span := Yard.height(spot.y, 1.0)
		effects.shield = Vector4(spot.x, spot.y - span * .92, span, world.shield / maxf(1.0, world.max_shield))
	for foe in world.foes:
		if not _shown.has(foe.id):
			continue
		var actor: Actor = _shown[foe.id]
		var at := actor.from.lerp(actor.to, alpha)
		var tall := Yard.height(at.y, Yard.TALL[foe.type])
		var soil := at
		at.y -= Yard.height(at.y, Yard.middle(foe.type))
		if world.tactic and foe.mind and foe.mind.get("unseen") != null and foe.mind.unseen >= Skirmish.HUNT.mark:
			effects.hunted.append([soil - Vector2(0.0, tall * 1.05), tall])
		if foe.type == &"sniper" and foe.telegraph > 0.0 and foe.aim_point:
			var tip := _shown_tip(actor, soil, foe, foe.aim_point.to_vector())
			effects.sights.append([tip, tip + (foe.aim_point.to_vector() - tip) * 1.4, foe.telegraph])
		if foe.type == &"marshal" and world.tactic and foe.mind:
			_cole(world, foe, actor, soil, tall)
		if Vane.is_vane(foe.type) and foe.mind:
			_vane(foe, actor, soil, tall)
		if foe.type == &"charger" and foe.telegraph > 0.0:
			effects.arrows.append([soil + Vector2(0, tall * .22), tall * .5])
		if foe.id in world.marked or world.rush_left > 0.0 and foe.id in world.chased:
			effects.marks.append([at, maxf(11.0, tall * .4)])
		elif world.tactic and world.duel_left > 0.0 and world.finish.kind != &"scope" and world.screen(foe):
			effects.sheltered.append(at - Vector2(0.0, tall * .62))
		if foe.telegraph > 0.0:
			# Le signal du tir est au bout du canon.
			if world.tactic:
				# Prototype : l'anneau se referme jusqu'au départ du coup.
				var share := clampf(foe.telegraph / float(Skirmish.MINDS[foe.type].lead), 0.0, 1.0)
				effects.warnings.append([at - Vector2(0, tall * .62), maxf(5.0, tall * (.1 + .22 * share)), 1.0 - share])
			var spark := _shown_tip(actor, soil, foe, Yard.chest(_feet(world.hero.pos))) if Aiming.TYPES.has(foe.type) else at
			effects.dots.append([spark, maxf(1.6, tall * .05)])
		if foe.id == world.target_id:
			effects.target = Vector3(at.x, at.y, maxf(13.0, tall * .5))
			effects.refused = "REVOLVER !" if world.turned_away() else "ACIER" if world.walled() else ""


## Les gestes de Vane : le fouet se lit au sol, une bande figée ; à découvert, elle le dit.
func _vane(foe: Body.Foe, actor: Actor, soil: Vector2, tall: float) -> void:
	var mind := foe.mind as Vane.Mind
	if not mind:
		return
	var head := soil - Vector2(0.0, tall * 1.08)
	if Vane.open(foe):
		effects.tags.append([head, "À DÉCOUVERT !", Effects.GOLD])
	if foe.type == &"vane":
		# Implants et fouet allumé, qu'elle tienne ou non son coup.
		var hand := _shown_tip(actor, soil, foe, _feet(Vec.new(200.0, 690.0)))
		effects.charges.append([soil - Vector2(0.0, tall * .86), hand, tall])
	if Vane.open(foe):
		pass
	elif mind.state == &"whip" and foe.telegraph > 0.0:
		var end := _feet(Skirmish.spot(mind.lash))
		effects.lashes.append([soil, end, foe.telegraph / float(Vane.WHIP.lead), _shown_tip(actor, soil, foe, end)])
		effects.tags.append([head, "FOUET", Effects.VOLT])
	elif foe.type == &"cavalier" and mind.state == &"aim" and foe.telegraph > 0.0:
		effects.tags.append([head, "BALAYAGE", Effects.VOLT])


## Les gestes de Cole se lisent avant de frapper : un trait figé, trois traits en éventail, ou sa recharge.
func _cole(world: World, foe: Body.Foe, actor: Actor, soil: Vector2, tall: float) -> void:
	var mind: Skirmish.Mind = foe.mind
	var head := soil - Vector2(0.0, tall * 1.08)
	if Cole.reloading(foe):
		effects.tags.append([head, "RECHARGE !", Effects.GOLD])
		return
	if foe.telegraph <= 0.0:
		return
	var aim := foe.aim_point.to_vector() if mind.heavy and foe.aim_point else Yard.chest(_feet(world.hero.pos))
	var tip := _shown_tip(actor, soil, foe, aim)
	var colour := Color(1.0, .22, .18) if mind.heavy else Color(1.0, .66, .25)
	for angle: float in Cole.fan(mind):
		effects.sights.append([tip, tip + (aim - tip).rotated(-angle) * 1.3, foe.telegraph, colour])
	effects.tags.append([head, "TIR AJUSTÉ" if mind.heavy else "ÉVENTAIL", colour])
