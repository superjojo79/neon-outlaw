class_name Finisher
extends RefCounted
## Attaque spéciale du prototype tactique : un seul bouton, une jauge commune, un effet selon
## l'arme en main. Tous les réglages sont ici. Distances en mètres, durées en secondes.

const NAMES := {&"revolver": "VERDICT", &"shotgun": "SOUFFLE", &"carbine": "LUNETTE", &"dual": "RAFALE"}
const MADE := [&"revolver", &"shotgun", &"carbine", &"dual"]
## Terrain d'essai seulement : la jauge se remplit `QUICK` fois plus vite, pour essayer les spéciaux.
static var quick := false
const QUICK := 6.0
## Remplissage : `time` secondes sans rien faire ; puis des parts de jauge. kill : ennemi abattu.
## suited : en plus, avec la bonne arme. decor : par un baril. late : balle évitée par une roulade.
const GAUGE := {time = 60.0, kill = .04, suited = .08, decor = .14, late = .10}
## Un abri arrête le Verdict : une cible masquée se refuse, et la jauge reste pleine si rien ne part.
## Verdict : ralenti de `time`, jusqu'à `marks` cibles, puis un tir toutes les `gap` secondes.
const VERDICT := {time = 2.8, marks = 3, gap = .20, draw = .22, power = 8.0}
## Souffle : l'arme se charge `load` secondes, puis l'onde blesse, repousse de `push`, brise les
## abris à moins de `cover`, efface les balles à moins de `reach` et sonne les ennemis.
const BREATH := {load = .75, reach = 6.0, push = 3.0, cover = 4.0, power = 3.0, stun = 1.2, rest = .3}
## Lunette : ralenti de `time`, image grossie `zoom` fois. La croix part du buste et reste dans la colonne
## de l'ennemi : il reste à monter jusqu'à la tête. Le doigt déplace la visée de `gain` fois son trajet,
## toujours pareil. Le lever tire seulement si la croix couvre un ennemi ; toucher passe au suivant ; la fin
## du temps tire. La balle perce le bois, l'acier l'arrête. Tête : mortel ; corps : `body` de la vie.
## `head` : rayon de la tête, `nape` : sa hauteur, en part du corps. Doigt immobile depuis `rest` secondes :
## la croix se centre sur l'ennemi (`align`, par seconde) et, à moins de `lock` rayons de la tête, s'y pose.
const SCOPE := {time = 7.0, slow = .10, zoom = 2.8, gain = .25, align = 8.0, lock = 1.5, rest = .12, draw = 5.0,
	body = .6, head = .24, nape = .90, half = .34}
## Après le coup, la vue reste sur la cible `time` secondes, au ralenti `slow`, pour en lire le résultat. Toucher l'écran y met fin.
const ECHO := {time = 1.1, slow = .45}
const TOUCHES := {&"douce": .6, &"normale": 1.0, &"vive": 1.7}   # au choix dans la pause
static var touch := &"normale"
## Rafale : pendant `time`, une paire de balles toutes les `gap` secondes, sans vider les chargeurs.
## Deux ennemis à la fois ; un seul s'il est désigné ou s'il n'en reste qu'un à portée de vue.
const VOLLEY := {time = 2.4, gap = .13, power = .8}
const TOUGH := [&"boss", &"marshal", &"cavalier", &"vane", &"sloane", &"baron"]
const TOUGH_SHARE := .15     # part de leur vie qu'un coup spécial peut ôter, sans jamais les achever

var gauge := 0.0
var kind := &""              # attaque en cours : &"verdict" ou &"breath"
var left := 0.0
var _beat := 0.0
var charge := 1.0            # Cœur débridé
var decor := false           # une explosion est en cours de calcul
var graze := false           # la roulade en cours peut encore rapporter
var queue: Array[int] = []
var kept := -1
var sight := Vector2.ZERO    # lunette : point visé, à l'écran
var echo := {}                # résultat du dernier coup de lunette : word, sort (&"head", &"body", &"steel", &"miss")
var release := false         # le doigt vient de se lever
var _held_foe := -1          # lunette : ennemi suivi, et sa tête à l'écran
var _held_at := Vector2.ZERO
var _idle := 0.0            # lunette : temps depuis le dernier geste
var second := Vector2.INF    # rafale : but de la main gauche
var chosen_one := -1         # rafale : ennemi désigné avant ou pendant


