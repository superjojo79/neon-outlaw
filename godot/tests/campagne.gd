extends SceneTree
## Règles de la campagne, de l'atelier et de la sauvegarde.
##   godot --headless --path godot -s tests/campagne.gd [-- bilan <parties par niveau> <première graine>]

const Bilan := preload("res://tests/bilan.gd")
var _failures := 0
var _checks := 0


func _initialize() -> void:
	Campaign.path = "user://essai-campagne-%d.json" % OS.get_process_id()
	var args := OS.get_cmdline_user_args()
	if args and args[0] == "bilan":
		_odds(int(args[1]), int(args[2]))
	else:
		_rules()
		_shop()
		_saves()
		print("CAMPAGNE %d vérifications, %d échecs" % [_checks, _failures])
	_wipe()
	quit(1 if _failures else 0)


func _wipe() -> void:
	for tail: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(Campaign.path + tail):
			DirAccess.remove_absolute(Campaign.path + tail)


func _ok(good: bool, label: String) -> void:
	_checks += 1
	if not good:
		_failures += 1
		print("ÉCHEC ", label)


func _win(it: Campaign) -> void:
	it.start_level()
	it.world.to_spawn = 0
	it.world.foes.clear()
	it.world.score = 500
	it.world.credits = 400
	it.world.xp = 260
	it.world.kills = 9
	it.world.step()
	it.settle()


func _rules() -> void:
	var it := Campaign.new()
	_ok(it.saved.is_empty() and not it.resume_save(), "sans sauvegarde")
	_ok(not it.start_level() and not it.take(&"upgrades", &"damage_1"), "rien depuis le menu")
	it.next_level()
	it.retry()
	it.pause()
	_ok(it.phase == &"menu", "phases protégées")
	it.new_game()
	_ok(it.phase == &"story" and it.start_level(), "nouvelle partie")
	it.pause()
	_ok(it.phase == &"paused" and not it.start_level(), "pause")
	it.resume()
	it.world.credits = 200
	it.world.score = 950
	it.world.hero.hp = 0.0
	it.world.step()
	it.settle()
	_ok(it.phase == &"lost" and it.hero.credits == 0 and it.score == 0, "défaite sans gain")
	_ok(Campaign.load_save().hero.credits == 0, "défaite enregistrée sans gain")
	it.retry()
	_ok(it.start_level() and it.world.hero.hp == 100.0, "nouvel essai")
	it.phase = &"story"
	for i in 6:
		_ok(it.level == i and it.phase == &"story", "niveau %d" % i)
		var plan := Campaign.plan(i)
		_ok(Songs.ALL.has(plan.music) and Campaign.STORY[i].length() > 30 and plan.act == i / 2 + 1, "contenu du niveau %d" % i)
		_win(it)
		_ok(it.phase == &"done" and it.score == 500 * (i + 1) and it.hero.credits == 400 * (i + 1), "gains du niveau %d" % i)
		it.next_level()
	_ok(it.phase == &"won" and it.kills == 54, "campagne terminée")
	_ok(it.hero.level == 6 and it.hero.xp == 1560 - 100 - 150 - 225 - 337 - 505, "expérience %d, %d" % [it.hero.level, it.hero.xp])
	var again := Campaign.new()
	_ok(again.resume_save() and again.phase == &"won", "victoire relue")
	# Le fichier d'un niveau au décor assemblé répète les règles de la campagne.
	for index: int in Campaign.SCENES:
		var scene := Campaign.scene(index)
		_ok(scene.errors.is_empty(), "décor du niveau %d : %s" % [index + 1, scene.errors])
		var plan := Campaign.plan(index)
		for key: StringName in [&"title", &"act", &"description", &"music", &"cap", &"spawn_rate", &"total", &"wave_size", &"formation", &"types", &"enemy_hp", &"enemy_damage"]:
			var free: bool = key == &"formation" and scene.level[key] == &"libre" and plan[key] == &""
			_ok(scene.level[key] == plan[key] or free, "%s du niveau %d" % [key, index + 1])
		_ok(absf(scene.level.enemy_speed - plan.enemy_speed) < .1 and scene.level.seed == index + 1, "vitesse et graine du niveau %d" % (index + 1))
		var spots: Array = Level.ALL[index].cover
		_ok(plan.cover.size() == spots.size(), "nombre de couverts du niveau %d" % (index + 1))
		for i in spots.size():
			_ok(Vector2(plan.cover[i].x, plan.cover[i].y).distance_to(Vector2(spots[i][0], spots[i][1])) < .1 and plan.cover[i].sort == &"crate", "couvert %d du niveau %d" % [i, index + 1])
	for text: String in Campaign.STORY:
		_ok(not RegEx.create_from_string("(?i)\\b(elle|la sheriff|hors-la-loi blessée)\\b").search(text), "Vesper au masculin")


