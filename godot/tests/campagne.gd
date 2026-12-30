extends SceneTree
## Règles de la campagne, de l'atelier et de la sauvegarde.
##   godot --headless --path godot -s tests/campagne.gd [-- bilan <parties par niveau> <première graine>]
##   godot --headless --path godot -s tests/campagne.gd -- coeur  (tout sauf la simulation, longue)
##   godot --headless --path godot -s tests/campagne.gd -- jouable <arc min> <arc max>  (simulation seule)

const Bilan := preload("res://tests/bilan.gd")
var _failures := 0
var _checks := 0

## Indépendant de Route.is_ready : oublier un arc ou une quête doit faire échouer le test.
const LIVRES := [["P"], ["1.1", "1.2", "1.3", "Q1"], ["2.1", "2.2", "2.3", "Q2"],
	["3.1", "3.2", "3.3", "Q3"], ["4.1", "4.2", "4.3", "Q4"],
	["F.1", "F.2", "Q5"]]


func _initialize() -> void:
	Campaign.path = "user://essai-campagne-%d.json" % OS.get_process_id()
	var args := OS.get_cmdline_user_args()
	if args and args[0] == "bilan":
		_odds(int(args[1]), int(args[2]))
	elif args.size() == 3 and args[0] == "jouable" and args[1].is_valid_int() and args[2].is_valid_int():
		# tout.sh découpe la simulation, seule partie lente : une tranche d'arcs
		# par invocation. Sans « jouable », tout le test s'exécute d'un bloc.
		_beatable(int(args[1]), int(args[2]))
	elif args.is_empty() or (args.size() == 1 and args[0] == "coeur"):
		# La première passe parcourt toute l'histoire, comme si tous les arcs étaient livrés.
		var shipped := Route.shipped
		Route.shipped = 5
		_rules()
		Route.shipped = 2
		_delivery()
		# La valeur livrée par le jeu, rétablie : les arcs 3 et 4 passent eux aussi
		# par la simulation de victoire sans achat.
		Route.shipped = shipped
		_ok(shipped == LIVRES.size() - 1, "chaque arc livré doit avoir une tranche dans tout.sh")
		if args.is_empty():
			_beatable(0, shipped)
		_rewards()
		Route.shipped = 5
		_map_rules()
		_shop()
		_migration()
		_saves()
	else:
		_ok(false, "arguments attendus : coeur, jouable <arc min> <arc max> ou bilan")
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
	_ok(not it.start_level() and not it.take(&"upgrades", &"damage_1") and not it.choose("P"), "rien depuis le menu")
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
	var mains := Route.mains()
	_ok(mains.size() == 15 and Route.PLACES.size() == 20, "15 lieux et 5 quêtes")
	for i in mains.size():
		var id: String = mains[i].id
		_ok(it.phase == &"story" and it.place == id, "lieu %s" % id)
		_ok(Route.is_open(id, it.done) and (i == 14 or not Route.is_open(mains[i + 1].id, it.done)), "ouverture en chaîne %s" % id)
		_win(it)
		_ok(it.phase == &"done" and it.score == 500 * (i + 1) and it.hero.credits == 400 * (i + 1), "gains de %s" % id)
		it.next_level()
		if i < 14:
			_ok(it.phase == &"map" and it.choose(mains[i + 1].id), "suite sur la carte après %s" % id)
	_ok(it.phase == &"won" and it.kills == 135 and it.done.size() == 15, "histoire terminée")
	_ok(it.hero.level > 6 and it.hero.xp < it.hero.xp_to_next, "expérience %d, %d" % [it.hero.level, it.hero.xp])
	var again := Campaign.new()
	_ok(again.resume_save() and again.phase == &"map" and again.done == it.done, "victoire relue")
	for spot in Route.PLACES:
		var plan := Campaign.plan_of(spot.id)
		var decor := Campaign.decor_of(spot.id)
		# Les règles du lieu font arriver des ennemis sans erreur.
		var world := World.new(plan, 1)
		for i in 600:
			world.step()
		_ok(world.to_spawn < plan.total, "arrivées de %s" % spot.id)
		_ok(plan.title == spot.title and Songs.ALL.has(plan.music) and spot.text.length() > 30 and spot.arc < Route.ARCS.size(), "contenu de %s" % spot.id)
		_ok(decor == null or decor.errors.is_empty(), "décor de %s" % spot.id)
		_ok(not spot.has("reward") or Route.ITEMS.has(spot.reward), "trophée de %s" % spot.id)
		_ok(Rect2(24, 24, 708, 1296).has_point(spot.spot), "%s dans la carte" % spot.id)
		for other in Route.PLACES:
			# 54 unités de bouton sur une carte large de 360.
			_ok(other == spot or spot.spot.distance_to(other.spot) >= 114.0, "%s et %s se touchent" % [spot.id, other.id])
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
	for spot in Route.PLACES:
		_ok(not RegEx.create_from_string("(?i)\\b(la sheriff|hors-la-loi blessée)\\b").search(spot.text), "Vesper au masculin")