func busy() -> bool:
	return kind != &""


## Avancement du chargement du fusil à pompe, de 0 à 1.
func loading() -> float:
	return clampf(1.0 - (left - BREATH.rest) / BREATH.load, 0.0, 1.0) if kind == &"breath" else 0.0


func gain(part: float) -> void:
	if not busy():
		gauge = minf(1.0, gauge + part * charge * (QUICK if quick else 1.0))


## L'arme que cet ennemi demande, là où il est.
static func needed(world: World, foe: Body.Foe) -> StringName:
	var gap := Footing.metres(foe.pos).distance_to(Footing.metres(world.hero.pos))
	if Skirmish.behind(world, foe):
		return &"revolver"
	if gap < 11.0 and world.screen(foe).any(func(c: Variant) -> bool: return c is Object and c.get(&"sort") in [&"crate", &"barrier"]):
		return &"shotgun"      # il déloge
	match foe.type:
		&"gatling": return &"carbine" if Gatling.bare(foe) or gap > 14.0 else &"dual" if gap > 6.0 else &"shotgun"
		&"enforcer": return &"shotgun" if gap < 9.0 else &"carbine"
		&"sniper": return &"carbine" if gap > 9.0 else &"dual"
		&"robot": return &"carbine" if gap > 9.0 else &"shotgun"
	return &"dual" if gap < 13.0 else &"carbine"


static func suited(world: World, foe: Body.Foe, weapon: StringName) -> bool:
	return needed(world, foe) == weapon


## L'arme en main perd ici l'essentiel de sa force : trop loin, trop près ou mal placée.
static func poor(world: World, foe: Body.Foe, weapon: StringName) -> bool:
	var gap := Footing.metres(foe.pos).distance_to(Footing.metres(world.hero.pos))
	match weapon:
		&"shotgun": return gap > 9.0
		&"dual": return gap > 14.0
		&"carbine": return gap < 9.0
	return false


func killed(world: World, foe: Body.Foe) -> void:
	gain(GAUGE.kill + (GAUGE.decor if decor else GAUGE.suited if suited(world, foe, world.weapon) else 0.0))


func start(world: World) -> bool:
	if world.phase != &"playing" or gauge < 1.0 or busy() or world.duel_left > 0.0 or world.dodge_left > 0.0 or world.swap_left > 0.0 or world.weapon not in MADE or Sloane.locked(world) == Sloane.SPECIAL:
		return false
	if world.weapon == &"revolver":
		if not world.foes.any(world._selectable):
			return false
		if _bare(world).is_empty():
			world._early.append({type = &"verdict_denied"})
			return false
		world.duel_duration = VERDICT.time
		world.duel_left = VERDICT.time
		world.marked.clear()
		world._early.append({type = &"duel_start"})
	elif world.weapon == &"carbine":
		if not world.foes.any(world._selectable):
			return false
		var foe := world.aimed_foe()
		if not foe or foe.type == &"barrel":
			foe = _near(world)[0]
		_aim(world, foe)
		release = false
		kind = &"scope"
		world.duel_duration = SCOPE.time
		world.duel_left = SCOPE.time
		world._early.append({type = &"duel_start"})
	elif world.weapon == &"dual":
		if not world.foes.any(world._selectable):
			return false
		kind = &"volley"
		left = VOLLEY.time
		_beat = 0.0
		chosen_one = world.target_id
		kept = world.target_id
	else:
		kind = &"breath"
		left = BREATH.load + BREATH.rest
		world._early.append({type = &"breath_load"})
	gauge = world.hero_keep
	return true


## Une cible vient d'être désignée : à la dernière possible, le ralenti s'arrête.
func chosen(world: World) -> void:
	var most := mini(VERDICT.marks, _bare(world).size())
	if world.marked.size() >= most:
		world.duel_left = minf(world.duel_left, .1)