func _shop() -> void:
	var it := Campaign.new()
	it.new_game()
	it.hero.credits = 300
	_ok(it.take(&"upgrades", &"damage_1") and it.hero.credits == 200, "achat")
	_ok(not it.take(&"upgrades", &"damage_1"), "pas deux fois")
	_ok(not it.take(&"upgrades", &"volley_1"), "trop cher")
	_ok(it.take(&"arsenal", &"dual") and it.hero.weapon == "revolver" and it.hero.credits == 110, "arme achetée, pas équipée")
	_ok(it.take(&"arsenal", &"dual") and it.hero.weapon == "dual" and it.hero.credits == 110, "arme équipée")
	_ok(it.take(&"skills", &"cyber") and it.hero.skills.cyber == 1 and it.hero.credits == 60, "compétence")
	_ok(not it.take(&"skills", &"cyber"), "deuxième rang trop cher")
	it.hero.credits = 1000
	it.take(&"skills", &"cyber")
	it.take(&"skills", &"cyber")
	_ok(it.hero.skills.cyber == 3 and it.skill_cost(&"cyber") == -1 and not it.take(&"skills", &"cyber"), "rang maximal")
	for tab: StringName in [&"upgrades", &"arsenal", &"skills"]:
		_ok(it.shelf(tab).size() == {upgrades = 6, arsenal = 4, skills = 3}[String(tab)], "rayon " + tab)
	it.start_level()
	_ok(it.world.weapon == &"dual" and it.world.max_shield == 38.0 and it.world.hero_damage == 17.0, "équipement porté au combat")
	_ok(not it.take(&"upgrades", &"speed_1"), "atelier fermé pendant le combat")
	_ok(it.world.carried == [&"dual", &"revolver"], "deux armes emportées")
	var again := Campaign.new()
	_ok(again.resume_save() and again.hero == it.hero, "équipement relu à l'identique")
	_pair()


## Deux armes, la carabine offerte, et les sauvegardes d'avant.
func _pair() -> void:
	var it := Campaign.new()
	it.new_game()
	it.hero.credits = 1000
	_ok(it.shelf(&"arsenal")[3][3] == "Au niveau 2" and not it.take(&"arsenal", &"carbine"), "la carabine ne s'achète pas avant d'être offerte")
	it.start_level()
	_ok(it.world.carried == [&"revolver"], "une seule arme au départ")
	it.phase = &"story"
	_win(it)
	_ok("carbine" in it.hero.weapons and it.hero.second == "carbine" and it.hero.credits == 1400, "carabine offerte")
	_ok(Campaign.load_save().hero.second == "carbine", "carabine enregistrée")
	it.take(&"arsenal", &"dual")
	_ok(it.hero.second == "carbine", "un achat ne remplace pas la seconde arme")
	it.take(&"arsenal", &"dual")
	_ok(it.hero.weapon == "revolver" and it.hero.second == "dual", "seconde arme choisie")
	it.take(&"arsenal", &"dual")
	_ok(it.hero.weapon == "dual" and it.hero.second == "revolver", "la seconde passe en premier")
	it.next_level()
	it.start_level()
	_ok(it.world.carried == [&"dual", &"revolver"] and it.hero.weapons.count("carbine") == 1, "paire portée au niveau 2")
	# Avant la 0.25.0, la sauvegarde n'avait ni seconde arme ni cadeau.
	for old: Array in [[["revolver"], "revolver", 3, "carbine"], [["revolver", "dual", "shotgun"], "dual", 3, "shotgun"], [["revolver"], "revolver", 0, ""]]:
		var data := Campaign.load_save()
		data.level = old[2]
		data.hero.weapons = old[0].duplicate()
		data.hero.weapon = old[1]
		data.hero.erase("second")
		_put("", JSON.stringify(data))
		var back := Campaign.new()
		_ok(back.resume_save() and back.hero.second == old[3] and back.hero.weapon == old[1], "ancienne sauvegarde %s" % [old])
		_ok(old[0].all(func(id: String) -> bool: return id in back.hero.weapons) and back.hero.credits == data.hero.credits and back.score == data.score
			and ("carbine" in back.hero.weapons) == (old[2] > 0), "rien de perdu %s" % [old])


