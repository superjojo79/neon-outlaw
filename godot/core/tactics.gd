class_name Tactics
extends RefCounted
## Déplacement au sol et cycle de couvert, d'après src/core/tactics.ts.

const APPROACH_TIME := 2.8
const SHELTER_TIME := .6
const PEEK_TIME := 2.2
const COVER_COOLDOWN := 2.0
const SIDE_ACCELERATION := 360.0
const ARRIVAL := 5.0


class Plan:
	var id: int
	var hide: Vec
	var peek: Vec
	var phase := &"approach"
	var side: int
	var remaining := APPROACH_TIME


class Movement:
	var age := 0.0
	var origin_x: float
	var cooldown := 0.0
	var plan: Plan
	var detour_id := -1
	var detour_x: float


static func _lane(foe: Body.Foe, width: float, x: float) -> float:
	return clampf(x, foe.radius, width - foe.radius)


static func _apart(a: Vec, b: Vec) -> float:
	return Vec.span(a.x - b.x, a.y - b.y)


static func _free_velocity(foe: Body.Foe, hero: Body) -> float:
	var phase := foe.id * 2.39996
	match foe.type:
		&"rider":
			return (foe.move.origin_x + sin(foe.move.age * 2.1 + phase) * 62.0 - foe.pos.x) * 2.3
		&"enforcer":
			return clampf((hero.pos.x - foe.pos.x) * .22, -28.0, 28.0)
		&"robot":
			return (foe.move.origin_x + sin(foe.move.age * 1.25 + phase) * 14.0 - foe.pos.x) * 2.0
		&"sniper":
			return (foe.move.origin_x + sin(foe.move.age * 1.5 + phase) * 19.0 - foe.pos.x) * 2.0
	return (foe.move.origin_x + sin(foe.move.age * 1.85 + phase) * 26.0 - foe.pos.x) * 2.0


## Largeur que l'emprise dessinée ajoute aux cercles du moteur d'origine. Nulle
## hors de la gare, où l'emprise n'existe pas.
static func _spare(foe: Body.Foe, obstacle: Body) -> float:
	if not obstacle.base:
		return 0.0
	return maxf(0.0, (maxf(-obstacle.base.x, obstacle.base.y) + Footing.half(foe.type).x) / Footing.X - obstacle.radius - foe.radius)


static func _flank(foe: Body.Foe, obstacle: Body, width: float, x: float) -> float:
	var margin := obstacle.radius + foe.radius + 13.0 + _spare(foe, obstacle)
	var left := obstacle.pos.x - margin
	var right := obstacle.pos.x + margin
	if left < foe.radius:
		return _lane(foe, width, right)
	if right > width - foe.radius:
		return _lane(foe, width, left)
	return left if x < obstacle.pos.x else right


static func _taken(foe: Body.Foe, group: Array[Body.Foe], id: int) -> bool:
	for other in group:
		if other != foe and other.hp > 0.0 and other.cover_id == id:
			return true
	return false


static func _find_cover(foe: Body.Foe, group: Array[Body.Foe], cover: Array[Body], hero: Body, width: float) -> Plan:
	var plan: Plan = null
	var best := INF
	for obstacle in cover:
		if obstacle.hp <= 0.0 or obstacle.pos.y + 36.0 >= hero.pos.y or _taken(foe, group, obstacle.id):
			continue
		var dx := obstacle.pos.x - hero.pos.x
		var dy := obstacle.pos.y - hero.pos.y
		var k := (obstacle.radius + foe.radius + 10.0) / Vec.span(dx, dy)
		var hide := Vec.new(_lane(foe, width, obstacle.pos.x + dx * k), obstacle.pos.y + dy * k)
		var reach := _apart(foe.pos, hide)
		if hide.y < foe.pos.y or reach > minf(115.0, foe.speed * 1.45) or reach >= best:
			continue
		var peek := Vec.new(_flank(foe, obstacle, width, hide.x), hide.y)
		if absf(peek.x - obstacle.pos.x) < obstacle.radius + foe.radius + _spare(foe, obstacle):
			continue
		if (peek.x - obstacle.pos.x) * (hide.x - obstacle.pos.x) < 0.0 \
				and obstacle.pos.y - hide.y < obstacle.radius + foe.radius + 3.0:
			continue
		plan = Plan.new()
		plan.id = obstacle.id
		plan.hide = hide
		plan.peek = peek
		plan.side = -1 if peek.x < obstacle.pos.x else 1
		best = reach
	return plan


static func _update_pose(foe: Body.Foe, plan: Plan, dt: float) -> void:
	var previous := foe.crouch
	var target := 0.0
	if plan:
		match plan.phase:
			&"approach":
				target = .65 * clampf((45.0 - _apart(foe.pos, plan.hide)) / (45.0 - ARRIVAL), 0.0, 1.0)
			&"shelter":
				target = 1.0
			&"peek":
				target = clampf((_apart(foe.pos, plan.peek) - ARRIVAL) / 18.0, 0.0, 1.0)
	var blended := previous + clampf(target - previous, -dt * 6.0, dt * 5.0)
	foe.crouch = minf(target, blended) if plan and plan.phase == &"peek" else blended
	if plan:
		foe.cover_phase = plan.phase
		foe.cover_side = plan.side
	else:
		foe.cover_phase = &""
		if foe.crouch == 0.0:
			foe.cover_side = 0


static func _standing(cover: Array[Body], id: int) -> Body:
	for obstacle in cover:
		if obstacle.id == id and obstacle.hp > 0.0:
			return obstacle
	return null


