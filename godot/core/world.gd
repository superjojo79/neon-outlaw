class_name World
extends RefCounted
## Règles du combat, d'après src/core/world.ts. Aucun nœud, aucun affichage.
## Avancer uniquement par step(), toujours de STEP.

const STEP := 1.0 / 60.0
const EPSILON := 1e-9
const AUTO_ARC := .45
const CHOSEN_ARC := 2.0
const BULLET_SPEED := 700.0
const BULLET_TTL := 1.5
const MAX_FOREGROUND := 72.0
const FOES := {
	&"bandit": {radius = 16.0, hp = 1.0, speed = 1.0, score = 100, xp = 50, credits = 10, interval = 2.8},
	&"robot": {radius = 19.0, hp = 1.35, speed = .75, score = 150, xp = 65, credits = 14, interval = 3.2},
}

var config: Dictionary
var road := Perspective.new()
## Tirs et contacts dans la géométrie dessinée, voir Yard. Faux : ceux du jeu
## d'origine, pour la comparaison avec le moteur TypeScript.
var fitted := false
var hero: Body
var hero_damage := 12.0
var hero_rate := 4.0
var hero_speed := 260.0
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

var _rng: Rng
var _next_id := 1
var _spawn_timer := 0.0
var _volley: Array = []
var _hero_feet: Vec      # pieds de Vesper au pas précédent, à l'écran
var _fire_timer := 0.0


func _init(level: Dictionary = Level.NEON_LINE, source := Level.SEED) -> void:
	config = level
	_rng = Rng.new(source)
	to_spawn = level.total
	wave_count = maxi(1, ceili(float(level.total) / level.wave_size))
	hero = Body.new()
	_enlist(hero, &"hero", Vec.new(level.width / 2.0, level.height - 80.0), 18.0, 100.0)
	for spot: Array in level.cover:
		var crate := Body.new()
		_enlist(crate, &"cover", Vec.new(spot[0], spot[1]), 23.0, 46.0)
		cover.append(crate)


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
	if phase != &"playing":
		return
	hero.pos.x = clampf(hero.pos.x + dx, hero.radius, config.width - hero.radius)
	hero.pos.y = clampf(hero.pos.y + dy, hero.radius, config.height - hero.radius)


func follow_target(point: Vec) -> void:
	var dx := clampf(point.x, hero.radius, config.width - hero.radius) - hero.pos.x
	var dy := clampf(point.y, hero.radius, config.height - hero.radius) - hero.pos.y
	var gap := Vec.span(dx, dy)
	if gap == 0.0:
		return
	var k := minf(1.0, hero_speed * STEP / gap)
	move_hero(dx * k, dy * k)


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


func _selectable(foe: Body.Foe) -> bool:
	return foe.hp > 0.0 and foe.pos.y >= 0.0 and foe.pos.y <= config.height


# ------------------------------------------------------------------- arrivées

func _spawn() -> void:
	var type: StringName = _rng.pick(config.types)
	var stats: Dictionary = FOES[type]
	var foe := Body.Foe.new()
	var speed: float = config.enemy_speed * stats.speed * _rng.between(.9, 1.1)
	var radius: float = stats.radius
	var width: float = config.width
	var random_x := _rng.between(radius + 12.0, width - radius - 12.0)
	var index: int = (config.total - to_spawn) % int(config.wave_size)
	var lane := clampf([.2, .4, .6, .8][index % 4] * width + (random_x / width - .5) * 55.0, radius, width - radius)
	var x := Spacing.approach_lane(lane, radius, foes, width)
	_enlist(foe, &"enemy", Vec.new(x, -radius), radius, ceilf(config.enemy_hp * stats.hp))
	foe.type = type
	foe.speed = speed
	foe.vel.y = speed
	foe.score = stats.score
	foe.xp = stats.xp
	foe.origin_x = x
	foe.fire_in = _rng.between(1.0, 3.0)
	foes.append(foe)


