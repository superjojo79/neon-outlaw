extends SceneTree
## Grenade à gaz : seulement sur un Vesper à l'abri, marquée avant de tomber, elle relève et blesse.
##   godot --headless --path . -s tests/gaz.gd

var _failures := 0
var _checks := 0


func _ok(good: bool, label: String) -> void:
	_checks += 1
	if not good:
		_failures += 1
		print("ÉCHEC ", label)


func _initialize() -> void:
	var world := World.new(Blueprint.open("res://niveaux/essai-tactique.json").level, 3)
	world.fitted = true
	world.to_spawn = 1
	world._spawn_timer = -INF
	world.foes.clear()
	var foe := Body.Foe.new()
	world._enlist(foe, &"enemy", Skirmish.spot(Vector2(world.config.width / 2.0 * Footing.X, 6.0)), 16.0, 40.0)
	foe.type = &"masked"
	world.foes.append(foe)
	_ok(not Gas.wants(world, foe), "pas de grenade sur un Vesper à découvert")
	# Derrière la première caisse devant lui.
	var crate: Body = world.cover.filter(func(c: Body) -> bool: return c.sort == &"crate")[-1]
	world.hero.pos = Skirmish.spot(Footing.metres(crate.pos) + Vector2(0, 1.0))
	_ok(Skirmish.shelter(world) != null, "à l'abri")
	for i in 90:
		Gas.update(world, World.STEP)
	_ok(Gas.wants(world, foe), "grenade sur un Vesper resté à l'abri")
	var at := Footing.metres(world.hero.pos)
	Gas.throw(world, foe, at)
	Gas.begin(world)
	_ok(not Gas.wants(world, foe), "une seule à la fois")
	var hp := world.hero.hp
	var flying := 0.0
	while not (world.gas.cans[0] as Gas.Can).cloud:
		world.time += World.STEP
		flying += World.STEP
		Gas.update(world, World.STEP)
	_ok(absf(flying - Gas.FLIGHT) < .05 and world.hero.hp == hp, "rien avant qu'elle tombe : %.2f s" % flying)
	_ok(Gas.inside(world), "dans le nuage")
	var spent := 0.0
	while world.gas.cans:
		world.time += World.STEP
		spent += World.STEP
		Gas.update(world, World.STEP)
	var lost := hp - world.hero.hp
	_ok(lost > 0.0 and lost <= Gas.HARM * ceilf((Gas.LIFE - Gas.GRACE) / Gas.TICK), "resté jusqu'au bout : %.0f PV perdus" % lost)
	_ok(not Gas.inside(world) and absf(spent - Gas.LIFE) < .05, "le nuage se dissipe")
	print("GAZ %d vérifications, %d échecs" % [_checks, _failures])
	quit(1 if _failures else 0)
