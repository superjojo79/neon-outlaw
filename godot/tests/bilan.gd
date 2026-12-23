extends SceneTree
## Compare les contacts d'origine et ceux des silhouettes sur les mêmes parties.
##   godot --headless --path godot -s tests/bilan.gd -- <première graine> <nombre>

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for fitted: bool in [false, true]:
		var t := {wins = 0, games = 0, kills = 0, hurt = 0, time = 0.0, hits = 0, fired = 0, flight = [0.0, 0.0, 0.0], landed = [0, 0, 0]}
		for source in range(int(args[0]), int(args[0]) + int(args[1])):
			for style in 3:
				_play(source, style, fitted, t)
		for i in 3:
			t.flight[i] = snappedf(t.flight[i] / maxf(1.0, t.landed[i]), .001)
		print("BILAN ", JSON.stringify(t.merged({fitted = fitted})))
	quit()


func _aim(style: int, step: int, world: World) -> Vec:
	if style == 0:
		return Vec.new(200.0 + 150.0 * sin(step / 40.0), 560.0 + 60.0 * cos(step / 97.0))
	if style == 1:
		return Vec.new(200.0 + 160.0 * sin(step / 55.0), 620.0)
	# Joueur simple : s'aligne sur l'ennemi le plus avancé, en s'écartant des balles.
	var x := world.hero.pos.x
	var near := -1.0
	for foe in world.foes:
		if foe.pos.y > near and foe.pos.y < world.hero.pos.y - 60.0:
			near = foe.pos.y
			x = foe.pos.x
	for shot in world.foe_shots:
		if shot.pos.y < world.hero.pos.y and shot.pos.y > world.hero.pos.y - 170.0 and absf(shot.pos.x - world.hero.pos.x) < 34.0:
			x = world.hero.pos.x + (60.0 if shot.pos.x < world.hero.pos.x else -60.0)
	return Vec.new(x, 620.0)


func _play(source: int, style: int, fitted: bool, t: Dictionary) -> void:
	var world := World.new(Level.NEON_LINE, source)
	world.fitted = fitted
	var step := 0
	var fired := {}
	while step < 7200 and world.phase == &"playing":
		world.follow_target(_aim(style, step, world))
		world.step()
		step += 1
		for shot in world.shots:
			if not fired.has(shot.id):
				fired[shot.id] = world.time
		# Temps de vol des balles qui touchent un ennemi, par profondeur.
		for event in world.events:
			if event.type == &"impact" and event.target is Body.Foe:
				t.hits += 1
				var bin := 0 if event.target.pos.y < 200.0 else 1 if event.target.pos.y < 400.0 else 2
				var best := -1
				for id: int in fired:
					if fired[id] > 0.0 and not world.shots.any(func(s: Body.Shot) -> bool: return s.id == id):
						best = id
				if best >= 0:
					t.flight[bin] += world.time - fired[best]
					t.landed[bin] += 1
		for id: int in fired:
			if fired[id] > 0.0 and not world.shots.any(func(s: Body.Shot) -> bool: return s.id == id):
				fired[id] = -1.0
	t.games += 1
	t.wins += int(world.phase == &"levelComplete")
	t.kills += world.kills
	t.hurt += 100.0 - world.hero.hp
	t.time += world.time
	t.fired += fired.size()
