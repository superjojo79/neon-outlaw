class_name Campaign
extends RefCounted
## Campagne sur carte (`Route`) : déroulé, progression, boutique et sauvegarde.
## Les six niveaux d'origine (`Level.ALL`) servent encore de modèles de règles.

const VERSION := 2
const PATH := "user://campagne.json"
const WEAPONS := {
	&"revolver": ["Revolver", "Arme équilibrée de Vesper.", 0],
	&"dual": ["Pistolets jumeaux", "Deux armes à cadence rapide.", 90],
	&"shotgun": ["Fusil à pompe", "Gerbe rapprochée, dégâts lourds.", 160],
	&"carbine": ["Carabine", "Tirs précis à longue portée.", 220],
}
## Armes offertes : lieu gagné -> arme. Tout le réglage est ici. Les jumeaux après le
## prologue, le pompe avant le bouclier du Dernier Saloon, la carabine avant la gare et
## ses tireurs d'élite. Une arme offerte ne s'achète pas.
const GIFTS := {"P": "dual", "1.1": "shotgun", "1.3": "carbine"}
## Seule offerte à prendre d'office la seconde place (lieux à deux armes).
const SECOND_GIFT := "carbine"
const GIFT_LABELS := {"P": "Après le prologue", "1.1": "Après Couvre-feu", "1.3": "Après Cole"}
const COSTS := [50, 80, 120]
const SKILLS := {
	&"gunslinger": ["As du tir", ["+3 dégâts de base.", "+0,7 tir/s.", "Chaque quatrième tir inflige ×1,65 dégâts."]],
	&"cyber": ["Réflexes cyber", ["Bouclier de 15 PV.", "Bouclier de 25 PV.",
		"Bouclier de 38 PV et régénération de 7 PV/s après 3 s sans dégâts."]],
	&"deadeye": ["Œil mort", ["Duel 3,45 s, recharge 15 s, critique ×1,08 ; ricochet et recharge du duel sur élimination.",
		"Duel 3,85 s, recharge 13 s, critique ×1,16 ; une élimination peut prolonger le duel.",
		"Duel 4,25 s, recharge 11 s, critique ×1,24 ; marque une cible voisine supplémentaire."]],
}
## Compétences sans effet au combat tactique : plus vendues. La clé et les rangs déjà
## achetés restent dans la sauvegarde.
const RETIRED: Array[StringName] = [&"deadeye"]
## Ajouts d'armes ; les composants du corps sont dans `Route.ITEMS`.
const UPGRADES := {
	&"damage_1": ["Pistolet néon", "+5 dégâts", 100, {damage = 5.0}],
	&"fireRate_1": ["Cadence néon", "+1 tir/s", 150, {rate = 1.0}],
	&"volley_1": ["Double néon", "+1 tir par salve avec le revolver (sans effet sur les autres armes)", 300, {volley = 1}],
	&"clip_dual": ["Chargeur long", "Jumeaux : +6 balles au chargeur", 120, {clip = {&"dual": 6}}],
	&"spare_shotgun": ["Cartouchière", "Fusil à pompe : +4 cartouches en réserve", 120, {spare = {&"shotgun": 4}}],
	&"clip_revolver": ["Barillet de récupération", "Revolver : +2 balles au barillet", 140, {clip = {&"revolver": 2}}],
	&"clip_carbine": ["Chargeur de drone", "Carabine : +2 balles au chargeur", 140, {clip = {&"carbine": 2}}],
}
## Ajouts de Rivet : au rayon une fois l'arc 1 terminé.
const RIVET: Array[StringName] = [&"clip_dual", &"spare_shotgun"]
## Ajouts de Salomé : une fois l'arc 2 terminé.
const SALOME: Array[StringName] = [&"clip_revolver", &"clip_carbine"]
## Anciennes améliorations devenues des composants du corps.
const MOVED := {"maxHp_1": "heart", "armor_1": "plating", "speed_1": "boots"}
const SONGS := [&"red-mesa", &"rails", &"canyon", &"citadel", &"relay", &"baron"]
## Ennemis présents à la fois, arrivées et total. Les valeurs du jeu d'origine
## étaient réglées pour des ennemis dessinés plus petits et des tirs moins sûrs.
const PACE := [[3, .8, 20, 5], [3, .8, 24, 8], [3, .8, 26, 9], [3, .8, 18, 6], [4, .8, 28, 9], [3, .8, 14, 5]]

