class_name World
extends RefCounted
## Règles du combat, d'après src/core/world.ts. Aucun nœud, aucun affichage.
## Avancer uniquement par step(), toujours de STEP.

const STEP := 1.0 / 60.0
const EPSILON := 1e-9
## Temps mort après un changement d'arme, en secondes.
const SWAP := .35
const PUMP_OPEN := .52
const PUMP_CLOSED := .95
const AUTO_ARC := .45
const CHOSEN_ARC := 2.0
const MAX_FOREGROUND := 72.0
const SPECIAL_COOLDOWN := 9.0
const SPECIAL_RADIUS := 270.0
const DUEL_DURATION := 3.0
const DUEL_COOLDOWN := 15.0
const DUEL_TIME_SCALE := .2
const MARK_REACH := 34.0
## Visée libre au stick, tolérance de cap et avantage de la cible en cours.
const FREE_ARC := 1.35
const STICK_CONE := .35
const STICK_HOLD := .06
const WEAPONS := {
	&"revolver": {damage = 1.0, rate = 1.0, pellets = 1, speed = 700.0, ttl = 1.5, spread = .08},
	&"dual": {damage = .78, rate = 1.08, pellets = 2, speed = 700.0, ttl = 1.4, spread = 0.0},
	&"shotgun": {damage = .62, rate = .68, pellets = 5, speed = 630.0, ttl = .52, spread = .16},
	&"carbine": {damage = 1.48, rate = .78, pellets = 1, speed = 965.0, ttl = 1.25, spread = 0.0},
}
const FOES := {
	&"bandit": {radius = 16.0, hp = 1.0, speed = 1.0, score = 100, xp = 50, credits = 10, interval = 2.8},
	&"robot": {radius = 19.0, hp = 1.35, speed = .75, score = 150, xp = 65, credits = 14, interval = 3.2},
	&"drone": {radius = 13.0, hp = .65, speed = 1.35, score = 130, xp = 55, credits = 12, interval = 2.2},
	&"enforcer": {radius = 24.0, hp = 1.7, speed = .6, score = 220, xp = 85, credits = 18, interval = 2.6},
	&"sniper": {radius = 15.0, hp = .92, speed = .68, score = 180, xp = 75, credits = 16, interval = 3.8},
	&"charger": {radius = 19.0, hp = 1.15, speed = .88, score = 190, xp = 72, credits = 16, interval = 0.0},
	&"explosive": {radius = 15.0, hp = .72, speed = 1.22, score = 170, xp = 68, credits = 15, interval = 0.0},
	&"rider": {radius = 20.0, hp = 1.25, speed = .89, score = 210, xp = 82, credits = 17, interval = 3.2},
	&"marshal": {radius = 30.0, hp = 3.65, speed = .55, score = 520, xp = 220, credits = 62, interval = 2.15},
	&"cavalier": {radius = 34.0, hp = 3.65, speed = .5, score = 1400, xp = 600, credits = 180, interval = 2.0},
	&"vane": {radius = 20.0, hp = 3.65, speed = 1.0, score = 1400, xp = 600, credits = 180, interval = 2.0},
	&"masked": {radius = 16.0, hp = 1.0, speed = 1.0, score = 120, xp = 55, credits = 12, interval = 2.8},
	&"veuve": {radius = 18.0, hp = 3.65, speed = 1.0, score = 1600, xp = 700, credits = 200, interval = 2.0},
	&"sloane": {radius = 18.0, hp = 3.65, speed = 1.0, score = 2000, xp = 900, credits = 250, interval = 2.0},
	&"baron": {radius = 24.0, hp = 3.65, speed = 1.0, score = 5000, xp = 1500, credits = 400, interval = 2.0},
	&"gatling": {radius = 26.0, hp = 2.4, speed = .5, score = 300, xp = 110, credits = 26, interval = 0.0},
	&"boss": {radius = 40.0, hp = 8.0, speed = .5, score = 1000, xp = 500, credits = 150, interval = 2.0},
}

var config: Dictionary
var road: Perspective
## Tirs et contacts dans la géométrie dessinée, voir Yard. Faux : ceux du jeu
## d'origine, pour la comparaison avec le moteur TypeScript.
var fitted := false:
	set(value):
		fitted = value
		for crate in cover:
			if value and not crate.base:
				crate.base = Footing.CRATE
var hero: Body
var hero_damage := 12.0
var hero_rate := 4.0
var hero_speed := 260.0
var hero_volley := 1
var hero_armor := 0.0
var hero_power := {}             # part de dégâts en plus, par arme : ajouts et trophées
var hero_recovery := 0.0        # secondes retirées au délai de protection de la roulade
var hero_bounce := false         # Lunette de la Veuve : les ricochets frappent encore plus fort
var hero_keep := 0.0             # Bras de Sloane : part de jauge gardée après un spécial
var hero_reload := 1.0           # Détente réflexe : facteur de durée de recharge
var relay := -1                  # paroi de verre par laquelle passent les tirs, voir Ricochet
var dark_left := 0.0             # secteur sans courant, voir Power
var dark_mark := Vector2.ZERO    # dernière place où les ennemis ont vu Vesper, en mètres
var heat := 0.0                  # chaleur des armes, dans la mine, voir Heat
var heat_call := 0.0
var far_wave := 0                # tirs de loin de la Veuve : vague suivie, attente, abri visé
var far_wait := INF
var far_mark := -1
var far_left := 0.0
var civil_hits := 0              # civils touchés ; à `CIVIL.hits` sur le même, la mission échoue
var civil_lost := false
var weapon := &"revolver"
## Armes emportées, dans l'ordre où le bouton les parcourt.
var carried: Array[StringName] = []
var swap_left := 0.0
var foes: Array[Body.Foe] = []
var shots: Array[Body.Shot] = []
var foe_shots: Array[Body.Shot] = []
var cover: Array[Body] = []
var loot: Array[Body.Loot] = []
## Événements du dernier pas, pour l'affichage.
var events: Array[Dictionary] = []

var time := 0.0
var phase := &"playing"
var score := 0
var combo := 0
var max_combo := 0
var combo_timer := 0.0
var kills := 0
var xp := 0
var credits := 0
var to_spawn: int
var wave := 1
var wave_count: int
var target_id := -1
var special_cooldown := 0.0
var duel_left := 0.0
var duel_cooldown := 0.0
var duel_duration := DUEL_DURATION
var duel_cooldown_max := DUEL_COOLDOWN
var marked: Array[int] = []
var shield := 0.0
var max_shield := 0.0

var _rng: Rng
var _next_id := 1
var _spawn_timer := 0.0
var _volley: Array = []
var _hero_feet: Vec      # pieds de Vesper au pas précédent, à l'écran
var _fire_timer := 0.0
var _stowed := {}        # arme rangée : sa recharge et la date
var _dt := STEP          # durée du pas en cours, ralentie pendant le Duel
var _gunslinger := 0
var _cyber := 0
var _deadeye := 0
var _regen_at := 0.0
var _shots_fired := 0
var pump_start := -INF
var pump_span := 0.0
var _pump_step := 0
var _duel_extension := 0.0
var _duel_kills := 0
var _duel_hits := {}
## Rafale des pistolets jumeaux : ennemis à abattre et temps restant.
var chased: Array[int] = []
var rush_left := 0.0
## Percée de la carabine : temps restant où ses balles traversent les couverts.
var pierce_left := 0.0
## Prototype du combat tactique, voir skirmish.gd : faux partout ailleurs.
var tactic := false
var ammo: Skirmish.Ammo
var next_aim := 0.0            # aucun ennemi ne commence à viser avant
var next_close := 0.0          # ni arrivée proche
var arrivals: Array[Dictionary] = []   # entrées signalées, voir Skirmish.announce
var gas := Gas.State.new()             # grenades à gaz
var puddles: Array[Water.Puddle] = []  # arc 5 : nappes d'eau
var fires: Array[Baron.Fire] = []      # feux laissés par le Baron
var flooded := false                   # la vanne du toit est rouverte
var ally := Ally.State.new()           # Jonas, au relais
var hero_charge := 1.0                 # Cœur débridé : la jauge monte plus vite
var lifeline := false                  # Médaillon de June : un coup mortel laisse 1 PV
var _covers: Array[Body] = []  # couverts dans l'ordre du niveau, debout ou non
var _decoy: Body.Foe           # le baril choisi pour cible
var _eager := false            # la cible est tombée : il prendra la suivante
var _fuses: Array[Array] = []  # barils prêts à sauter : [place, date]
## Esquive : &"roll" ou &"slide" pendant `dodge_left`.
var dodge_kind := &""
var dodge_left := 0.0
var dodge_time := 1.0
var dodge_way := 1
var guard_left := 0.0          # protection de la roulade en cours
var veteran := false           # mode « Aguerri » : voir Skirmish.VETERAN
var grit := false              # « Aguerri » des arcs 2 à 5, voir Grit ; les quatre suivants valent 1 sinon
var boss_toughness := 1.0
var grit_gear := 0.0           # 0 sans équipement, 1 équipé
var foe_toughness := 1.0
var foe_haste := 1.0
var foe_harm := 1.0
var guard_wait := 0.0          # avant qu'une roulade protège de nouveau
var _graze_at := 0.0           # prochaine balle frôlée récompensée
var _assault := false          # le dernier assaut est annoncé
var _dodge_rest := 0.0
var finish := Finisher.new()   # attaque spéciale du prototype
var ducked := 0.0              # baissé derrière son abri, de 0 à 1
var _dodge_road := Vector2.ZERO
var _special_pending := false
var _free_aim := NAN
var _early: Array[Dictionary] = []   # événements nés entre deux pas


func _init(level: Dictionary = Level.NEON_LINE, source := Level.SEED) -> void:
	config = level
	tactic = level.get("tactic", false)
	if tactic:
		fitted = true      # ce combat se joue aux tailles réelles
		ammo = Skirmish.Ammo.new()
	road = Perspective.new(Perspective.ROUTES[level.get("road", 1)])
	_rng = Rng.new(source)
	to_spawn = level.total
	wave_count = level.waves.size() if level.has("waves") else maxi(1, ceili(float(level.total) / level.wave_size))
	hero = Body.new()
	_enlist(hero, &"hero", Vec.new(level.width / 2.0, level.height - 80.0), 18.0, 100.0)
	for spot: Variant in level.cover:
		var crate := Body.new()
		var barrier := false
		var barrel := false
		var steel := false
		var odd := &""
		if spot is Dictionary:
			barrier = spot.sort == &"barrier"
			barrel = spot.sort == &"barrel"
			steel = spot.sort == &"steel"
			odd = spot.sort if spot.sort in [Ricochet.SORT, Power.SORT, Water.SORT, Baron.CELL, Baron.VALVE, Tomb.SORT, &"civil", &"chained"] else &""
			crate.boxes = spot.boxes
			crate.base = spot.get("base", Vector3.ZERO)
			spot = [spot.x, spot.y]
		else:
			barrier = spot.size() > 2 and spot[2] == &"barrier"
		crate.sort = odd if odd else &"barrier" if barrier else &"barrel" if barrel else &"steel" if steel else &"crate"
		_enlist(crate, &"cover", Vec.new(spot[0], spot[1]), 29.0 if barrier else 23.0, Skirmish.HOLD.get(crate.sort, 100.0) if tactic else 85.0 if barrier else 46.0)
		cover.append(crate)
	_covers = cover.duplicate()


func _enlist(body: Body, kind: StringName, pos: Vec, radius: float, hp: float) -> void:
	body.id = _next_id
	_next_id += 1
	body.kind = kind
	body.pos = pos
	body.radius = radius
	body.hp = hp
	body.max_hp = hp


static func _round(value: float) -> float:
	return floorf(value + .5)


func move_hero(dx: float, dy: float) -> void:
	if phase != &"playing" or duel_left > 0.0:
		return
	var x := clampf(hero.pos.x + dx, hero.radius, config.width - hero.radius)
	var y := clampf(hero.pos.y + dy, hero.radius, config.height - hero.radius)
	if fitted:
		_release_hero()
		var list := Footing.walls(cover, Footing.HERO)
		var from := Footing.metres(hero.pos)
		var goal := Vector2(x * Footing.X, y * Footing.Y)
		var spot := Footing.slide(from, goal, list)
		if spot != goal:
			x = spot.x / Footing.X
			y = spot.y / Footing.Y
	hero.pos.x = x
	hero.pos.y = y