func _update_spawn() -> void:
	if to_spawn == 0:
		return
	_spawn_timer += STEP
	var interval: float = 1.0 / config.spawn_rate
	while _spawn_timer + EPSILON >= interval and to_spawn > 0:
		_spawn_timer -= interval
		var spawned: int = config.total - to_spawn
		@warning_ignore("integer_division")
		var next_wave: int = 1 + spawned / int(config.wave_size)
		if next_wave != wave:
			wave = next_wave
			events.append({type = &"wave"})
		_spawn()
		to_spawn -= 1
		if to_spawn > 0 and (spawned + 1) % int(config.wave_size) == 0:
			_spawn_timer -= 1.65


# ----------------------------------------------------------------------- tirs

func hero_muzzle() -> Vec:
	return Ballistics.muzzle(road.project(hero.pos), hero.radius * road.hero_scale(hero.pos.y), &"revolver")


func foe_muzzle(foe: Body.Foe) -> Vec:
	return Ballistics.muzzle(road.project(foe.pos), foe.radius * road.scale(foe.pos.y), foe.type)


func _fire_hero() -> void:
	if fitted:
		_aim_drawn()
		return
	var tip := hero_muzzle()
	var angle := 0.0
	var chosen := false
	for foe in foes:
		if foe.id != target_id or not _selectable(foe):
			continue
		var point := road.project(foe.pos)
		var side := atan2(point.x - tip.x, tip.y - point.y)
		if absf(side) <= CHOSEN_ARC:
			angle = clampf(side, -CHOSEN_ARC, CHOSEN_ARC)
			chosen = true
	if not chosen:
		var foe := _auto_target()
		if foe:
			var point := road.project(foe.pos)
			angle = clampf(atan2(point.x - tip.x, tip.y - point.y), -AUTO_ARC, AUTO_ARC)
	hero.fired_at = time
	var damage := _round(hero_damage)
	_shoot(shots, &"bullet", tip, PI - angle, BULLET_SPEED, 7.0 if damage >= 17.0 else 5.0, damage, BULLET_TTL)


func _aim_drawn() -> void:
	var target: Body.Foe = null
	for foe in foes:
		if foe.id == target_id and _selectable(foe):
			target = foe
	if not target:
		target = _auto_target()
	hero.fired_at = time
	var feet := Yard.project(hero.pos)
	var tip := Vec.new(0, 0)
	var at := Yard.muzzle(feet.to_vector(), &"hero")
	tip.x = at.x
	tip.y = at.y
	# Sans cible, tir droit vers le fond.
	var line := Yard.BACK
	var goal := Vec.new(tip.x, line - Yard.height(line, Yard.CHEST))
	var before := road.project(Vec.new(200.0, 0.0))
	before.x = hero_muzzle().x
	if target:
		var spot := Yard.project(target.pos)
		line = spot.y
		goal = Vec.new(spot.x, line - Yard.height(line, Yard.CHEST))
		before = road.project(target.pos)
	var damage := _round(hero_damage)
	_shoot_drawn(shots, &"bullet", hero, tip, goal, line, hero_muzzle(), before, BULLET_SPEED,
		7.0 if damage >= 17.0 else 5.0, damage, BULLET_TTL)


## Tir droit de `tip` vers `goal`, posé sur la ligne `line`. La vitesse donne le
## même temps de vol que dans le jeu d'origine, de `old_tip` à `old_goal`.
func _shoot_drawn(list: Array[Body.Shot], kind: StringName, owner: Body, tip: Vec, goal: Vec, line: float,
		old_tip: Vec, old_goal: Vec, speed: float, radius: float, damage: float, ttl: float) -> void:
	var gap := maxf(1.0, Vec.span(goal.x - tip.x, goal.y - tip.y))
	var old_gap := maxf(20.0, Vec.span(old_goal.x - old_tip.x, old_goal.y - old_tip.y))
	var pace := clampf(gap / old_gap, .45, 1.2)
	_shoot(list, kind, tip, atan2(goal.x - tip.x, goal.y - tip.y), speed * pace, radius, damage, ttl)
	var shot := list[-1]
	shot.line = Yard.project(owner.pos).y
	shot.sink = (line - shot.line) * speed * .62 * pace / gap
	shot.pos = Yard.inverse(Vec.new(tip.x, shot.line))


