extends SceneTree
## Un effet de Duel par arme, réglé dans core/showdown.gd.
##   godot --headless --path . -s tests/duel.gd
##   godot --path . --resolution 720x900 -s tests/duel.gd -- film <dossier>

var _failures := 0
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _ok(good: bool, label: String) -> void:
	_checks += 1
	if not good:
		_failures += 1
		print("ÉCHEC ", label)


func _world(weapon: StringName, foes: Array, cover := []) -> World:
	var world := World.new(Level.STATION.merged({cover = cover}, true), 3)
	world.fitted = true
	world.to_spawn = 0
	world.weapon = weapon
	world.hero.pos = Vec.new(200, 600)
	world.hero.hp = 1e6
	for at: Array in foes:
		var foe := Body.Foe.new()
		world._enlist(foe, &"enemy", Vec.new(at[0], at[1]), 16.0, 1e5)
		foe.type = at[2] if at.size() > 2 else &"bandit"
		foe.origin_x = at[0]
		foe.fire_in = 1e6
		world.foes.append(foe)
	return world


## Marque les ennemis dont le rang est donné, puis va au bout du Duel. Rend les dégâts.
func _duel(world: World, picks: Array, after := 0) -> Array:
	world._fire_timer = -1e6
	_ok(world.start_duel(), "duel lancé")
	for i: int in picks:
		_ok(world.mark(world.foes[i]), "ennemi marqué")
	var all := world.foes.duplicate()
	while world.duel_left > 0.0:
		world.step()
	world._fire_timer = 0.0
	for i in after:
		world.step()
	return all.map(func(foe: Body.Foe) -> float: return 1e5 - foe.hp)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args and args[0] == "film":
		await _film(args[1])
		quit()
		return
	var line := [[200, 200], [200, 330], [60, 200]]
	# Revolver : seul le marqué est touché, comme à l'origine.
	var harm := _duel(_world(&"revolver", line), [1])
	_ok(harm == [0.0, 120.0, 0.0], "verdict %s" % [harm])
	# Carabine : une caisse n'arrête rien, l'ennemi aligné derrière est touché aussi.
	harm = _duel(_world(&"carbine", line, [[200.0, 450.0]]), [1])
	_ok(harm[1] == 120.0 or harm[1] > 120.0, "percée : marqué %s" % [harm])
	_ok(absf(harm[0] - harm[1] * Showdown.EFFECTS[&"carbine"].through) < 1.0 and harm[2] == 0.0, "percée : alignés %s" % [harm])
	# Puis ses balles traversent les couverts, le temps réglé.
	var hidden := _world(&"carbine", [[200, 330]], [[200.0, 450.0]])
	hidden.foes[0].speed = 0.0
	hidden.hero.pos.x = 185.0
	hidden.cover[0].hp = 1e6
	harm = _duel(hidden, [], 200)
	_ok(harm[0] > 0.0 and hidden.cover[0].hp == 1e6, "percée : balles à travers la caisse %s" % [harm])
	for i in 60:
		hidden.step()
	_ok(hidden.pierce_left == 0.0 and hidden.shots.all(func(shot: Body.Shot) -> bool: return not shot.ghost), "percée finie")
	# Fusil à pompe : recul et dégâts de près, couverts proches détruits, marqué lointain touché à moitié.
	var world := _world(&"shotgun", [[200, 440], [60, 60], [340, 60]], [[240.0, 520.0], [90.0, 200.0]])
	for foe in world.foes:
		foe.speed = 0.0
	var spots := world.foes.map(func(foe: Body.Foe) -> Vector2: return Footing.metres(foe.pos))
	var near := world.cover[0]
	var far := world.cover[1]
	harm = _duel(world, [1])
	_ok(near.hp <= 0.0 and far.hp > 0.0, "décharge : seuls les couverts proches")
	_ok(harm[0] > 0.0 and harm[1] == 60.0 and harm[2] == 0.0, "décharge : dégâts %s" % [harm])
	var moved := Footing.metres(world.foes[0].pos).distance_to(spots[0])
	_ok(absf(moved - Showdown.EFFECTS[&"shotgun"].push) < .6, "décharge : recul %.1f m" % moved)
	# Le Marshal, à sa place, encaisse sans reculer.
	world = _world(&"shotgun", [[120, 259, &"marshal"]])
	world.hero.pos = Vec.new(200, 500)
	harm = _duel(world, [])
	_ok(harm[0] > 0.0 and world.foes[0].pos.y == 259.0, "Marshal : %s, y %.0f" % [harm, world.foes[0].pos.y])
	# Pistolets jumeaux : rafale sur le marqué, même hors de portée, à double cadence.
	world = _world(&"dual", [[200, 330], [260, 60]])
	for foe in world.foes:
		foe.speed = 0.0
	var plain := world.shot_rate()
	harm = _duel(world, [1], 6)
	_ok(absf(world.shot_rate() / plain - 2.0) < .01, "rafale : cadence doublée")
	for i in 170:
		world.step()
	_ok(1e5 - world.foes[0].hp == 0.0 and 1e5 - world.foes[1].hp > 300.0, "rafale : seul le marqué, au loin %.0f" % (1e5 - world.foes[1].hp))
	for i in 20:
		world.step()
	_ok(world.shot_rate() == plain and world.aimed_foe() == world.foes[0], "rafale finie")
	world = _world(&"dual", [[200, 330]])
	_duel(world, [], 3)
	_ok(world.rush_left == 0.0, "aucun marqué, aucune rafale")
	# L'arme tenue à la fin décide.
	world = _world(&"revolver", line)
	world.carried.assign([&"revolver", &"carbine"])
	world.start_duel()
	world.mark(world.foes[1])
	world.swap()
	while world.duel_left > 0.0:
		world.step()
	_ok(1e5 - world.foes[0].hp > 0.0, "arme changée pendant le Duel")
	# Le moteur d'origine garde son Duel.
	for weapon: StringName in Level.WEAPONS:
		world = _world(weapon, line)
		world.fitted = false
		harm = _duel(world, [1])
		_ok(harm[0] == 0.0 and harm[1] >= 120.0 and harm[2] == 0.0, "duel d'origine, %s %s" % [weapon, harm])
	print("DUEL %d vérifications, %d échecs" % [_checks, _failures])
	quit(1 if _failures else 0)


## Le même Duel avec chaque arme : trois ennemis marqués, une caisse devant l'un d'eux.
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
	for weapon: StringName in Level.WEAPONS:
		var world := _world(weapon, [[200, 380], [90, 300], [300, 170], [212, 190], [330, 420]], [[296.0, 500.0], [120.0, 480.0]])
		for foe in world.foes:
			foe.speed = 12.0
			foe.hp = 110.0
			foe.max_hp = 110.0
		var stage := Stage.new()
		root.add_child(stage)
		stage.dress(Campaign.scene(1), 2.7)
		stage.backdrop.fit(-200.0, 772.0)
		stage.reset(world)
		world._fire_timer = -1e6
		await process_frame
		title.text = "%s : %s" % [(Level.WEAPONS[weapon] as String).left(1).to_upper() + (Level.WEAPONS[weapon] as String).substr(1), Showdown.of(weapon).name]
		var targets := world.foes.slice(0, 3)
		for i in 330:
			if i == 20:
				world.start_duel()
			for k in 3:
				if i == 50 + 35 * k:
					world.mark(targets[k])
			var dueling := world.duel_left > 0.0
			world.step()
			if dueling and world.duel_left <= 0.0:
				world._fire_timer = 0.0
			stage.capture(world)
			stage.consume(world)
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
	print("DUEL film : %d images" % frame)