## Niveaux dont le décor est assemblé. Leur fichier donne le décor et les couverts ;
## les règles restent celles d'ici, et `tests/campagne.gd` vérifie qu'il dit la même chose.
const SCENES := {0: "res://niveaux/saloon-dernier.json", 1: "res://niveaux/gare-neons.json"}

static var path := PATH
static var _scenes := {}

var phase := &"menu"     # menu, map, story, playing, paused, done, lost, won
var place := "P"         # lieu choisi sur la carte
var done: Array = []     # lieux terminés
var best := {}           # meilleur score par lieu
var level := 0           # modèle de règles du lieu choisi
var replay := false      # le lieu venait d'une partie déjà gagnée
var earned := {}         # gains du dernier niveau : crédits, trophée
var hero := newcomer()
var score := 0
var kills := 0
var best_combo := 0
var world: World
## Duel final perdu en mode normal : la phase atteinte, où il reprendra. Oublié si le jeu est fermé.
var checkpoint := 0
## Recopié des réglages par le jeu avant de lancer un niveau.
var veteran := false
## Vrai si le téléphone a refusé d'écrire : la progression ne survit pas au jeu.
var session_only := false
var saved := {}


func _init() -> void:
	saved = load_save()


static func newcomer() -> Dictionary:
	return {level = 1, xp = 0, xp_to_next = 100, credits = 0, upgrades = [], weapon = "revolver", second = "", weapons = ["revolver"],
		skills = {gunslinger = 0, cyber = 0, deadeye = 0}, items = [], worn = {}, choices = {}}


static func scene(index: int) -> Blueprint:
	if SCENES.has(index) and not _scenes.has(index):
		_scenes[index] = Blueprint.open(SCENES[index])
	return _scenes.get(index)


static func plan(index: int) -> Dictionary:
	var pace: Array = PACE[index]
	var base: Dictionary = Level.ALL[index]
	# Les barrières n'ont pas encore d'image : une caisse dessinée se comporte en caisse.
	var cover: Array = base.cover.map(func(spot: Array) -> Array: return spot.slice(0, 2))
	if scene(index):
		cover = scene(index).level.cover
	return base.merged({cap = pace[0], spawn_rate = pace[1], total = pace[2], wave_size = pace[3], cover = cover,
		music = SONGS[index], plate = index}, true)


## Règles d'un lieu : celles de son modèle, retouchées, devant son décor.
static func plan_of(id: String) -> Dictionary:
	var spot := Route.find(id)
	var own := decor_of(id)
	# Combat tactique : le fichier du lieu dit tout, vagues, abris et entrées.
	if own and own.level.get("tactic", false):
		return own.level.merged({place = id, title = spot.title, road = Level.ALL[spot.level].road, plate = spot.level}, true)
	var result := plan(spot.level).merged(spot.get("rules", {}), true)
	result.title = spot.title
	var decor := decor_of(id)
	if decor:
		result.cover = decor.level.cover
	return result


static func decor_of(id: String) -> Blueprint:
	var spot := Route.find(id)
	if not spot.has("decor"):
		return scene(spot.level)
	return _decor(spot.decor)


static func _decor(path_to: String) -> Blueprint:
	if not _scenes.has(path_to):
		_scenes[path_to] = Blueprint.open(path_to)
	return _scenes[path_to]


static func act(index: int) -> int:
	return Level.ALL[index].act


# ------------------------------------------------------------------ déroulé

func new_game() -> void:
	done = []
	best = {}
	hero = newcomer()
	score = 0
	kills = 0
	best_combo = 0
	_go("P")
	phase = &"story"
	# Écrite tout de suite : l'ancienne campagne reste en copie jusqu'à la suivante.
	save()


func resume_save() -> bool:
	if phase != &"menu" or saved.is_empty():
		return false
	done = saved.done.duplicate()
	best = saved.best.duplicate()
	hero = saved.hero.duplicate(true)
	# Partie commencée avant les cadeaux : les lieux déjà gagnés les donnent.
	_offer(hero, done)
	score = saved.score
	kills = saved.kills
	best_combo = saved.best_combo
	_go(saved.place)
	phase = &"map"
	return true