## Vesper apparu sur un couvert en sort par le plus court.
func _release_hero() -> void:
	var list := Footing.walls(cover, Footing.HERO)
	var from := Footing.metres(hero.pos)
	if Footing.blocked(from, list):
		var low := Vector2(hero.radius * Footing.X, hero.radius * Footing.Y)
		var high := Vector2((config.width - hero.radius) * Footing.X, (config.height - hero.radius) * Footing.Y)
		var spot := Footing.release(from, list, Rect2(low, high - low))
		hero.pos = Vec.new(spot.x / Footing.X, spot.y / Footing.Y)


func follow_target(point: Vec) -> void:
	if dodge_left > 0.0 or finish.kind == &"scope":
		return
	var dx := clampf(point.x, hero.radius, config.width - hero.radius) - hero.pos.x
	var dy := clampf(point.y, hero.radius, config.height - hero.radius) - hero.pos.y
	var gap := Vec.span(dx, dy)
	if gap == 0.0:
		return
	var k := minf(1.0, hero_speed * STEP / gap * (float(Skirmish.WHEEL.slow) if eased() else 1.0)) * Water.drag(self, hero.pos, Water.HERO_SLOW)
	move_hero(dx * k, dy * k)


var browsing := false        # prototype : l'éventail des armes est ouvert
var calm: float = Skirmish.WHEEL.full      # ralenti encore disponible


func eased() -> bool:
	return browsing and calm > 0.0 and duel_left <= 0.0


func select_target(id: int) -> void:
	target_id = -1
	for foe in foes:
		if foe.id == id and _selectable(foe):
			target_id = id


## Ennemi le plus proche du doigt à l'écran, comme Road.target.
func foe_near(point: Vec) -> Body.Foe:
	var best: Body.Foe = null
	var nearest := INF
	for foe in foes:
		if not _selectable(foe):
			continue
		var center := road.project(foe.pos)
		var gap := Vec.span(center.x - point.x, center.y - point.y)
		if gap <= 23.0 + foe.radius * road.scale(foe.pos.y) and gap < nearest:
			best = foe
			nearest = gap
	return best


## Prototype : le doigt désigne un ennemi ou un objet à détruire ; retoucher la cible la relâche.
func designate(point: Vec) -> void:
	var foe := Yard.foe_at(point, foes)
	var target := Touch.object(self, point, foe)
	if foe and not target:
		relay = -1
		_eager = false
		_decoy = null
		select_target(-1 if foe.id == target_id else foe.id)
		return
	var pane := null if foe else Ricochet.tapped(self, point)
	if pane:
		if relay == pane.id:
			relay = -1
			target_id = -1
		else:
			_decoy = null
			_eager = false
			relay = pane.id
			target_id = Ricochet.pick(self, pane, target_id)
		return
	if target:
		if _decoy and _decoy.id == target.id:
			_decoy = null
		else:
			aim_barrel(target)


func aim_barrel(barrel: Body) -> void:
	relay = -1
	_eager = false
	target_id = -1
	_decoy = Body.Foe.new()
	_decoy.id = barrel.id
	_decoy.type = &"barrel"
	# Un rien derrière sa face : la balle finit dessus et non juste devant.
	_decoy.pos = Vec.new(barrel.pos.x, barrel.pos.y - .3 / Footing.Y)


## Esquive vers la gauche (-1) ou la droite (1).
func dodge(way: int) -> bool:
	if not tactic or phase != &"playing" or duel_left > 0.0 or finish.busy() or dodge_left > 0.0 or _dodge_rest > 0.0 or Sloane.locked(self) == Sloane.ROLL:
		return false
	var me := Footing.metres(hero.pos)
	var haven := Skirmish.haven(self, way)
	dodge_way = way
	if haven.is_finite():
		dodge_kind = &"slide"
		_dodge_road = haven - me
		dodge_time = maxf(.2, _dodge_road.length() / float(Skirmish.SLIDE.pace))
	else:
		dodge_kind = &"roll"
		_dodge_road = Vector2(way * float(Skirmish.ROLL.far), 0.0)
		dodge_time = Skirmish.ROLL.time
		if guard_wait <= 0.0:
			guard_left = Skirmish.ROLL.guard
			guard_wait = Skirmish.ROLL.wait - hero_recovery
			finish.graze = true
	dodge_left = dodge_time
	_early.append({type = &"dodge", kind = dodge_kind, way = way, guarded = guard_left > 0.0})
	return true


## À l'abri, il se baisse sans cible ou pour recharger ; sinon il se découvre et tire.
func _update_duck(dt: float) -> void:
	var low := dodge_left <= 0.0 and not Gas.inside(self) and not finish.busy() and duel_left <= 0.0 and Skirmish.shelter(self) != null and (ammo.left > 0.0 or not aimed_foe() and is_nan(_free_aim) or turned_away())
	ducked = move_toward(ducked, float(low), dt * float(Skirmish.DUCK.pace))


## Le point de Vesper que visent les ennemis, à l'écran.
func hero_chest() -> Vector2:
	var feet := Yard.project(hero.pos).to_vector()
	if tactic and ducked < .5 and Skirmish.shelter(self):
		return feet - Vector2(0.0, Yard.height(feet.y, Skirmish.PEEK))
	return Yard.chest(feet)


func _update_dodge(dt: float) -> void:
	guard_left = _settle(guard_left - dt)
	if guard_wait > 0.0:
		guard_wait = _settle(guard_wait - dt)
		if guard_wait == 0.0:
			events.append({type = &"guard"})
	_dodge_rest = _settle(_dodge_rest - dt)
	if dodge_left <= 0.0:
		return
	var part := minf(dt, dodge_left) / dodge_time
	dodge_left = _settle(dodge_left - dt)
	move_hero(_dodge_road.x * part / Footing.X, _dodge_road.y * part / Footing.Y)
	if dodge_left == 0.0:
		dodge_kind = &""
		_dodge_rest = Skirmish.BREATH


## Couvert debout de rang `index` dans le niveau, sinon rien.
func cover_at(index: int) -> Body:
	return _covers[index] if index < _covers.size() and _covers[index].hp > 0.0 else null


## Recharge demandée au bouton : rapide tant qu'il reste une balle.
func reload() -> bool:
	if not tactic or phase != &"playing" or swap_left > 0.0 or finish.busy() or ammo.left > 0.0 or ammo.clip[weapon] == 0:
		return false
	ammo.ask(weapon, time, Skirmish.shelter(self) != null)
	return ammo.left > 0.0


## La cible est derrière lui et l'arme en main ne peut pas l'atteindre.
func turned_away() -> bool:
	var foe := aimed_foe()
	return tactic and weapon != &"revolver" and foe != null and Skirmish.behind(self, foe)


## Le baril visé, sinon rien.
func aimed_barrel() -> Body:
	return Tactics._standing(cover, _decoy.id) if _decoy else null


## La cible est tombée ou a disparu : il cesse le feu, ou guette la suivante.
func _retarget() -> void:
	if relay >= 0:
		var pane := Ricochet.find(self, relay)
		if not pane:
			relay = -1
			target_id = -1
		else:
			target_id = Ricochet.pick(self, pane, target_id)
		return
	if _decoy and not aimed_barrel():
		_decoy = null
		_eager = Skirmish.on_fall == &"next"
	if _eager and target_id < 0 and not _decoy:
		var near := INF
		for foe in foes:
			var gap := Footing.metres(foe.pos).distance_to(Footing.metres(hero.pos))
			if _selectable(foe) and gap < near and not _masked(foe) and (weapon == &"revolver" or not Skirmish.behind(self, foe)):
				near = gap
				target_id = foe.id


func _selectable(foe: Body.Foe) -> bool:
	return foe.hp > 0.0 and foe.freed <= 0.0 and foe.pos.y >= 0.0 and foe.pos.y <= config.height and not Sloane.shielded(self, foe) and not Baron.shielded(self, foe)


# ------------------------------------------------------------------- arrivées

func _spawn(chosen := &"") -> void:
	var boss: bool = config.get("boss", false) and to_spawn == 1
	var marshal: bool = config.get("marshal", false) and to_spawn == 1
	var pool: Array = config.opening if wave == 1 and config.has("opening") else config.get("types", [])
	var type: StringName = chosen if chosen else &"boss" if boss else &"marshal" if marshal else _planned() if config.has("waves") else _rng.pick(pool)
	var sewn := type == Sewn.TYPE
	var raider := type == Tomb.TYPE
	type = Tomb.body(Sewn.body(type))
	var stats: Dictionary = FOES[type]
	var foe := Body.Foe.new()
	foe.sewn = sewn
	foe.raider = raider
	var speed: float = config.enemy_speed * stats.speed * (1.0 if boss else _rng.between(.9, 1.1))
	var radius: float = stats.radius
	var width: float = config.width
	var x := width / 2.0
	if not boss and not marshal:
		x = Spacing.approach_lane(_formation(_rng.between(radius + 12.0, width - radius - 12.0), radius), radius, foes, width)
	_enlist(foe, &"boss" if boss else &"enemy", Vec.new(x, -radius), radius, ceilf(config.enemy_hp * stats.hp * foe_toughness * (boss_toughness if type in Skirmish.BOSSES else 1.0)))
	foe.type = type
	foe.speed = speed
	foe.vel.y = speed
	foe.score = stats.score
	foe.xp = stats.xp
	foe.origin_x = x
	foe.fire_in = 1.6 if boss else _rng.between(1.0, 3.0)
	foes.append(foe)


## Vague, à partir de 0, et rang dans la vague de la n-ième arrivée.
func _rank(spawned: int) -> Vector2i:
	if not config.has("waves"):
		@warning_ignore("integer_division")
		return Vector2i(spawned / int(config.wave_size), spawned % int(config.wave_size))
	var index := 0
	while index < config.waves.size() - 1 and spawned >= config.waves[index].order.size():
		spawned -= config.waves[index].order.size()
		index += 1
	return Vector2i(index, spawned)


func _planned() -> StringName:
	var rank := _rank(config.total - to_spawn)
	return config.waves[rank.x].order[rank.y]


func _formation(random_x: float, radius: float) -> float:
	var index := _rank(config.total - to_spawn).y
	var width: float = config.width
	var lane := 0.0
	match config.waves[wave - 1].formation if config.has("waves") else config.get("formation", &"line"):
		&"line": lane = [.2, .4, .6, .8][index % 4]
		&"flanks": lane = .24 if index % 2 == 0 else .76
		&"wedge": lane = [.5, .32, .68, .16, .84][index % 5]
		_: return random_x
	return clampf(lane * width + (random_x / width - .5) * 55.0, radius, width - radius)


func _update_spawn() -> void:
	if to_spawn == 0:
		return
	_spawn_timer += _dt
	while to_spawn > 0:
		var spawned: int = config.total - to_spawn
		var next := _rank(spawned)
		var interval: float = 1.0 / (config.waves[next.x].rate if config.has("waves") else config.spawn_rate)
		# Vrai temps calme : la vague suivante attend le dernier ennemi, puis `calm` secondes.
		var calm_time: float = config.get("calm", 0.0)
		if calm_time > 0.0 and spawned > 0 and next.y == 0 and not (foes.is_empty() and arrivals.is_empty()):
			_spawn_timer = interval - calm_time
			return
		if _spawn_timer + EPSILON < interval:
			return
		if foes.size() + arrivals.size() >= int(config.get("cap", 999)):
			# Assez d'ennemis à la fois : le suivant attend qu'une place se libère.
			_spawn_timer = interval
			return
		if tactic and not Skirmish.announce(self, _planned()):
			_spawn_timer = interval
			return
		_spawn_timer -= interval
		if next.x + 1 != wave:
			wave = next.x + 1
			events.append({type = &"wave"})
			if not _assault and Skirmish.assault(self):
				_assault = true
				events.append({type = &"assault"})
		if not tactic:
			_spawn()
		to_spawn -= 1
		if calm_time == 0.0 and to_spawn > 0 and _rank(spawned + 1).y == 0:
			# Temps calme entre deux vagues, réglable par lieu de campagne.
			_spawn_timer -= float(config.get("lull", 1.65))


