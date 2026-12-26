class_name Finisher
extends RefCounted
## Attaque spéciale du prototype tactique : un seul bouton, une jauge commune, un effet selon
## l'arme en main. Tous les réglages sont ici. Distances en mètres, durées en secondes.

const NAMES := {&"revolver": "VERDICT", &"shotgun": "SOUFFLE", &"carbine": "LUNETTE", &"dual": "RAFALE"}
const MADE := [&"revolver", &"shotgun"]      # carabine et jumeaux viendront ensuite
## Remplissage : `time` secondes sans rien faire ; puis des parts de jauge. kill : ennemi abattu.
## suited : en plus, avec la bonne arme. decor : par un baril. late : balle évitée par une roulade.
const GAUGE := {time = 60.0, kill = .04, suited = .08, decor = .14, late = .10}
## Verdict : ralenti de `time`, jusqu'à `marks` cibles, puis un tir toutes les `gap` secondes.
const VERDICT := {time = 2.8, marks = 3, gap = .20, draw = .22, power = 8.0}
## Souffle : l'arme se charge `load` secondes, puis l'onde blesse, repousse de `push`, brise les
## abris à moins de `cover`, efface les balles à moins de `reach` et sonne les ennemis.
const BREATH := {load = .75, reach = 6.0, push = 3.0, cover = 4.0, power = 3.0, stun = 1.2, rest = .3}
const TOUGH := [&"boss", &"marshal"]
const TOUGH_SHARE := .15     # part de leur vie qu'un coup spécial peut ôter, sans jamais les achever

var gauge := 0.0
var kind := &""              # attaque en cours : &"verdict" ou &"breath"
var left := 0.0
var decor := false           # une explosion est en cours de calcul
var graze := false           # la roulade en cours peut encore rapporter
var queue: Array[int] = []
var kept := -1


func busy() -> bool:
	return kind != &""


## Avancement du chargement du fusil à pompe, de 0 à 1.
func loading() -> float:
	return clampf(1.0 - (left - BREATH.rest) / BREATH.load, 0.0, 1.0) if kind == &"breath" else 0.0


func gain(part: float) -> void:
	if not busy():
		gauge = minf(1.0, gauge + part)


## L'arme que cet ennemi demande, là où il est.
static func suited(world: World, foe: Body.Foe, weapon: StringName) -> bool:
	var gap := Footing.metres(foe.pos).distance_to(Footing.metres(world.hero.pos))
	if Skirmish.behind(world, foe):
		return weapon == &"revolver"
	if gap < 6.5:
		return weapon == &"shotgun"
	if foe.type == &"robot" or gap > 13.0:
		return weapon == &"carbine"
	return weapon == &"shotgun" if foe.type == &"enforcer" else weapon == &"dual"


func killed(world: World, foe: Body.Foe) -> void:
	gain(GAUGE.kill + (GAUGE.decor if decor else GAUGE.suited if suited(world, foe, world.weapon) else 0.0))


func start(world: World) -> bool:
	if world.phase != &"playing" or gauge < 1.0 or busy() or world.duel_left > 0.0 or world.dodge_left > 0.0 or world.swap_left > 0.0 or world.weapon not in MADE:
		return false
	if world.weapon == &"revolver":
		if not world.foes.any(world._selectable):
			return false
		world.duel_duration = VERDICT.time
		world.duel_left = VERDICT.time
		world.marked.clear()
		world._early.append({type = &"duel_start"})
	else:
		kind = &"breath"
		left = BREATH.load + BREATH.rest
		world._early.append({type = &"breath_load"})
	gauge = 0.0
	return true


## Une cible vient d'être désignée : à la dernière possible, le ralenti s'arrête.
func chosen(world: World) -> void:
	var most := mini(VERDICT.marks, world.foes.filter(world._selectable).size())
	if world.marked.size() >= most:
		world.duel_left = minf(world.duel_left, .1)


## Fin du ralenti. Sans cible désignée, Vesper choisit la sienne puis les plus proches.
func fan(world: World) -> void:
	queue.assign(world.marked)
	world.marked.clear()
	if queue.is_empty():
		var me := Footing.metres(world.hero.pos)
		var near := world.foes.filter(world._selectable)
		near.sort_custom(func(a: Body.Foe, b: Body.Foe) -> bool:
			return a.id == world.target_id or b.id != world.target_id and Footing.metres(a.pos).distance_to(me) < Footing.metres(b.pos).distance_to(me))
		for foe: Body.Foe in near.slice(0, VERDICT.marks):
			queue.append(foe.id)
	kept = world.target_id
	kind = &"verdict"
	left = VERDICT.draw
	_next(world)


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
	var before := left
	left -= dt
	if kind == &"breath":
		if before > BREATH.rest and left <= BREATH.rest:
			_breathe(world)
		if left <= 0.0:
			kind = &""
		return
	if left > 0.0:
		return
	_next(world)
	if queue:
		var foe := _find(world, queue.pop_front())
		world.hero.goal = world.hero_goal()
		world.hero.fired_at = world.time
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
		damage = minf(damage, minf(foe.max_hp * TOUGH_SHARE, foe.hp - 1.0))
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
	for foe in world.foes.duplicate():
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
