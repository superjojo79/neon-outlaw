class_name Level
extends RefCounted
## Niveaux de src/game/levels.ts.

## Le pilote : LEVELS[1] réduit au bandit et au robot.

const NEON_LINE := {
	title = "La Ligne des néons", width = 400.0, height = 700.0,
	spawn_rate = 2.0, total = 30, wave_size = 8,
	enemy_speed = 100.0, enemy_hp = 40.0, enemy_damage = 12.0,
	# Même proportion de deux bandits pour un robot que dans le niveau complet.
	types = [&"bandit", &"bandit", &"robot"],
	cover = [[118.0, 440.0], [298.0, 520.0]],
}
## Le même niveau tel qu'on y joue dans la gare. `cap` : ennemis présents à la fois.
static var STATION := NEON_LINE.merged({cap = 3, spawn_rate = 0.8, total = 20}, true)
## Essai d'un seul type d'ennemi dans la gare.
static func trial(type: StringName) -> Dictionary:
	var level := STATION.merged({title = "Essai : " + NAMES[type], total = 8, cap = 2, types = [type]}, true)
	if type in [&"marshal", &"boss"]:
		level.merge({total = 1, types = [&"bandit"]}, true)
		level[type] = true
	return level


const NAMES := {
	&"bandit": "bandit", &"masked": "bandit au masque", &"robot": "robot", &"sniper": "sniper", &"marshal": "marshal", &"cavalier": "Vane", &"vane": "Vane à pied", &"enforcer": "enforcer", &"charger": "taureau",
	&"drone": "drone", &"explosive": "mine volante", &"rider": "cavalier", &"veuve": "la Veuve", &"sloane": "le docteur Sloane", &"baron": "Baron Neon", &"boss": "Baron Neon",
}
const WEAPONS := {&"revolver": "revolver", &"dual": "deux revolvers", &"shotgun": "fusil à pompe", &"carbine": "carabine"}
## La campagne sème le générateur avec le numéro du niveau.
const SEED := 2

const GANG := [&"bandit", &"robot", &"explosive", &"enforcer", &"sniper", &"charger", &"rider"]
const ALL: Array[Dictionary] = [
	{road = 0, title = "Le Dernier Saloon", act = 1, description = "Red Mesa est assiégée. Le Syndicat Dust s'en empare.",
		width = 400.0, height = 700.0, spawn_rate = 1.5, total = 20, wave_size = 5, formation = &"",
		opening = [&"bandit", &"bandit", &"bandit", &"robot"], types = [&"bandit", &"bandit", &"robot", &"charger"],
		cover = [], enemy_speed = 80.0, enemy_hp = 30.0, enemy_damage = 10.0},
	{road = 1, title = "La Ligne des néons", act = 1, description = "Le Syndicat progresse vers la ville.",
		width = 400.0, height = 700.0, spawn_rate = 2.0, total = 30, wave_size = 8, formation = &"line",
		types = [&"bandit", &"bandit", &"robot", &"drone", &"sniper", &"charger", &"rider"],
		cover = [[118.0, 440.0], [298.0, 520.0]], enemy_speed = 100.0, enemy_hp = 40.0, enemy_damage = 12.0},
	{road = 2, title = "Le Canyon de verre", act = 2, description = "Les robots du Syndicat chassent.",
		width = 400.0, height = 700.0, spawn_rate = 2.5, total = 40, wave_size = 10, formation = &"flanks",
		types = [&"bandit", &"robot", &"drone", &"explosive", &"sniper", &"charger", &"rider"],
		cover = [[91.0, 460.0, &"barrier"], [309.0, 460.0, &"barrier"]], enemy_speed = 120.0, enemy_hp = 50.0, enemy_damage = 15.0},
	{road = 3, title = "La Citadelle", act = 2, description = "Le Syndicat s'installe dans la citadelle.",
		width = 400.0, height = 700.0, spawn_rate = 3.0, total = 50, wave_size = 10, formation = &"wedge", marshal = true, types = GANG,
		cover = [[158.0, 405.0, &"barrier"], [284.0, 525.0, &"crate"]], enemy_speed = 140.0, enemy_hp = 60.0, enemy_damage = 18.0},
	{road = 4, title = "Le Dernier Relais", act = 3, description = "Le Baron Neon se dresse.",
		width = 400.0, height = 700.0, spawn_rate = 3.5, total = 60, wave_size = 12, formation = &"flanks", types = GANG,
		cover = [[100.0, 490.0], [300.0, 490.0]], enemy_speed = 160.0, enemy_hp = 70.0, enemy_damage = 20.0},
	{road = 5, title = "Le Baron Neon", act = 3, description = "Le boss final. Le Baron Neon.",
		width = 400.0, height = 700.0, spawn_rate = 4.0, total = 30, wave_size = 10, formation = &"", boss = true, types = GANG,
		cover = [], enemy_speed = 180.0, enemy_hp = 80.0, enemy_damage = 25.0},
]