# ----------------------------------------------------------------------- tirs

## Améliorations de l'atelier, comme applyUpgrade.
func upgrade(gain: Dictionary) -> void:
	hero_damage += gain.get("damage", 0.0)
	hero_rate += gain.get("rate", 0.0)
	hero_volley += gain.get("volley", 0)
	hero_armor += gain.get("armor", 0.0)
	hero_speed += gain.get("speed", 0.0)
	hero_recovery += gain.get("recovery", 0.0)
	hero_bounce = hero_bounce or gain.get("bounce", false)
	hero_keep = maxf(hero_keep, gain.get("keep", 0.0))
	hero_reload *= gain.get("reload", 1.0)
	hero_charge *= gain.get("charge", 1.0)
	finish.charge = hero_charge
	lifeline = lifeline or gain.get("lifeline", false)
	if ammo:
		ammo.pace = hero_reload
	for id: StringName in gain.get("power", {}):
		hero_power[id] = hero_power.get(id, 0.0) + gain.power[id]
	if ammo:
		for id: StringName in Skirmish.AMMO:
			ammo.enlarge(id, gain.get("clip", {}).get(id, 0), gain.get("spare", {}).get(id, 0))
	if gain.get("max_hp", 0.0) > 0.0:
		hero.max_hp += gain.max_hp
		hero.hp = minf(hero.hp + gain.max_hp, hero.max_hp)


## Arme et rangs des compétences, de 0 à 3.
func equip(choice: StringName, skills := {}) -> void:
	weapon = choice
	_gunslinger = clampi(skills.get("gunslinger", 0), 0, 3)
	_cyber = clampi(skills.get("cyber", 0), 0, 3)
	_deadeye = clampi(skills.get("deadeye", 0), 0, 3)
	var previous := max_shield
	max_shield = [0.0, 15.0, 25.0, 38.0][_cyber]
	shield = clampf(shield + maxf(0.0, max_shield - previous), 0.0, max_shield)
	duel_duration = [DUEL_DURATION, 3.45, 3.85, 4.25][_deadeye]
	duel_cooldown_max = DUEL_COOLDOWN - maxi(0, _deadeye - 1) * 2.0


## Arme suivante parmi celles emportées. Chacune garde sa recharge, qui continue
## pendant qu'elle est rangée : alterner ne fait pas tirer plus vite.
## Prend directement cette arme. Faux si elle est déjà en main, absente ou sans cartouche.
func swap_to(id: StringName) -> bool:
	if not tactic or id == weapon or id not in carried or ammo.dry(id) or id == Sloane.locked(self):
		return false
	return swap(id)


func swap(to := &"") -> bool:
	if phase != &"playing" or carried.size() < 2 or swap_left > 0.0 or tactic and (finish.busy() or duel_left > 0.0):
		return false
	_stowed[weapon] = [_fire_timer, time]
	weapon = to if to else carried[(carried.find(weapon) + 1) % carried.size()]
	if tactic:
		while ammo.dry(weapon) or weapon == Sloane.locked(self) and carried.size() > 1:
			weapon = carried[(carried.find(weapon) + 1) % carried.size()]
		ammo.put_away()
		if Skirmish.on_swap == &"stop":
			relay = -1
			target_id = -1
			_decoy = null
			_eager = false
	pump_start = -INF
	_pump_step = 0
	var kept: Array = _stowed.get(weapon, [INF, time])
	_fire_timer = minf(1.0 / shot_rate(), kept[0] + time - kept[1])
	swap_left = SWAP
	_early.append({type = &"swap", weapon = weapon})
	return true


func shot_damage() -> float:
	return _round((hero_damage + (3.0 if _gunslinger >= 1 else 0.0)) * WEAPONS[weapon].damage)


func shot_rate() -> float:
	return (hero_rate + (.7 if _gunslinger >= 2 else 0.0)) * WEAPONS[weapon].rate * (Showdown.EFFECTS[&"dual"].rate if rushing() else 1.0)


func piercing() -> bool:
	return pierce_left > 0.0 and weapon == &"carbine"


func rushing() -> bool:
	return rush_left > 0.0 and weapon == &"dual"


func shot_count() -> int:
	return hero_volley if weapon == &"revolver" else int(WEAPONS[weapon].pellets)


func hero_muzzle(barrel := &"") -> Vec:
	return Ballistics.muzzle(road.project(hero.pos), hero.radius * road.hero_scale(hero.pos.y), barrel if barrel else weapon)


func foe_muzzle(foe: Body.Foe, barrel := &"") -> Vec:
	return Ballistics.muzzle(road.project(foe.pos), foe.radius * road.scale(foe.pos.y), barrel if barrel else foe.type)


## Visée au stick, selon une direction à l'écran. NAN relâche et garde la cible.
func aim_toward(x: float, y: float) -> void:
	_free_aim = NAN
	if not is_finite(x) or not is_finite(y) or (x == 0.0 and y == 0.0):
		return
	var angle := atan2(x, -y)
	var best := -1
	var nearest := STICK_CONE
	for foe in foes:
		if not _selectable(foe) or not _in_arc(foe):
			continue
		var offset := absf(atan2(foe.pos.x - hero.pos.x, hero.pos.y - foe.pos.y) - angle) - (STICK_HOLD if foe.id == target_id else 0.0)
		if offset < nearest:
			best = foe.id
			nearest = offset
	target_id = best
	if best < 0:
		_free_aim = clampf(angle, -FREE_ARC, FREE_ARC)


func _in_arc(foe: Body.Foe) -> bool:
	var tip := hero_muzzle()
	var point := road.project(foe.pos)
	return absf(atan2(point.x - tip.x, tip.y - point.y)) <= CHOSEN_ARC


## Ennemi visé par le prochain tir : le choisi, sinon le plus proche en face.
func aimed_foe() -> Body.Foe:
	if rush_left > 0.0:
		for id in chased:
			for foe in foes:
				if foe.id == id and _selectable(foe) and not _masked(foe):
					return foe
	if not is_nan(_free_aim):
		return null
	if tactic and relay >= 0 and target_id < 0:
		# Seul le fusil à pompe tire sur une paroi sans personne derrière : il la brise.
		var pane := Ricochet.find(self, relay)
		if not pane or weapon not in Ricochet.PELLETS:
			return null
		var glass := Body.Foe.new()
		glass.id = pane.id
		glass.type = &"glass"
		glass.pos = pane.pos
		return glass
	for foe in foes:
		if foe.id == target_id and _selectable(foe) and (tactic or _in_arc(foe)):
			return foe
	return _decoy if tactic else _auto_target()


func _fire_hero() -> void:
	var stats: Dictionary = WEAPONS[weapon]
	var count := shot_count()
	var damage := shot_damage()
	_shots_fired += 1
	var critical := _shots_fired % 4 == 0 and _gunslinger >= 3
	if critical:
		damage = _round(damage * 1.65)
	var size := 4.0 if weapon == &"shotgun" else 7.0 if critical or damage >= 17.0 else 5.0
	var target := aimed_foe()
	var arc := FREE_ARC if not is_nan(_free_aim) else CHOSEN_ARC if target and target.id == target_id else AUTO_ARC
	var goal: Vec = null
	if not is_nan(_free_aim):
		var tip := hero_muzzle()
		goal = Vec.new(tip.x + sin(_free_aim) * 400.0, tip.y - cos(_free_aim) * 400.0)
	elif target:
		goal = road.project(target.pos)
	hero.fired_at = time
	if weapon == &"shotgun":
		pump_start = time
		pump_span = minf(.47, .92 / shot_rate())
		_pump_step = 1
	for i in count:
		var pellet := i - (count - 1) / 2.0
		var barrel := &"left" if weapon == &"dual" and pellet < 0.0 else weapon
		if fitted:
			_aim_drawn(target, barrel, pellet * stats.spread, stats, size, damage)
		else:
			var tip := hero_muzzle(barrel)
			var angle := clampf(atan2(goal.x - tip.x, tip.y - goal.y), -arc, arc) if goal else 0.0
			_shoot(shots, &"bullet", tip, PI - angle - pellet * stats.spread, stats.speed, size, damage, stats.ttl)
		var shot := shots[-1]
		shot.weapon = weapon
		shot.volley = _shots_fired
		if fitted:
			# Le contact se fait sur le dessin, et non plus à un rayon du centre : sans ce
			# délai, un plomb à bout de portée s'éteint juste devant sa cible.
			shot.ttl += .04
			shot.origin = Footing.metres(hero.pos)
			shot.free = rushing()
			shot.ghost = piercing()
		shot.critical = critical
		shot.pierce = int(weapon == &"carbine")
		var pane := Ricochet.find(self, relay) if tactic and relay >= 0 else null
		if pane:
			shot.relay = pane.id
			shot.relay_at = Ricochet.point(pane)
			shot.then_foe = target_id
			shot.ttl += .2
		if tactic:
			var own := Skirmish.shelter(self)
			shot.over = own.id if own else -1
	if tactic:
		ammo.take(weapon)
		Heat.fired(self, weapon)


## Rafale des jumeaux : une balle par main, chacune vers son ennemi.
func burst_pair(pair: Array[Body.Foe], power: float) -> void:
	var stats: Dictionary = WEAPONS[weapon]
	_shots_fired += 1
	hero.fired_at = time
	var kept := target_id
	for i in 2:
		target_id = pair[i].id
		_aim_drawn(pair[i], [&"left", &"dual"][i], 0.0, stats, 5.0, _round(shot_damage() * power))
		var shot := shots[-1]
		shot.weapon = weapon
		shot.volley = _shots_fired
		shot.ttl += .04
		shot.origin = Footing.metres(hero.pos)
		var own := Skirmish.shelter(self)
		shot.over = own.id if own else -1
	target_id = kept


## L'acier cache la cible : tirer ne servirait à rien, Vesper attend qu'elle se montre.
func walled() -> bool:
	var foe := aimed_foe()
	if not tactic or not foe or relay >= 0:
		return false
	var walls := cover.filter(func(c: Body) -> bool: return c.sort == &"steel")
	if walls.is_empty():
		return false
	var spot := Yard.project(foe.pos)
	var goal := Vec.new(spot.x, spot.y - Yard.height(spot.y, _chest(foe)))
	return _blocked(&"bullet", hero_tip(goal.to_vector()), Yard.project(hero.pos).y, goal, spot.y, walls)


func _aim_drawn(target: Body.Foe, barrel: StringName, spread: float, stats: Dictionary, size: float, damage: float) -> void:
	var aim := hero_goal()
	_face(aim)
	var at := hero_tip(aim, barrel)
	var tip := Vec.new(at.x, at.y)
	var old_tip := hero_muzzle(barrel)
	# Sans cible, tir vers le fond, droit ou dans la direction du stick.
	var line := Yard.BACK
	var angle := 0.0 if is_nan(_free_aim) else _free_aim
	var reach := (tip.y - line + Yard.height(line, Yard.CHEST)) / cos(angle)
	var before := road.project(Vec.new(200.0, 0.0))
	before.x = old_tip.x
	var pane := Ricochet.find(self, relay) if tactic and relay >= 0 else null
	if pane:
		line = Ricochet.line(pane)
		var via := Ricochet.point(pane)
		angle = atan2(via.x - tip.x, tip.y - via.y)
		reach = Vec.span(via.x - tip.x, tip.y - via.y)
		before = road.project(pane.pos)
		hero.goal = via
	elif target:
		var spot := Yard.project(target.pos)
		line = spot.y
		var chest := line - Yard.height(line, _chest(target))
		angle = atan2(spot.x - tip.x, tip.y - chest)
		reach = Vec.span(spot.x - tip.x, tip.y - chest)
		before = road.project(target.pos)
		hero.goal = Vector2(spot.x, chest)
	elif aim.is_finite():
		angle = atan2(aim.x - tip.x, tip.y - aim.y)
		reach = Vec.span(aim.x - tip.x, tip.y - aim.y)
		hero.goal = aim
	else:
		hero.goal = Vector2.INF
	hero.bearing = angle
	angle += spread
	_shoot_drawn(shots, &"bullet", hero, tip, Vec.new(tip.x + sin(angle) * reach, tip.y - cos(angle) * reach), line,
		old_tip, before, stats.speed, size, damage, stats.ttl)
	if tactic and target == _decoy and aimed_barrel() and aimed_barrel().sort in Power.PERCHED:
		shots[-1].fuse = _decoy.id      # perché : la balle passe au-dessus des abris


