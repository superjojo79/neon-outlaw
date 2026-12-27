extends SceneTree
## Aucun ennemi restant n'est introuvable ni intouchable : dans chaque niveau tactique, Vesper ne bouge plus,
## caché derrière chaque abri tour à tour, face à un seul ennemi de chaque sorte posé à l'abri. Vesper doit
## pouvoir le toucher dans les `LIMIT` secondes.

const LIMIT := 20.0
const TYPES := [&"bandit", &"masked", &"robot", &"enforcer", &"sniper", &"marshal"]


func _initialize() -> void:
	var cases := 0
	var late := 0
	var worst := 0.0
	for spot in Route.PLACES:
		var plan := Campaign.plan_of(spot.id) if Route.is_ready(spot.id) else {}
		if not plan.get("tactic", false):
			continue
		var covers: int = World.new(plan, 1).cover.size()
		for behind in covers:
			for type: StringName in TYPES:
				var world := World.new(plan, 7 + behind)
				world.fitted = true
				world.equip(&"revolver")
				var crate: Body = world.cover[behind]
				var at := Footing.metres(crate.pos)
				var home := Skirmish.spot(at + Vector2(0.0, 1.0))
				# Un seul ennemi, le plus loin possible, derrière le premier abri du fond.
				world.to_spawn = 1
				world._spawn_timer = -INF
				world._spawn(type)
				var foe: Body.Foe = world.foes[-1]
				foe.mind = Skirmish.Mind.new()
				foe.fire_in = INF
				var back: Body = world.cover[0]
				for c in world.cover:
					if c.pos.y < back.pos.y:
						back = c
				foe.pos = Skirmish.spot(Footing.metres(back.pos) - Vector2(0.0, 1.0))
				var found := false
				var time := 0.0
				while time < LIMIT and not found:
					world.hero.pos = home.copy()
					world.hero.hp = world.hero.max_hp
					world.select_target(foe.id)      # le joueur le touche : Vesper se découvre pour tirer
					world.step()
					time += World.STEP
					found = foe.hp <= 0.0 or not world._masked(foe)
				cases += 1
				worst = maxf(worst, time)
				if not found:
					late += 1
					print("ÉCHEC %s abri %d %s : %s en %s" % [spot.id, behind, type, foe.mind.state, Footing.metres(foe.pos)])
	# Passé dans le dos sans jamais pouvoir tirer : il revient devant, au lieu d'errer au fond hors de l'écran.
	var lost := World.new(Campaign.plan_of("2.3"), 12)
	lost.fitted = true
	lost.equip(&"revolver")
	lost.to_spawn = 1
	lost._spawn_timer = -INF
	lost._spawn(&"bandit")
	var stray: Body.Foe = lost.foes[-1]
	stray.mind = Skirmish.Mind.new()
	stray.mind.rear = true
	stray.fire_in = INF
	var middle: float = lost.config.width / 2.0 * Footing.X
	var stand := Skirmish.spot(Vector2(middle, 12.0))
	stray.pos = Skirmish.spot(Vector2(middle + 1.4, 25.8))
	var waited := 0.0
	while waited < LIMIT and Footing.metres(stray.pos).y > 12.0:
		lost.hero.pos = stand.copy()
		lost.hero.hp = lost.hero.max_hp
		lost.next_aim = INF      # aucun tour de tir ne lui vient
		lost.step()
		waited += World.STEP
	cases += 1
	if Footing.metres(stray.pos).y > 12.0:
		late += 1
		print("ÉCHEC ennemi resté dans le dos : %s en %s" % [stray.mind.state, Footing.metres(stray.pos)])
	else:
		print("ennemi passé dans le dos : revenu devant en %.1f s" % waited)
	print("DÉBUSQUER %d cas, pire attente %.1f s, %d échecs" % [cases, worst, late])
	quit(1 if late or cases == 0 else 0)
