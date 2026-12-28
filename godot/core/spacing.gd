class_name Spacing
extends RefCounted
## Couloirs d'arrivée et écartement du groupe, d'après src/core/spacing.ts.

const OFFSETS := [0, -56, 56, -112, 112, -168, 168, -224, 224, -280, 280]


static func approach_lane(lane: float, radius: float, group: Array[Body.Foe], width: float) -> float:
	var edge := radius + 8.0
	var choice := lane
	var best := INF
	for offset: int in OFFSETS:
		var x := clampf(lane + offset, edge, width - edge)
		var cost := absf(x - lane) * .17
		for other in group:
			if other.hp <= 0.0 or other.pos.y > 112.0:
				continue
			cost += maxf(0.0, 115.0 - absf(other.pos.x - x)) * (1.0 - other.pos.y / 112.0)
		if cost < best:
			best = cost
			choice = x
	return choice


static func separate(group: Array[Body.Foe], cover: Array[Body], road: Perspective, width: float, dt: float) -> void:
	if group.size() < 2 or dt <= 0.0:
		return
	var seen: Array[Body.Foe] = []
	var centers: Array[Vec] = []
	var sizes := PackedFloat64Array()
	var pushes := PackedFloat64Array()
	for foe in group:
		if foe.hp > 0.0 and foe.pos.y >= 0.0:
			seen.append(foe)
			centers.append(road.project(foe.pos))
			sizes.append(foe.radius * road.scale(foe.pos.y))
			pushes.append(0.0)
	for i in seen.size():
		for j in range(i + 1, seen.size()):
			var reach := sizes[i] + sizes[j]
			var dy := (centers[i].y - centers[j].y) / (1.72 * reach)
			if absf(dy) >= 1.0:
				continue
			var dx := centers[i].x - centers[j].x
			var deficit := 1.18 * reach * sqrt(1.0 - dy * dy) - absf(dx)
			if deficit <= 0.0:
				continue
			var direction := signf(dx)
			if direction == 0.0:
				direction = -1.0 if seen[i].id < seen[j].id else 1.0
			var impulse := direction * minf(115.0, 6.0 * deficit)
			pushes[i] += impulse
			pushes[j] -= impulse
	for i in seen.size():
		var foe := seen[i]
		if foe.kind == &"boss" or foe.type in [&"marshal", &"cavalier", &"vane"] or foe.sheltered or foe.charging or foe.cover_id >= 0 \
				or (foe.telegraph > 0.0 and foe.type in [&"sniper", &"explosive", &"charger"]):
			foe.yield_speed = 0.0
			continue
		var speed := foe.yield_speed + (clampf(pushes[i], -110.0, 110.0) - foe.yield_speed) * minf(1.0, dt * 13.0)
		var x := clampf(foe.pos.x + speed * dt, foe.radius, width - foe.radius)
		if foe.type != &"drone" and foe.type != &"explosive" and _blocked(foe, x, cover):
			foe.yield_speed = 0.0
			continue
		foe.pos.x = x
		foe.yield_speed = speed


static func _blocked(foe: Body.Foe, x: float, cover: Array[Body]) -> bool:
	for c in cover:
		if c.hp <= 0.0 or absf(c.pos.y - foe.pos.y) > foe.radius + c.radius:
			continue
		if absf(x - c.pos.x) < absf(foe.pos.x - c.pos.x) \
				and Vec.span(x - c.pos.x, foe.pos.y - c.pos.y) < foe.radius + c.radius + 3.0:
			return true
	return false