## Bout du canon de Vesper s'il vise `goal`, à l'écran.
func hero_tip(goal: Vector2, barrel := weapon) -> Vector2:
	var feet := Yard.project(hero.pos).to_vector()
	var low := Skirmish.low(self)
	if low:
		# En glissade, le corps penche et descend : l'arme avec lui.
		return feet + (_tip_of(feet, _seen(goal, feet), barrel, low.x == 0.0) + Vector2(0.0, Yard.height(feet.y, low.y)) - feet).rotated(low.x)
	return _tip_of(feet, goal, barrel, true)


## Le but dans le repère du corps, quand il penche ou se baisse.
func _seen(goal: Vector2, feet: Vector2) -> Vector2:
	var low := Skirmish.low(self)
	return feet + (goal - feet).rotated(-low.x) - Vector2(0.0, Yard.height(feet.y, low.y)) if low and goal.is_finite() else goal


func _tip_of(feet: Vector2, goal: Vector2, barrel: StringName, turns: bool) -> Vector2:
	if tactic and turns and barrel == &"revolver" and Yard.rear(goal - feet, Yard.width(feet.y, &"hero")):
		return feet + Yard.rear_tip(goal - feet, Yard.width(feet.y, &"hero"))
	if Stance.used and barrel in [&"dual", &"left"]:
		return Stance.twin_muzzle(feet, barrel, goal, free_bearing())
	if not Stance.braced(barrel):
		return Yard.muzzle(feet, &"hero", barrel)
	return Stance.muzzle(feet, barrel, goal, free_bearing(), hero.side)


## Vesper se tourne vers son but.
func _face(goal: Vector2) -> void:
	if fitted and Stance.braced(weapon):
		var feet := Yard.project(hero.pos).to_vector()
		hero.side = Stance.side(Stance.cap(_seen(goal, feet) - feet, Yard.width(feet.y, &"hero"), free_bearing()), hero.side)


## Point de l'écran que Vesper vise en ce moment, ou l'infini ; le cap est alors `free_bearing`.
func hero_goal() -> Vector2:
	if finish.kind == &"scope":
		return finish.sight
	if tactic and relay >= 0:
		var pane := Ricochet.find(self, relay)
		if pane:
			return Ricochet.point(pane)
	var foe := aimed_foe()
	if not foe:
		return _lane()
	var spot := Yard.project(foe.pos).to_vector()
	return spot - Vector2(0, Yard.height(spot.y, _chest(foe)))


## Hauteur visée. Dans le prototype, Vesper suit un ennemi qui se baisse.
func _chest(foe: Body.Foe) -> float:
	if foe == _decoy and aimed_barrel() and aimed_barrel().sort in Power.PERCHED:
		return Power.HEIGHT
	return Yard.chest_of(foe.type) * (1.0 - .26 * foe.crouch if tactic else 1.0)


## Sans cible, Vesper tourné tire vers le fond du couloir que suivent ses balles droites
## quand il ne se tourne pas : les ennemis qui le traversent sont touchés de même.
func _lane() -> Vector2:
	if not fitted or not Stance.braced(weapon) or not is_nan(_free_aim):
		return Vector2.INF
	return Vector2(Yard.muzzle(Yard.project(hero.pos).to_vector(), &"hero", weapon).x, Yard.BACK - Yard.height(Yard.BACK, Yard.CHEST))


func free_bearing() -> float:
	return 0.0 if is_nan(_free_aim) else _free_aim


## Tir droit de `tip` vers `goal`, posé sur la ligne `line`. La vitesse donne le
## même temps de vol que dans le jeu d'origine, de `old_tip` à `old_goal`.
func _shoot_drawn(list: Array[Body.Shot], kind: StringName, owner: Body, tip: Vec, goal: Vec, line: float,
		old_tip: Vec, old_goal: Vec, speed: float, radius: float, damage: float, ttl: float) -> void:
	var gap := maxf(1.0, Vec.span(goal.x - tip.x, goal.y - tip.y))
	var old_gap := maxf(20.0, Vec.span(old_goal.x - old_tip.x, old_goal.y - old_tip.y))
	var pace := clampf(gap / old_gap, .45, 1.2)
	_shoot(list, kind, tip, atan2(goal.x - tip.x, goal.y - tip.y), speed * pace, radius, damage, ttl)
	var shot := list[-1]
	# La lumière reprend les départs de la salve, une fois par canon même pour le pompe.
	if owner.muzzle_at != time:
		owner.muzzle_at = time
		owner.muzzles.clear()
	var start := shot.flight.origin.to_vector()
	if not owner.muzzles.has(start):
		owner.muzzles.append(start)
	shot.line = Yard.project(owner.pos).y
	shot.sink = (line - shot.line) * speed * .62 * pace / gap
	shot.origin_line = shot.line
	shot.goal_line = line
	shot.pos = Yard.inverse(Vec.new(tip.x, shot.line))


## Le plus proche en face. Dans la gare, un ennemi qu'une caisse masque au canon ne
## passe qu'à défaut d'un autre.
func _auto_target() -> Body.Foe:
	var target: Body.Foe = null
	var closest := INF
	var open: Body.Foe = null
	var open_gap := INF
	for foe in foes:
		var dy := hero.pos.y - hero.radius - foe.pos.y
		if foe.hp <= 0.0 or foe.pos.y < 0.0 or dy < 45.0 or absf(foe.pos.x - hero.pos.x) > 40.0 or dy >= closest:
			continue
		closest = dy
		target = foe
	if not fitted or not target or not _masked(target):
		return target
	for foe in foes:
		var dy := hero.pos.y - hero.radius - foe.pos.y
		if foe.hp <= 0.0 or foe.pos.y < 0.0 or dy < 45.0 or absf(foe.pos.x - hero.pos.x) > 40.0 or dy >= open_gap or _masked(foe):
			continue
		open_gap = dy
		open = foe
	return open if open else target


## Une balle tirée maintenant vers cet ennemi finirait-elle dans une caisse ?
func _masked(foe: Body.Foe) -> bool:
	if piercing():
		return false
	var spot := Yard.project(foe.pos)
	return _screened(Vec.new(spot.x, spot.y - Yard.height(spot.y, _chest(foe))), spot.y)


## Sans cible, Vesper garde sa balle si une caisse l'arrêterait. La visée au stick
## tire toujours : le joueur choisit la direction.
func _holds() -> bool:
	if not fitted or piercing() or cover.is_empty() or not is_nan(_free_aim) or aimed_foe():
		return false
	return _screened(Vec.new(Yard.muzzle(Yard.project(hero.pos).to_vector(), &"hero", weapon).x, Yard.BACK - Yard.height(Yard.BACK, Yard.CHEST)), Yard.BACK)


## Vesper retient son tir direct quand un civil est sur la ligne. Restent risqués : la volée du fusil à
## pompe, le ricochet et le tir libre au stick, qui sont des choix du joueur.
func _civil_ahead() -> bool:
	if not tactic or relay >= 0 or not is_nan(_free_aim) or weapon in Ricochet.PELLETS:
		return false
	var civils := cover.filter(func(c: Body) -> bool: return c.sort == &"civil" and c.hp > 0.0)
	var foe := aimed_foe()
	if civils.is_empty() or not foe:
		return false
	var spot := Yard.project(foe.pos)
	var aim := Vector2(spot.x, spot.y - Yard.height(spot.y, _chest(foe)))
	var feet := Yard.project(hero.pos).y
	# La balle continue derrière une cible qui bouge : la ligne est prolongée jusqu'au fond, avec une marge.
	var tip := hero_tip(aim)
	var far := aim + (aim - tip) * .8
	var back := maxf(Yard.BACK, spot.y - (feet - spot.y) * .8)
	for side: float in [-CIVIL.margin, 0.0, CIVIL.margin]:
		if _blocked(&"bullet", tip, feet, Vec.new(aim.x + side, aim.y), spot.y, civils) \
				or _blocked(&"bullet", tip, feet, Vec.new(far.x + side, far.y), back, civils):
			return true
	return false


## Une caisse arrêterait-elle la balle, du canon au point `goal` posé sur `line` ?
func _screened(goal: Vec, line: float) -> bool:
	var feet := Yard.project(hero.pos).to_vector()
	return _blocked(&"bullet", hero_tip(goal.to_vector()), feet.y, goal, line, Skirmish.open(self) if tactic else cover)


## La même question pour une balle de `tip`, tirée depuis la ligne au sol `from`.
func _blocked(kind: StringName, tip: Vector2, from: float, goal: Vec, line: float, among := cover) -> bool:
	if among.is_empty():
		return false
	var ghost := Body.Shot.new()
	ghost.kind = kind
	ghost.radius = 5.0
	ghost.origin_line = from
	ghost.goal_line = line
	ghost.flight = Ballistics.Flight.new()
	ghost.flight.point = goal
	for crate in among:
		if crate.hp > 0.0 and crate.sort not in Power.PERCHED and crate.sort != &"chained":
			ghost.line = Yard.project(crate.pos).y
			if _contact_crate(Vec.new(tip.x, tip.y), ghost, crate) != INF:
				return true
	return false


## Ce qu'une balle du Verdict rencontre avant cet ennemi : [abri, balle, départ, part du trajet],
## ou rien. L'abri de Vesper ne compte pas : il se découvre pour tirer.
func screen(foe: Body.Foe) -> Array:
	var spot := Yard.project(foe.pos)
	var shot := Body.Shot.new()
	shot.kind = &"bullet"
	shot.radius = 5.0
	shot.origin_line = Yard.project(hero.pos).y
	shot.goal_line = spot.y
	shot.flight = Ballistics.Flight.new()
	shot.flight.point = Vec.new(spot.x, spot.y - Yard.height(spot.y, _chest(foe)))
	var tip := hero_tip(shot.flight.point.to_vector())
	var start := Vec.new(tip.x, tip.y)
	var own := Skirmish.shelter(self)
	var found := []
	var nearest := INF
	for crate in cover:
		if crate.hp <= 0.0 or crate == own:
			continue
		shot.line = Yard.project(crate.pos).y
		var when := _contact_crate(start, shot, crate)
		if when < nearest:
			nearest = when
			found = [crate, shot, start, when]
	return found


func _shoot(list: Array[Body.Shot], kind: StringName, tip: Vec, angle: float, speed: float,
		radius: float, damage: float, ttl: float) -> void:
	var shot := Body.Shot.new()
	_enlist(shot, kind, road.inverse(tip), radius, 1.0)
	shot.flight = Ballistics.flight(tip, angle, speed)
	shot.damage = damage
	shot.ttl = ttl
	list.append(shot)


## Angles d'une salve. `aimed` est le cap vers Vesper.
func _spread(foe: Body.Foe, aimed: float) -> Array:
	match foe.type:
		&"boss":
			if foe.phase == 1:
				return [-.29, 0.0, .29]
			if foe.phase == 2:
				return [-.4, -.2, 0.0, .2, .4].map(func(a: float) -> float: return a + aimed * .45)
			return [-.55, -.36, -.18, 0.0, .18, .36, .55].map(func(a: float) -> float: return a + aimed * .65)
		&"drone": return [aimed * .8]
		&"rider": return [-.16 + aimed * .33, .16 + aimed * .33]
		&"marshal": return [-.33 + aimed * .24, aimed * .24, .33 + aimed * .24]
		&"enforcer": return [-.22, 0.0, .22]
		&"robot": return [-.14, .14]
		&"sniper": return [foe.aim_angle]
	return [0.0]


## Le Baron tire par ses deux flancs dès la deuxième phase.
func _barrel(foe: Body.Foe, index: int, count: int) -> StringName:
	@warning_ignore("integer_division")
	var middle := count / 2
	if foe.type == &"boss" and foe.phase > 1 and index != middle:
		return &"port" if index < middle else &"starboard"
	return foe.type