func _go(id: String) -> void:
	place = id
	level = Route.find(id).level
	replay = id in done
	world = null


## Choisit un lieu ouvert de la carte.
func choose(id: String) -> bool:
	if phase != &"map" or not Route.is_playable(id, done):
		return false
	_go(id)
	phase = &"story"
	return true


func to_map() -> void:
	if phase in [&"story", &"done", &"lost", &"won"]:
		world = null
		phase = &"map"


func start_level() -> bool:
	if phase != &"story":
		return false
	world = World.new(plan_here(), level + 1)
	world.veteran = veteran
	world.fitted = true
	outfit(world)
	Grit.harden(world, int(Route.find(place).arc))
	phase = &"playing"
	return true


## Le niveau tel que cette partie le joue : le choix sur Jonas, puis la reprise du duel final.
func plan_here() -> Dictionary:
	var spot := Route.find(place)
	if spot.has("decor_alone") and hero.choices.get("jonas", "") != "pardonne":
		return _decor(spot.decor_alone).level.merged({title = spot.title, road = Level.ALL[spot.level].road, plate = spot.level}, true)
	var rules := plan_of(place)
	if place == Route.LAST and checkpoint >= 2 and not veteran:
		var last: Dictionary = rules.waves[-1]
		rules = rules.merged({resume = checkpoint, waves = [last], total = last.order.size()}, true)
	return rules


func story_text(id: String) -> String:
	var spot := Route.find(id)
	var made: String = hero.choices.get("jonas", "")
	var key: String = {"pardonne": "text_pardon", "seul": "text_alone"}.get(made, "text")
	return spot.get(key, spot.text)


func epilogue() -> String:
	var lines: Array[String] = [Route.EPILOGUE]
	var made: String = hero.choices.get("jonas", "")
	if Route.EPILOGUE_JONAS.has(made):
		lines.append(Route.EPILOGUE_JONAS[made])
	if "Q4" in done:
		lines.append(Route.EPILOGUE_WIDOW)
	return " ".join(lines)


## L'histoire est finie : le choix sur Jonas peut être repris pour voir l'autre route.
func can_redo_choice() -> bool:
	return Route.LAST in done


func outfit(target: World) -> void:
	for id: String in hero.upgrades:
		target.upgrade(UPGRADES[StringName(id)][3])
	for id: String in hero.worn.values():
		target.upgrade(Route.ITEMS[StringName(id)].get("gain", {}))
	# Les ajouts d'armes n'occupent aucun emplacement : ils agissent dès qu'on les a.
	for id: String in hero.items:
		var item: Dictionary = Route.ITEMS[StringName(id)]
		if not item.has("slot"):
			target.upgrade(item.get("gain", {}))
	target.equip(StringName(hero.weapon), hero.skills)
	# Combat tactique : toutes les armes possédées ; sinon les deux emportées.
	if target.tactic:
		target.carried.assign(Level.WEAPONS.keys().filter(func(id: StringName) -> bool: return String(id) in hero.weapons))
	else:
		target.carried.assign([hero.weapon, hero.second].filter(func(id: String) -> bool: return id != ""))


func pause() -> void:
	if phase == &"playing":
		phase = &"paused"


func resume() -> void:
	if phase == &"paused":
		phase = &"playing"


## Après chaque pas : fin du niveau, gagné ou perdu. Un lieu rejoué paie moitié
## crédits et expérience, sans points : sinon le score se fabrique à volonté.
func settle() -> void:
	if phase != &"playing" or world.phase == &"playing":
		return
	if world.phase == &"levelComplete":
		phase = &"done"
		replay = place in done
		var share := 2 if replay else 1
		@warning_ignore("integer_division")  # Troncature voulue : un lieu rejoué paie la moitié, arrondie au dessous.
		earned = {credits = world.credits / share, item = &""}
		hero.credits += earned.credits
		best[place] = maxi(int(best.get(place, 0)), world.score)
		@warning_ignore("integer_division")  # Troncature voulue : moitié de l'expérience d'un lieu rejoué.
		_gain(world.xp / share)
		if not replay:
			score += world.score
			kills += world.kills
			best_combo = maxi(best_combo, world.max_combo)
			done.append(place)
			var spot := Route.find(place)
			var reward: StringName = spot.get("reward", spot.get("rewards", {}).get(hero.choices.get("jonas", ""), &""))
			if reward and String(reward) not in hero.items:
				_own(String(reward))
				earned.item = reward
			earned.weapon = _offer(hero, [place])
	else:
		phase = &"lost"
		var chief := Baron.find(world)
		if chief and chief.mind is Baron.Mind:
			checkpoint = maxi(checkpoint, (chief.mind as Baron.Mind).phase)
	if phase == &"done":
		checkpoint = 0
	save()