## Fin du ralenti. Sans cible désignée, Vesper choisit la sienne puis les plus proches.
func fan(world: World) -> void:
	if kind == &"scope":
		_snipe(world)
		return
	queue.assign(world.marked)
	world.marked.clear()
	if queue.is_empty():
		for foe: Body.Foe in _bare(world).slice(0, VERDICT.marks):
			queue.append(foe.id)
	if queue.is_empty():
		# Tous se sont mis à l'abri pendant le ralenti : rien ne part, rien n'est perdu.
		gauge = 1.0
		world.events.append({type = &"verdict_denied"})
		world.events.append({type = &"duel_end", bonus = 0})
		return
	kept = world.target_id
	kind = &"verdict"
	left = VERDICT.draw
	_next(world)


## Ennemis présents, la cible choisie d'abord, puis du plus proche au plus lointain.
static func _near(world: World) -> Array[Body.Foe]:
	var me := Footing.metres(world.hero.pos)
	var near := world.foes.filter(world._selectable)
	near.sort_custom(func(a: Body.Foe, b: Body.Foe) -> bool:
		if (a.id == world.target_id) != (b.id == world.target_id):
			return a.id == world.target_id
		return Footing.metres(a.pos).distance_to(me) < Footing.metres(b.pos).distance_to(me))
	return near


## Ceux qu'aucun abri ne protège du Verdict.
static func _bare(world: World) -> Array[Body.Foe]:
	return _near(world).filter(func(foe: Body.Foe) -> bool: return world.screen(foe).is_empty())


## Le doigt glisse : la visée suit, plus lentement, sans quitter le terrain.
func pull(by: Vector2) -> void:
	_idle = 0.0
	sight += by * SCOPE.gain * TOUCHES[touch]
	sight = Vector2(clampf(sight.x, 5.0, 395.0), clampf(sight.y, Yard.BACK - 80.0, 700.0))


## Toucher sans glisser : la croix passe au buste de l'ennemi suivant, de gauche à droite.
func turn(world: World) -> void:
	var row := world.foes.filter(world._selectable)
	if row.size() < 2:
		return
	row.sort_custom(func(a: Body.Foe, b: Body.Foe) -> bool: return Yard.project(a.pos).x < Yard.project(b.pos).x)
	var now := _find(world, _held_foe)
	_aim(world, row[(row.find(now) + 1) % row.size()] if now else row[0])


## Il part du buste : aller chercher la tête reste l'affaire du joueur.
func _aim(world: World, foe: Body.Foe) -> void:
	var feet := Yard.project(foe.pos).to_vector()
	sight = feet - Vector2(0.0, Yard.height(feet.y, world._chest(foe)))
	_held_foe = foe.id
	_held_at = Vector2(head(foe).x, head(foe).y)
	_idle = 0.0


## Tête d'un ennemi à l'écran : centre et rayon.
static func head(foe: Body.Foe) -> Vector3:
	var feet := Yard.project(foe.pos).to_vector()
	var tall: float = Yard.height(feet.y, Yard.TALL[foe.type]) * (1.0 - .26 * foe.crouch)
	return Vector3(feet.x, feet.y - tall * SCOPE.nape, Yard.height(feet.y, SCOPE.head))


## L'ennemi que la croix couvre suit ses déplacements. Doigt posé sans bouger, elle se centre sur lui,
## puis se pose sur la tête si le geste l'en a assez approchée : monter reste à faire.
func _steady(world: World) -> void:
	_idle += World.STEP
	var foe: Body.Foe = seen(world)[0]
	if not foe:
		foe = _find(world, _held_foe)
		if not foe or sight.distance_to(Vector2(head(foe).x, head(foe).y)) > head(foe).z * SCOPE.lock:
			_held_foe = -1
			return
	var skull := head(foe)
	var at := Vector2(skull.x, skull.y)
	if foe.id == _held_foe:
		sight += at - _held_at
	_held_foe = foe.id
	_held_at = at
	if _idle < SCOPE.rest:
		return
	if sight.distance_to(at) <= skull.z * SCOPE.lock:
		sight = sight.move_toward(at, sight.distance_to(at) * float(SCOPE.draw) * World.STEP)
	else:
		sight.x = move_toward(sight.x, at.x, absf(sight.x - at.x) * float(SCOPE.align) * World.STEP)