func _shot_stats(foe: Body.Foe) -> Array:
	var heavy := foe.type == &"boss" or foe.type == &"sniper"
	return [215.0 + 22.0 * foe.phase if foe.type == &"boss" else 405.0 if foe.type == &"sniper" else 245.0, 7.0 if heavy else 6.0,
		_round(config.enemy_damage * 1.35) if foe.type == &"sniper" else float(config.enemy_damage)]


func _fire_foe(foe: Body.Foe) -> void:
	foe.fired_at = time
	events.append({type = &"foe_fire", foe = foe})
	if fitted:
		_volley.append([foe, foe_muzzle(foe)])
		return
	var dx := hero.pos.x - foe.pos.x
	var dy := hero.pos.y - foe.pos.y
	var angles := _spread(foe, atan2(dx, maxf(35.0, dy)))
	var stats := _shot_stats(foe)
	for i in angles.size():
		var angle: float = angles[i]
		if foe.type == &"boss" and dy < 0.0:
			angle += atan2(dx, dy)
		var tip := foe_muzzle(foe, _barrel(foe, i, angles.size()))
		if foe.type == &"sniper" and foe.aim_point:
			angle = atan2(foe.aim_point.x - tip.x, foe.aim_point.y - tip.y)
		_shoot(foe_shots, &"enemyBullet", tip, angle, stats[0], stats[1], stats[2], 4.0)


## Même salve, depuis le canon dessiné et vers la ligne au sol de Vesper.
func _fire_drawn(foe: Body.Foe, old_tip: Vec) -> void:
	var cole: Skirmish.Mind = foe.mind if tactic and foe.type == &"marshal" else null
	var feet := Yard.project(foe.pos).to_vector()
	var spot := Power.believed(self)
	var line := spot.y
	var chest := Yard.chest(spot.to_vector()).y if Power.dark(self) else hero_chest().y
	foe.goal = Vector2(spot.x, chest)
	var ground := line
	if (foe.type == &"sniper" or cole and cole.heavy) and foe.aim_point and not Power.dark(self):
		# Le tireur d'élite vise l'endroit où était Vesper quand il a visé.
		ground = foe.aim_line
		foe.goal = foe.aim_point.to_vector()
	var vane := tactic and Vane.is_vane(foe.type)
	if vane:
		foe.goal = Vane.goal(self, foe)
	var at := Vane.muzzle(foe, feet, foe.goal) if vane else Yard.aimed_muzzle(feet, foe.type, foe.goal)
	var heading := atan2(foe.goal.x - at.x, foe.goal.y - at.y)
	# Vesper découvert : la balle passe au-dessus de son abri. S'il se baisse à temps, elle le manque.
	var own := Skirmish.shelter(self) if tactic and ducked < .5 else null
	var angles := Cole.fan(cole) if cole else Vane.angles(foe) if vane else Aiming.fan(foe)
	var stats := Cole.shot(self, cole) if cole else Vane.shot(self, foe) if vane else _shot_stats(foe)
	if foe.type == &"sniper" and foe.mind and foe.mind.get("close_shot"):
		var wide := float(Skirmish.SIDEARM.spread)
		angles = [-wide, 0.0, wide]
		stats = [245.0, 6.0, _round(config.enemy_damage * float(Skirmish.SIDEARM.harm))]
	var reach := maxf(10.0, at.distance_to(foe.goal))
	var old_goal := road.project(hero.pos)
	var old_reach := Vec.span(old_goal.x - old_tip.x, old_goal.y - old_tip.y)
	for i in angles.size():
		var angle: float = heading + angles[i]
		var barrel := _barrel(foe, i, angles.size())
		if foe.phase == 3 and barrel in [&"port", &"starboard"]:
			barrel = StringName(barrel + "_fist")
		var tip := Yard.muzzle(feet, foe.type, barrel) if barrel != foe.type else at
		_shoot_drawn(foe_shots, &"enemyBullet", foe, Vec.new(tip.x, tip.y), Vec.new(tip.x + sin(angle) * reach, tip.y + cos(angle) * reach),
			ground, old_tip, Vec.new(old_tip.x + sin(angle) * old_reach, old_tip.y + cos(angle) * old_reach), stats[0], stats[1], stats[2], 4.0)
		if own:
			foe_shots[-1].over = own.id


## Un ennemi au sol longe les couverts dessinés au lieu d'y entrer.
func _skirt(foe: Body.Foe, from: Vector2) -> void:
	if foe.type in [&"drone", &"explosive", &"charger", &"cavalier"]:
		return
	var goal := Footing.metres(foe.pos)
	var walls := Footing.walls(cover, Footing.half(foe.type))
	var spot := Footing.slide(from, goal, walls)
	if foe.type in [&"marshal", &"boss"] and spot.y < goal.y - 1e-4:
		# Ils avancent tout droit : arrêtés de face, ils font le tour.
		var side := _way_round(foe, from, spot.y, walls)
		spot = Footing.slide(from, Vector2(move_toward(from.x, side, foe.speed * 1.6 * _dt * Footing.X), spot.y), walls)
	if spot != goal:
		foe.pos = Vec.new(spot.x / Footing.X, spot.y / Footing.Y)


## Côté libre le plus proche du groupe de couverts qui barre la route.
func _way_round(foe: Body.Foe, from: Vector2, line: float, walls: Array[Rect2]) -> float:
	var group := Rect2()
	for wall in walls:
		if from.x > wall.position.x and from.x < wall.end.x and absf(line - wall.position.y) < .05:
			group = wall
	if not group.has_area():
		return from.x
	for turn in walls.size():
		for wall in walls:
			if group.intersects(wall):
				group = group.merge(wall)
	var best := from.x
	var near := INF
	for side: float in [group.position.x - .01, group.end.x + .01]:
		if side < foe.radius * Footing.X or side > (config.width - foe.radius) * Footing.X or absf(side - from.x) >= near:
			continue
		if absf(Footing.slide(from, Vector2(side, from.y), walls).x - side) < 1e-6:
			near = absf(side - from.x)
			best = side
	return best


func _rams(foe: Body.Foe, obstacle: Body) -> bool:
	if not fitted:
		return Vec.overlap(foe.pos, foe.radius, obstacle.pos, obstacle.radius)
	return Footing.blocked(Footing.metres(foe.pos), Footing.walls([obstacle] as Array[Body], Footing.half(foe.type)))


func _update_charger(foe: Body.Foe) -> void:
	if foe.dash_left > 0.0:
		foe.pos.x = clampf(foe.pos.x + foe.dash_x * _dt, foe.radius, config.width - foe.radius)
		foe.pos.y += maxf(320.0, foe.speed * 2.45) * _dt
		foe.charging = foe.dash_left > _dt
		foe.dash_left = maxf(0.0, foe.dash_left - _dt)
	elif foe.dash_done or foe.pos.y < config.height * .26:
		foe.pos.y += foe.vel.y * _dt
	else:
		var left := (foe.telegraph if foe.telegraph > 0.0 else .65) - _dt
		foe.telegraph = maxf(0.0, left)
		if left <= EPSILON:
			foe.dash_x = clampf((hero.pos.x - foe.pos.x) * 2.2, -185.0, 185.0)
			foe.dash_left = .95
			foe.dash_done = true
			foe.charging = true
	for obstacle in cover:
		if obstacle.hp <= 0.0 or not _rams(foe, obstacle):
			continue
		if obstacle.sort == &"crate":
			_damage_cover(obstacle, obstacle.hp)
		else:
			_damage_cover(obstacle, 40.0)
			_damage_foe(foe, foe.hp)
		break


func _update_explosive(foe: Body.Foe) -> void:
	var dx := hero.pos.x - foe.pos.x
	var dy := hero.pos.y - foe.pos.y
	if foe.pos.y >= 0.0 and (foe.telegraph > 0.0 or (dy > 0.0 and Vec.span(dx, dy) < 112.0)):
		var left := (foe.telegraph if foe.telegraph > 0.0 else .62) - _dt
		foe.telegraph = maxf(left, 0.0)
		if left <= EPSILON:
			foe.hp = 0.0
			_explode(foe)
		return
	foe.pos.x = clampf(foe.pos.x + clampf(dx, -62.0, 62.0) * _dt, foe.radius, config.width - foe.radius)
	foe.pos.y += foe.vel.y * _dt


func _explode(foe: Body.Foe) -> void:
	events.append({type = &"explosion", pos = foe.pos.copy(), radius = 72.0, foe = foe})
	if hero.hp > 0.0 and Vec.overlap(foe.pos, 72.0, hero.pos, hero.radius):
		_damage_hero(config.enemy_damage * 1.35)


func _update_foe(foe: Body.Foe) -> void:
	foe.age += _dt
	var width: float = config.width
	var boss := foe.kind == &"boss"
	if tactic and foe.freed > 0.0:
		Sewn.update(self, foe, _dt)
		return
	if tactic and foe.raider:
		Tomb.update(self, foe, _dt)
		return
	if tactic and foe.type == Baron.TYPE:
		Baron.update(self, foe, _dt)
		return
	if tactic and foe.type == &"gatling":
		if Power.dark(self):
			return      # sans courant, la tourelle s'arrête
		Gatling.update(self, foe, _dt)
		return
	if tactic and Vane.is_vane(foe.type):
		Vane.update(self, foe, _dt)
		return
	if tactic and foe.type == Drone.TYPE:
		Drone.update(self, foe, _dt)
		return
	if tactic and foe.type == Veuve.TYPE:
		Veuve.update(self, foe, _dt)
		return
	if tactic and foe.type == Sloane.TYPE:
		Sloane.update(self, foe, _dt)
		return
	if tactic and Skirmish.MINDS.has(foe.type):
		Skirmish.update(self, foe, _dt)
		return
	if fitted:
		_halt(foe)
	match foe.type:
		&"charger":
			_update_charger(foe)
			return
		&"explosive":
			_update_explosive(foe)
			return
		&"marshal":
			foe.pos.y = minf(config.height * .37, foe.pos.y + foe.speed * _dt)
			foe.pos.x = clampf(foe.pos.x + cos(foe.age * 1.55) * 68.0 * _dt, foe.radius, width - foe.radius)
		&"boss":
			var anchor: float = config.height * .23
			foe.pos.y = minf(anchor, foe.pos.y + foe.speed * _dt)
			if foe.pos.y >= anchor:
				var sway := width * (.13 + foe.phase * .04)
				foe.pos.x = clampf(foe.pos.x + cos(foe.age * (1.3 + foe.phase * .16)) * sway * _dt, foe.radius, width - foe.radius)
		&"drone":
			if not foe.halted:
				foe.pos.y += _hurry(foe, foe.vel.y) * _dt
			var wish := foe.origin_x + sin(foe.age * 3.2) * 42.0
			foe.pos.x = clampf(foe.pos.x + (wish - foe.pos.x) * minf(1.0, _dt * 5.0), foe.radius, width - foe.radius)
		_:
			if foe.halted:
				Tactics.stand(foe, _dt)
				return _take_aim(foe)
			var pace := foe.speed
			foe.speed = _hurry(foe, pace)
			Tactics.move_ground(foe, foes, cover, hero, width, _dt)
			foe.speed = pace
			if foe.sheltered:
				foe.telegraph = 0.0
				return
	if fitted:
		_take_aim(foe)
		return
	var sniper := foe.type == &"sniper"
	if foe.pos.y < foe.radius or (not boss and not sniper and foe.pos.y > hero.pos.y - 35.0):
		return
	var fire_in := foe.fire_in - _dt
	var charge := .45 if boss or foe.type == &"marshal" else .9 if sniper else .2
	if sniper and fire_in <= charge and foe.telegraph <= 0.0:
		foe.aim_angle = atan2(hero.pos.x - foe.pos.x, hero.pos.y - foe.pos.y)
		foe.aim_point = road.project(hero.pos)
	foe.fire_in = fire_in
	foe.telegraph = fire_in if fire_in > 0.0 and fire_in <= charge else 0.0
	if fire_in <= EPSILON:
		_fire_foe(foe)
		foe.fire_in = fire_in + (2.35 - .29 * foe.phase if boss else float(FOES[foe.type].interval))


