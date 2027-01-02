extends SceneTree
## Compare les balles à la planche de référence, pas à la pose articulée du rendu.
##   godot --headless --path godot -s tests/contact.gd -- <première graine> <nombre>
## « traverse » : au moins 3 images sur le corps, sans jamais le toucher.

## Contour de référence : la planche dont les pièces de Vesper sont tirées.
const HERO := "res://art/sources/outlaw.webp"
const FOES := preload("res://assets/syndicate.webp")

var _hero: Image
var _foes: Image
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_hero = Image.load_from_file(HERO)
	_foes = FOES.get_image()
	for image: Image in [_hero, _foes]:
		if image.is_compressed():
			image.decompress()
	var args := OS.get_cmdline_user_args()
	_dual_range()
	var first := int(args[0]) if args.size() > 0 else 100
	var count := int(args[1]) if args.size() > 1 else 6
	for style: String in ["arrêt", "va-et-vient", "esquive"]:
		var t := {hero = _tally(), foe = _tally()}
		for source in range(first, first + count):
			_play(source, style, t)
		for who: String in t:
			var r: Dictionary = t[who]
			r.late.sort()
			print("CONTACT %s, Vesper %s : %d balles vues sur le corps, %d traversent (%.0f %%), %d arrêtées ensuite par une caisse ; %d touches, images sur le corps avant contact médiane %d, max %d ; écart au dessin max %.1f" % [
				"balles ennemies" if who == "hero" else "balles de Vesper", style, r.seen, r.through, 100.0 * r.through / maxf(1, r.seen), r.crate, r.hits,
				r.late[r.late.size() / 2] if r.late else 0, r.late[-1] if r.late else 0, r.gap])
			if who == "foe":
				print("CONTACT   dont %d sur l'ennemi visé, %d vers un ennemi abattu entre-temps" % [r.get("aimed", 0), r.get("gone", 0)])
			if who == "hero":
				_failures += int(r.through > 0) + int(r.get("light", 0.0) > 4.0)
	_types(first, count)
	_crates()
	print("CONTACT %d échecs" % _failures)
	quit(1 if _failures else 0)


## Chaque type d'ennemi, chaque arme : tirs reçus par Vesper et tirs donnés.
func _types(first: int, count: int) -> void:
	for type: StringName in Level.NAMES:
		if type == &"veuve" or type == &"sloane":
			continue   # maîtres du combat tactique seulement : voir tests/arc3.gd et tests/sloane.gd
		for weapon: StringName in Level.WEAPONS:
			var t := {hero = _tally(), foe = _tally()}
			for source in range(first, first + maxi(1, count / 3)):
				_play(source, "va-et-vient", t, Level.trial(type), weapon)
			print("CONTACT essai %s, %s : reçues %d, traversent %d, écart %.1f dont jour %.1f ; données %d, écart %.1f, passent sans toucher %d : %d déjà abattu, %d portée, %d bord, %d plein corps" % [
				Level.NAMES[type], Level.WEAPONS[weapon], t.hero.hits, t.hero.through, t.hero.gap, t.hero.get("light", 0.0), t.foe.hits, t.foe.gap, t.foe.through, t.foe.get("abattu", 0), t.foe.get("portée", 0), t.foe.get("bord", 0), t.foe.get("plein corps", 0)])
			# Qui tire de loin sans avancer peut rester hors de portée d'une arme courte.
			var far: bool = Aiming.TYPES.get(type, {}).get("stays", false) and Arms.reach(weapon) < Aiming.reach(type)
			_failures += int(t.hero.through > 0) + int(t.hero.get("light", 0.0) > 4.0) + int(t.foe.hits == 0 and not far)


## Le dernier pixel commun peut précéder la fin du tir de plusieurs pas.
## Le projectile reste accessible ici après son retrait de world.shots.
func _out_of_range(shot: Body.Shot) -> bool:
	return not shot.free and shot.ttl <= 0.0 and Footing.metres(shot.pos).distance_to(shot.origin) > Arms.reach(shot.weapon)


## Même tireur et même cible immobiles, un tir de chaque canon de part et d'autre des 14 m.
func _dual_range() -> void:
	for distance: float in [12.0, 16.0]:
		var world := World.new()
		world.fitted = true
		world.equip(&"dual", {})
		world.cover.clear()
		world.hero.pos = Vec.new(200, 620)
		var foe := Body.Foe.new()
		world._enlist(foe, &"enemy", Vec.new(200, 620 - distance / Footing.Y), 16.0, 9999.0)
		foe.type = &"boss"
		world.foes.append(foe)
		world.select_target(foe.id)
		world._fire_hero()
		var pair := world.shots.duplicate()
		for step in 120:
			if world.shots.is_empty():
				break
			world._update_shots()
		var hits := world.events.filter(func(e: Dictionary) -> bool: return e.type == &"impact" and e.target == foe)
		var expired := pair.filter(_out_of_range)
		print("CONTACT jumeaux %.0f m : %d impacts, %d hors portée" % [distance, hits.size(), expired.size()])
		if pair.size() != 2 or not world.shots.is_empty() or hits.size() != (2 if distance < 14.0 else 0) or expired.size() != 2 - hits.size():
			_failures += 1
			print("ÉCHEC jumeaux à %.0f m" % distance)