## Donne les armes des lieux `places` qui manquent encore ; rend la dernière donnée.
static func _offer(who: Dictionary, places: Array) -> String:
	var given := ""
	for id: String in GIFTS:
		var weapon: String = GIFTS[id]
		if id in places and weapon not in who.weapons:
			who.weapons.append(weapon)
			given = weapon
			if weapon == SECOND_GIFT and who.second == "":
				who.second = weapon
	return given


static func _gift_place(weapon: String) -> String:
	var found: Variant = GIFTS.find_key(weapon)
	return "" if found == null else found


func retry() -> void:
	if phase == &"lost":
		world = null
		phase = &"story"


## Après la boutique : retour à la carte, ou fin de l'histoire.
func next_level() -> void:
	if phase != &"done":
		return
	world = null
	phase = &"won" if place == Route.LAST and not replay else &"map"
	save()


## Retient un choix lié à un personnage. Le premier est définitif : rejouer un lieu
## ne l'efface pas. Le premier : Jonas, après le 4.3.
func decide(key: String, option: String) -> bool:
	if key == "" or option == "" or hero.choices.has(key) and not can_redo_choice():
		return false
	hero.choices[key] = option
	save()
	return true


## Une pièce gagnée ou achetée se porte d'office si l'emplacement est libre.
func _own(id: String) -> void:
	hero.items.append(id)
	var item: Dictionary = Route.ITEMS[StringName(id)]
	if item.has("slot") and item.has("gain") and not hero.worn.has(String(item.slot)):
		hero.worn[String(item.slot)] = id


func to_menu() -> void:
	world = null
	phase = &"menu"
	saved = load_save() if not session_only else saved


func _gain(xp: int) -> void:
	hero.xp += xp
	while hero.xp >= hero.xp_to_next:
		hero.xp -= hero.xp_to_next
		hero.level += 1
		hero.xp_to_next = hero.xp_to_next * 3 / 2


# ------------------------------------------------------------------ atelier

func shopping() -> bool:
	return phase in [&"map", &"story", &"done"]


## Prix du rang suivant, ou -1 au maximum.
func skill_cost(id: StringName) -> int:
	var rank: int = hero.skills[id]
	return -1 if rank >= COSTS.size() else COSTS[rank]


## Lignes d'un rayon : identifiant, nom, détail, bouton, possible.
func shelf(tab: StringName) -> Array:
	var rows := []
	match tab:
		&"upgrades":
			for id: StringName in UPGRADES:
				var item: Array = UPGRADES[id]
				var owned: bool = String(id) in hero.upgrades
				if not owned and (id in RIVET and "1.3" not in done or id in SALOME and "2.3" not in done):
					continue
				rows.append([id, item[0], item[1], "Installé" if owned else "%d cr" % item[2], not owned and hero.credits >= item[2]])
		&"body":
			for id: StringName in Route.ITEMS:
				var item: Dictionary = Route.ITEMS[id]
				var owned: bool = String(id) in hero.items
				if not owned and not item.has("price"):
					continue
				var slot: String = Route.SLOTS.get(item.get("slot", &""), "")
				var words: String = item.detail + ("" if item.has("gain") else " · effet à venir")
				var title: String = item.name if slot == "" else "%s · %s" % [item.name, slot]
				if not owned:
					rows.append([id, title, words, "%d cr" % item.price, hero.credits >= item.price])
				elif not item.has("gain") or not item.has("slot"):
					rows.append([id, title, words, "Installé" if item.has("gain") else "Gardé", false])
				else:
					var worn: bool = hero.worn.get(String(item.slot)) == String(id)
					rows.append([id, title, words, "Porté" if worn else "Porter", not worn])
		&"arsenal":
			for id: StringName in WEAPONS:
				var item: Array = WEAPONS[id]
				var owned: bool = String(id) in hero.weapons
				var worn: bool = hero.weapon == String(id)
				var gift := "" if owned else _gift_place(String(id))
				rows.append([id, item[0], item[1], "1re arme" if worn else "2e arme" if hero.second == String(id) else "Emporter" if owned
					else GIFT_LABELS[gift] if gift else "%d cr" % item[2], not worn and not gift and (owned or hero.credits >= item[2])])
		&"skills":
			for id: StringName in SKILLS:
				var rank: int = hero.skills[id]
				var cost := skill_cost(id)
				if id in RETIRED:
					rows.append([id, SKILLS[id][0], "Rang %d/3 · sans effet au nouveau combat, retiré de la vente." % rank, "Retiré", false])
					continue
				rows.append([id, SKILLS[id][0], "Rang %d/3 · %s" % [rank, SKILLS[id][1][mini(rank, 2)]],
					"Maximum" if cost < 0 else "%d cr" % cost, cost >= 0 and hero.credits >= cost])
	return rows