## S'arrête-t-il pour ce pas ? Un tir commencé va jusqu'au bout.
func _halt(foe: Body.Foe) -> void:
	var plan: Dictionary = Aiming.TYPES.get(foe.type, {})
	if not plan or is_inf(plan.reach):
		return
	foe.rest = maxf(0.0, foe.rest - _dt)
	foe.halted = not foe.sheltered and (foe.telegraph > 0.0 or foe.rest > 0.0 or (plan.stays and _in_reach(foe, plan)))


## Tant que Vesper est hors de portée, le tireur presse le pas jusqu'à `Aiming.rush`.
func _hurry(foe: Body.Foe, speed: float) -> float:
	var rush := Aiming.rush(foe.type) if fitted else 0.0
	if rush <= 0.0 or speed <= 0.0 or Footing.metres(foe.pos).distance_to(Footing.metres(hero.pos)) <= Aiming.reach(foe.type):
		return speed
	return maxf(speed, rush / Footing.Y)


## À portée, devant Vesper et sans couvert sur le trajet de la balle.
func _in_reach(foe: Body.Foe, _plan: Dictionary) -> bool:
	if foe.pos.y < foe.radius or foe.pos.y > hero.pos.y - 35.0:
		return false
	if Footing.metres(foe.pos).distance_to(Footing.metres(hero.pos)) > Aiming.reach(foe.type) + (Aiming.SLACK if foe.halted else 0.0):
		return false
	var feet := Yard.project(foe.pos).to_vector()
	var spot := Yard.project(hero.pos).to_vector()
	var chest := Yard.chest(spot)
	return not _blocked(&"enemyBullet", Yard.aimed_muzzle(feet, foe.type, chest), feet.y, Vec.new(chest.x, chest.y), spot.y)


## Attente, arme levée, tir. Le tireur d'élite fixe sa ligne dès qu'il vise, et son
## trait la montre ; les autres suivent Vesper jusqu'au départ du coup.
func _take_aim(foe: Body.Foe) -> void:
	var plan: Dictionary = Aiming.TYPES[foe.type]
	if foe.pos.y < foe.radius:
		return
	var fire_in := foe.fire_in - _dt
	if foe.telegraph <= 0.0 and fire_in <= plan.lead:
		if not is_inf(plan.reach) and not _in_reach(foe, plan):
			foe.fire_in = plan.lead
			return
		fire_in = maxf(fire_in, plan.lead - _dt)
		if foe.type == &"sniper":
			var spot := Yard.project(hero.pos)
			foe.aim_line = spot.y
			foe.aim_point = Vec.new(spot.x, spot.y - Yard.height(spot.y, Yard.CHEST))
	foe.fire_in = fire_in
	foe.telegraph = fire_in if fire_in > EPSILON and fire_in <= plan.lead else 0.0
	if fire_in <= EPSILON:
		_fire_foe(foe)
		foe.fire_in = fire_in + Aiming.every(foe)
		foe.rest = plan.after


func _advance(shot: Body.Shot) -> Vec:
	var ray := shot.flight
	var start := ray.point.copy()
	ray.point.x += ray.velocity.x * _dt
	ray.point.y += ray.velocity.y * _dt
	shot.ttl -= _dt
	if fitted:
		shot.line += shot.sink * _dt
		shot.pos = Yard.inverse(Vec.new(ray.point.x, shot.line))
		if shot.weapon and not shot.free and Footing.metres(shot.pos).distance_to(shot.origin) > Arms.reach(shot.weapon):
			shot.ttl = 0.0
		return start
	shot.pos = road.inverse(ray.point)
	return start


## Contact avec le dessin d'une caisse placée entre le tireur et son but. Le but des
## balles ennemies est Vesper, là où il se trouve.
func _contact_crate(start: Vec, shot: Body.Shot, crate: Body) -> float:
	if not fitted:
		return _contact(start, shot, crate)
	var feet := Yard.project(crate.pos).to_vector()
	var goal := Yard.project(hero.pos).y if shot.kind == &"enemyBullet" and shot.relay < 0 and not shot.bounced else shot.goal_line
	if feet.y <= minf(shot.origin_line, goal) or feet.y >= maxf(shot.origin_line, goal):
		return INF
	var plain := crate.boxes.is_empty()
	return Yard.drawn_time(start.to_vector() - feet, shot.flight.point.to_vector() - feet,
		Yard.width(feet.y, &"cover") if plain else Yard.height(feet.y, 1.0), Yard.drawn_radius(shot.radius, shot.line),
		Yard.CRATE if plain else crate.boxes)


func _contact(start: Vec, shot: Body.Shot, target: Body) -> float:
	if fitted:
		var type := (target as Body.Foe).type if target is Body.Foe else target.kind
		var feet := Yard.project(target.pos)
		var end := shot.flight.point
		var when := Yard.impact_time(Vec.new(start.x, shot.line - shot.sink * _dt), Vec.new(end.x, shot.line), feet, type)
		if when == INF or not _within(start, shot, feet, target, when):
			# Passée à côté puis dessinée sur le corps, juste derrière lui : à l'écran, elle
			# le touche. C'est le cas des ennemis volants et de ceux qui se déplacent.
			if target is Body.Foe and shot.kind == &"bullet" and shot.line < feet.y and shot.line > feet.y - 34.0 \
					and _within(start, shot, feet, target, 1.0, .85):
				return 1.0
			return INF
		return when
	var k := road.object_scale(target.pos.y) if target.kind == &"cover" else road.scale(target.pos.y)
	var reach := target.radius * k * (.65 if target.kind == &"hero" else 1.0)
	reach = shot.radius * maxf(.77, road.object_scale(shot.pos.y)) + reach
	return Ballistics.impact_time(start, shot.flight.point, reach, road.project(target.pos))


## La balle, à la fraction `when` du pas, est-elle à hauteur du corps dessiné ? `share`
## vérifie aussi la largeur, en part du corps plein.
func _within(start: Vec, shot: Body.Shot, feet: Vec, target: Body, when: float, share := 0.0) -> bool:
	var type := (target as Body.Foe).type if target is Body.Foe else target.kind
	var end := shot.flight.point
	if share > 0.0 and absf(end.x - feet.x) > Yard.height(feet.y, Yard.SOLID[type]) * share:
		return false
	# Une balle peut passer au-dessus d'un ennemi accroupi.
	var y := lerpf(start.y, end.y, when)
	var tall := Yard.height(feet.y, Yard.TALL[type])
	if target is Body.Foe:
		tall *= 1.0 - .26 * smoothstep(0.0, 1.0, (target as Body.Foe).crouch)
	var low := feet.y - Yard.height(feet.y, Yard.lift(type))
	return y <= low and y >= low - tall


## Contact d'une balle ennemie avec le dessin de Vesper, sur le trajet du pas.
## Vesper bouge aussi : le trajet est pris par rapport à ses pieds.
func _contact_hero(start: Vec, shot: Body.Shot) -> float:
	if hero.hp <= 0.0:
		return INF
	if guard_left > 0.0:
		if finish.graze:
			# Prototype : la balle l'aurait touché, l'esquive tardive remplit la jauge.
			var kept := guard_left
			guard_left = 0.0
			if _contact_hero(start, shot) != INF:
				finish.graze = false
				finish.gain(Finisher.GAUGE.late)
			guard_left = kept
		return INF
	if not fitted:
		return _contact(start, shot, hero)
	var feet := Yard.project(hero.pos)
	var was := _hero_feet if _hero_feet else feet
	var one := start.to_vector() - was.to_vector()
	var two := shot.flight.point.to_vector() - feet.to_vector()
	var low := Skirmish.low(self)
	if low:
		if (shot.line - feet.y) * signf(shot.sink) > 0.0:
			# Elle a franchi sa ligne au-dessus de lui : elle file, sans redescendre sur le dessin.
			shot.ttl = minf(shot.ttl, .04)
			return INF
		# La balle est ramenée dans le repère du corps penché.
		var sunk := Vector2(0.0, Yard.height(feet.y, low.y))
		one = one.rotated(-low.x) - sunk
		two = two.rotated(-low.x) - sunk
	var when := Yard.drawn_time(one, two,
		Yard.width(feet.y, &"hero"), Yard.drawn_radius(shot.radius, shot.line), Yard.FLESH)
	return INF if when != INF and _shielded(shot, feet.y) else when


## Une balle qui passe tout près sans le toucher, puis s'éloigne. Sous la protection d'une roulade,
## l'esquive tardive a déjà sa récompense.
func _graze(start: Vec, shot: Body.Shot) -> void:
	if shot.grazed or guard_left > 0.0 or hero.hp <= 0.0 or dodge_left > 0.0 and dodge_kind == &"slide":
		return
	var feet := Yard.project(hero.pos)
	var was := _hero_feet if _hero_feet else feet
	var near := Yard.drawn_time(start.to_vector() - was.to_vector(), shot.flight.point.to_vector() - feet.to_vector(),
		Yard.width(feet.y, &"hero"), Yard.drawn_radius(shot.radius, shot.line) + float(Skirmish.GRAZE.near), Yard.FLESH) != INF
	if near:
		shot.close = not _shielded(shot, feet.y)
		return
	if not shot.close:
		return
	shot.grazed = true
	if time < _graze_at:
		return
	_graze_at = time + float(Skirmish.GRAZE.every)
	finish.gain(Skirmish.GRAZE.gauge)
	events.append({type = &"graze", pos = hero.pos.copy(), x = start.x})


## Une caisse encore devant la balle l'arrêtera avant la ligne de Vesper.
func _shielded(shot: Body.Shot, line: float) -> bool:
	if cover.is_empty() or shot.line >= line or shot.sink <= 0.0:
		return false
	var ghost := Body.Shot.new()
	ghost.flight = Ballistics.Flight.new()
	ghost.flight.point = shot.flight.point.copy()
	ghost.sink = shot.sink
	ghost.line = shot.line
	ghost.kind = shot.kind
	ghost.radius = shot.radius
	ghost.origin_line = shot.origin_line
	ghost.above = shot.above
	while ghost.line < line:
		var start := ghost.flight.point.copy()
		ghost.flight.point.x += shot.flight.velocity.x * STEP
		ghost.flight.point.y += shot.flight.velocity.y * STEP
		ghost.line += ghost.sink * STEP
		for crate in cover:
			if crate.hp > 0.0 and (ghost.above == -INF or Yard.project(crate.pos).y >= ghost.above) and _contact_crate(start, ghost, crate) != INF:
				return true
	return false


func _hit_cover(start: Vec, shot: Body.Shot, before: float) -> bool:
	if shot.ghost:
		return false
	if shot.fuse >= 0:
		return Power.strike(self, shot)
	var target: Body = null
	var nearest := before
	for crate in cover:
		if crate.sort == &"chained" and not (shot.kind == &"enemyBullet" and Power.dark(self)):
			continue
		if crate.sort in Power.PERCHED or crate.sort == Tomb.SORT or crate.hp <= 0.0 or crate.id == shot.over or crate.id == shot.relay or shot.over_rock and crate.sort == &"steel" or shot.above > -INF and Yard.project(crate.pos).y < shot.above:
			continue
		var when := _contact_crate(start, shot, crate)
		if when < nearest:
			nearest = when
			target = crate
	if not target:
		return false
	_impact(start, shot, target, nearest)
	if target.sort == &"chained":
		# Assis, enchaîné : les balles passent au-dessus, sauf les tirs au jugé dans le noir.
		_hurt_civil(target)
		shot.ttl = 0.0
		return true
	if target.sort == &"civil":
		if shot.kind == &"bullet":
			_hurt_civil(target)
		shot.ttl = 0.0
		return true
	var wreck := float(Skirmish.ASSAULT.wreck) if shot.kind == &"enemyBullet" and Skirmish.assault(self) else 1.0
	_damage_cover(target, shot.damage * wreck * (Skirmish.WALL.get(shot.weapon, 1.0) if tactic else 1.0))
	if target.sort == Ricochet.SORT and target.hp <= 0.0 and shot.weapon in Ricochet.PELLETS:
		target.hp = .01
		Ricochet.damage(self, target, 1.0, true)
	shot.ttl = 0.0
	return true


## Un civil touché par Vesper : crédits perdus et jauge vidée ; au troisième coup il tombe, mission ratée.
const CIVIL := {credits = 20, hits = 3.0, margin = 24.0}


