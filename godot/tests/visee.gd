extends SceneTree
## L'arme dessinée pointe-t-elle là où part la balle ? Écart entre l'axe du canon à
## l'écran et la trajectoire réelle, pour chaque arme de Vesper et pour le bandit.
##   godot --headless --path . -s tests/visee.gd [-- mesure]
## « mesure » affiche les écarts sans juger.
##   godot --path . --resolution 720x900 -s tests/visee.gd -- film <dossier>

## Axe des canons relevé sur les dessins, en degrés depuis la verticale.
const AXES := {&"hero": 25.0, &"dual": 0.0, &"left": 8.0, &"shotgun": 62.0, &"carbine": 62.0, &"bandit": 193.0}
const LIMIT := 5.0
## De près et loin sur le côté, le bras de Vesper est au bout : l'arme cède cet angle.
const NEAR := 20.0
## Part des tirs d'une partie qui peut dépasser LIMIT.
const RARE := .08

var _failures := 0
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _ok(good: bool, label: String) -> void:
	_checks += 1
	if not good:
		_failures += 1
		if _failures < 20:
			print("ÉCHEC ", label)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	Stance.used = Stance.TURNED or args.has("tourne")
	if args and args[0] == "film":
		await _film(args[1])
		quit()
		return
	var judge := not OS.get_cmdline_user_args().has("mesure")
	var worst := 0.0
	for weapon: StringName in Level.WEAPONS:
		worst = maxf(worst, await _grid(weapon, judge))
		worst = maxf(worst, await _play(weapon, judge))
	worst = maxf(worst, await _bandit(judge))
	print("VISÉE %d vérifications, %d échecs, écart maximal %.1f°" % [_checks, _failures, worst])
	quit(1 if _failures else 0)


func _world() -> World:
	var world := World.new(Level.STATION.merged({cover = []}, true), 3)
	world.fitted = true
	world.to_spawn = 0
	return world


func _stage(world: World) -> Stage:
	var stage := Stage.new()
	root.add_child(stage)
	stage.dress(Campaign.scene(1), 2.7)
	stage.backdrop.fit(-200.0, 772.0)
	stage.reset(world)
	return stage


func _foe(world: World, at: Vec, type := &"bandit") -> Body.Foe:
	var foe := Body.Foe.new()
	world._enlist(foe, &"enemy", at, 16.0, 1e6)
	foe.type = type
	foe.origin_x = at.x
	foe.fire_in = 99.0
	world.foes.append(foe)
	return foe


## Écart en degrés, sur le canon dont part `shot`.
func _gap(motion: ProceduralMotion, tip: StringName, shot: Body.Shot) -> float:
	for grip in motion.grips:
		if grip.aimed and grip.tip == tip and grip.weapon == motion.weapon:
			var axis := grip.barrel.global_transform.basis_xform(Vector2.from_angle(deg_to_rad(AXES[tip] - 90.0)))
			return absf(rad_to_deg(angle_difference(axis.angle(), shot.flight.velocity.to_vector().angle())))
	return 180.0


## Écart moyen et maximal des tirs que Vesper vient de faire.
func _hero_gap(world: World, motion: ProceduralMotion, first: int) -> float:
	var shots := world.shots.slice(first)
	if world.weapon == &"dual":
		return maxf(_gap(motion, &"left", shots[0]), _gap(motion, &"dual", shots[-1]))
	@warning_ignore("integer_division")
	return _gap(motion, &"hero" if world.weapon == &"revolver" else world.weapon, shots[shots.size() / 2])


## Écart entre l'origine simulée et le Marker2D du canon réellement utilisé.
func _origin_gap(stage: Stage, motion: ProceduralMotion, tip: StringName, shot: Body.Shot) -> float:
	for grip in motion.grips:
		if grip.aimed and grip.tip == tip and grip.weapon == motion.weapon:
			var shown := stage._actors.get_global_transform().affine_inverse() * grip.barrel.global_position
			return shown.distance_to(shot.flight.origin.to_vector())
	return INF


