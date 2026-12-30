extends SceneTree
## Joueur automatique du combat tactique : -- <arme|toutes> <graines> <next|stop> [styles] [sans-masque] [compte]. Mesure victoires, durée, PV, tirs.
## lieu=1.2 : un lieu de campagne au lieu de l'arène ; armes=revolver,dual : les armes possédées ; achats=damage_1 :
## ajouts de boutique ; objets=star : pièces ; competences=1,1,0 ; aguerri : le mode des réglages ; maladroit : vise et esquive tard, n'esquive qu'une fois sur trois, ni recharge ni spécial.
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	Skirmish.on_fall = &"next" if a.size() > 2 and a[2] == "next" else &"stop"
	Skirmish.on_swap = &"keep"
	var n := int(a[1])
	var opts := {}
	for x in a:
		if "=" in x: opts[x.get_slice("=", 0)] = x.get_slice("=", 1)
	var clumsy := "maladroit" in a
	var ricochets := 0
	var deaths := {}
	for id: String in (["revolver", "dual", "shotgun", "carbine", "toutes"] if a[0] == "tout" else [a[0]]):
		var cart := [0, 0, 0, 0.0, 0]; var wins := 0; var time := 0.0; var lost := 0.0; var ff := 0; var swaps := 0; var broken := 0; var _masked := 0; var barrels := 0; var shots := 0; var rolls := 0; var near := 0; var stuck := 0; var specials := 0; var gassed := 0.0; var lobs := 0; var used := {}; var views := {}
		var level: Dictionary = Campaign.plan_of(opts.lieu) if opts.has("lieu") else Blueprint.open("res://niveaux/essai-tactique.json").level
		if "gat" in a: level = Gatling.added(level)
		for source in n:
			var w := World.new(level, source + (5000 if "neuf" in a else 0))
			for bought in String(opts.get("achats", "")).split(",", false):
				w.upgrade(Campaign.UPGRADES[StringName(bought)][3])
			# objets=star,spurs : pièces gagnées ou achetées ; competences=2,1,0 : as du tir, réflexes, œil mort.
			for worn in String(opts.get("objets", "")).split(",", false):
				w.upgrade(Route.ITEMS[StringName(worn)].get("gain", {}))
			w.fitted = true
			w.veteran = "aguerri" in a
			if "sans-masque" in a:
				# Comparaison : chaque bandit au masque redevient un bandit ordinaire.
				w.config.waves = w.config.waves.duplicate(true)
				for wave: Dictionary in w.config.waves:
					for k: int in wave.order.size():
						if wave.order[k] == &"masked": wave.order[k] = &"bandit"
			var ranks := String(opts.get("competences", "0,0,0")).split(",")
			w.equip(&"revolver" if id == "toutes" else StringName(id), {gunslinger = int(ranks[0]), cyber = int(ranks[1]), deadeye = int(ranks[2])})
			if opts.has("lieu"): Grit.harden(w, int(Route.find(opts.lieu).arc))
			w.carried.assign(Array(String(opts.armes).split(",")).map(func(x: String) -> StringName: return StringName(x)) if opts.has("armes") else Level.WEAPONS.keys() if id == "toutes" else [StringName(id), &"revolver"] if id != "revolver" else [&"revolver"])
			var seen := []; var decided := -1; var turning := false; var dodge := 0.0; var pick := 0.0; var way := 1.0; var hold := 0.0; var veiled := 0.0; var replan := 0.0; var spot4 := Vector2.ZERO; var goal4 := Vector2.ZERO; var wish := &""; var wish_at := 0.0; var next2 := Vector2.ZERO
			while w.phase == &"playing" and w.time < 240.0:
				pick -= World.STEP
				if w.walled() and w.foes.size() > 1 and pick <= 0.0: w.target_id = -1
				if pick <= 0.0 and not w.aimed_foe():
					pick = 1.1 if clumsy else .45      # temps de réaction du joueur
					var best: Body.Foe = null; var gone := INF
					for f in w.foes:
						if not w._selectable(f): continue
						var gap := Footing.metres(f.pos).distance_to(Footing.metres(w.hero.pos)) + (8.0 if w._masked(f) else 0.0)
						# La tombe : le pilleur le plus près d'elle passe devant tous.
						if f.raider and Tomb.grave(w): gap = Footing.metres(f.pos).distance_to(Footing.metres(Tomb.grave(w).pos)) - 100.0
						if gap < gone: gone = gap; best = f
					var done := false
					for c in w.cover:
						if c.sort == &"barrel" and Footing.metres(c.pos).distance_to(Footing.metres(w.hero.pos)) > 4.0 and w.foes.filter(func(f: Body.Foe) -> bool: return f.hp > 0.0 and Footing.metres(f.pos).distance_to(Footing.metres(c.pos)) < 2.0).size() >= 1:
							w.aim_barrel(c); done = true; barrels += 1; break
					if best and not done:
						w.relay = -1
						w.select_target(best.id)
				# Ricochet : cible cachée et une paroi la donne, il la touche (un maladroit met du temps à y penser).
				if "sans-ricochet" not in a and pick <= (0.0 if clumsy else .3):
					var seeking: Body.Foe = w.aimed_foe()
					if w.relay >= 0 and seeking and not w._masked(seeking) and seeking.type != &"glass":
						w.relay = -1
					elif w.relay < 0 and seeking and seeking.type != &"barrel" and w._masked(seeking) and w.weapon not in Ricochet.PELLETS:
						for pane in Ricochet.panes(w):
							if Ricochet.reaches(w, pane, seeking):
								w.relay = pane.id
								if "compte" in a: ricochets += 1
								break
				# Drone : quand la visée se charge, il sort du cercle.
				for f: Body.Foe in w.foes:
					if f.type == &"drone" and f.mind is Drone.Mind and f.mind.lock > (.65 if clumsy else .4) and Footing.metres(w.hero.pos).distance_to(f.mind.mark) < Drone.RADIUS + .2:
						var me8 := Footing.metres(w.hero.pos)
						var side8 := 1.0 if me8.x >= f.mind.mark.x else -1.0
						if absf(me8.x + side8 * 1.6 - Skirmish._middle(w)) > Blueprint.HALF - .5: side8 = -side8
						w.follow_target(Skirmish.spot(me8 + Vector2(side8 * 1.8, 0.0))); dodge = .25; way = side8
				if id == "toutes" and "malin" in a:
					# Pompe de près ; à vide, il change d'arme au lieu de recharger, et revient ensuite.
					if w.swap_left <= 0.0 and w.aimed_foe():
						var near2 := Footing.metres(w.aimed_foe().pos).distance_to(Footing.metres(w.hero.pos))
						var list: Array = [&"revolver"] if Skirmish.behind(w, w.aimed_foe()) else [&"shotgun", &"dual", &"revolver"] if near2 < 6.5 else [&"dual", &"revolver"] if near2 < 13.0 else [&"carbine", &"revolver"]
						var pick2: StringName = &""
						for g: StringName in list:
							if w.ammo.clip[g] > 0: pick2 = g; break
						if pick2 != &"" and pick2 != w.weapon and (w.ammo.clip[w.weapon] == 0 or list[0] == pick2 and w.time > hold):
							if w.swap(): swaps += 1; hold = w.time + 1.5
				elif id == "toutes" and "expert" in a:
					# Il suit le conseil affiché, .3 s après l'avoir vu ; chargeur vide, il prend la meilleure arme chargée au lieu de recharger.
					var prey3 := w.aimed_foe()
					if prey3 and w.swap_left <= 0.0:
						var want3: StringName = Finisher.needed(w, prey3)
						if want3 != wish: wish = want3; wish_at = w.time + .3
						if w.time >= wish_at and w.time > hold:
							var order3: Array = [want3]
							var gap3 := Footing.metres(prey3.pos).distance_to(Footing.metres(w.hero.pos))
							for g: StringName in ([&"dual", &"revolver", &"shotgun", &"carbine"] if gap3 < 13.0 else [&"carbine", &"revolver", &"shotgun"]):
								if g not in order3: order3.append(g)
							var best3 := &""
							for g: StringName in order3:
								if g in w.carried and not w.ammo.dry(g) and w.ammo.jammed.get(g, 0.0) <= w.time: best3 = g; break
							if best3 and best3 != w.weapon and (best3 == want3 and not w.ammo.dry(want3) or w.ammo.dry(w.weapon)) and w.swap_to(best3): swaps += 1; hold = w.time + .8; used[best3] = used.get(best3, 0) + 1
				elif id == "toutes" and w.aimed_foe() and w.swap_left <= 0.0 and (w.aimed_foe().id != decided or turning):
					decided = w.aimed_foe().id
					var t := w.aimed_foe(); var gap := Footing.metres(t.pos).distance_to(Footing.metres(w.hero.pos))
					var want := &"revolver" if Skirmish.behind(w, t) else &"shotgun" if gap < 6.5 or w._masked(t) and gap < 11.0 else &"dual" if gap < 12.0 else &"carbine"
					if w.ammo.dry(want): want = &"revolver"
					turning = want != w.weapon
					if turning and w.swap(): swaps += 1
				# Cible cachée depuis deux secondes : il change de couloir, comme un joueur.
				if w.aimed_foe() and (w._masked(w.aimed_foe()) or w._civil_ahead()): veiled += World.STEP
				else: veiled = 0.0
				if veiled > (4.0 if "place" in a else 2.0) and "fonce" not in a:
					w.follow_target(Vec.new(200.0 + 130.0 * sin(w.time * .9), w.hero.pos.y))
				# Gatling : prudent, il court derrière le plus proche abri dès l'annonce ; sinon il roule quand la rafale arrive sur lui.
				for f in w.foes:
					if f.type == &"gatling" and Gatling.band(f) and "ng" not in a:
						var b5 := Gatling.band(f); var me5 := Footing.metres(w.hero.pos)
						if "fonce" not in a and "terre" not in a and Skirmish.shelter(w) == null:
							var near5 := INF; var go5 := Vector2.ZERO
							for c in w.cover:
								var q5 := Footing.metres(c.pos) + Vector2(0.0, 1.0)
								if c.sort != &"barrel" and c.hp > 20.0 and q5.distance_to(me5) < near5: near5 = q5.distance_to(me5); go5 = q5
							if near5 < 5.0: w.follow_target(Skirmish.spot(go5)); replan = w.time + .3
						if f.mind.state == &"burst" and Skirmish.shelter(w) == null and absf(lerpf(b5[0], b5[1], b5[2]) - me5.x) < .8 and (f.id % 5 < 3 or "fonce" not in a) and w.dodge(int(signf(b5[0] - b5[1]))): rolls += 1
				# Il voit partir la balle et réagit .25 s après, par une esquive ou un pas de côté.
				for e in w.events:
					if e.type == &"foe_fire" and e.foe.type != &"gatling": seen.append(w.time + (.45 if clumsy else .25))
				if seen and w.time >= seen[0]:
					seen.pop_front()
					way = -1.0 if w.hero.pos.x > 260.0 else 1.0 if w.hero.pos.x < 140.0 else -way
					if (w._rng.between(0.0, 1.0) < (.35 if clumsy else .6 if "fonce" in a else 1.0)) and w.dodge(int(way)): rolls += 1
					dodge = .5
				dodge -= World.STEP
				if "terre" in a and Skirmish.shelter(w) == null and dodge <= 0.0:
					# Terré : il gagne l'abri le plus proche et n'en bouge que si celui-ci cède.
					var me7 := Footing.metres(w.hero.pos); var near7 := INF; var go7 := Vector2.ZERO
					for c in w.cover:
						var q7 := Footing.metres(c.pos) + Vector2(0.0, 1.0)
						if c.sort != &"barrel" and c.hp > 20.0 and q7.distance_to(me7) < near7: near7 = q7.distance_to(me7); go7 = q7
					if near7 < INF:
						var road7 := Skirmish.route(me7, go7, Footing.walls(w.cover, Footing.HERO), Skirmish._middle(w))
						w.follow_target(Skirmish.spot(road7[0] if road7 else go7))
				if dodge > 0.0: w.follow_target(Vec.new(w.hero.pos.x + 60.0 * way, w.hero.pos.y))
				# Gaz : .4 s après avoir vu la marque, il sort du cercle par le côté le plus proche.
				var bad := Vector2.INF
				for c: Gas.Can in w.gas.cans:
					if (c.cloud or c.left < Gas.FLIGHT - (.8 if clumsy else .4)) and Footing.metres(w.hero.pos).distance_to(c.at) < Gas.RADIUS + .4: bad = c.at
				if bad.is_finite():
					var me7 := Footing.metres(w.hero.pos)
					var out7 := Vector2(1.0 if me7.x >= bad.x else -1.0, .4)
					if absf(me7.x + out7.x * 2.0 - Skirmish._middle(w)) > Blueprint.HALF - .5: out7.x = -out7.x
					w.follow_target(Skirmish.spot(me7 + out7.normalized() * 2.5)); replan = w.time + .4; dodge = .3; way = signf(out7.x)
					if "compte" in a: gassed += World.STEP if Gas.inside(w) else 0.0
				# Fouet de Vane : après son temps de réaction, il sort de la ligne d'un pas vif (maladroit : une fois sur deux).
				for f: Body.Foe in w.foes:
					if f.type == &"vane" and f.mind.state == &"whip" and f.telegraph < Vane.WHIP.lead - (.6 if clumsy else .3) and Vane.caught(w, f):
						if not clumsy or f.id % 2 == 0 or int(f.mind.whip_at + w.time) % 2 == 0:
							var line := (f.mind as Vane.Mind).lash - Footing.metres(f.pos)
							var out := line.orthogonal().normalized()
							if out.x * ((f.mind as Vane.Mind).lash.x - Skirmish._middle(w)) > 0.0: out = -out
							w.follow_target(Skirmish.spot(Footing.metres(w.hero.pos) + out * 1.5)); replan = w.time + .4; dodge = .3; way = signf(out.x)
				if w.ammo.left <= 0.0 and w.ammo.clip[w.weapon] <= w.ammo.size[w.weapon] * .34 and "nr" not in a and not clumsy: w.reload()
				if "ns" not in a and not clumsy and w.finish.gauge >= 1.0 and w.foes.size() >= 2 and w.weapon in Finisher.MADE and (w.weapon != &"shotgun" or w.foes.any(func(f: Body.Foe) -> bool: return Footing.metres(f.pos).distance_to(Footing.metres(w.hero.pos)) < 6.0)):
					if w.special(): specials += 1
				if w.finish.kind == &"scope" and w.duel_left < 3.6:
					var prey: Body.Foe = null
					for f in w.foes:
						if w._selectable(f) and (not prey or f.pos.y < prey.pos.y): prey = f
					if prey:
						var skull := Finisher.head(prey)
						w.finish.sight = Vector2(skull.x, skull.y + (0.0 if w._rng.between(0.0, 1.0) < .7 else skull.z * 2.0)); w.finish.release = true
				if w.duel_left > 0.0 and w.duel_left < 2.2 - .4 * w.marked.size():
					for f in w.foes:
						if w.mark(f): break
				if "place" in a and dodge <= 0.0 and w.aimed_foe() and not Skirmish.behind(w, w.aimed_foe()):
					# Prudent : d'abri en abri, il prend celui qui met la cible à la bonne distance de son arme.
					var me4 := Footing.metres(w.hero.pos); var at4 := Footing.metres(w.aimed_foe().pos)
					var ideal: float = {&"shotgun": 4.8, &"dual": 9.0, &"revolver": 11.0, &"carbine": 15.0}[w.weapon]
					if w.time >= replan:
						replan = w.time + .3
						var best4 := INF
						for c in w.cover:
							if c.sort == &"barrel" or c.hp < 20.0: continue
							var q4 := Footing.metres(c.pos) + Vector2(0.0, 1.15)
							if q4.y > 25.0: continue
							var off4 := q4.distance_to(at4)
							var note := absf(off4 - ideal) * (1.0 if off4 < ideal else .8) + q4.distance_to(me4) * .35 + (4.0 if at4.y > q4.y - 1.0 else 0.0)
							if spot4 and q4.distance_to(spot4) < .3: note -= 2.0
							if note < best4: best4 = note; goal4 = q4
						if best4 == INF: goal4 = Vector2(me4.x, clampf(at4.y + ideal, 3.0, 24.2))
						spot4 = goal4
						var road4 := Skirmish.route(me4, goal4, Footing.walls(w.cover, Footing.HERO), Skirmish._middle(w))
						next2 = road4[0] if road4 else goal4
					if me4.distance_to(next2) > .2: w.follow_target(Skirmish.spot(next2))
				if "fonce" in a and dodge <= 0.0:
					# Il court sur l'ennemi le plus proche et tourne autour à bout portant.
					var me := Footing.metres(w.hero.pos); var prey2: Body.Foe = null
					for f in w.foes:
						if w._selectable(f) and (not prey2 or Footing.metres(f.pos).distance_to(me) < Footing.metres(prey2.pos).distance_to(me)): prey2 = f
					if prey2:
						if w.target_id != prey2.id and not (w.aimed_foe() and Footing.metres(w.aimed_foe().pos).distance_to(me) < 5.0): w.select_target(prey2.id)
						var goal2 := Footing.metres(prey2.pos) + Vector2(0.0, 3.0)
						if w.time >= replan:
							replan = w.time + .15
							var road2 := Skirmish.route(me, goal2, Footing.walls(w.cover, Footing.HERO), Skirmish._middle(w))
							next2 = road2[0] if road2 else goal2
						if me.distance_to(goal2) > .4: w.follow_target(Skirmish.spot(next2))
				# Arc 4 : il coupe le courant quand Sloane est derrière sa vitre ou quand les gardes sont nombreux, et sort des cercles.
				var boss4: Body.Foe = null
				for f: Body.Foe in w.foes:
					if f.type == Sloane.TYPE and f.hp > 0.0: boss4 = f
				var prize := boss4 != null and Sloane.shielded(w, boss4)
				if "sans-courant" not in a and pick <= (.15 if clumsy else .3) and not Power.dark(w) and not w.aimed_barrel() and (prize or w.foes.size() >= 3):
					for c in w.cover:
						if c.sort == Power.SORT and c.hp > 0.0:
							w.aim_barrel(c); pick = .9 if clumsy else .5; break
				# Dans le noir, il quitte la place où on le croit.
				if Power.dark(w) and dodge <= 0.0 and Footing.metres(w.hero.pos).distance_to(w.dark_mark) < 1.4:
					way = -1.0 if w.hero.pos.x > 200.0 else 1.0
					w.follow_target(Vec.new(w.hero.pos.x + 60.0 * way, w.hero.pos.y)); dodge = .5 if clumsy else .7
				if boss4 and boss4.mind is Sloane.Mind:
					var mind4: Sloane.Mind = boss4.mind
					var threat := Vector2.INF
					for strike: Dictionary in mind4.strikes:
						if strike.left < Sloane.ARM.lead - (.7 if clumsy else .35): threat = strike.at
					if mind4.broken and mind4.state == &"aim" and boss4.telegraph < Sloane.PUNCH.lead - (.6 if clumsy else .3): threat = mind4.punch_at
					var me9 := Footing.metres(w.hero.pos)
					if threat.is_finite() and me9.distance_to(threat) < 1.9:
						var side9 := 1.0 if me9.x >= threat.x else -1.0
						if absf(me9.x + side9 * 1.8 - Skirmish._middle(w)) > Blueprint.HALF - .5: side9 = -side9
						w.follow_target(Skirmish.spot(me9 + Vector2(side9 * 2.0, 0.0))); dodge = .3; way = side9
				# Arc 5 : batteries puis vanne ; il sort des cercles et des feux, et roule quand on le tire à soi.
				var boss5 := Baron.find(w)
				if boss5 and boss5.mind is Baron.Mind:
					var mind5: Baron.Mind = boss5.mind
					var want5: StringName = Baron.CELL if mind5.phase == 1 else Baron.VALVE if mind5.phase == 3 and not w.flooded and boss5.hp <= Baron.floor_of(w, boss5) else &""
					if want5 and pick <= (.15 if clumsy else .3) and not w.aimed_barrel():
						for c in w.cover:
							if c.sort == want5 and c.hp > 0.0:
								w.aim_barrel(c); pick = .9 if clumsy else .5; break
					elif mind5.phase > 1 and not want5 and w.target_id != boss5.id and pick <= .2:
						w.select_target(boss5.id)
					if mind5.action == &"pull" and mind5.wait < Baron.PULL.time - (.9 if clumsy else .4) and w.dodge(1 if w.hero.pos.x < 200.0 else -1): rolls += 1
					var threat5 := Vector2.INF
					for strike: Dictionary in mind5.strikes:
						if strike.left < Baron.SLAM.lead - (.7 if clumsy else .35): threat5 = strike.at
					if mind5.action == &"aim" and boss5.telegraph < Baron.PUNCH.lead - (.6 if clumsy else .3): threat5 = mind5.punch_at
					for fire: Baron.Fire in w.fires:
						if Footing.metres(w.hero.pos).distance_to(fire.at) < Baron.FIRE.radius: threat5 = fire.at
					var me5 := Footing.metres(w.hero.pos)
					if threat5.is_finite() and me5.distance_to(threat5) < 1.9:
						var side5 := 1.0 if me5.x >= threat5.x else -1.0
						if absf(me5.x + side5 * 1.8 - Skirmish._middle(w)) > Blueprint.HALF - .5: side5 = -side5
						w.follow_target(Skirmish.spot(me5 + Vector2(side5 * 2.0, 0.0))); dodge = .3; way = side5
				var was6 := {}
				if "vues" in a:
					for f in w.foes: was6[f] = Footing.metres(f.pos)
				var hp := w.hero.hp; var fired := w._shots_fired; var c0 := w.cover.size()
				var there := w.foes.any(func(f: Body.Foe) -> bool: return f.type == &"gatling")
				var crates := w.cover.filter(func(c: Body) -> bool: return c.sort == &"crate" and c.hp > 0.0).size()
				w.step()
				for e in w.events:
					if e.type == &"arrival" and e.foe.type == &"gatling": cart[0] += 1; cart[4] += crates
					elif e.type == &"kill" and e.foe.type == &"gatling": cart[1] += 1
					elif e.type == &"hero_hit" and there and e.damage + e.absorbed == 4.0: cart[2] += 1; cart[3] += 4.0
				for f: Body.Foe in was6:
					var by6: Vector2 = Footing.metres(f.pos) - was6[f]
					if by6.length() > .01:
						var row6: Array = views.get_or_add(f.type, [0, 0, 0]); row6[1 if absf(by6.x) > absf(by6.y) else 2 if by6.y < 0.0 else 0] += 1
				lost += maxf(0.0, hp - w.hero.hp); shots += w._shots_fired - fired; broken += c0 - w.cover.size()
				for e in w.events:
					if e.type == &"gas_throw": lobs += 1
					elif e.type == &"foe_fire": ff += 1
					elif e.type == &"arrival" and (e.foe.mind as Skirmish.Mind).close: near += 1
			if w.time >= 239.0:
				stuck += 1
				if stuck < 3: print(id, source, w.foes.map(func(f: Body.Foe) -> Array: return [f.type, f.mind.state, Footing.metres(f.pos), f.hp, w._masked(f)]), Footing.metres(w.hero.pos), w.weapon, w.ammo.clip, w.target_id)
			wins += int(w.phase == &"levelComplete"); time += w.time
			if w.phase != &"levelComplete": deaths[w.wave] = deaths.get(w.wave, 0) + 1
			if w.civil_lost: deaths["civil"] = deaths.get("civil", 0) + 1
		if cart[0]: print("vict CHARIOT %s : venu %d, abattu %d, PV pris par partie %.1f, caisses debout à son arrivée %.1f" % [id, cart[0], cart[1], cart[3] / cart[0], float(cart[4]) / cart[0]])
		for t6: StringName in views: print("vict VUE %s face %d profil %d dos %d" % [t6, views[t6][0], views[t6][1], views[t6][2]])
		print("%-9s victoires %d/%d  durée %.0f s  PV perdus %.0f  tirs ennemis %.0f  tirs %.0f  couverts cassés %.1f  changements %.1f  barils visés %.1f  esquives %.1f  arrivées proches %.1f  bloquées %d  spéciaux %.1f" % [id, wins, n, time / n, lost / n, float(ff) / n, float(shots) / n, float(broken) / n, float(swaps) / n, float(barrels) / n, float(rolls) / n, float(near) / n, stuck, float(specials) / n], str(used) if used else "", " morts par vague %s" % deaths if deaths else "")
		if "compte" in a: print("ricochets par partie %.1f" % (float(ricochets) / n))
		if "compte" in a: print("victoires (gaz) %-9s grenades %.1f  secondes dans le nuage %.1f" % [id, float(lobs) / n, gassed / n])
	quit()