## Quêtes, rejeu et composants du corps.
func _map_rules() -> void:
	var it := Campaign.new()
	it.new_game()
	_ok(not Route.is_shown("Q1", it.done) and not Route.is_shown("2.1", it.done) and Route.is_shown("P", it.done), "carte cachée au départ")
	_win(it)
	it.next_level()
	_ok(Route.is_shown("1.3", it.done) and not it.choose("1.3") and not it.choose("Q1") and it.choose("1.1"), "arc 1 dévoilé, en ordre")
	_win(it)
	it.next_level()
	_ok(Route.is_shown("Q1", it.done) and it.choose("Q1"), "la quête paraît en passant à côté")
	_win(it)
	_ok("heavy_rounds" in it.hero.items and it.earned.item == &"heavy_rounds" and it.hero.worn.is_empty(), "récompense de quête")
	it.next_level()
	var before := [it.score, it.kills, it.hero.credits, it.hero.items.size()]
	_ok(it.choose("Q1") and it.replay, "rejouer")
	_win(it)
	_ok(it.earned.credits == 200 and it.hero.credits == before[2] + 200 and [it.score, it.kills, it.hero.items.size()] == [before[0], before[1], before[3]]
		and it.done.count("Q1") == 1, "moitié des crédits, sans points ni doublon")
	it.next_level()
	for id: String in ["1.2", "1.3"]:
		it.choose(id)
		_win(it)
		it.next_level()
	_ok("star" in it.hero.items and "carbine" in it.hero.weapons and Route.is_shown("2.3", it.done), "Cole : étoile, carabine, arc 2")
	it.hero.credits = 1000
	_ok(it.take(&"body", &"heart") and it.hero.worn.torso == "heart", "premier torse porté d’office")
	_ok(it.take(&"body", &"plating") and it.hero.worn.torso == "plating" and it.hero.credits == 750, "un seul composant par emplacement")
	_ok(it.take(&"body", &"heart") and it.hero.worn.torso == "heart" and it.hero.credits == 750, "changer sans repayer")
	_ok(not it.take(&"body", &"medallion") and not it.take(&"body", &"scope"), "pas de pièce sans effet ni de trophée acheté")
	it.choose("2.1")
	it.start_level()
	_ok(it.world.hero.max_hp == 125.0 and it.world.hero_armor == 0.0, "seul le composant porté agit")


## Le prologue et les arcs 1 et 2 sont livrés ; un choix pris ne change plus.
func _delivery() -> void:
	var it := Campaign.new()
	it.new_game()
	for id: String in ["P", "1.1", "1.2", "1.3"]:
		if id != "P":
			_ok(it.choose(id), "lieu livré %s" % id)
		_win(it)
		it.next_level()
	_ok(it.phase == &"map" and it.choose("2.1"), "arc 2 ouvert")
	it.to_map()
	_ok(Route.is_shown("3.1", it.done) == false and not Route.is_shown("F.2", it.done), "la suite reste masquée")
	_ok(Route.is_playable("2.1", ["P", "1.1", "1.2", "1.3", "2.1"]), "un lieu déjà gagné se rejoue")
	_ok(it.best.size() == 4 and Campaign.load_save().best == it.best, "meilleur score par lieu")
	_ok(it.decide("cole", "epargne") and not it.decide("cole", "tue") and not it.decide("", "x"), "choix définitif")
	_ok(Campaign.load_save().hero.choices == {"cole": "epargne"}, "choix enregistré")
	var good := Campaign.load_save()
	for bad: Variant in [[], {cole = 1}, null]:
		_ok(Campaign.check(good.merged({hero = good.hero.merged({choices = bad}, true)}, true)).is_empty(), "choix abîmés %s" % [bad])
	_wipe()


