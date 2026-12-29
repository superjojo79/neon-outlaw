extends SceneTree
## Compare le portage GDScript aux traces du moteur TypeScript.
##   godot --headless --path godot -s tests/run.gd

const TOLERANCE := 1e-6
var _checks := 0
var _failures := 0
var _worst := 0.0


func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/reference.json"))
	_units(data.units)
	_rules()
	for trace: Dictionary in data.runs:
		_replay(trace)
	for trace: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://tests/combat.json")):
		_battle(trace)
	print("TESTS %d vérifications, %d échecs, écart maximal %s" % [_checks, _failures, String.num_scientific(_worst)])
	quit(1 if _failures else 0)


func _near(actual: float, expected: float, label: String) -> bool:
	_checks += 1
	var gap := absf(actual - expected)
	_worst = maxf(_worst, gap)
	if gap <= TOLERANCE:
		return true
	_fail("%s : %s au lieu de %s" % [label, actual, expected])
	return false


func _same(actual: Variant, expected: Variant, label: String) -> bool:
	_checks += 1
	if actual == expected:
		return true
	_fail("%s : %s au lieu de %s" % [label, actual, expected])
	return false


func _fail(message: String) -> void:
	_failures += 1
	if _failures <= 40:
		print("ÉCHEC ", message)


func _units(units: Dictionary) -> void:
	var rng := Rng.new(2)
	for value: float in units.rng:
		_near(rng.next(), value, "tirage")
	var road := Perspective.new()
	# Les points de référence restent dans la voie après projection. Tester aussi
	# une entrée écran au-dessus de la voie et un objet qui en dépasse le bas.
	_near(road.inverse(Vec.new(205.0, 200.0)).y, 0.0, "au-dessus de la voie : retour au bord lointain")
	_near(road.object_scale(800.0), 1.05, "plafond de taille au-delà du premier plan")
	for row: Array in units.points:
		var p := road.project(Vec.new(row[0], row[1]))
		var q := road.inverse(p)
		var c := road.constrain(Vec.new(p.x * 1.3 - 40.0, p.y * 1.1), 18.0)
		var got := [p.x, p.y, q.x, q.y, c.x, c.y, road.scale(row[1]), road.object_scale(row[1]), road.hero_scale(row[1])]
		for i in got.size():
			_near(got[i], row[i + 2], "projection %d de (%s, %s)" % [i, row[0], row[1]])


func _rules() -> void:
	# Caisse : 46 PV, quatre balles de 12 la détruisent, trois non.
	var world := World.new()
	_same([world.cover[0].pos.x, world.cover[0].pos.y, world.cover[0].hp], [118.0, 440.0, 46.0], "première caisse")
	_same([world.cover[1].pos.x, world.cover[1].pos.y, world.cover[1].hp], [298.0, 520.0, 46.0], "seconde caisse")
	var crate := world.cover[0]
	var broken := 0
	for i in 4:
		var center := world.road.project(crate.pos)
		world._shoot(world.shots, &"bullet", Vec.new(center.x, center.y + 40.0), PI, 700.0, 5.0, 12.0, 1.5)
		while not world.shots.is_empty():
			world._update_shots()
		_same(crate.hp, maxf(0.0, 46.0 - 12.0 * (i + 1)), "caisse après %d balles" % (i + 1))
		broken = world.events.filter(func(e: Dictionary) -> bool: return e.type == &"cover_break").size()
	_same(broken, 1, "une seule rupture")
	# Une balle rapide ne traverse pas une cible entre deux pas.
	_near(Ballistics.impact_time(Vec.new(0, 0), Vec.new(100, 0), 5.0, Vec.new(50, 0)), .45, "contact balayé")
	_same(Ballistics.impact_time(Vec.new(0, 0), Vec.new(100, 0), 5.0, Vec.new(50, 6)), INF, "tir à côté")
	# Une trajectoire reste droite à l'écran.
	var ray := Ballistics.flight(Vec.new(10, 20), .3, 700.0)
	_near(atan2(ray.velocity.x, ray.velocity.y), .3, "cap du tir")


func _path(name: String, n: int) -> Vec:
	match name:
		"balayage": return Vec.new(200.0 + 160.0 * sin(n / 55.0), 610.0)
		"offensif": return Vec.new(200.0 + 150.0 * sin(n / 40.0), 500.0 + 90.0 * cos(n / 97.0))
		"abri": return Vec.new(118.0 + 20.0 * sin(n / 30.0), 640.0)
	return null


func _replay(trace: Dictionary) -> void:
	var world := World.new(Level.NEON_LINE, int(trace.seed))
	var name := "%s/%d" % [trace.path, trace.seed]
	var before := _failures
	var cursor := 0
	var step := 0
	while step < 7200 and world.phase == &"playing" and cursor < trace.frames.size():
		var point := _path(trace.path, step)
		if point:
			world.follow_target(point)
		if trace.pick and step % 90 == 0:
			world.select_target(world.foes[-1].id if not world.foes.is_empty() else -1)
		world.step()
		var frame: Dictionary = trace.frames[cursor]
		if int(frame.step) == step:
			cursor += 1
			if not _compare(world, frame, "%s pas %d" % [name, step]):
				break
		step += 1
	_same(step, int(trace.steps), name + " durée")
	print("%s %s : %d pas, %s, %d éliminations" % ["OK   " if _failures == before else "ÉCART", name, step, world.phase, world.kills])