func _hurt_civil(target: Body) -> void:
	civil_hits += 1
	target.hp = maxf(0.0, target.hp - 1.0)
	credits = maxi(0, credits - int(CIVIL.credits))
	finish.gauge = 0.0
	combo = 0
	events.append({type = &"civil_hit", pos = target.pos.copy(), fallen = target.hp <= 0.0})
	if target.hp <= 0.0:
		civil_lost = true


func _damage_cover(target: Body, damage: float, fuse := 0.0) -> void:
	if target.sort in [&"steel", &"civil", &"chained", Tomb.SORT] or target.sort == Baron.VALVE and not Baron.valve_live(self):
		return
	target.hp = maxf(0.0, target.hp - damage)
	if target.hp == 0.0:
		events.append({type = &"cover_break", pos = target.pos.copy(), radius = target.radius, sort = target.sort})
		if tactic and target.sort == &"barrel":
			_fuses.append([target.pos.copy(), time + fuse])
		elif tactic and target.sort == Power.SORT:
			Water.shock(self, target.pos)
			Power.cut(self, target.pos)
		elif tactic and target.sort == Water.SORT:
			Water.burst(self, target.pos)
		elif tactic and target.sort == Baron.VALVE:
			Baron.open_valve(self, target.pos)


func _impact(start: Vec, shot: Body.Shot, target: Body, fraction: float) -> void:
	var ray := shot.flight
	var point := Vec.new(start.x + (ray.point.x - start.x) * fraction, start.y + (ray.point.y - start.y) * fraction)
	if fitted and target == hero and _hero_feet:
		# Vesper finit son pas après le contact : l'éclat reste sur son corps.
		var feet := Yard.project(hero.pos)
		point.x += (feet.x - _hero_feet.x) * (1.0 - fraction)
		point.y += (feet.y - _hero_feet.y) * (1.0 - fraction)
	target.impact_at = time
	var middle := Yard.project(target.pos).x if fitted else road.project(target.pos).x
	target.impact_side = clampf((middle - point.x) / target.radius, -1.0, 1.0)
	events.append({type = &"impact", shot = shot.id, point = point, kind = target.kind, target = target,
		metal = target is Body.Foe and (target as Body.Foe).type != &"bandit"})


## Abattus de l'instant : [ennemi, salve, date]. Les plombs de cette salve s'y arrêtent.
var _felled: Array = []


func _update_shots(frozen := false) -> void:
	_felled = _felled.filter(func(f: Array) -> bool: return time - f[2] < .4)
	for shot: Body.Shot in ([] if frozen else shots):
		var start := _advance(shot)
		if shot.ttl <= 0.0:
			continue
		if shot.relay >= 0 and _arrived(shot):
			if not Ricochet.bounce(self, shot):
				shot.ttl = 0.0
			continue
		var best: Body.Foe = null
		var best_time := INF
		for foe in foes:
			if foe.hp <= 0.0 or foe.freed > 0.0 or foe.pos.y < 0.0 or foe.id == shot.pierced or shot.free and chased and foe.id not in chased:
				continue
			var when := _contact(start, shot, foe)
			if when < best_time:
				best = foe
				best_time = when
		var spent: Body.Foe = null
		for fallen: Array in _felled:
			if fallen[1] == shot.volley and (fallen[0] as Body.Foe).id != shot.pierced:
				var when := _contact(start, shot, fallen[0])
				if when < best_time:
					spent = fallen[0]
					best_time = when
		if _hit_cover(start, shot, best_time):
			continue
		if spent:
			# Déjà abattu : ni dégât, ni score.
			_impact(start, shot, spent, best_time)
			shot.ttl = 0.0
			continue
		if best:
			_impact(start, shot, best, best_time)
			if shot.bounced:
				events.append({type = &"glass_strike", foe = best})
				if best.type == Veuve.TYPE:
					Veuve.shaken(self, best)
			_damage_foe(best, shot.damage * (1.0 + hero_power.get(shot.weapon, 0.0)) * (Arms.power(shot.weapon, Footing.metres(best.pos).distance_to(shot.origin)) if fitted else 1.0) * (Skirmish.wound(best.type, shot.weapon) * Gatling.armour(best, shot.weapon) if tactic else 1.0))
			if fitted and best.hp <= 0.0 and best.type != &"explosive":
				_felled.append([best, shot.volley, time])
			if shot.pierce > 0:
				shot.pierce = 0
				shot.pierced = best.id
			else:
				shot.ttl = 0.0
	for shot in foe_shots:
		var start := _advance(shot)
		if shot.ttl <= 0.0:
			continue
		if shot.relay >= 0 and _arrived(shot):
			# `then_foe` à -2 : le tir visait la paroi elle-même.
			if shot.then_foe == -2:
				var pane := Ricochet.find(self, shot.relay)
				if pane:
					Ricochet.damage(self, pane, shot.damage)
				shot.ttl = 0.0
			elif not Ricochet.bounce(self, shot):
				shot.ttl = 0.0
			continue
		var when := _contact_hero(start, shot)
		if not _hit_cover(start, shot, when) and when != INF:
			_impact(start, shot, hero, when)
			_damage_hero(shot.damage)
			shot.ttl = 0.0
		elif tactic and fitted and shot.ttl > 0.0 and when == INF:
			_graze(start, shot)
	_hero_feet = Yard.project(hero.pos)
	shots.assign(shots.filter(_in_bounds))
	foe_shots.assign(foe_shots.filter(_in_bounds))


## La balle a-t-elle atteint sa paroi ?
func _arrived(shot: Body.Shot) -> bool:
	var ray := shot.flight
	return (ray.point.x - shot.relay_at.x) * ray.velocity.x + (ray.point.y - shot.relay_at.y) * ray.velocity.y >= 0.0


func _in_bounds(shot: Body.Shot) -> bool:
	var p := shot.flight.point
	if fitted:
		return shot.ttl > 0.0 and p.x > -20.0 and p.x < 420.0 and shot.line > Yard.BACK - 6.0 and p.y < 700.0 + MAX_FOREGROUND + 20.0
	return shot.ttl > 0.0 and p.x > -20.0 and p.x < 420.0 \
		and p.y > road.project(Vec.new(200.0, 0.0)).y - 30.0 and p.y < 700.0 + MAX_FOREGROUND + 20.0


# --------------------------------------------------------------------- dégâts

func _damage_foe(foe: Body.Foe, damage: float) -> void:
	if tactic:
		if foe.freed > 0.0 or Sewn.release(self, foe):
			return
		damage *= Cole.factor(foe) * Vane.factor(foe) * Veuve.factor(foe) * Sloane.factor(self, foe) * Baron.factor(self, foe)
		if damage <= 0.0:
			events.append({type = &"glass_stop", foe = foe})
			return
	foe.hp = maxf(minf(foe.hp, Baron.floor_of(self, foe)), foe.hp - damage)
	if foe.type == &"cavalier" and foe.hp <= foe.max_hp * Vane.FOOT:
		foe.hp = ceilf(foe.max_hp * Vane.FOOT)
		foe.hurt_at = time
		Vane.dismount(self, foe)
		return
	if foe.hp > 0.0:
		foe.hurt_at = time
		if foe.kind == &"boss":
			var ratio := foe.hp / foe.max_hp
			var stage := 3 if ratio <= 1.0 / 3.0 else 2 if ratio <= 2.0 / 3.0 else 1
			if stage > foe.phase:
				foe.phase = stage
				foe.fire_in = .75
				foe.telegraph = 0.0
				events.append({type = &"boss_phase", foe = foe, phase = stage})
		return
	kills += 1
	if tactic:
		ammo.gain()
		finish.killed(self, foe)
		if foe.id == target_id:
			target_id = -1
			_eager = Skirmish.on_fall == &"next"
	var bonus := 0 if combo < 2 else int(_round(foe.score * minf(combo * .05, .4)))
	score += foe.score + bonus
	xp += foe.xp
	credits += FOES[foe.type].credits
	combo += 1
	max_combo = maxi(max_combo, combo)
	combo_timer = 2.0
	events.append({type = &"kill", foe = foe})
	if foe.kind == &"boss":
		return
	if foe.type == &"explosive":
		_explode(foe)
	var drop := _rng.next()
	if drop < .24:
		_drop(foe.pos, &"health", 20.0)
	elif drop < .39:
		_drop(foe.pos, &"xp", 40.0)
	elif drop < .49:
		_drop(foe.pos, &"credits", 12.0)


func _damage_hero(raw: float) -> void:
	if guard_left > 0.0:
		return
	var impact := maxf(0.0, raw * (Skirmish.VETERAN.harm if veteran else 1.0) * foe_harm - hero_armor)
	var absorbed := minf(shield, impact)
	shield -= absorbed
	if impact > 0.0:
		_regen_at = time + 3.0
	hero.hp = maxf(0.0, hero.hp - (impact - absorbed))
	if hero.hp <= 0.0 and lifeline:
		lifeline = false
		hero.hp = 1.0
		guard_left = 1.5
		events.append({type = &"lifeline"})
	combo = 0
	combo_timer = 0.0
	events.append({type = &"hero_hit", damage = impact - absorbed, absorbed = absorbed})


func _drop(pos: Vec, kind: StringName, value: float) -> void:
	var item := Body.Loot.new()
	_enlist(item, kind, pos.copy(), 12.0, 1.0)
	item.vel.y = 112.0
	item.value = value
	loot.append(item)


func _update_loot() -> void:
	for item in loot:
		item.ttl -= _dt
		if item.ttl <= 0.0:
			continue
		var dx := hero.pos.x - item.pos.x
		var dy := hero.pos.y - item.pos.y
		var gap := Vec.span(dx, dy)
		if hero.hp > 0.0 and gap > 0.0 and gap < 96.0:
			var travel := minf(gap, 230.0 * _dt)
			item.pos.x += dx / gap * travel
			item.pos.y += dy / gap * travel
		else:
			item.pos.y += item.vel.y * _dt
		if hero.hp <= 0.0 or item.pos.y >= config.height + 20.0 \
				or not Vec.overlap(item.pos, item.radius, hero.pos, hero.radius):
			continue
		match item.kind:
			&"health": hero.hp = minf(hero.max_hp, hero.hp + item.value)
			&"xp": xp += int(item.value)
			&"credits": credits += int(item.value)
		item.ttl = 0.0
		events.append({type = &"pickup", kind = item.kind, pos = item.pos.copy()})
	loot.assign(loot.filter(func(item: Body.Loot) -> bool: return item.ttl > 0.0 and item.pos.y < config.height + 20.0))


# ------------------------------------------------------- Duel et pouvoir spécial

func special() -> bool:
	if tactic:
		return finish.start(self)
	if phase != &"playing" or special_cooldown > 0.0:
		return false
	special_cooldown = SPECIAL_COOLDOWN - maxi(0, _cyber - 1)
	_special_pending = true
	return true


func _apply_special() -> void:
	_special_pending = false
	var reach := SPECIAL_RADIUS + _cyber * 24.0
	events.append({type = &"special", pos = hero.pos.copy(), radius = reach})
	foe_shots.assign(foe_shots.filter(func(shot: Body.Shot) -> bool: return not Vec.overlap(hero.pos, reach, shot.pos, shot.radius)))
	for foe: Body.Foe in foes.duplicate():
		if foe.hp > 0.0 and foe.pos.y >= 0.0 and Vec.overlap(hero.pos, reach, foe.pos, foe.radius):
			_damage_foe(foe, 3.0 * hero_damage + 22.0 + _cyber * 12.0)


func start_duel() -> bool:
	if tactic:
		return finish.start(self)
	if phase != &"playing" or duel_left > 0.0 or duel_cooldown > 0.0:
		return false
	duel_left = duel_duration
	duel_cooldown = duel_cooldown_max
	_duel_extension = 1.2 if _deadeye >= 2 else 0.0
	_duel_kills = 0
	_duel_hits.clear()
	marked.clear()
	_early.append({type = &"duel_start"})
	return true


func _markable(foe: Body.Foe) -> bool:
	return _selectable(foe) and not _duel_hits.has(foe.id)