func _tally() -> Dictionary:
	return {seen = 0, through = 0, crate = 0, hits = 0, late = [], gap = 0.0}


func _aim(style: String, step: int, world: World) -> Vec:
	if style == "arrêt":
		return Vec.new(200, 620)
	if style == "va-et-vient":
		return Vec.new(200.0 + 150.0 * sin(step / 40.0), 560.0 + 60.0 * cos(step / 97.0))
	var x := world.hero.pos.x
	for shot in world.foe_shots:
		var gap := shot.flight.point.x - Yard.project(world.hero.pos).x
		if absf(gap) < 45.0 and shot.flight.point.y < Yard.project(world.hero.pos).y:
			x += -80.0 if gap > 0.0 else 80.0
	return Vec.new(x if x > 30.0 and x < 370.0 else 200.0, 620)


## Le pixel sous `at` appartient-il au corps, sans écharpe, bord de chapeau ni revolver ?
func _on(at: Vector2, body: Body) -> bool:
	var feet := Yard.project(body.pos).to_vector()
	if body is Body.Foe:
		var foe := body as Body.Foe
		var size := Yard.width(feet.y, foe.type)
		var p := (at - feet) / size
		if absf(p.x) * size > Yard.height(feet.y, Yard.SOLID[foe.type]) or foe.crouch > .1:
			return false
		var cell := _foes.get_width() / 4.0
		var pose: Array = Stage.POSES[foe.type]
		var frame: int = 12 + foe.phase if foe.type == &"boss" else pose[0]
		p.y += Yard.height(feet.y, Yard.lift(foe.type)) / size
		var spot := Vector2(p.x + .5, p.y + pose[1])
		if spot.y < 0.0 or spot.y >= 1.0:
			return false
		return _foes.get_pixelv(Vector2i(int((spot.x + frame % 4) * cell), int((spot.y + frame / 4) * cell))).a > .5
	var s := (at - feet) / Yard.width(feet.y, &"hero") + Vector2(.5, .943)
	if s.x <= 0.0 or s.y <= 0.0 or s.x >= 1.0 or s.y >= 1.0:
		return false
	if (s.x < .39 and s.y < .34) or (s.x > .64 and s.y < .24) or (s.y < .20 and (s.x < .46 or s.x > .59)):
		return false
	return _hero.get_pixelv(Vector2i(s * _hero.get_width() / 4.0)).a > .5


func _distance(at: Vector2, body: Body) -> float:
	for r in range(0, 24):
		for a in 16:
			if _on(at + Vector2.from_angle(a * TAU / 16.0) * r * .5, body):
				return r * .5
	return 12.0