static func _update_cover(foe: Body.Foe, group: Array[Body.Foe], cover: Array[Body], hero: Body, width: float, dt: float) -> Vec:
	var move := foe.move
	move.cooldown = maxf(0.0, move.cooldown - dt)
	var plan := move.plan
	if plan:
		plan.remaining -= dt
		if not _standing(cover, plan.id):
			plan = null
		elif plan.phase == &"approach" and _apart(foe.pos, plan.hide) <= ARRIVAL:
			plan.phase = &"shelter"
			plan.remaining = SHELTER_TIME
		elif plan.phase == &"shelter" and plan.remaining <= 0.0:
			plan.phase = &"peek"
			plan.remaining = PEEK_TIME
		elif plan.phase == &"peek" and _apart(foe.pos, plan.peek) <= ARRIVAL:
			plan.phase = &"fire"
			plan.remaining = .4
			foe.fire_in = minf(foe.fire_in, .25)
		elif plan.remaining <= 0.0:
			plan = null
		if not plan:
			move.cooldown = COVER_COOLDOWN
	elif move.cooldown == 0.0 and foe.type in [&"bandit", &"robot", &"enforcer"]:
		plan = _find_cover(foe, group, cover, hero, width)
	move.plan = plan
	if not plan:
		foe.cover_id = -1
		foe.sheltered = false
		return null
	foe.cover_id = plan.id
	foe.sheltered = plan.phase == &"shelter" or plan.phase == &"peek"
	return plan.hide if plan.phase == &"approach" or plan.phase == &"shelter" else plan.peek


static func _detour(foe: Body.Foe, cover: Array[Body], width: float) -> Body:
	var move := foe.move
	var previous := _standing(cover, move.detour_id)
	if previous and foe.pos.y < previous.pos.y + previous.radius + foe.radius + 8.0:
		return previous
	move.detour_id = -1
	var nearest: Body = null
	for obstacle in cover:
		var dy := obstacle.pos.y - foe.pos.y
		var margin := obstacle.radius + foe.radius + 10.0
		if obstacle.hp <= 0.0 or dy < -margin or dy > margin + foe.speed * .6 \
				or absf(obstacle.pos.x - foe.pos.x) > margin + _spare(foe, obstacle) or (nearest and obstacle.pos.y >= nearest.pos.y):
			continue
		nearest = obstacle
	if nearest:
		move.detour_id = nearest.id
		move.detour_x = _flank(foe, nearest, width, foe.pos.x)
	return nearest


static func _clear(foe: Body.Foe, cover: Array[Body], sideways: bool, amount: float) -> float:
	var start := foe.pos.x if sideways else foe.pos.y
	var end := start + amount
	for obstacle in cover:
		var radius := obstacle.radius + foe.radius + 1.0
		var offset := obstacle.pos.y - foe.pos.y if sideways else obstacle.pos.x - foe.pos.x
		if obstacle.hp <= 0.0 or absf(offset) >= radius:
			continue
		var reach := sqrt(radius * radius - offset * offset)
		var center := obstacle.pos.x if sideways else obstacle.pos.y
		if amount > 0.0 and start <= center:
			end = minf(end, maxf(start, center - reach))
		if amount < 0.0 and start >= center:
			end = maxf(end, minf(start, center + reach))
	return end


## Arrêté pour viser : il se redresse et son élan retombe.
static func stand(foe: Body.Foe, dt: float) -> void:
	foe.vel.x = move_toward(foe.vel.x, 0.0, SIDE_ACCELERATION * dt)
	foe.crouch = maxf(0.0, foe.crouch - dt * 6.0)


static func move_ground(foe: Body.Foe, group: Array[Body.Foe], cover: Array[Body], hero: Body, width: float, dt: float) -> void:
	if dt <= 0.0 or foe.speed <= 0.0 or (foe.type == &"sniper" and foe.telegraph > 0.0):
		return
	if not foe.move:
		foe.move = Movement.new()
		foe.move.origin_x = foe.origin_x
	var move := foe.move
	move.age += dt
	var target := _update_cover(foe, group, cover, hero, width, dt)
	var vx := _free_velocity(foe, hero)
	var vy := foe.speed
	var limit := foe.speed * (1.45 if foe.type == &"rider" else .85)
	if move.plan and move.plan.phase == &"shelter":
		vx = 0.0
		vy = 0.0
	elif target:
		move.detour_id = -1
		vx = (target.x - foe.pos.x) * 6.0
		vy = clampf((target.y - foe.pos.y) * 6.0, -foe.speed, foe.speed)
	else:
		var obstacle := _detour(foe, cover, width)
		if obstacle:
			var gap := absf(obstacle.pos.x - foe.pos.x) - obstacle.radius - foe.radius - _spare(foe, obstacle)
			vx = (move.detour_x - foe.pos.x) * 6.0
			if gap < 7.0:
				vy = minf(vy, maxf(0.0, (obstacle.pos.y - foe.pos.y - obstacle.radius - foe.radius - 6.0) * 5.0))
	foe.vel.x += clampf(clampf(vx, -limit, limit) - foe.vel.x, -SIDE_ACCELERATION * dt, SIDE_ACCELERATION * dt)
	foe.vel.y = vy
	foe.pos.x = _lane(foe, width, _clear(foe, cover, true, foe.vel.x * dt))
	foe.pos.y = _clear(foe, cover, false, vy * dt)
	_update_pose(foe, move.plan, dt)
