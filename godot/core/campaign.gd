class_name Campaign
extends RefCounted
## Campagne en six niveaux : récit, progression, atelier et sauvegarde, d'après
## src/game/game.ts, progression.ts, save.ts et story.ts.

const VERSION := 1
const PATH := "user://campagne.json"
const WEAPONS := {
	&"revolver": ["Revolver", "Arme équilibrée de Vesper.", 0],
	&"dual": ["Pistolets jumeaux", "Deux armes à cadence rapide.", 90],
	&"shotgun": ["Fusil à pompe", "Gerbe rapprochée, dégâts lourds.", 160],
	&"carbine": ["Carabine", "Tirs précis à longue portée.", 220],
}
## Arme offerte une fois le premier niveau gagné : le sniper apparaît au suivant.
const GIFT := "carbine"
const COSTS := [50, 80, 120]
const SKILLS := {
	&"gunslinger": ["As du tir", ["+3 dégâts de base.", "+0,7 tir/s.", "Chaque quatrième tir inflige ×1,65 dégâts."]],
	&"cyber": ["Réflexes cyber", ["Bouclier de 15 PV, impulsion renforcée et élargie.", "Bouclier de 25 PV, recharge de l’impulsion −1 s.",
		"Bouclier de 38 PV, recharge −2 s, régénération de 7 PV/s après 3 s sans dégâts."]],
	&"deadeye": ["Œil mort", ["Duel 3,45 s, recharge 15 s, critique ×1,08 ; ricochet et recharge du duel sur élimination.",
		"Duel 3,85 s, recharge 13 s, critique ×1,16 ; une élimination peut prolonger le duel.",
		"Duel 4,25 s, recharge 11 s, critique ×1,24 ; marque une cible voisine supplémentaire."]],
}
const UPGRADES := {
	&"damage_1": ["Pistolet Neon", "+5 dégâts", 100, {damage = 5.0}],
	&"fireRate_1": ["Cadence Neon", "+1 tir/s", 150, {rate = 1.0}],
	&"volley_1": ["Double Neon", "+1 tir par salve avec le revolver (sans effet sur les autres armes)", 300, {volley = 1}],
	&"maxHp_1": ["Cœur bionique", "+25 PV max", 100, {max_hp = 25.0}],
	&"armor_1": ["Armure Neon", "+3 armure", 150, {armor = 3.0}],
	&"speed_1": ["Bottes Neon", "+50 vitesse", 100, {speed = 50.0}],
}
const STORY := [
	"Le piano du saloon joue encore, mais toute la ville est dans le noir. Vesper repère les câbles du Syndicat Dust. Ils pompent le courant de Red Mesa.",
	"Les rails rougeoient sous les bottes de Vesper. Un train blindé emporte les batteries de la ville. Il faut dégager la voie.",
	"Au fond du canyon, les drones suivent la chaleur du convoi. Vesper glisse son étoile de shérif dans la poussière. Les leurres sont prêts.",
	"Derrière les portes de la citadelle, une voix grésille à la radio. « Ici Red Mesa. Les pompes à eau tiendront encore dix minutes. »",
	"Le dernier relais alimente le bouclier du Baron. Vesper arme ses revolvers. Une seule ligne de défense sépare encore la ville de ses batteries.",
	"Sur le toit, le Baron Neon branche son armure au réseau. Ses canons virent au rouge. Détruis son armure pour rallumer Red Mesa.",
]
const SONGS := [&"red-mesa", &"rails", &"canyon", &"citadel", &"relay", &"baron"]
## Ennemis présents à la fois, arrivées et total. Les valeurs du jeu d'origine
## étaient réglées pour des ennemis dessinés plus petits et des tirs moins sûrs.
const PACE := [[3, .8, 20, 5], [3, .8, 24, 8], [3, .8, 26, 9], [3, .8, 18, 6], [4, .8, 28, 9], [3, .8, 14, 5]]

## Niveaux dont le décor est assemblé. Leur fichier donne le décor et les couverts ;
## les règles restent celles d'ici, et `tests/campagne.gd` vérifie qu'il dit la même chose.
const SCENES := {0: "res://niveaux/saloon-dernier.json", 1: "res://niveaux/gare-neons.json"}

static var path := PATH
static var _scenes := {}

var phase := &"menu"     # menu, story, playing, paused, done, lost, won
var level := 0
var hero := newcomer()
var score := 0
var kills := 0
var best_combo := 0
var world: World
## Vrai si le téléphone a refusé d'écrire : la progression ne survit pas au jeu.
var session_only := false
var saved := {}


func _init() -> void:
	saved = load_save()


static func newcomer() -> Dictionary:
	return {level = 1, xp = 0, xp_to_next = 100, credits = 0, upgrades = [], weapon = "revolver", second = "", weapons = ["revolver"],
		skills = {gunslinger = 0, cyber = 0, deadeye = 0}}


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


static func act(index: int) -> int:
	return Level.ALL[index].act


# ------------------------------------------------------------------ déroulé