func _play(source: int, style: String, t: Dictionary, level := Level.STATION, weapon := &"revolver") -> void:
	var world := World.new(level, source)
	world.fitted = true
	world.equip(weapon, {})
	var over := {}
	var goals := {}
	var last := {}
	var sizes := {}
	var killed := {}
	for step in 2400:
		if world.phase != &"playing":
			break
		world.hero.hp = world.hero.max_hp
		world.follow_target(_aim(style, step, world))
		world.step()
		for event in world.events:
			if event.type != &"impact":
				continue
			var who := "hero" if event.target == world.hero else "foe" if event.target is Body.Foe else ""
			if who:
				var key := Vector2i(event.shot, event.target.id)
				t[who].hits += 1
				t[who].late.append(over.get(key, 0))
				var off := _distance(event.point.to_vector(), event.target)
				t[who].gap = maxf(t[who].gap, off)
				# Jour réel entre le bord de la balle dessinée et le dessin.
				t[who].light = maxf(t[who].get("light", 0.0), off - sizes.get(event.shot, 0.0))
				t[who].seen += int(over.get(key, 0) >= 3)
				over.erase(key)
				if event.target is Body.Foe and not (world.weapon == &"carbine"):
					# Arrêtée ici : les autres corps qu'elle survolait ne comptent plus.
					for other: Vector2i in over.keys():
						if other.x == event.shot:
							over.erase(other)
			else:
				for key: Vector2i in over.keys():
					if key.x == event.shot:
						var kind := "hero" if key.y == world.hero.id else "foe"
						t[kind].crate += int(over[key] >= 3)
						t[kind].seen += int(over[key] >= 3)
						over.erase(key)
		for shot: Body.Shot in world.foe_shots + world.shots:
			sizes[shot.id] = Yard.drawn_radius(shot.radius, shot.line)
		for shot in world.foe_shots:
			if _on(shot.flight.point.to_vector(), world.hero):
				var key := Vector2i(shot.id, world.hero.id)
				over[key] = over.get(key, 0) + 1
		for event in world.events:
			if event.type == &"kill":
				killed[event.foe.id] = true
		for shot in world.shots:
			if not goals.has(shot.id):
				# Ennemi visé : le plus proche de la droite, à la ligne d'arrivée.
				var near := 9.0
				for foe in world.foes:
					var feet := Yard.project(foe.pos)
					var goal := Vector2(feet.x, feet.y - Yard.height(feet.y, Yard.chest_of(foe.type)))
					var off := absf((goal - shot.flight.point.to_vector()).cross(shot.flight.velocity.to_vector().normalized()))
					var line := shot.line + shot.sink * goal.distance_to(shot.flight.point.to_vector()) / shot.flight.velocity.to_vector().length()
					if off + absf(line - feet.y) < near:
						near = off + absf(line - feet.y)
						goals[shot.id] = foe.id
			for foe in world.foes:
				if foe.id == shot.pierced:
					continue # la carabine l'a déjà touché et le perfore
				if foe.pos.y > 0.0 and _on(shot.flight.point.to_vector(), foe):
					var key := Vector2i(shot.id, foe.id)
					last[key] = [shot.ttl, (shot.flight.point.x - Yard.project(foe.pos).x) / Yard.height(Yard.project(foe.pos).y, Yard.SOLID[foe.type]), shot,
						"%s ligne %.1f, balle %.1f (sink %.0f), hauteur %.2f m, x %.2f, visé %s, accroupi %.2f, image %d" % [foe.type, Yard.project(foe.pos).y, shot.line, shot.sink,
							(Yard.project(foe.pos).y - shot.flight.point.y) / Yard.height(Yard.project(foe.pos).y, 1.0), (shot.flight.point.x - Yard.project(foe.pos).x) / Yard.height(Yard.project(foe.pos).y, 1.0),
							goals.get(shot.id, -1) == foe.id, foe.crouch, step]]
					over[key] = over.get(key, 0) + 1
	for key: Vector2i in over:
		if over[key] >= 3 and key.y != world.hero.id:
			t.foe.aimed = t.foe.get("aimed", 0) + int(goals.get(key.x, -1) == key.y)
			t.foe.gone = t.foe.get("gone", 0) + int(killed.has(goals.get(key.x, -1)))
		if over[key] >= 3:
			var kind := "hero" if key.y == world.hero.id else "foe"
			t[kind].seen += 1
			t[kind].through += 1
			if kind == "foe":
				# Pourquoi : cible abattue entre-temps, portée épuisée, ou sortie par le bord.
				var ended: bool = _out_of_range(last[key][2]) or last[key][0] <= World.STEP * 1.5
				var why := "abattu" if killed.has(key.y) else "portée" if ended else "bord" if absf(last[key][1]) > .6 else "plein corps"
				t.foe[why] = t.foe.get(why, 0) + 1
				if why != "abattu" or OS.get_cmdline_user_args().has("abattus"):
					print("VIVANT %s, %s, %d images, %s" % [weapon, why, over[key], last[key][3]])


## Vesper derrière une caisse, à plusieurs distances : la caisse prend la balle
## qui la vise ; sans caisse, la même balle touche Vesper.
func _crates() -> void:
	var shielded := 0
	var over_head := 0
	var total := 0
	for back in range(45, 220, 15):
		for side in [-12, 0, 12]:
			for crate in [true, false]:
				var world := World.new()
				world.fitted = true
				world.to_spawn = 0
				world.cover.resize(1)
				world.cover[0].pos = Vec.new(200, 420)
				world.hero.pos = Vec.new(200 + side, 420 + back)
				if not crate:
					world.cover.clear()
				var foe := Body.Foe.new()
				world._enlist(foe, &"enemy", Vec.new(200, 60), 16.0, 9999.0)
				foe.type = &"bandit"
				var v := Yard.project(foe.pos)
				foe.pos.x = Yard.inverse(Vec.new(v.x - Yard.TIPS.bandit.x * Yard.width(v.y, &"bandit"), v.y)).x
				world._fire_drawn(foe, world.foe_muzzle(foe))
				var hit := &""
				var seen := 0
				for step in 300:
					world._update_shots()
					for event in world.events:
						if event.type == &"impact" and hit == &"":
							hit = event.kind
					if hit == &"" and world.foe_shots and _on(world.foe_shots[0].flight.point.to_vector(), world.hero):
						seen += 1
					world.events = []
				total += 1
				if crate:
					shielded += int(hit == &"cover")
					over_head += int(seen > 0)
				if hit != (&"cover" if crate else &"hero"):
					_failures += 1
					print("ÉCHEC caisse %s, recul %d, côté %d : touche « %s »" % [crate, back, side, hit])
	print("CONTACT caisses : %d essais, %d balles arrêtées par la caisse, dont %d déjà dessinées sur Vesper" % [total, shielded, over_head])
