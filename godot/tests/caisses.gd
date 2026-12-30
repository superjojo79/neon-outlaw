extends SceneTree
## Une caisse entre le tireur et sa cible arrête ce qui la touche à l'écran.
##   godot --headless --path godot -s tests/caisses.gd -- <première graine> <nombre>
## Arbitre : les pixels opaques de la caisse, pas les largeurs du moteur.

const CRATES := preload("res://assets/caisses.webp")
var _ink: Image
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_ink = CRATES.get_image()
	if _ink.is_compressed():
		_ink.decompress()
	var args := OS.get_cmdline_user_args()
	var first := int(args[0]) if args else 100
	var count := int(args[1]) if args.size() > 1 else 10
	for moving: bool in [false, true]:
		var t := {hero = [0, 0, 0], foe = [0, 0, 0]}
		for source in range(first, first + count):
			for x: float in ([118.0, 200.0, 298.0] if not moving else [0.0]):
				_play(source, x, t)
		for who: String in t:
			print("CAISSES balles %s, Vesper %s : %d vues sur une caisse à franchir, %d la traversent (%.0f %%) ; %d arrêtées sans la toucher à l'écran" % [
				"de Vesper" if who == "hero" else "ennemies", "mobile" if moving else "à l'arrêt", t[who][0], t[who][1], 100.0 * t[who][1] / maxf(1, t[who][0]), t[who][2]])
			_failures += int(t[who][1] > 0) + int(t[who][2] > 0)
	_behind()
	print("CAISSES %d échecs" % _failures)
	quit(1 if _failures else 0)


func _on(at: Vector2, crate: Body, margin := 0.0) -> bool:
	var feet := Yard.project(crate.pos).to_vector()
	var size := Yard.width(feet.y, &"cover")
	for a in (9 if margin > 0.0 else 1):
		var p := (at + (Vector2.from_angle(a * TAU / 8.0) * margin if a < 8 else Vector2.ZERO) - feet) / size + Vector2(.5, .985)
		if p.x > 0.0 and p.y > 0.0 and p.x < 1.0 and p.y < 1.0 and _ink.get_pixelv(Vector2i(p * 256.0)).a > .5:
			return true
	return false


func _play(source: int, x: float, t: Dictionary) -> void:
	var world := World.new(Level.STATION, source)
	world.fitted = true
	var spans := {}
	var over := {}
	var crates := {}
	for crate in world.cover:
		crates[crate.id] = crate
	for step in 1800:
		if world.phase != &"playing":
			break
		world.hero.hp = world.hero.max_hp
		for crate in world.cover:
			crate.hp = crate.max_hp
		world.follow_target(Vec.new(x, 620) if x > 0.0 else Vec.new(200.0 + 150.0 * sin(step / 40.0), 590.0 + 50.0 * cos(step / 97.0)))
		world.step()
		for event in world.events:
			if event.type == &"impact" and event.target.kind == &"cover":
				var who := "hero" if spans.get(event.shot, [0, 0, true])[2] else "foe"
				t[who][0] += 1
				t[who][2] += int(not _on(event.point.to_vector(), event.target, 8.0))
				over.erase(Vector2i(event.shot, event.target.id))
		for shot: Body.Shot in world.shots + world.foe_shots:
			var ours := shot.kind == &"bullet"
			if not spans.has(shot.id):
				var goal := Yard.project(world.hero.pos).y
				if ours:
					goal = Yard.BACK
					var near := 9.0
					for foe in world.foes:
						var feet := Yard.project(foe.pos)
						var chest := Vector2(feet.x, feet.y - Yard.height(feet.y, Yard.CHEST))
						var way := shot.flight.velocity.to_vector()
						var gap := chest - shot.flight.point.to_vector()
						var off := absf(gap.cross(way.normalized())) + absf(shot.line + shot.sink * gap.length() / way.length() - feet.y)
						if off < near:
							near = off
							goal = feet.y
				if ours and shot.get("goal_line"):
					goal = shot.goal_line
				spans[shot.id] = [minf(goal, shot.line), maxf(goal, shot.line), ours]
			for crate in world.cover:
				var line := Yard.project(crate.pos).y
				if line > spans[shot.id][0] + 2.0 and line < spans[shot.id][1] - 2.0 and _on(shot.flight.point.to_vector(), crate):
					over[Vector2i(shot.id, crate.id)] = true
	for key: Vector2i in over:
		var who := "hero" if spans[key.x][2] else "foe"
		t[who][0] += 1
		t[who][1] += 1


## Vesper derrière une caisse, un ennemi en face : combien de ses balles passent ?
func _behind() -> void:
	for back: int in [45, 60, 90, 120, 160, 200]:
		var row := []
		for side: int in [-40, -20, 0, 20, 40]:
			var world := World.new()
			world.fitted = true
			world.to_spawn = 0
			world.cover.resize(1)
			world.cover[0].pos = Vec.new(200, 440)
			world.hero.pos = Vec.new(200 + side, minf(682.0, 440 + back))
			var foe := Body.Foe.new()
			world._enlist(foe, &"enemy", Vec.new(200, 150), 16.0, 9999.0)
			foe.type = &"bandit"
			world.foes.append(foe)
			world.target_id = foe.id
			world._fire_hero()
			var hit := "rien"
			for step in 200:
				world._update_shots()
				for event in world.events:
					if event.type == &"impact":
						hit = "caisse" if event.target.kind == &"cover" else "ennemi"
				world.events = []
			row.append("%+d %s" % [side, hit])
		print("CAISSES Vesper %d derrière (%.1f m) : %s" % [back, back * Yard.RUN / 700.0, ", ".join(row)])
