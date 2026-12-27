class_name Fumes
extends RefCounted
## Dessin du gaz : point de chute marqué, grenade en cloche, puis nuage vert au sol.
## Une entrée : [sol au point de chute, rayon au sol en pixels, nuage, part écoulée, grenade ou INF].

const GAS := Color(.62, .78, .22)


static func gather(into: Array, world: World) -> void:
	# Le point de chute est marqué dès que le bras se lève.
	for foe in world.foes:
		if foe.mind and foe.telegraph > 0.0 and (foe.mind as Skirmish.Mind).lob.is_finite():
			into.append(_entry((foe.mind as Skirmish.Mind).lob, false, 0.0, Vector2.INF))
	for can: Gas.Can in world.gas.cans:
		var part := 1.0 - can.left / (Gas.LIFE if can.cloud else Gas.FLIGHT)
		var flying := Vector2.INF
		if not can.cloud:
			var ground := _soil(can.from.lerp(can.at, part))
			flying = ground - Vector2(0, Yard.height(ground.y, 1.4 * (1.0 - part) + 3.0 * sin(PI * part)))
		into.append(_entry(can.at, can.cloud, part, flying))
	# Vesper dans la zone : on le lui dit au-dessus de la tête.
	var me := Footing.metres(world.hero.pos)
	if into and _spots(world).any(func(at: Vector2) -> bool: return me.distance_to(at) < Gas.RADIUS):
		var soil := _soil(me)
		into.append([soil - Vector2(0, Yard.height(soil.y, 2.15))])


static func _spots(world: World) -> Array:
	var all: Array = world.gas.cans.map(func(c: Gas.Can) -> Vector2: return c.at)
	for foe in world.foes:
		if foe.mind and foe.telegraph > 0.0 and (foe.mind as Skirmish.Mind).lob.is_finite():
			all.append((foe.mind as Skirmish.Mind).lob)
	return all


static func _soil(at: Vector2) -> Vector2:
	return Yard.project(Skirmish.spot(at)).to_vector()


static func _entry(at: Vector2, cloud: bool, part: float, flying: Vector2) -> Array:
	var soil := _soil(at)
	var side := _soil(at + Vector2(Gas.RADIUS, 0))
	return [soil, absf(side.x - soil.x), cloud, part, flying]


## Pendant le geste, le lanceur vise haut.
static func raise(foe: Body.Foe) -> Vector2:
	if not foe.mind or foe.telegraph <= 0.0 or not (foe.mind as Skirmish.Mind).lob.is_finite():
		return Vector2.ZERO
	return Vector2(0, 260)


static func paint(on: Effects) -> void:
	for f: Array in on.fumes:
		var at: Vector2 = f[0]
		if f.size() == 1:
			on.draw_set_transform(Vector2.ZERO)
			var font := ThemeDB.fallback_font
			var tint := Color(.85, .95, .45).lerp(Color.WHITE, .5 + .5 * sin(on.clock * 14.0))
			on.draw_string_outline(font, at - Vector2(100.0, 0.0), "GAZ : SORTEZ !", HORIZONTAL_ALIGNMENT_CENTER, 200, 20, 7, Color(.04, .05, .08))
			on.draw_string(font, at - Vector2(100.0, 0.0), "GAZ : SORTEZ !", HORIZONTAL_ALIGNMENT_CENTER, 200, 20, tint)
			continue
		var r: float = f[1]
		if not f[2]:
			var beat := .5 + .5 * sin(on.clock * 12.0)
			on.draw_set_transform(at, 0.0, Vector2(1.0, .42))
			on.draw_circle(Vector2.ZERO, r, Color(GAS, .10 + .10 * beat))
			on.draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(GAS, .65 + .35 * beat), 2.5, true)
			on.draw_set_transform(Vector2.ZERO)
			on._tag(at + Vector2(0, r * .42 + 14.0), "GAZ", Color(.85, .95, .45))
			if (f[4] as Vector2).is_finite():
				on.draw_set_transform(Vector2.ZERO)
				on.draw_circle(f[4], maxf(3.0, r * .09), Color(.16, .2, .1))
				on._halo(f[4], Vector2.ONE * maxf(7.0, r * .22), Color(GAS, .8))
			continue
		# Le nuage gonfle vite, puis s'efface sur son dernier quart.
		var grow := minf(1.0, f[3] * 8.0)
		var fade := minf(1.0, (1.0 - f[3]) * 4.0)
		on.draw_set_transform(at, 0.0, Vector2(1.0, .42))
		on.draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(GAS, .6 * fade), 1.8, true)
		on.draw_set_transform(Vector2.ZERO)
		for i in 14:
			var turn := i * 2.399 + on.clock * (.25 if i % 2 else -.2)
			var far := sqrt((i + .5) / 14.0) * r * .82 * grow
			var spot := at + Vector2(cos(turn) * far, sin(turn) * far * .42 - r * (.16 + .08 * sin(on.clock * 1.7 + i)))
			on._halo(spot, Vector2(r * .62, r * .40) * grow, Color(GAS.darkened(.25 if i % 3 == 0 else 0.0), .48 * fade))
