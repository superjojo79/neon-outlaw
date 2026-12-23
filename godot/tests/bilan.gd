extends SceneTree
## Difficulté d'un réglage du niveau, sur trois façons de jouer par graine.
##   godot --headless --path godot -s tests/bilan.gd -- <première graine> <nombre> [origine | clé=valeur ...]
## « origine » reprend les contacts du jeu TypeScript et son niveau, sans plafond.

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var origin := args.has("origine")
	var level: Dictionary = (Blueprint.open("res://niveaux/gare-triage.json").level if args.has("triage") else Blueprint.open("res://niveaux/gare-depot.json").level if args.has("depot") else Blueprint.open("res://niveaux/saloon-couvre-feu.json").level if args.has("couvre-feu") else Level.NEON_LINE if origin else Level.STATION).duplicate()
	for arg in args.slice(2):
		if "=" in arg:
			level[StringName(arg.get_slice("=", 0))] = str_to_var(arg.get_slice("=", 1))
	var t := {wins = 0, games = 0, kills = 0, time = 0.0, won_time = 0.0, steps = 0, present = 0, most = 0, stopped = 0, styles = [0, 0, 0]}
	for source in range(int(args[0]), int(args[0]) + int(args[1])):
		for style in 3:
			_play(level, source, style, not origin, t)
	print("BILAN ", JSON.stringify({args = " ".join(args), parties = t.games, gagnees = t.wins, par_style = t.styles,
		abattus = snappedf(float(t.kills) / t.games, .1), duree = snappedf(t.time / t.games, .1),
		duree_gagnee = snappedf(t.won_time / maxf(1, t.wins), .1),
		presents = snappedf(float(t.present) / t.steps, .1), maximum = t.most}))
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


func _play(level: Dictionary, source: int, style: int, fitted: bool, t: Dictionary) -> void:
	var world := World.new(level, source)
	world.fitted = fitted
	var step := 0
	while step < 7200 and world.phase == &"playing":
		world.follow_target(_aim(style, step, world))
		world.step()
		step += 1
		t.present += world.foes.size()
		t.most = maxi(t.most, world.foes.size())
	t.steps += step
	t.games += 1
	t.kills += world.kills
	t.time += world.time
	if world.phase == &"levelComplete":
		t.wins += 1
		t.styles[style] += 1
		t.won_time += world.time