## Achète, équipe ou entraîne. Une arme possédée devient la seconde ; la seconde passe
## en premier et l'ancienne première prend sa place. Refuse ce que `shelf` montre comme impossible.
func take(tab: StringName, id: StringName) -> bool:
	if not shopping() or not shelf(tab).any(func(row: Array) -> bool: return row[0] == id and row[4]):
		return false
	var key := String(id)
	match tab:
		&"upgrades":
			hero.credits -= UPGRADES[id][2]
			hero.upgrades.append(key)
		&"body":
			if key not in hero.items:
				hero.credits -= Route.ITEMS[id].price
				_own(key)
			hero.worn[String(Route.ITEMS[id].slot)] = key
		&"arsenal":
			if key not in hero.weapons:
				hero.credits -= WEAPONS[id][2]
				hero.weapons.append(key)
				if hero.second == "":
					hero.second = key
			elif hero.second == key:
				hero.second = hero.weapon
				hero.weapon = key
			else:
				hero.second = key
		&"skills":
			hero.credits -= skill_cost(id)
			hero.skills[key] += 1
	save()
	return true


# --------------------------------------------------------------- sauvegarde

func save() -> void:
	var data := {version = VERSION, place = place, done = done.duplicate(), best = best.duplicate(), hero = hero.duplicate(true), score = score, kills = kills,
		best_combo = best_combo, time = int(Time.get_unix_time_from_system())}
	session_only = not Store.write(path, data)
	saved = data


## La sauvegarde, sinon la précédente si elle est abîmée, sinon rien.
static func load_save() -> Dictionary:
	for file: String in [path, path + ".bak"]:
		var data := check(Store.read_one(file))
		if data:
			return data
	return {}