## Marque l'ennemi le plus proche d'un point de la simulation.
func mark_target(point: Vec) -> bool:
	var target: Body.Foe = null
	var nearest := INF
	for foe in foes:
		if not _markable(foe):
			continue
		var gap := Vec.span(foe.pos.x - point.x, foe.pos.y - point.y)
		if gap <= foe.radius + MARK_REACH and gap < nearest:
			target = foe
			nearest = gap
	return mark(target)


func mark(target: Body.Foe) -> bool:
	if phase != &"playing" or duel_left <= 0.0 or finish.kind == &"scope" or not target or not _markable(target) or target.id in marked or tactic and marked.size() >= Finisher.VERDICT.marks:
		return false
	if tactic and screen(target):
		_early.append({type = &"mark_denied", foe = target})
		return false
	marked.append(target.id)
	_early.append({type = &"mark", foe = target})
	if tactic:
		finish.chosen(self)
		return true
	if _deadeye >= 3:
		for foe in foes:
			if foe != target and _markable(foe) and foe.id not in marked \
					and Vec.span(target.pos.x - foe.pos.x, target.pos.y - foe.pos.y) <= 68.0:
				marked.append(foe.id)
				_early.append({type = &"mark", foe = foe})
				break
	return true


func _resolve_duel() -> void:
	if tactic:
		finish.fan(self)
		return
	var damage := _round(maxf(120.0, 8.0 * shot_damage()) * (1.0 + _deadeye * .08))
	var before := kills
	var queued := marked.duplicate()
	if fitted and Showdown.varied and weapon != &"revolver":
		var effect := Showdown.of(weapon)
		events.append({type = &"showdown", weapon = weapon, pos = hero.pos.copy()})
		match weapon:
			&"dual":
				chased.assign(queued)
				rush_left = effect.time if queued else 0.0
				queued.clear()
			&"shotgun": _blast(effect)
			&"carbine":
				_pierce(effect, queued, damage)
				pierce_left = effect.time
		damage = _round(damage * effect.marked)
	for id: int in queued:
		for foe in foes:
			if foe.id != id or foe.hp <= 0.0:
				continue
			_duel_hits[id] = true
			events.append({type = &"critical", foe = foe, damage = damage})
			_damage_foe(foe, damage)
			if foe.hp == 0.0 and _deadeye >= 1:
				_ricochet(foe, queued, damage)
			break
	marked.clear()
	var gained := kills - before
	if gained > 0:
		score += 50 * (gained - (1 if _duel_kills == 0 else 0))
		_duel_kills += gained
		if _deadeye > 0:
			duel_cooldown = maxf(0.0, duel_cooldown - gained * .75)
		if _duel_extension > 0.0 and foes.any(func(foe: Body.Foe) -> bool: return foe.hp > 0.0 and not _duel_hits.has(foe.id)):
			duel_left = minf(_duel_extension, gained * .4)
			_duel_extension = maxf(0.0, _duel_extension - duel_left)
			return
	events.append({type = &"duel_end", bonus = maxi(0, _duel_kills - 1) * 50})


## Décharge du fusil à pompe, tout autour de Vesper.
func _blast(effect: Dictionary) -> void:
	var from := Footing.metres(hero.pos)
	for crate in cover:
		if crate.hp > 0.0 and Footing.metres(crate.pos).distance_to(from) <= effect.cover:
			_damage_cover(crate, crate.hp)
	for foe: Body.Foe in foes.duplicate():
		if foe.hp <= 0.0 or foe.pos.y < 0.0:
			continue
		var gap := Footing.metres(foe.pos) - from
		if gap.length() > effect.reach:
			continue
		_damage_foe(foe, _round(shot_damage() / WEAPONS[weapon].damage * effect.damage))
		if foe.hp > 0.0 and foe.type not in [&"boss", &"marshal", &"cavalier"]:
			var to: Vector2 = Footing.metres(foe.pos) + gap.normalized() * float(effect.push)
			foe.pos = Vec.new(clampf(to.x / Footing.X, foe.radius, config.width - foe.radius), maxf(foe.radius, to.y / Footing.Y))
			foe.telegraph = 0.0
			foe.fire_in = maxf(foe.fire_in, .8)


## Trait de la carabine : ceux qu'il croise, devant ou derrière la cible.
func _pierce(effect: Dictionary, queued: Array[int], damage: float) -> void:
	var from := Footing.metres(hero.pos)
	var struck := {}
	for id in queued:
		for target in foes:
			if target.id != id or target.hp <= 0.0:
				continue
			var way := (Footing.metres(target.pos) - from).normalized()
			events.append({type = &"duel_ray", foe = target})
			for foe in foes:
				var gap := Footing.metres(foe.pos) - from
				if foe.id not in queued and foe.hp > 0.0 and foe.pos.y >= 0.0 and gap.dot(way) > 0.0 and absf(gap.cross(way)) <= effect.width:
					struck[foe] = true
	for foe: Body.Foe in struck:
		_duel_hits[foe.id] = true
		_damage_foe(foe, _round(damage * effect.through))


func _ricochet(origin: Body.Foe, queued: Array[int], damage: float) -> void:
	var target: Body.Foe = null
	var nearest := 125.0
	for foe in foes:
		if foe.hp <= 0.0 or foe.pos.y < 0.0 or foe.id in queued or _duel_hits.has(foe.id):
			continue
		var gap := Vec.span(foe.pos.x - origin.pos.x, foe.pos.y - origin.pos.y)
		if gap < nearest:
			nearest = gap
			target = foe
	if target:
		_duel_hits[target.id] = true
		events.append({type = &"ricochet", from = origin, foe = target})
		_damage_foe(target, _round(damage * .48))


# ------------------------------------------------------------------------ pas

## Un pas de 1/60 s. La fin du Duel le coupe en deux, comme dans update().
func step() -> void:
	if phase != &"playing":
		return
	if fitted:
		_release_hero()
	events = _early
	_early = []
	var left := STEP
	while true:
		var part := minf(left, duel_left) if duel_left > 0.0 else left
		_advance_all(part)
		left -= part
		if left <= EPSILON or phase != &"playing":
			break
	cover.assign(cover.filter(func(crate: Body) -> bool: return crate.hp > 0.0))


static func _settle(value: float) -> float:
	return 0.0 if value < EPSILON else value


func _advance_all(real: float) -> void:
	var dueling := duel_left > 0.0
	_dt = real * (Finisher.SCOPE.slow if finish.kind == &"scope" else DUEL_TIME_SCALE) if dueling else real
	if tactic:
		if eased():
			_dt = real * Skirmish.WHEEL.slow
			calm = _settle(calm - real)
		elif finish.kind == &"echo":
			_dt = real * Finisher.ECHO.slow
		elif not browsing:
			calm = minf(Skirmish.WHEEL.full, calm + real * Skirmish.WHEEL.back)
	duel_cooldown = _settle(duel_cooldown - real)
	duel_left = _settle(duel_left - real)
	time += _dt
	if _cyber >= 3 and time >= _regen_at:
		shield = minf(max_shield, shield + _dt * 7.0)
	special_cooldown = _settle(special_cooldown - _dt)
	swap_left = _settle(swap_left - _dt)
	if duel_left <= 0.0:
		rush_left = _settle(rush_left - _dt) if chased else 0.0
		pierce_left = _settle(pierce_left - _dt)
	combo_timer = maxf(0.0, combo_timer - _dt)
	if combo_timer <= EPSILON:
		combo = 0
	if _special_pending:
		_apply_special()
	var before := foes.map(func(foe: Body.Foe) -> Vector2: return Footing.metres(foe.pos)) if fitted else []
	for foe in foes:
		if foe.hp > 0.0:
			_update_foe(foe)
	if tactic:
		Skirmish.arrive(self, _dt)
	else:
		Spacing.separate(foes, cover, road, config.width, _dt)
	for i in before.size():
		_skirt(foes[i], before[i])
	# Les ennemis viennent de se décaler : le tir part du canon à sa vraie place.
	for salvo: Array in _volley:
		_fire_drawn(salvo[0], salvo[1])
	_volley.clear()
	var alive := chased.size() if rushing() else 0
	_update_shots(dueling)
	if alive and _deadeye > 0:
		# Comme pour les tirs critiques, une cible abattue recharge le Duel.
		alive -= foes.filter(func(foe: Body.Foe) -> bool: return foe.id in chased and foe.hp > 0.0).size()
		duel_cooldown = maxf(0.0, duel_cooldown - alive * .75)
	if dueling and duel_left == 0.0 and hero.hp > 0.0:
		_resolve_duel()
	elif tactic:
		finish.update(self, _dt)
	for foe in foes:
		if foe.hp <= 0.0 or foe.pos.y < 0.0 or hero.hp <= 0.0 or not Vec.overlap(foe.pos, foe.radius, hero.pos, hero.radius):
			continue
		if foe.type == &"explosive":
			foe.hp = 0.0
			_explode(foe)
			continue
		if foe.kind == &"boss" or foe.type in [&"marshal", &"gatling", &"cavalier", &"vane", &"veuve", &"sloane", &"baron"]:
			if foe.contact_ready > time:
				continue
			foe.contact_ready = time + .7
		else:
			foe.hp = 0.0
			events.append({type = &"contact", foe = foe})
		_damage_hero(config.enemy_damage)
	foes.assign(foes.filter(func(foe: Body.Foe) -> bool: return foe.hp > 0.0 and (foe.kind == &"boss" or foe.pos.y < config.height + foe.radius)))
	marked.assign(marked.filter(func(id: int) -> bool: return foes.any(func(foe: Body.Foe) -> bool: return foe.id == id)))
	chased.assign(chased.filter(func(id: int) -> bool: return foes.any(func(foe: Body.Foe) -> bool: return foe.id == id)))
	if target_id >= 0 and not foes.any(func(foe: Body.Foe) -> bool: return foe.id == target_id):
		target_id = -1
	_update_loot()
	if tactic:
		_update_dodge(_dt)
		_update_duck(_dt)
		for fuse: Array in _fuses.duplicate():
			if time >= fuse[1]:
				_fuses.erase(fuse)
				Skirmish.burst(self, fuse[0])
		Gas.update(self, _dt)
		Heat.update(self, _dt)
		Power.update(self, _dt)
		Water.update(self, _dt)
		Baron.burn(self, _dt)
		Ally.update(self, _dt)
		Veuve.distant(self, _dt)
		_retarget()
		ammo.now = time
		ammo.sheltered = Skirmish.shelter(self) != null
		ammo.tick(weapon, _dt)
		if ammo.dry(weapon) and carried.has(&"revolver"):
			_stowed[weapon] = [_fire_timer, time]
			weapon = &"revolver"
			ammo.put_away()
			swap_left = SWAP
			events.append({type = &"swap", weapon = weapon})
			events.append({type = &"dry"})
	if hero.hp <= 0.0 or civil_lost:
		phase = &"gameOver"
	elif to_spawn == 0 and foes.is_empty() and arrivals.is_empty():
		phase = &"levelComplete"
	else:
		if weapon != &"shotgun":
			pump_start = -INF
			_pump_step = 0
		if _pump_step == 1 and time >= pump_start + pump_span * PUMP_OPEN - EPSILON:
			_pump_step = 2
			events.append({type = &"pump_eject", at = time, x = Yard.project(hero.pos).x})
		if _pump_step == 2 and time >= pump_start + pump_span * PUMP_CLOSED - EPSILON:
			_pump_step = 0
			events.append({type = &"pump_close", x = Yard.project(hero.pos).x})
		_update_spawn()
		_face(hero_goal())
		if not dueling:
			_fire_timer += _dt
			var interval := 1.0 / shot_rate()
			while _fire_timer + EPSILON >= interval:
				if swap_left > 0.0 or _holds() or _civil_ahead() or tactic and (finish.busy() or dodge_kind == &"roll" or ducked > Skirmish.DUCK.up or turned_away() or walled() or weapon == Sloane.locked(self) or not (ammo.ready(weapon) and (aimed_foe() or not is_nan(_free_aim)))):
					# Prêt à tirer dès qu'une cible se présente.
					_fire_timer = interval
					break
				_fire_timer -= interval
				_fire_hero()
	if phase != &"playing":
		duel_left = 0.0
		marked.clear()