## Chaque lieu livré se gagne avec l'équipement attendu, sans aucun achat : au prologue et à l'arc 1, le
## revolver seul suffit ; ensuite, avec les armes offertes, que le joueur a forcément.
## Le joueur automatique maladroit de outils/partie.gd (il vise et esquive tard, n'esquive
## qu'un tir sur trois, ne recharge pas au bouton, sans spécial) doit réussir au moins
## 12 parties sur 20. Les lieux simulés et leurs résultats s'affichent, avec la durée ;
## la tranche d'arcs en argument découpe la simulation pour tenir le délai de tout.sh.
func _beatable(low: int, high: int) -> void:
	if low < 0 or high >= LIVRES.size() or high < low:
		_ok(false, "tranche d'arcs invalide : %d à %d" % [low, high])
		return
	var it := Campaign.new()
	it.new_game()
	var played: Array[String] = []
	var clock := Time.get_ticks_msec()
	for spot in Route.PLACES:
		if not Route.is_ready(spot.id) or spot.arc < low or spot.arc > high:
			continue
		played.append(spot.id)
		var plan := Campaign.plan_of(spot.id)
		_ok(plan.tactic and plan.calm >= 4.0 and not plan.entries.is_empty() and (&"gatling" in _foes(plan)) == (spot.id == "2.3"), "%s : combat tactique, temps calmes, gatling au seul 2.3" % spot.id)
		var out := []
		var gear := ["revolver", "20", "next", "neuf", "place", "maladroit", "lieu=" + spot.id]
		if spot.arc >= 2:
			gear[0] = "toutes"
			gear.append_array(["expert", "armes=" + ",".join(["revolver"] + Campaign.GIFTS.values())])
		if spot.id == "Q4":
			# Le prisonnier ne risque rien en pleine lumière. Ne pas appliquer
			# ici la coupure automatique du bot face à trois gardes.
			gear.append("sans-courant")
		var place := Time.get_ticks_msec()
		var err := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "-s", "outils/partie.gd", "--"] + gear, out, true)
		var text := "\n".join(out)
		var found := RegEx.create_from_string("victoires (\\d+)/20").search(text)
		var wins := int(found.get_string(1)) if found else 0
		var games := (Time.get_ticks_msec() - place) / 1000.0
		# Un lancement raté (processus tué, erreur de script) n'est pas une défaite
		# de jeu : il se distingue d'un vrai zéro, sortie tronquée à l'appui.
		var ran := err == OK and found != null and not text.contains("SCRIPT ERROR") and not text.contains("Parse Error")
		_ok(ran, "%s : simulation menée à bien (code %d)" % [spot.id, err])
		if not ran:
			print("ÉCHEC technique %s : %s" % [spot.id, text.strip_edges().substr(0, 400)])
			continue
		_ok(wins >= 12, "%s gagnable sans achat : %d/20" % [spot.id, wins])
		# Chaque ennemi est abattu dès son arrivée : on mesure le vide entre deux vagues.
		var world := World.new(plan, 1)
		var quiet := 0.0
		var calm := INF
		var wave := 0
		while world.time < 240.0 and world.phase == &"playing":
			world.step()
			quiet = quiet + World.STEP if world.foes.is_empty() else 0.0
			for e: Dictionary in world.events:
				if e.type == &"wave":
					if wave > 0:
						calm = minf(calm, quiet)
					wave += 1
			for foe: Body.Foe in world.foes.duplicate():
				if Sloane.shielded(world, foe):
					# La mesure accélère les dégâts, sans contourner la vitre.
					for box in world.cover:
						if box.sort == Power.SORT and box.hp > 0.0:
							world._damage_cover(box, box.hp)
							break
				world._damage_foe(foe, 10000.0)
			world.foes.assign(world.foes.filter(func(f: Body.Foe) -> bool: return f.hp > 0.0))
		_ok(world.phase == &"levelComplete", "%s : mesure des pauses inachevée (%s)" % [spot.id, world.phase])
		_ok(calm >= float(plan.calm) - .05, "%s : %.2f s sans ennemi entre deux vagues" % [spot.id, calm])
		print("JOUABLE %s : %d/20 sans achat en %.0f s, %.2f s sans ennemi entre deux vagues" % [spot.id, wins, games, calm])
	var expected: Array[String] = []
	for arc in range(low, high + 1):
		expected.append_array(LIVRES[arc])
	expected.sort()
	played.sort()
	_ok(played == expected, "lieux simulés des arcs %d à %d : %s" % [low, high, ", ".join(played)])
	print("JOUABLE arcs %d à %d : %d lieux en %.0f s" % [low, high, played.size(), (Time.get_ticks_msec() - clock) / 1000.0])
	Skirmish.on_fall = &"stop"
	# Au combat tactique, toutes les armes possédées ; ailleurs les deux emportées.
	it.hero.weapons = ["revolver", "carbine", "dual"]
	it.hero.second = "dual"
	var tactic := World.new(Campaign.plan_of("1.2"), 1)
	it.outfit(tactic)
	_ok(tactic.carried == [&"revolver", &"dual", &"carbine"], "toutes les armes possédées")
	var former := World.new(Campaign.plan(0), 1)
	it.outfit(former)
	_ok(former.carried == [&"revolver", &"dual"], "deux armes hors combat tactique")
	_wipe()