## Combat complet : tous les ennemis, armes, compétences, Duel, impulsion et visée.
func _battle(trace: Dictionary) -> void:
	var level := int(trace.level)
	var rank := int(trace.rank)
	var style := int(trace.style)
	var world := World.new(Level.ALL[level], int(trace.seed))
	world.upgrade({max_hp = trace.hp, damage = rank * 4.0, rate = rank * .5, volley = 1 if rank else 0, armor = rank * .1, speed = rank * 20.0})
	world.equip(StringName(trace.weapon), {gunslinger = rank, cyber = (rank + style) % 4, deadeye = (rank + level) % 4})
	var name := "niveau %d %s rang %d style %d" % [level + 1, trace.weapon, rank, style]
	var before := _failures
	var cursor := 0
	var step := 0
	while step < 5400 and world.phase == &"playing" and cursor < trace.frames.size():
		world.follow_target(Vec.new(200.0 + (150.0 - 40.0 * style) * sin(step / (40.0 + 9.0 * style)), 560.0 + 60.0 * cos(step / 97.0)))
		if style == 1 and step % 75 == 0:
			world.select_target(world.foes[-1].id if not world.foes.is_empty() else -1)
		if style == 2 and step % 20 == 0:
			@warning_ignore("integer_division")
			var turn := step / 20 % 9
			if turn == 8:
				world.aim_toward(0.0, 0.0)
			else:
				world.aim_toward(sin(turn / 2.0 - 2.0), -cos(turn / 2.0 - 2.0))
		if step % 330 == 200:
			world.special()
		if step % 240 == 120:
			world.start_duel()
		if world.duel_left > 0.0 and step % 9 == 0 and not world.foes.is_empty():
			@warning_ignore("integer_division")
			var foe := world.foes[step / 9 % world.foes.size()]
			world.mark_target(Vec.new(foe.pos.x + 3.0, foe.pos.y - 4.0))
		world.step()
		var f: Array = trace.frames[cursor]
		if int(f[0]) == step:
			cursor += 1
			var label := "%s pas %d" % [name, step]
			var held := _failures
			_same(String(world.phase), f[1], label + " phase")
			_row([world.score, world.kills, world.combo, world.max_combo, world.xp, world.credits, world.wave, world.to_spawn, world.target_id, world.marked.size()], f[2], label + " bilan")
			_row([world.hero.pos.x, world.hero.pos.y, world.hero.hp, world.shield, world.special_cooldown, world.duel_left, world.duel_cooldown, world.time], f[3], label + " héros")
			_table(world.cover.map(func(c: Body) -> Array: return [c.id, c.hp]), f[4], label + " couverts")
			_table(world.foes.map(func(e: Body.Foe) -> Array: return [e.id, e.pos.x, e.pos.y, e.hp, e.fire_in, e.crouch,
				["approach", "shelter", "peek", "fire"].find(String(e.cover_phase))]), f[5], label + " ennemis")
			var shots: Array = []
			for shot: Body.Shot in world.shots + world.foe_shots:
				shots.append([shot.id, shot.flight.point.x, shot.flight.point.y, shot.damage])
			_table(shots, f[6], label + " tirs")
			_table(world.loot.map(func(p: Body.Loot) -> Array: return [p.id, p.pos.x, p.pos.y]), f[7], label + " butin")
			if _failures > held:
				break
		step += 1
	if _failures == before:
		_same(step, int(trace.steps), name + " durée")
	print("%s %s : %d pas, %s, %d éliminations" % ["OK   " if _failures == before else "ÉCART", name, step, world.phase, world.kills])


func _compare(world: World, frame: Dictionary, label: String) -> bool:
	var before := _failures
	_same([String(world.phase), world.score, world.kills, world.combo, world.xp, world.credits, world.wave, world.to_spawn, world.target_id],
		[frame.phase, int(frame.score), int(frame.kills), int(frame.combo), int(frame.xp), int(frame.credits), int(frame.wave), int(frame.spawn), int(frame.target)],
		label + " bilan")
	_row([world.hero.pos.x, world.hero.pos.y, world.hero.hp], frame.hero, label + " héros")
	_table(world.cover.map(func(c: Body) -> Array: return [c.id, c.hp]), frame.cover, label + " caisses")
	_table(world.foes.map(func(f: Body.Foe) -> Array: return [f.id, f.pos.x, f.pos.y, f.hp, f.fire_in, f.crouch,
		["approach", "shelter", "peek", "fire"].find(String(f.cover_phase))]), frame.foes, label + " ennemis")
	var shots: Array = []
	for shot: Body.Shot in world.shots + world.foe_shots:
		shots.append([shot.id, shot.flight.point.x, shot.flight.point.y])
	_table(shots, frame.shots, label + " tirs")
	_table(world.loot.map(func(p: Body.Loot) -> Array: return [p.id, p.pos.x, p.pos.y]), frame.loot, label + " butin")
	return _failures == before


func _table(actual: Array, expected: Array, label: String) -> void:
	if _same(actual.size(), expected.size(), label + " nombre"):
		for i in actual.size():
			_row(actual[i], expected[i], label)


func _row(actual: Array, expected: Array, label: String) -> void:
	for i in actual.size():
		if not _near(actual[i], expected[i], "%s [%d]" % [label, i]):
			return