func _report(name: String, gaps: Dictionary, judge: bool) -> float:
	var line := "%-22s" % name
	var worst := 0.0
	for key: String in gaps:
		var list: Array = gaps[key]
		worst = maxf(worst, list.max())
		line += "  %s %.0f/%.0f" % [key, list.reduce(func(a: float, b: float) -> float: return a + b) / list.size(), list.max()]
	if gaps.has("tirs"):
		line += "  plus de 5° : %.0f %%" % (100.0 * gaps.tirs.filter(func(a: float) -> bool: return a > LIMIT).size() / gaps.tirs.size())
	print(line)
	if judge:
		for key: String in gaps:
			var list: Array = gaps[key]
			if key == "tirs":
				_ok(list.filter(func(a: float) -> bool: return a > LIMIT).size() <= RARE * list.size(), "%s : trop de tirs de travers" % name)
			else:
				var most := NEAR if key.begins_with("près") and not name.begins_with("bandit") else LIMIT
				_ok(list.max() < most, "%s, %s : %.1f° d'écart" % [name, key, list.max()])
	return worst


func _grid(weapon: StringName, judge: bool) -> float:
	var world := _world()
	world.weapon = weapon
	var foe := _foe(world, Vec.new(200, 200))
	var stage := _stage(world)
	await process_frame
	var motion := (stage._shown[world.hero.id] as Gunman).motion
	var gaps := {}
	for x: float in [60.0, 200.0, 340.0]:
		var depths := [40.0, 220.0, 400.0, 520.0, 607.0] if weapon == &"dual" else [40.0, 220.0, 400.0, 520.0]
		for y: float in depths:
			for to: float in [30.0, 120.0, 200.0, 280.0, 370.0]:
				world.hero.pos = Vec.new(x, 610)
				foe.pos = Vec.new(to, y)
				world.select_target(foe.id)
				world.shots.clear()
				var follow_body := weapon == &"dual" and x == 200.0 and y == 220.0 and absf(to - x) > 160.0
				for i in 30:
					world.time += World.STEP
					if i == 29:
						world._fire_hero()
					stage.capture(world)
					if i == 29:
						stage.effects._flashes.clear()
						stage.consume(world)
					stage.render(world, 1.0, world.time)
					if i == 28 and follow_body:
						var feet := Yard.project(world.hero.pos).to_vector()
						var side := signf(to - x)
						for grip in motion.grips:
							if grip.weapon == weapon:
								var shown := stage._actors.get_global_transform().affine_inverse() * grip.barrel.global_position
								var fixed := Yard.muzzle(feet, &"hero", grip.tip)
								_ok((shown.x - fixed.x) * side > 5.0, "le canon %s accompagne le buste en visée" % grip.tip)
				var key := ("loin " if y < 300.0 else "près ") + ("gauche" if to < x - 45.0 else "droite" if to > x + 45.0 else "centre")
				gaps.get_or_add(key, []).append(_hero_gap(world, motion, 0))
				var max_origin := 0.0
				for i in world.shots.size():
					var tip: StringName = (&"left" if i == 0 else &"dual") if weapon == &"dual" else &"hero" if weapon == &"revolver" else weapon
					max_origin = maxf(max_origin, _origin_gap(stage, motion, tip, world.shots[i]))
				_ok(max_origin < .05, "%s, %s : départ d'un plomb à %.3f px du canon" % [Level.WEAPONS[weapon], key, max_origin])
				if weapon == &"dual" and x == 200.0 and y == 520.0 and (to == x or absf(to - x) > 160.0):
					var hidden := &"dual" if to < x else &"left" if to > x else &""
					for grip in motion.grips:
						if grip.weapon == weapon:
							var pistol := grip.pieces[-1]
							var alpha := 0.0 if grip.tip == hidden else 1.0
							_ok(is_equal_approx(pistol.self_modulate.a, alpha), "%s : visibilité du pistolet %s" % [key, grip.tip])
				for origin in world.hero.muzzles:
					var flashes := stage.effects._flashes.filter(func(flash: Array) -> bool: return (flash[0] as Vector2).is_equal_approx(origin))
					_ok(flashes.size() == 1, "%s, %s : un éclair par canon, au départ du tir" % [weapon, key])
				if judge and motion.turned.on:
					_ok(motion.turned.stretch < 1.4, "%s : bras étiré %.2f fois" % [weapon, motion.turned.stretch])
				elif judge:
					for grip in motion.grips:
						if grip.aimed and grip.weapon == weapon:
							var scale := (grip.upper.get_parent() as Node2D).global_transform.get_scale().y
							var span := grip.upper.global_position.distance_to(grip.hand.global_position) / scale
							_ok(span < Grip.ARM * 1.03, "%s : bras de %.0f" % [weapon, span])
	stage.queue_free()
	return _report("%s, grille" % Level.WEAPONS[weapon], gaps, judge)