func _auto_target() -> Body.Foe:
	var target: Body.Foe = null
	var closest := INF
	for foe in foes:
		var dy := hero.pos.y - hero.radius - foe.pos.y
		if foe.hp <= 0.0 or foe.pos.y < 0.0 or dy < 45.0 or absf(foe.pos.x - hero.pos.x) > 40.0 or dy >= closest:
			continue
		closest = dy
		target = foe
	return target


func _shoot(list: Array[Body.Shot], kind: StringName, tip: Vec, angle: float, speed: float,
		radius: float, damage: float, ttl: float) -> void:
	var shot := Body.Shot.new()
	_enlist(shot, kind, road.inverse(tip), radius, 1.0)
	shot.flight = Ballistics.flight(tip, angle, speed)
	shot.damage = damage
	shot.ttl = ttl
	list.append(shot)


func _fire_foe(foe: Body.Foe) -> void:
	foe.fired_at = time
	var tip := foe_muzzle(foe)
	if fitted:
		_volley.append([foe, tip])
		events.append({type = &"foe_fire"})
		return
	for angle: float in ([-.14, .14] if foe.type == &"robot" else [0.0]):
		_shoot(foe_shots, &"enemyBullet", tip, angle, 245.0, 6.0, config.enemy_damage, 4.0)
	events.append({type = &"foe_fire"})


## Comme à l'origine, les ennemis tirent droit devant eux, sans viser Vesper.
func _fire_drawn(foe: Body.Foe, old_tip: Vec) -> void:
	var at := Yard.muzzle(Yard.project(foe.pos).to_vector(), foe.type)
	var line := Yard.project(hero.pos).y
	var drop := maxf(10.0, line - Yard.height(line, Yard.CHEST) - at.y)
	var old_drop := road.project(hero.pos).y - old_tip.y
	for angle: float in ([-.14, .14] if foe.type == &"robot" else [0.0]):
		_shoot_drawn(foe_shots, &"enemyBullet", foe, Vec.new(at.x, at.y), Vec.new(at.x + tan(angle) * drop, at.y + drop), line,
			old_tip, Vec.new(old_tip.x + tan(angle) * old_drop, old_tip.y + old_drop), 245.0, 6.0, config.enemy_damage, 4.0)


func _update_foe(foe: Body.Foe) -> void:
	foe.age += STEP
	Tactics.move_ground(foe, foes, cover, hero, config.width, STEP)
	if foe.sheltered:
		foe.telegraph = 0.0
		return
	if foe.pos.y < foe.radius or foe.pos.y > hero.pos.y - 35.0:
		return
	var fire_in := foe.fire_in - STEP
	foe.fire_in = fire_in
	foe.telegraph = fire_in if fire_in > 0.0 and fire_in <= .2 else 0.0
	if fire_in <= EPSILON:
		_fire_foe(foe)
		foe.fire_in = fire_in + FOES[foe.type].interval


func _advance(shot: Body.Shot) -> Vec:
	var ray := shot.flight
	var start := ray.point.copy()
	ray.point.x += ray.velocity.x * STEP
	ray.point.y += ray.velocity.y * STEP
	shot.ttl -= STEP
	if fitted:
		shot.line += shot.sink * STEP
		shot.pos = Yard.inverse(Vec.new(ray.point.x, shot.line))
		return start
	shot.pos = road.inverse(ray.point)
	return start