## Rend une sauvegarde sûre, aux bons types, ou un dictionnaire vide.
static func check(data: Dictionary) -> Dictionary:
	if data.get("version") == 1:
		data = _from_v1(data)
	if data.get("version") != VERSION or not data.get("hero") is Dictionary:
		return {}
	var h: Dictionary = data.hero
	for value: Variant in [data.get("score"), data.get("kills"), data.get("best_combo"), h.get("level"), h.get("xp"),
			h.get("xp_to_next"), h.get("credits")]:
		if not _count(value):
			return {}
	if h.level < 1 or h.xp >= h.xp_to_next or not _known(data.get("done"), _ids()):
		return {}
	if not data.get("place") is String or not Route.is_open(data.place, data.done):
		return {}
	if not _known(h.get("upgrades"), UPGRADES) or not _known(h.get("weapons"), WEAPONS) or "revolver" not in h.weapons or h.get("weapon") not in h.weapons:
		return {}
	if not _known(h.get("items"), Route.ITEMS) or not h.get("worn") is Dictionary:
		return {}
	for slot: Variant in h.worn:
		var id: Variant = h.worn[slot]
		if not id is String or id not in h.items or String(Route.ITEMS[StringName(id)].get("slot", "")) != str(slot):
			return {}
	var second: Variant = h.get("second")
	if not second is String or second != "" and (second not in h.weapons or second == h.weapon):
		return {}
	if not h.get("skills") is Dictionary or h.skills.size() != SKILLS.size():
		return {}
	var records: Variant = data.get("best", {})
	if not records is Dictionary:
		return {}
	var tops := {}
	for id: Variant in records:
		if not id is String or Route.find(id).is_empty() or not _count(records[id]):
			return {}
		tops[id] = int(records[id])
	var choices: Variant = h.get("choices", {})
	if not choices is Dictionary:
		return {}
	for key: Variant in choices:
		if not key is String or not choices[key] is String:
			return {}
	var skills := {}
	for id: StringName in SKILLS:
		var rank: Variant = h.skills.get(String(id))
		if not _count(rank) or rank > COSTS.size():
			return {}
		skills[String(id)] = int(rank)
	var result := {version = VERSION, place = data.place, done = data.done.duplicate(), best = tops, score = int(data.score), kills = int(data.kills),
		best_combo = int(data.best_combo), hero = {level = int(h.level), xp = int(h.xp), xp_to_next = int(h.xp_to_next), credits = int(h.credits),
		upgrades = h.upgrades.duplicate(), weapon = h.weapon, second = second, weapons = h.weapons.duplicate(), skills = skills,
		items = h.items.duplicate(), worn = h.worn.duplicate(), choices = choices.duplicate()}}
	if data.has("time"):
		result.time = data.time
	return result


## La campagne en six niveaux (0.16 à 0.38) devient des lieux terminés sur la carte :
## un niveau gagné couvre tous les lieux qui reprennent son modèle. Rien n'est retiré
## au joueur ; les trophées des lieux ainsi couverts sont donnés.
static func _from_v1(data: Dictionary) -> Dictionary:
	if not data.get("hero") is Dictionary or not _count(data.get("level")) or data.level >= Level.ALL.size() \
			or data.get("phase") not in ["story", "done", "won"] or (data.phase == "won" and data.level != Level.ALL.size() - 1):
		return {}
	var h: Dictionary = data.hero.duplicate(true)
	var won := int(data.level) + (0 if data.phase == "story" else 1)
	var finished: Array = []
	for spot in Route.mains():
		if spot.level < won:
			finished.append(spot.id)
	h.items = []
	h.worn = {}
	h.choices = {}
	var upgrades: Variant = h.get("upgrades")
	if not upgrades is Array:
		return {}
	h.upgrades = []
	var had := {}
	for id: Variant in upgrades:
		if not id is String or had.has(id):
			return {}
		had[id] = true
		if MOVED.has(id):
			h.items.append(MOVED[id])
			# Cœur et armure partagent le torse : le premier acheté reste porté.
			var slot := String(Route.ITEMS[StringName(MOVED[id])].slot)
			if not h.worn.has(slot):
				h.worn[slot] = MOVED[id]
		else:
			h.upgrades.append(id)
	for spot in Route.PLACES:
		var reward := String(spot.get("reward", ""))
		if spot.id in finished and reward:
			h.items.append(reward)
	var weapons: Variant = h.get("weapons")
	if not weapons is Array:
		return {}
	# Absente avant la 0.25.0 : la dernière arme acquise en dehors de la première.
	var others: Array = weapons.filter(func(id: Variant) -> bool: return id != h.get("weapon"))
	if h.get("second") not in others:
		h.second = others[-1] if others else ""
	_offer(h, finished)
	var place_now := Route.next(finished)
	var result := {version = VERSION, place = place_now if place_now else Route.LAST, done = finished, hero = h,
		score = data.get("score"), kills = data.get("kills"), best_combo = data.get("best_combo")}
	if data.has("time"):
		result.time = data.time
	return result


static func _ids() -> Dictionary:
	var result := {}
	for spot in Route.PLACES:
		result[StringName(spot.id)] = true
	return result


static func _count(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(value) and value >= 0 and value == floorf(value) and value < 1e15


static func _known(list: Variant, catalogue: Dictionary) -> bool:
	if not list is Array:
		return false
	var seen := {}
	for id: Variant in list:
		if not id is String or not catalogue.has(StringName(id)) or seen.has(id):
			return false
		seen[id] = true
	return true