## Ce que la balle toucherait : [ennemi ou null, à la tête, arrêtée par l'acier].
func seen(world: World) -> Array:
	var tip := world.hero_tip(sight)
	var from := Yard.project(world.hero.pos).y
	var walls := world.cover.filter(func(c: Body) -> bool: return c.sort == &"steel")
	var near := _near(world)
	near.sort_custom(func(a: Body.Foe, b: Body.Foe) -> bool: return a.pos.y > b.pos.y)
	for foe: Body.Foe in near:
		var feet := Yard.project(foe.pos).to_vector()
		var skull := head(foe)
		var top := sight.distance_to(Vector2(skull.x, skull.y)) <= skull.z
		if not top and (absf(sight.x - feet.x) > Yard.height(feet.y, SCOPE.half) or sight.y > feet.y or sight.y < skull.y):
			continue
		if world._blocked(&"bullet", tip, from, Vec.new(sight.x, sight.y), feet.y, walls):
			return [null, false, true]
		return [foe, top, false]
	return [null, false, false]


func _snipe(world: World) -> void:
	var got := seen(world)
	var foe: Body.Foe = got[0]
	world.hero.goal = sight
	world.hero.fired_at = world.time
	world.duel_left = 0.0
	world.events.append({type = &"scope_shot", at = sight, foe = foe, head = got[1], steel = got[2]})
	kind = &"echo"
	left = ECHO.time * ECHO.slow
	echo = {sort = &"steel", word = "ARRÊTÉ PAR L'ACIER"} if got[2] else {sort = &"miss", word = "MANQUÉ" + _astray(world)}
	if foe:
		foe.impact_at = world.time
		_hurt(world, foe, foe.max_hp if got[1] else foe.max_hp * SCOPE.body)
		echo = {sort = &"head" if got[1] else &"body", word = ("EN PLEINE TÊTE" if got[1] else "TOUCHÉ AU CORPS") + (", À TERRE" if foe.hp <= 0.0 else "")}
	world.events.append({type = &"duel_end", bonus = 0})


## De quel côté le coup est passé de l'ennemi le plus proche de la croix.
func _astray(world: World) -> String:
	var best := ""
	var least := INF
	for foe: Body.Foe in _near(world):
		var feet := Yard.project(foe.pos).to_vector()
		var skull := head(foe)
		var half := Yard.height(feet.y, SCOPE.half)
		var side := maxf(0.0, absf(sight.x - feet.x) - half)
		var high := maxf(0.0, skull.y - skull.z - sight.y)
		var low := maxf(0.0, sight.y - feet.y)
		var gap := side + high + low
		if gap < least:
			least = gap
			best = " : TROP HAUT" if high > side else " : TROP BAS" if low > side else " : TROP À GAUCHE" if sight.x < feet.x else " : TROP À DROITE"
	return best


## Buts des deux mains. La gauche prend l'ennemi le plus à gauche : les bras ne se croisent pas.
func _pair(world: World) -> Array[Body.Foe]:
	var open: Array[Body.Foe] = _near(world).filter(func(foe: Body.Foe) -> bool: return not Skirmish.behind(world, foe) and not world._masked(foe))
	var one := _find(world, chosen_one)
	if one and one in open:
		return [one, one]
	if open.is_empty():
		return []
	if open.size() == 1:
		return [open[0], open[0]]
	var two: Array[Body.Foe] = [open[0], open[1]]
	two.sort_custom(func(a: Body.Foe, b: Body.Foe) -> bool: return Yard.project(a.pos).x < Yard.project(b.pos).x)
	return two


func _volley(world: World, dt: float) -> void:
	_beat -= dt
	var pair := _pair(world)
	second = Vector2.INF
	if pair:
		world._decoy = null
		world.target_id = pair[1].id
		var spot := Yard.project(pair[0].pos).to_vector()
		second = spot - Vector2(0.0, Yard.height(spot.y, world._chest(pair[0])))
		if _beat <= 0.0:
			_beat += VOLLEY.gap
			world.burst_pair(pair, VOLLEY.power)
	if left <= 0.0:
		kind = &""
		second = Vector2.INF
		world.target_id = kept if _find(world, kept) else -1
		world._eager = world.target_id < 0 and Skirmish.on_fall == &"next"