func _saves() -> void:
	var it := Campaign.new()
	it.new_game()
	_win(it)
	it.take(&"upgrades", &"speed_1")
	var good := Campaign.load_save()
	_ok(good.hero.upgrades == ["speed_1"], "sauvegarde")
	# Coupure pendant l'écriture : le fichier temporaire ne compte pas.
	_put(".tmp", "{\"version\": 1, \"ph")
	_ok(Campaign.load_save() == good, "coupure pendant l'écriture")
	# Fichier principal abîmé : la copie précédente.
	for text: String in ["", "{", "[]", "null", "{\"version\": 99}", JSON.stringify(good).left(200)]:
		_put("", text)
		var spare := Campaign.load_save()
		_ok(spare.get("phase") == "done" and spare.hero.upgrades.is_empty() and spare.hero.credits == 400, "copie de secours")
	_put(".bak", "{")
	_ok(Campaign.load_save().is_empty(), "tout abîmé : pas de sauvegarde")
	for patch: Dictionary in [{level = 6}, {level = -1}, {level = .5}, {phase = "won"}, {phase = "x"}, {score = "a"}, {kills = INF}, {hero = null}]:
		_ok(Campaign.check(good.merged(patch, true)).is_empty(), "refus %s" % patch)
	for patch: Dictionary in [{weapon = "dual"}, {weapons = ["revolver", "revolver"]}, {weapons = ["dual"], weapon = "dual"}, {weapons = ["revolver", "x"]},
			{skills = null}, {skills = {gunslinger = 4, cyber = 0, deadeye = 0}}, {skills = {gunslinger = .5, cyber = 0, deadeye = 0}},
			{upgrades = ["x"]}, {upgrades = ["speed_1", "speed_1"]}, {upgrades = [3]}, {xp = 1000}, {credits = -1}, {level = 0}]:
		_ok(Campaign.check(good.merged({hero = good.hero.merged(patch, true)}, true)).is_empty(), "refus du héros %s" % patch)
	_ok(Campaign.check(good) == good, "sauvegarde valide acceptée")
	# Écriture impossible : la partie continue, l'avertissement s'affiche.
	var place := Campaign.path
	Campaign.path = "user://absent/campagne.json"
	it.save()
	_ok(it.session_only, "écriture refusée signalée")
	it.to_menu()
	_ok(it.resume_save() and it.hero.upgrades == ["speed_1"], "progression gardée pour la session")
	Campaign.path = place


func _put(tail: String, text: String) -> void:
	var file := FileAccess.open(Campaign.path + tail, FileAccess.WRITE)
	file.store_string(text)
	file.close()


## Taux de réussite d'un joueur automatique, avec les achats d'une campagne moyenne.
func _odds(count: int, first: int) -> void:
	var tool := Bilan.new()
	var it := Campaign.new()
	it.new_game()
	var wishes := [[&"upgrades", &"damage_1"], [&"skills", &"gunslinger"], [&"upgrades", &"maxHp_1"], [&"skills", &"cyber"], [&"upgrades", &"fireRate_1"],
		[&"upgrades", &"armor_1"], [&"skills", &"gunslinger"], [&"skills", &"cyber"], [&"upgrades", &"volley_1"], [&"skills", &"cyber"], [&"skills", &"gunslinger"]]
	for index in 6:
		var wins := [0, 0, 0]
		var time := 0.0
		var earned := []
		var most := 0
		for source in range(first, first + count):
			for style in 3:
				var world := World.new(Campaign.plan(index), source)
				world.fitted = true
				it.outfit(world)
				var step := 0
				while step < 10800 and world.phase == &"playing":
					world.follow_target(tool._aim(style, step, world))
					if world.special_cooldown <= 0.0 and world.foes.size() >= 2:
						world.special()
					world.step()
					step += 1
				time += world.time
				most = maxi(most, step)
				if world.phase == &"levelComplete":
					wins[style] += 1
					earned.append(world.credits)
		earned.sort()
		var gain: int = earned[earned.size() / 2] if earned else 90
		print("CAMPAGNE niveau %d : %d/%d gagnés %s, %.0f s en moyenne, au plus %.0f s, %d crédits, équipé %s %s" % [index + 1, wins[0] + wins[1] + wins[2], count * 3, wins, time / count / 3.0, most / 60.0, gain, it.hero.upgrades, it.hero.skills.values()])
		it.hero.credits += gain
		it.phase = &"done"
		while wishes and it.take(wishes[0][0], wishes[0][1]):
			wishes.pop_front()
	tool.free()