func _contact(start: Vec, shot: Body.Shot, target: Body) -> float:
	if fitted:
		var type := (target as Body.Foe).type if target is Body.Foe else target.kind
		var feet := Yard.project(target.pos)
		var end := shot.flight.point
		var when := Yard.impact_time(Vec.new(start.x, shot.line - shot.sink * STEP), Vec.new(end.x, shot.line), feet, type)
		if when == INF:
			return INF
		# Une balle peut passer au-dessus d'une caisse ou d'un ennemi accroupi.
		var y := lerpf(start.y, end.y, when)
		var tall := Yard.height(feet.y, Yard.TALL[type])
		if target is Body.Foe:
			tall *= 1.0 - .26 * smoothstep(0.0, 1.0, (target as Body.Foe).crouch)
		return when if y <= feet.y and y >= feet.y - tall else INF
	var k := road.object_scale(target.pos.y) if target.kind == &"cover" else road.scale(target.pos.y)
	var reach := target.radius * k * (.65 if target.kind == &"hero" else 1.0)
	reach = shot.radius * maxf(.77, road.object_scale(shot.pos.y)) + reach
	return Ballistics.impact_time(start, shot.flight.point, reach, road.project(target.pos))


## Contact d'une balle ennemie avec le dessin de Vesper, sur le trajet du pas.
## Vesper bouge aussi : le trajet est pris par rapport à ses pieds.
func _contact_hero(start: Vec, shot: Body.Shot) -> float:
	if hero.hp <= 0.0:
		return INF
	if not fitted:
		return _contact(start, shot, hero)
	var feet := Yard.project(hero.pos)
	var was := _hero_feet if _hero_feet else feet
	var when := Yard.flesh_time(start.to_vector() - was.to_vector(), shot.flight.point.to_vector() - feet.to_vector(),
		feet.y, Yard.drawn_radius(shot.radius, shot.line))
	return INF if when != INF and _shielded(shot, feet.y) else when


## Une caisse encore devant la balle l'arrêtera avant la ligne de Vesper.
func _shielded(shot: Body.Shot, line: float) -> bool:
	if cover.is_empty() or shot.line >= line or shot.sink <= 0.0:
		return false
	var ghost := Body.Shot.new()
	ghost.flight = Ballistics.Flight.new()
	ghost.flight.point = shot.flight.point.copy()
	ghost.sink = shot.sink
	ghost.line = shot.line
	while ghost.line < line:
		var start := ghost.flight.point.copy()
		ghost.flight.point.x += shot.flight.velocity.x * STEP
		ghost.flight.point.y += shot.flight.velocity.y * STEP
		ghost.line += ghost.sink * STEP
		for crate in cover:
			if crate.hp > 0.0 and _contact(start, ghost, crate) != INF:
				return true
	return false


func _hit_cover(start: Vec, shot: Body.Shot, before: float) -> bool:
	var target: Body = null
	var nearest := before
	for crate in cover:
		if crate.hp <= 0.0:
			continue
		var when := _contact(start, shot, crate)
		if when < nearest:
			nearest = when
			target = crate
	if not target:
		return false
	_impact(start, shot, target, nearest)
	target.hp = maxf(0.0, target.hp - shot.damage)
	if target.hp == 0.0:
		events.append({type = &"cover_break", pos = target.pos.copy(), radius = target.radius})
	shot.ttl = 0.0
	return true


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
		metal = target is Body.Foe and (target as Body.Foe).type == &"robot"})


func _update_shots() -> void:
	for shot in shots:
		var start := _advance(shot)
		if shot.ttl <= 0.0:
			continue
		var best: Body.Foe = null
		var best_time := INF
		for foe in foes:
			if foe.hp <= 0.0 or foe.pos.y < 0.0:
				continue
			var when := _contact(start, shot, foe)
			if when < best_time:
				best = foe
				best_time = when
		if _hit_cover(start, shot, best_time):
			continue
		if best:
			_impact(start, shot, best, best_time)
			_damage_foe(best, shot.damage)
			shot.ttl = 0.0
	for shot in foe_shots:
		var start := _advance(shot)
		if shot.ttl <= 0.0:
			continue
		var when := _contact_hero(start, shot)
		if not _hit_cover(start, shot, when) and when != INF:
			_impact(start, shot, hero, when)
			_damage_hero(shot.damage)
			shot.ttl = 0.0
	_hero_feet = Yard.project(hero.pos)
	shots.assign(shots.filter(_in_bounds))
	foe_shots.assign(foe_shots.filter(_in_bounds))