static func _foes(plan: Dictionary) -> Array:
	var all := []
	for wave: Dictionary in plan.waves:
		all.append_array(wave.order)
	return all


## Trophées, récompenses de quête et ajouts de Rivet agissent en jeu.
func _rewards() -> void:
	var it := Campaign.new()
	it.new_game()
	_ok(not it.shelf(&"upgrades").any(func(row: Array) -> bool: return row[0] == &"clip_dual"), "Rivet pas encore là")
	for id: String in ["P", "1.1", "1.2", "1.3"]:
		if id != "P":
			it.choose(id)
		_win(it)
		it.next_level()
	it.hero.credits = 1000
	_ok(it.take(&"upgrades", &"clip_dual") and it.take(&"upgrades", &"spare_shotgun"), "ajouts de Rivet")
	it.hero.items.append_array(["heavy_rounds", "long_barrel", "spurs"])
	it.hero.worn["legs"] = "spurs"
	var world := World.new(Campaign.plan_of("2.1"), 1)
	it.outfit(world)
	_ok(world.ammo.clip[&"dual"] == 20 and world.ammo.size[&"dual"] == 20 and world.ammo.stock[&"shotgun"] == 12, "chargeur et réserve")
	_ok(world.hero_power == {&"revolver": .2, &"carbine": .2} and world.hero_recovery == 1.0, "munitions, canon, éperons")
	_ok(it.shelf(&"body").any(func(row: Array) -> bool: return row[0] == &"long_barrel" and row[3] == "Installé"), "ajout montré installé")
	_wipe()