## Une vraie partie : le tir, la marche et les changements de cible se mêlent.
func _play(weapon: StringName, judge: bool) -> float:
	var world := World.new(Level.STATION, 5)
	world.fitted = true
	world.weapon = weapon
	world.hero.hp = 1e6
	var stage := _stage(world)
	await process_frame
	var motion := (stage._shown[world.hero.id] as Gunman).motion
	var gaps := {"tirs": []}
	for step in 2400:
		world.follow_target(Vec.new(200.0 + 150.0 * sin(step / 40.0), 560.0 + 60.0 * cos(step / 97.0)))
		if step % 120 == 0 and world.foes:
			world.select_target(world.foes[-1].id)
		world.step()
		if world.phase != &"playing":
			break
		stage.capture(world)
		stage.render(world, 1.0, world.time)
		if world.hero.fired_at == world.time:
			gaps["tirs"].append(_hero_gap(world, motion, world.shots.size() - world.shot_count()))
	stage.queue_free()
	return _report("%s, en jeu" % Level.WEAPONS[weapon], gaps, judge)


func _bandit(judge: bool) -> float:
	var world := _world()
	var foe := _foe(world, Vec.new(200, 200))
	var stage := _stage(world)
	await process_frame
	var motion := (stage._shown[foe.id] as Gunman).motion
	var gaps := {}
	for x: float in [60.0, 200.0, 340.0]:
		for y: float in [60.0, 220.0, 400.0]:
			for to: float in [30.0, 120.0, 200.0, 280.0, 370.0]:
				foe.pos = Vec.new(x, y)
				world.hero.pos = Vec.new(to, 610)
				world.foe_shots.clear()
				for i in 30:
					world.time += World.STEP
					foe.telegraph = (29 - i) * World.STEP
					if i == 29:
						world._fire_foe(foe)
						world._fire_drawn(foe, world._volley.pop_back()[1])
					stage.capture(world)
					stage.render(world, 1.0, world.time)
				var key := ("loin " if y < 300.0 else "près ") + ("gauche" if to < x - 45.0 else "droite" if to > x + 45.0 else "centre")
				gaps.get_or_add(key, []).append(_gap(motion, &"bandit", world.foe_shots[-1]))
				var shown := stage._actors.get_global_transform().affine_inverse() * motion.barrel()
				var origin_gap := shown.distance_to(world.foe_shots[-1].flight.origin.to_vector())
				_ok(origin_gap < .05, "bandit, %s : départ à %.3f px du canon" % [key, origin_gap])
	stage.queue_free()
	return _report("bandit, grille", gaps, judge)


## Vesper suit une cible de gauche à droite avec chaque arme, puis un bandit marche,
## s'arrête, vise Vesper qui se déplace, tire et repart.
func _film(folder: String) -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var title := Label.new()
	title.add_theme_font_size_override(&"font_size", 28)
	title.position = Vector2(24, 18)
	var above := CanvasLayer.new()
	above.layer = 50
	above.add_child(title)
	root.add_child(above)
	var frame := 0
	for part: StringName in Level.WEAPONS.keys() + [&"bandit"]:
		var world := _world()
		var ours := part != &"bandit"
		world.weapon = part if ours else &"revolver"
		world.hero.hp = 1e6
		world.hero.pos = Vec.new(200, 610)
		var foe := _foe(world, Vec.new(40, 300) if ours else Vec.new(150, 130))
		foe.speed = 0.0 if ours else 75.0
		foe.fire_in = 99.0 if ours else .8
		if not ours:
			world._fire_timer = -1e6
		var stage := _stage(world)
		await process_frame
		title.text = (Level.WEAPONS[part] as String).left(1).to_upper() + (Level.WEAPONS[part] as String).substr(1) + " : le canon suit la cible" if ours else "Bandit : il s’arrête, vise, tire et repart"
		for i in 200 if ours else 480:
			if ours:
				foe.pos = Vec.new(200.0 - 165.0 * cos(i / 200.0 * TAU), 330.0 + 90.0 * sin(i / 200.0 * PI))
				world.select_target(foe.id)
			else:
				world.hero.pos.x = 200.0 + 130.0 * sin(i / 75.0)
			world.step()
			stage.capture(world)
			stage.render(world, 1.0, world.time)
			stage.scale = Vector2(2.1, 2.1)
			stage.position = Vector2(360, 860) - Vector2(200, 650) * 2.1
			await process_frame
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			image.convert(Image.FORMAT_RGB8)
			image.save_jpg(folder.path_join("%04d.jpg" % frame), .92)
			frame += 1
		stage.queue_free()
		await process_frame
	print("VISÉE film : %d images" % frame)