func _in_bounds(shot: Body.Shot) -> bool:
	var p := shot.flight.point
	if fitted:
		return shot.ttl > 0.0 and p.x > -20.0 and p.x < 420.0 and shot.line > Yard.BACK - 6.0 and p.y < 700.0 + MAX_FOREGROUND + 20.0
	return shot.ttl > 0.0 and p.x > -20.0 and p.x < 420.0 \
		and p.y > road.project(Vec.new(200.0, 0.0)).y - 30.0 and p.y < 700.0 + MAX_FOREGROUND + 20.0


# --------------------------------------------------------------------- dégâts

func _damage_foe(foe: Body.Foe, damage: float) -> void:
	foe.hp = maxf(0.0, foe.hp - damage)
	if foe.hp > 0.0:
		foe.hurt_at = time
		return
	kills += 1
	var bonus := 0 if combo < 2 else int(_round(foe.score * minf(combo * .05, .4)))
	score += foe.score + bonus
	xp += foe.xp
	credits += FOES[foe.type].credits
	combo += 1
	max_combo = maxi(max_combo, combo)
	combo_timer = 2.0
	events.append({type = &"kill", foe = foe})
	var drop := _rng.next()
	if drop < .24:
		_drop(foe.pos, &"health", 20.0)
	elif drop < .39:
		_drop(foe.pos, &"xp", 40.0)
	elif drop < .49:
		_drop(foe.pos, &"credits", 12.0)


func _damage_hero(damage: float) -> void:
	hero.hp = maxf(0.0, hero.hp - damage)
	combo = 0
	combo_timer = 0.0
	events.append({type = &"hero_hit"})


func _drop(pos: Vec, kind: StringName, value: float) -> void:
	var item := Body.Loot.new()
	_enlist(item, kind, pos.copy(), 12.0, 1.0)
	item.vel.y = 112.0
	item.value = value
	loot.append(item)


func _update_loot() -> void:
	for item in loot:
		item.ttl -= STEP
		if item.ttl <= 0.0:
			continue
		var dx := hero.pos.x - item.pos.x
		var dy := hero.pos.y - item.pos.y
		var gap := Vec.span(dx, dy)
		if hero.hp > 0.0 and gap > 0.0 and gap < 96.0:
			var travel := minf(gap, 230.0 * STEP)
			item.pos.x += dx / gap * travel
			item.pos.y += dy / gap * travel
		else:
			item.pos.y += item.vel.y * STEP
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


# ------------------------------------------------------------------------ pas

func step() -> void:
	if phase != &"playing":
		return
	events = []
	time += STEP
	combo_timer = maxf(0.0, combo_timer - STEP)
	if combo_timer <= EPSILON:
		combo = 0
	for foe in foes:
		if foe.hp > 0.0:
			_update_foe(foe)
	Spacing.separate(foes, cover, road, config.width, STEP)
	# Les ennemis viennent de se décaler : le tir part du canon à sa vraie place.
	for salvo: Array in _volley:
		_fire_drawn(salvo[0], salvo[1])
	_volley.clear()
	_update_shots()
	for foe in foes:
		if foe.hp <= 0.0 or foe.pos.y < 0.0 or hero.hp <= 0.0 \
				or not Vec.overlap(foe.pos, foe.radius, hero.pos, hero.radius):
			continue
		foe.hp = 0.0
		events.append({type = &"contact", foe = foe})
		_damage_hero(config.enemy_damage)
	foes.assign(foes.filter(func(foe: Body.Foe) -> bool: return foe.hp > 0.0 and foe.pos.y < config.height + foe.radius))
	if target_id >= 0 and not foes.any(func(foe: Body.Foe) -> bool: return foe.id == target_id):
		target_id = -1
	_update_loot()
	if hero.hp <= 0.0:
		phase = &"gameOver"
	elif to_spawn == 0 and foes.is_empty():
		phase = &"levelComplete"
	else:
		_update_spawn()
		_fire_timer += STEP
		var interval := 1.0 / hero_rate
		while _fire_timer + EPSILON >= interval:
			_fire_timer -= interval
			_fire_hero()
	cover.assign(cover.filter(func(crate: Body) -> bool: return crate.hp > 0.0))