## La campagne en six niveaux se relit sur la carte.
func _migration() -> void:
	var old := {version = 1, phase = "story", level = 2, score = 900, kills = 40, best_combo = 7, hero = {level = 3, xp = 10, xp_to_next = 225,
		credits = 120, upgrades = ["damage_1", "maxHp_1", "armor_1", "speed_1"], weapon = "dual", second = "revolver",
		weapons = ["revolver", "dual", "carbine"], skills = {gunslinger = 1, cyber = 0, deadeye = 0}}}
	_put("", JSON.stringify(old))
	var it := Campaign.new()
	_ok(it.resume_save() and it.place == "3.1" and it.done == ["P", "1.1", "1.2", "1.3", "2.1", "2.2", "2.3"], "niveaux gagnés devenus lieux")
	_ok(it.hero.credits == 120 and it.score == 900 and it.hero.weapons == ["revolver", "dual", "carbine", "shotgun"] and it.hero.second == "revolver", "rien de perdu")
	_ok(it.hero.upgrades == ["damage_1"] and it.hero.worn == {torso = "heart", legs = "boots"} and "plating" in it.hero.items, "composants repris")
	_ok("star" in it.hero.items and "spurs" in it.hero.items, "trophées des lieux couverts")
	_put("", JSON.stringify(old.merged({level = 5, phase = "won"}, true)))
	var won := Campaign.load_save()
	_ok(won.done.size() == 15 and won.place == "F.2", "campagne gagnée reprise")
	for patch: Dictionary in [{level = 6}, {level = .5}, {phase = "x"}, {hero = null}]:
		_ok(Campaign.check(old.merged(patch, true)).is_empty(), "ancienne sauvegarde refusée %s" % patch)
	_wipe()


func _shop() -> void:
	var it := Campaign.new()
	it.new_game()
	it.hero.credits = 300
	_ok(it.take(&"upgrades", &"damage_1") and it.hero.credits == 200, "achat")
	_ok(not it.take(&"upgrades", &"damage_1"), "pas deux fois")
	_ok(not it.take(&"upgrades", &"volley_1"), "trop cher")
	_ok(not it.take(&"arsenal", &"dual") and it.shelf(&"arsenal")[1][3] == "Après le prologue", "une arme offerte ne s'achète pas")
	it.hero.weapons.append("dual")
	_ok(it.take(&"arsenal", &"dual") and it.take(&"arsenal", &"dual") and it.hero.weapon == "dual" and it.hero.credits == 200, "arme équipée")
	it.hero.credits = 110
	_ok(it.take(&"skills", &"cyber") and it.hero.skills.cyber == 1 and it.hero.credits == 60, "compétence")
	_ok(not it.take(&"skills", &"cyber"), "deuxième rang trop cher")
	it.hero.credits = 1000
	it.take(&"skills", &"cyber")
	it.take(&"skills", &"cyber")
	_ok(it.hero.skills.cyber == 3 and it.skill_cost(&"cyber") == -1 and not it.take(&"skills", &"cyber"), "rang maximal")
	for tab: StringName in [&"upgrades", &"arsenal", &"skills", &"body"]:
		_ok(it.shelf(tab).size() == {upgrades = 3, arsenal = 4, skills = 3, body = 3}[String(tab)], "rayon " + tab)
	it.start_level()
	_ok(it.world.weapon == &"dual" and it.world.max_shield == 38.0 and it.world.hero_damage == 17.0, "équipement porté au combat")
	_ok(not it.take(&"body", &"boots"), "atelier fermé pendant le combat")
	_ok(it.world.carried == [&"revolver", &"dual"], "toutes les armes possédées au combat")
	var again := Campaign.new()
	_ok(again.resume_save() and again.hero == it.hero, "équipement relu à l'identique")
	_pair()


## Deux armes et la carabine offerte après Cole.
func _pair() -> void:
	var it := Campaign.new()
	it.new_game()
	it.hero.credits = 1000
	_ok(it.shelf(&"arsenal")[3][3] == "Après Cole" and not it.take(&"arsenal", &"carbine"), "la carabine ne s'achète pas avant d'être offerte")
	it.start_level()
	_ok(it.world.carried == [&"revolver"], "une seule arme au départ")
	it.phase = &"story"
	for id: String in ["P", "1.1", "1.2", "1.3"]:
		if id != "P":
			it.choose(id)
		_win(it)
		it.next_level()
	_ok(it.hero.weapons == ["revolver", "dual", "shotgun", "carbine"] and it.hero.second == "carbine", "les trois cadeaux")
	_ok(Campaign.load_save().hero.weapons == it.hero.weapons, "cadeaux enregistrés")
	it.take(&"arsenal", &"dual")
	_ok(it.hero.second == "dual", "seconde arme choisie")
	it.take(&"arsenal", &"dual")
	_ok(it.hero.weapon == "dual" and it.hero.second == "revolver", "la seconde passe en premier")
	# Partie enregistrée avant les cadeaux : ils arrivent à la reprise.
	var old: Dictionary = it.saved.duplicate(true)
	old.done = ["P", "1.1"]
	old.place = "1.2"
	old.hero.weapons = ["revolver"]
	old.hero.weapon = "revolver"
	old.hero.second = ""
	_ok(Campaign.check(old) == old, "ancienne partie sur la carte acceptée")
	var back := Campaign.new()
	back.saved = old
	_ok(back.resume_save() and back.hero.weapons == ["revolver", "dual", "shotgun"] and back.hero.second == "", "cadeaux rattrapés")
	it.choose("2.1")
	it.start_level()
	_ok(it.world.carried.size() == it.hero.weapons.size() and it.hero.weapons.count("carbine") == 1, "toutes les armes à la gare")


