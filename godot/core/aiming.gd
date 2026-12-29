class_name Aiming
extends RefCounted
## Comment chaque tireur vise dans les niveaux dessinés. Tous les réglages sont ici.
## Il marche, s'arrête à portée quand sa ligne est dégagée, lève son arme pendant
## `lead`, tire vers la place de Vesper à cet instant, attend `after` et repart.
## `stays` : une fois à portée il ne repart plus, tant que Vesper y reste.

const TYPES := {
	&"bandit": {reach = 23.0, lead = .45, after = .30, every = 2.0, stays = false},
	&"masked": {reach = 23.0, lead = .45, after = .30, every = 2.0, stays = false},
	&"robot": {reach = 22.0, lead = .55, after = .45, every = 2.2, stays = false},
	&"enforcer": {reach = 21.0, lead = .60, after = .50, every = 2.0, stays = false},
	&"rider": {reach = 23.0, lead = .30, after = .15, every = 2.2, stays = false},
	&"drone": {reach = 22.0, lead = .35, after = .20, every = 1.6, stays = false},
	&"sniper": {reach = 24.0, lead = .90, after = .40, every = 3.0, stays = true},
	&"veuve": {reach = 30.0, lead = 1.25, after = .50, every = 2.0, stays = true},
	&"sloane": {reach = 3.0, lead = .90, after = .50, every = 2.0, stays = true},
	&"baron": {reach = INF, lead = .8, after = .50, every = 2.0, stays = true},
	# Ils ont déjà leur place dans la scène, d'où ils tirent sans cesse.
	&"marshal": {reach = INF, lead = .45, after = 0.0, every = 2.15, stays = false},
	&"cavalier": {reach = INF, lead = .9, after = 0.0, every = 2.0, stays = false},
	&"vane": {reach = INF, lead = .55, after = 0.0, every = 2.0, stays = false},
	&"boss": {reach = INF, lead = .45, after = 0.0, every = 0.0, stays = false},
}
## À l'essai : ils viennent plus près avant de viser, chacun à sa distance, et pressent
## le pas jusqu'à `rush` mètres par seconde tant qu'ils n'y sont pas. Le sniper reste loin.
const CLOSE := {
	&"bandit": {reach = 15.0, rush = 5.5},
	&"robot": {reach = 12.0, rush = 4.0},
	&"enforcer": {reach = 11.0, rush = 4.5},
	&"drone": {reach = 10.0, rush = 6.0},
	&"rider": {reach = 9.0, rush = 7.0},
}
## Réglage du jeu : vrai pour appliquer CLOSE.
const APPROACH := false
static var approach := APPROACH
## Marge de sortie, en mètres : il n'hésite pas au bord de sa portée.
const SLACK := 2.0
## Écarts d'une salve autour de la visée, en radians. Sans entrée : une seule balle.
const FAN := {&"robot": [-.05, .05], &"enforcer": [-.22, 0.0, .22], &"rider": [-.16, .16], &"marshal": [-.33, 0.0, .33]}
const BARON := {1: [-.29, 0.0, .29], 2: [-.4, -.2, 0.0, .2, .4], 3: [-.55, -.36, -.18, 0.0, .18, .36, .55]}


## Portée en mètres : INF pour qui ne s'arrête jamais.
static func reach(type: StringName) -> float:
	return CLOSE[type].reach if approach and CLOSE.has(type) else TYPES[type].reach


## Allure pressée, en mètres par seconde ; 0 : il garde son pas.
static func rush(type: StringName) -> float:
	return CLOSE[type].rush if approach and CLOSE.has(type) else 0.0


static func fan(foe: Body.Foe) -> Array:
	return BARON[foe.phase] if foe.type == &"boss" else FAN.get(foe.type, [0.0])


## Le Baron accélère d'une phase à l'autre.
static func every(foe: Body.Foe) -> float:
	return 2.35 - .29 * foe.phase if foe.type == &"boss" else float(TYPES[foe.type].every)
