extends SceneTree
## Dégâts par seconde de chaque arme, 8 s, rechargement compris ; cible immobile, puis qui traverse à 4,6 m/s.
func _initialize() -> void:
	for type: StringName in [&"bandit", &"robot", &"enforcer", &"sniper"]:
		for moving: bool in [false, true]:
			if moving and type != &"bandit": continue
			for id: StringName in Level.WEAPONS:
				var row := []
				for away: float in [4.0, 7.0, 10.0, 13.0, 17.0, 21.0]:
					var w := World.new(Blueprint.open("res://niveaux/essai-tactique.json").level, 3)
					w.fitted = true; w.equip(id); w.carried.assign([id])
					w.cover.clear(); w.to_spawn = 0; w.config = w.config.merged({cap = 0}, true)
					w.hero.pos = Skirmish.spot(Vector2(2.9, 24.0))
					w._spawn(type)
					var f: Body.Foe = w.foes[-1]
					f.mind = Skirmish.Mind.new(); f.mind.state = &"pose"; f.mind.left = INF; f.hp = 1e5; f.max_hp = 1e5
					var _n := 0
					for i in 480:
						f.pos = Skirmish.spot(Vector2(2.9 + (1.5 * sin(i / 60.0 * 3.0) if moving else 0.0), 24.0 - away)); f.fire_in = INF; f.telegraph = 0.0
						w.hero.hp = 100.0; w.target_id = f.id
						w.step()
					row.append("%5.1f" % ((1e5 - f.hp) / 8.0))
				print("%-9s %s %-9s %s" % [type, "bouge" if moving else "fixe ", id, " ".join(row)])
	quit()