func _saves() -> void:
	var it := Campaign.new()
	it.new_game()
	_win(it)
	it.take(&"body", &"boots")
	var good := Campaign.load_save()
	_ok(good.hero.items == ["boots"], "sauvegarde")
	# Coupure pendant l'écriture : le fichier temporaire ne compte pas.
	_put(".tmp", "{\"version\": 1, \"ph")
	_ok(Campaign.load_save() == good, "coupure pendant l'écriture")
	# Fichier principal abîmé : la copie précédente.
	for text: String in ["", "{", "[]", "null", "{\"version\": 99}", JSON.stringify(good).left(200)]:
		_put("", text)
		var spare := Campaign.load_save()
		_ok(spare.get("done") == ["P"] and spare.hero.items.is_empty() and spare.hero.credits == 400, "copie de secours")
	_put(".bak", "{")
	_ok(Campaign.load_save().is_empty(), "tout abîmé : pas de sauvegarde")
	for patch: Dictionary in [{place = "9"}, {place = "2.1"}, {done = ["x"]}, {done = ["P", "P"]}, {done = null}, {score = "a"}, {kills = INF}, {hero = null}]:
		_ok(Campaign.check(good.merged(patch, true)).is_empty(), "refus %s" % patch)
	for patch: Dictionary in [{weapon = "carbine"}, {weapons = ["revolver", "revolver"]}, {weapons = ["dual"], weapon = "dual"}, {weapons = ["revolver", "x"]},
			{skills = null}, {skills = {gunslinger = 4, cyber = 0, deadeye = 0}}, {skills = {gunslinger = .5, cyber = 0, deadeye = 0}},
			{upgrades = ["x"]}, {upgrades = ["damage_1", "damage_1"]}, {upgrades = [3]}, {items = ["x"]}, {worn = {torso = "boots"}}, {worn = {legs = "spurs"}}, {xp = 1000}, {credits = -1}, {level = 0}]:
		_ok(Campaign.check(good.merged({hero = good.hero.merged(patch, true)}, true)).is_empty(), "refus du héros %s" % patch)
	_ok(Campaign.check(good) == good, "sauvegarde valide acceptée")
	# Écriture impossible : la partie continue, l'avertissement s'affiche.
	var place := Campaign.path
	Campaign.path = "user://absent/campagne.json"
	it.save()
	_ok(it.session_only, "écriture refusée signalée")
	it.to_menu()
	_ok(it.resume_save() and it.hero.items == ["boots"], "progression gardée pour la session")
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
		@warning_ignore("integer_division")  # Troncature voulue : médiane, indice du milieu.
		var gain: int = earned[earned.size() / 2] if earned else 90
		print("CAMPAGNE niveau %d : %d/%d gagnés %s, %.0f s en moyenne, au plus %.0f s, %d crédits, équipé %s %s" % [index + 1, wins[0] + wins[1] + wins[2], count * 3, wins, time / count / 3.0, most / 60.0, gain, it.hero.upgrades, it.hero.skills.values()])
		it.hero.credits += gain
		it.phase = &"done"
		while wishes and it.take(wishes[0][0], wishes[0][1]):
			wishes.pop_front()
	tool.free()
