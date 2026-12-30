extends SceneTree
## Arc 5 : l'eau et le courant, le duel contre le Baron (armure, main tendue, vanne), Jonas, la tombe,
## et les embranchements de la campagne.
##   godot --headless --path . -s tests/arc5.gd
var _failures := 0
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _ok(good: bool, label: String) -> void:
	_checks += 1
	if not good:
		_failures += 1
		print("ÉCHEC ", label)


func _level(name: String) -> Dictionary:
	return Blueprint.open("res://niveaux/%s.json" % name).level


func _world(level: Dictionary) -> World:
	var world := World.new(level, 3)
	world.fitted = true
	world.to_spawn = 1
	world._spawn_timer = -INF
	return world


func _foe(world: World, type: StringName, at: Vector2) -> Body.Foe:
	world._spawn(type)
	var foe: Body.Foe = world.foes[-1]
	foe.pos = Skirmish.spot(at)
	foe.age = 2.0
	return foe


func _box(world: World, sort: StringName) -> Body:
	for c in world.cover:
		if c.sort == sort and c.hp > 0.0:
			return c
	return null


func _baron(resume := 1) -> World:
	var world := _world(_level("arc5-toit").merged({resume = resume}, true))
	var foe := _foe(world, Baron.TYPE, Footing.metres(world.hero.pos) + Vector2(0.0, -10.0))
	Baron.enter(world, foe)
	return world


func _chief(world: World) -> Body.Foe:
	return Baron.find(world)


func _play(world: World, seconds: float, alive := true) -> void:
	for i in int(seconds * 60.0):
		if alive:
			world.hero.hp = world.hero.max_hp
		Baron.update(world, _chief(world), 1.0 / 60.0)
		world.time += 1.0 / 60.0


func _break(world: World, sort: StringName) -> void:
	while _box(world, sort):
		var box := _box(world, sort)
		world._damage_cover(box, box.hp)
		world.cover.erase(box)


func _run() -> void:
	for name: String in ["arc5-relais", "arc5-relais-seul", "arc5-tombe", "arc5-toit"]:
		var read := Blueprint.open("res://niveaux/%s.json" % name)
		_ok(read.errors.is_empty(), "%s se lit : %s" % [name, read.errors])
	_water()
	_duel()
	_jonas()
	_tomb()
	_campaign()
	print("ARC5 %d vérifications, %d échecs" % [_checks, _failures])
	quit(1 if _failures else 0)


func _water() -> void:
	var world := _world(_level("arc5-relais-seul"))
	var tank := _box(world, Water.SORT)
	world._damage_cover(tank, tank.hp)
	_ok(world.puddles.size() == 1, "la citerne crevée laisse une nappe")
	var puddle: Water.Puddle = world.puddles[0]
	_ok(Water.drag(world, Skirmish.spot(puddle.at), Water.HERO_SLOW) == Water.HERO_SLOW, "on y patauge")
	var wet := _foe(world, &"bandit", puddle.at)
	var dry := _foe(world, &"bandit", puddle.at + Vector2(0.0, 9.0))
	var full := dry.hp
	world.hero.pos = Skirmish.spot(puddle.at + Vector2(0.0, -Water.RADIUS - 2.0))
	var mine := world.hero.hp
	Water.shock(world, Skirmish.spot(puddle.at + Vector2(1.0, 0.0)))
	_ok(wet.hp <= 0.0 or wet.hp < wet.max_hp, "les pieds dans l'eau, on est foudroyé")
	_ok(dry.hp == full and world.hero.hp == mine, "au sec, rien")
	_ok(world.puddles.is_empty(), "la nappe est consommée")

	Water.burst(world, Skirmish.spot(Footing.metres(world.hero.pos)))
	world.hero.pos = Skirmish.spot(world.puddles[0].at)
	Water.shock(world, world.hero.pos.copy())
	_ok(world.hero.hp < mine, "Vesper aussi, s'il y reste")
	Water.burst(world, Skirmish.spot(Vector2(0.0, 20.0)))
	Water.update(world, Water.LIFE + .1)
	_ok(world.puddles.is_empty(), "la nappe finit par sécher")

	var fire := Baron.Fire.new()
	fire.at = Vector2(Skirmish._middle(world), 20.0)
	fire.left = 5.0
	world.fires.append(fire)
	Water.burst(world, Skirmish.spot(fire.at))
	_ok(world.fires.is_empty(), "l'eau éteint les feux")