func _find(world: World, id: int) -> Body.Foe:
	for foe in world.foes:
		if foe.id == id and world._selectable(foe):
			return foe
	return null


## Il vise le suivant avant de tirer : son bras y est quand le coup part.
func _next(world: World) -> void:
	while queue and not _find(world, queue[0]):
		queue.pop_front()
	if queue:
		world._decoy = null
		world.target_id = queue[0]


func update(world: World, dt: float) -> void:
	if not busy():
		if world.duel_left <= 0.0:
			gain(dt / GAUGE.time)
		return
	if kind == &"scope":
		_steady(world)
		if release:
			# Dans le vide ou sur l'acier, lever le doigt ne gâche pas le coup : on le repose.
			release = false
			if seen(world)[0]:
				_snipe(world)
		return
	var before := left
	left -= dt
	if kind == &"echo":
		if left <= 0.0:
			kind = &""
		return
	if kind == &"breath":
		if before > BREATH.rest and left <= BREATH.rest:
			_breathe(world)
		if left <= 0.0:
			kind = &""
		return
	if kind == &"volley":
		_volley(world, dt)
		return
	if left > 0.0:
		return
	_next(world)
	if queue:
		var foe := _find(world, queue.pop_front())
		world.hero.goal = world.hero_goal()
		world.hero.fired_at = world.time
		var stop := world.screen(foe)
		if stop:
			# La cible s'est abritée depuis : la balle abîme l'abri comme une balle ordinaire.
			world._impact(stop[2], stop[1], stop[0], stop[3])
			world.events.append({type = &"verdict_stopped", at = world.events[-1].point})
			world._damage_cover(stop[0], world.shot_damage() * Skirmish.WALL.get(world.weapon, 1.0))
		else:
			foe.impact_at = world.time
			var damage: float = maxf(120.0, VERDICT.power * world.shot_damage())
			world.events.append({type = &"critical", foe = foe, damage = damage})
			_hurt(world, foe, damage)
		left = VERDICT.gap
		_next(world)
		return
	kind = &""
	world.target_id = kept if _find(world, kept) else -1
	world._eager = world.target_id < 0 and Skirmish.on_fall == &"next"
	world.events.append({type = &"duel_end", bonus = 0})


static func _hurt(world: World, foe: Body.Foe, damage: float) -> void:
	if foe.type in TOUGH:
		# La garde de Cole s'applique après : le plafond en tient compte.
		var guard := Cole.factor(foe) if world.tactic else 1.0
		damage = minf(damage, minf(foe.max_hp * TOUGH_SHARE, foe.hp - 1.0) / guard)
	world._damage_foe(foe, damage)


static func _breathe(world: World) -> void:
	var from := Footing.metres(world.hero.pos)
	world.hero.fired_at = world.time
	world.hero.goal = world.hero_goal()
	world.events.append({type = &"showdown", weapon = &"shotgun", pos = world.hero.pos.copy(), reach = BREATH.reach})
	world.foe_shots.assign(world.foe_shots.filter(func(shot: Body.Shot) -> bool: return Footing.metres(shot.pos).distance_to(from) > BREATH.reach))
	for crate in world.cover:
		if crate.hp > 0.0 and Footing.metres(crate.pos).distance_to(from) <= BREATH.cover:
			world._damage_cover(crate, crate.hp)
	for foe: Body.Foe in world.foes.duplicate():
		var gap: Vector2 = Footing.metres(foe.pos) - from
		if foe.hp <= 0.0 or foe.pos.y < 0.0 or gap.length() > BREATH.reach:
			continue
		_hurt(world, foe, world._round(world.shot_damage() / World.WEAPONS[world.weapon].damage * BREATH.power))
		if foe.hp <= 0.0 or foe.type in TOUGH:
			continue
		var to: Vector2 = Footing.metres(foe.pos) + gap.normalized() * float(BREATH.push)
		foe.pos = Vec.new(clampf(to.x / Footing.X, foe.radius, world.config.width - foe.radius), clampf(to.y / Footing.Y, foe.radius, world.config.height))
		foe.telegraph = 0.0
		if foe.mind:
			foe.mind.state = &"rest"
			foe.mind.left = BREATH.stun
			foe.fire_in = INF