func new_game() -> void:
	level = 0
	hero = newcomer()
	score = 0
	kills = 0
	best_combo = 0
	world = null
	phase = &"story"
	# Écrite tout de suite : l'ancienne campagne reste en copie jusqu'à la suivante.
	save()


func resume_save() -> bool:
	if phase != &"menu" or saved.is_empty():
		return false
	level = saved.level
	hero = saved.hero.duplicate(true)
	score = saved.score
	kills = saved.kills
	best_combo = saved.best_combo
	world = null
	phase = StringName(saved.phase)
	_gift()
	return true


func start_level() -> bool:
	if phase != &"story":
		return false
	world = World.new(plan(level), level + 1)
	world.fitted = true
	outfit(world)
	phase = &"playing"
	return true


func outfit(target: World) -> void:
	for id: String in hero.upgrades:
		target.upgrade(UPGRADES[StringName(id)][3])
	target.equip(StringName(hero.weapon), hero.skills)
	target.carried.assign([hero.weapon, hero.second].filter(func(id: String) -> bool: return id != ""))


func pause() -> void:
	if phase == &"playing":
		phase = &"paused"


func resume() -> void:
	if phase == &"paused":
		phase = &"playing"


## Après chaque pas : fin du niveau, gagné ou perdu.
func settle() -> void:
	if phase != &"playing" or world.phase == &"playing":
		return
	if world.phase == &"levelComplete":
		phase = &"done"
		score += world.score
		kills += world.kills
		best_combo = maxi(best_combo, world.max_combo)
		hero.credits += world.credits
		_gain(world.xp)
		_gift()
	else:
		phase = &"lost"
	save()


## Aussi pour une campagne commencée avant ce cadeau.
func _gift() -> void:
	if (level > 0 or phase == &"done") and GIFT not in hero.weapons:
		hero.weapons.append(GIFT)
		if hero.second == "":
			hero.second = GIFT


func retry() -> void:
	if phase == &"lost":
		world = null
		phase = &"story"


func next_level() -> void:
	if phase != &"done":
		return
	if level + 1 >= STORY.size():
		phase = &"won"
	else:
		level += 1
		world = null
		phase = &"story"
	save()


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
	return phase in [&"story", &"done"]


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
				rows.append([id, item[0], item[1], "Installé" if owned else "%d cr" % item[2], not owned and hero.credits >= item[2]])
		&"arsenal":
			for id: StringName in WEAPONS:
				var item: Array = WEAPONS[id]
				var owned: bool = String(id) in hero.weapons
				var worn: bool = hero.weapon == String(id)
				var gift: bool = String(id) == GIFT and not owned
				rows.append([id, item[0], item[1], "1re arme" if worn else "2e arme" if hero.second == String(id) else "Emporter" if owned
					else "Au niveau 2" if gift else "%d cr" % item[2], not worn and not gift and (owned or hero.credits >= item[2])])
		&"skills":
			for id: StringName in SKILLS:
				var rank: int = hero.skills[id]
				var cost := skill_cost(id)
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
	var data := {version = VERSION, phase = String(phase) if phase in [&"done", &"won"] else "story", level = level,
		hero = hero.duplicate(true), score = score, kills = kills, best_combo = best_combo, time = int(Time.get_unix_time_from_system())}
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
	if data.get("version") != VERSION or not data.get("hero") is Dictionary:
		return {}
	var h: Dictionary = data.hero
	for value: Variant in [data.get("level"), data.get("score"), data.get("kills"), data.get("best_combo"), h.get("level"), h.get("xp"),
			h.get("xp_to_next"), h.get("credits")]:
		if not _count(value):
			return {}
	if data.level >= STORY.size() or data.get("phase") not in ["story", "done", "won"] or h.level < 1 or h.xp >= h.xp_to_next:
		return {}
	if data.phase == "won" and data.level != STORY.size() - 1:
		return {}
	if not _known(h.get("upgrades"), UPGRADES) or not _known(h.get("weapons"), WEAPONS) or "revolver" not in h.weapons or h.get("weapon") not in h.weapons:
		return {}
	if not h.get("skills") is Dictionary or h.skills.size() != SKILLS.size():
		return {}
	var skills := {}
	for id: StringName in SKILLS:
		var rank: Variant = h.skills.get(String(id))
		if not _count(rank) or rank > COSTS.size():
			return {}
		skills[String(id)] = int(rank)
	# Absente des anciennes sauvegardes : la dernière arme acquise en dehors de la première.
	var others: Array = h.weapons.filter(func(id: String) -> bool: return id != h.weapon)
	var second: Variant = h.get("second")
	if second not in others:
		second = others[-1] if others else ""
	return {version = VERSION, phase = data.phase, level = int(data.level), score = int(data.score), kills = int(data.kills),
		best_combo = int(data.best_combo), hero = {level = int(h.level), xp = int(h.xp), xp_to_next = int(h.xp_to_next), credits = int(h.credits),
		upgrades = h.upgrades.duplicate(), weapon = h.weapon, second = second, weapons = h.weapons.duplicate(), skills = skills}}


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