func _duel() -> void:
	var world := _baron()
	var baron := _chief(world)
	var full := baron.hp
	_ok(Baron.shielded(world, baron) and not world._selectable(baron), "l'armure le protège")
	world._damage_foe(baron, 500.0)
	_ok(baron.hp == full, "rien ne passe")

	# La frappe au sol : annoncée, puis un feu.
	for i in 900:
		_play(world, 1.0 / 60.0)
		if not (baron.mind as Baron.Mind).strikes.is_empty():
			break
	_ok(not (baron.mind as Baron.Mind).strikes.is_empty(), "la frappe s'annonce")
	_play(world, Baron.SLAM.lead + .1, false)
	_ok(world.hero.hp < world.hero.max_hp and world.fires.size() == 1, "resté dans le cercle : touché, et le sol brûle")

	_break(world, Baron.CELL)
	_play(world, .1)
	var mind: Baron.Mind = baron.mind
	_ok(mind.phase == 2 and not Baron.shielded(world, baron), "les batteries cassées ouvrent l'armure")
	_ok(Baron.factor(world, baron) == Baron.CLOSED, "poitrine fermée, les balles mordent peu")
	for i in 1200:
		_play(world, 1.0 / 60.0)
		if mind.action == &"pull":
			break
	_ok(mind.action == &"pull" and Baron.factor(world, baron) == Baron.OPEN, "il tire Vesper à lui, poitrine ouverte")
	var gap := Footing.metres(world.hero.pos).distance_to(Footing.metres(baron.pos))
	_play(world, .5)
	_ok(Footing.metres(world.hero.pos).distance_to(Footing.metres(baron.pos)) < gap, "Vesper est traîné")
	_ok(world.dodge(1), "la roulade part")
	_play(world, .05)
	_ok(mind.action == &"rest", "elle rompt le lien")
	world.dodge_left = 0.0
	world.guard_left = 0.0

	world._damage_foe(baron, baron.max_hp * 2.0)
	_play(world, .1)
	_ok(baron.hp > 0.0 and mind.phase == 3, "l'armure tombe au tiers de vie")
	world._damage_foe(baron, baron.max_hp * 2.0)
	_ok(baron.hp == Baron.floor_of(world, baron) and baron.hp > 0.0, "vanne fermée, il ne tombe pas")
	_ok(Baron.valve_live(world), "la vanne peut se tourner")
	var hurt := world.hero.hp
	for i in 900:
		_play(world, 1.0 / 60.0, false)
		if world.hero.hp < hurt:
			break
	_ok(world.hero.hp < hurt, "au contact, il frappe")
	var wheel := _box(world, Baron.VALVE)
	while wheel.hp > 0.0:
		world._damage_cover(wheel, wheel.hp)
	_ok(world.flooded and mind.action == &"dazed" and Baron.factor(world, baron) == Baron.SOAKED, "l'eau revient, il est à découvert")
	world._damage_foe(baron, baron.max_hp)
	_ok(baron.hp <= 0.0, "cette fois il tombe")

	_ok((_chief(_baron(2)).mind as Baron.Mind).phase == 2, "reprise à la phase 2")
	var third := _baron(3)
	_ok((_chief(third).mind as Baron.Mind).phase == 3 and _box(third, Baron.CELL) == null, "reprise à la phase 3")
	_ok(_box(_baron(), Baron.VALVE) != null and not Baron.valve_live(_baron()), "la vanne ne sert qu'en phase 3")


func _jonas() -> void:
	var world := _world(_level("arc5-relais"))
	var foe := _foe(world, &"bandit", Vector2(Skirmish._middle(world), 18.0))
	for i in int((Ally.FIRST + Ally.LEAD + .5) * 60.0):
		Ally.update(world, 1.0 / 60.0)
	_ok(foe.hp <= 0.0, "Jonas marque puis abat")
	_ok(not _level("arc5-relais-seul").get("ally", false), "seul, pas de Jonas")
	_ok(_level("arc5-relais-seul").waves.size() == _level("arc5-relais").waves.size() + 1, "seul, une vague de plus")


func _tomb() -> void:
	var world := _world(_level("arc5-tombe"))
	var grave := Tomb.grave(world)
	_ok(grave != null, "la tombe est là")
	var at := Footing.metres(grave.pos)
	world._damage_cover(grave, 999.0)
	_ok(grave.hp == grave.max_hp, "les balles l'épargnent")
	for i in 3:
		var foe := _foe(world, Tomb.TYPE, at + Vector2(0.0, .5))
		_ok(foe.type == Tomb.BODY and foe.raider, "le pilleur a le corps d'un bandit")
		Tomb.update(world, foe, 1.0 / 60.0)
	_ok(Tomb.grave(world) == null and world.civil_lost, "trois contacts : mission perdue")


func _campaign() -> void:
	var end := Scenes.after(Route.LAST, ["Q4"], {"jonas": "seul"})
	_ok(end == [Scenes.BARON, Scenes.AUBE, Scenes.CAMP, Scenes.RETROUVAILLES], "l'épilogue suit le choix et la quête")
	_ok(Scenes.after(Route.LAST, [], {"jonas": "pardonne"}) == [Scenes.BARON, Scenes.AUBE, Scenes.POMPES], "sans la quête, pas de retrouvailles")
	var campaign := Campaign.new()
	campaign.session_only = true
	campaign.done = []
	campaign.hero = Campaign.newcomer()
	var spot := Route.find("F.1")
	campaign.place = "F.1"
	campaign.level = spot.level
	var alone: int = campaign.plan_here().waves.size()
	var told := campaign.story_text("F.1")
	campaign.hero.choices["jonas"] = "pardonne"
	_ok(campaign.plan_here().get("ally", false) and campaign.plan_here().waves.size() == alone - 1, "pardonné : Jonas, une vague de moins")
	_ok(campaign.story_text("F.1") != told, "le récit change")
	_ok(not campaign.decide("jonas", "seul"), "le choix est pris")
	campaign.done = [Route.LAST]
	_ok(campaign.decide("jonas", "seul") and not campaign.plan_here().get("ally", false), "histoire finie, on peut voir l'autre route")

	campaign.place = Route.LAST
	campaign.level = Route.find(Route.LAST).level
	var waves: int = campaign.plan_here().waves.size()
	campaign.checkpoint = 3
	_ok(campaign.plan_here().resume == 3 and campaign.plan_here().waves.size() == 1 and waves > 1, "duel perdu : reprise à la phase atteinte")
	campaign.veteran = true
	_ok(not campaign.plan_here().has("resume"), "en mode aguerri, tout recommence")
	var plain := campaign.epilogue()
	campaign.done = [Route.LAST, "Q4"]
	_ok(campaign.epilogue().length() > plain.length() and Route.EPILOGUE_WIDOW in campaign.epilogue(), "la Veuve a son mot si sa quête est faite")
