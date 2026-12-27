class_name Arms
extends RefCounted
## Effet de la distance sur les armes de Vesper, dans les niveaux dessinés. Tout se
## règle ici. `reach` : portée en mètres, au-delà de laquelle la balle s'éteint.
## `power` : facteur des dégâts. `far` et `fade` : au-delà de `far` mètres, les dégâts
## sont multipliés par `fade` ; en deçà de `near`, par `blunt`. Une arme absente garde ses valeurs de World.WEAPONS.

const SETS := {
	# Avant la 0.24.0 : rien ne change avec la distance.
	&"actuel": {},
	# A : chaque arme a sa portée, la carabine frappe plus fort.
	&"portees": {
		&"dual": {reach = 14.0}, &"revolver": {reach = 19.0}, &"carbine": {power = 1.4},
	},
	# C, de la 0.24.0 à la 0.37.0 : comme A, mais le revolver, arme de départ, porte partout, et la carabine
	# reste moins forte que les jumeaux de près.
	&"mesure": {
		&"dual": {reach = 14.0}, &"carbine": {power = 1.15},
	},
	# D, en vigueur : un rôle par arme. Fusil à pompe : le groupe tout près. Jumeaux : la cible
	# seule à moyenne distance. Carabine : le fond, gênée de près. Revolver : partout, inchangé.
	&"roles": {
		&"dual": {reach = 14.0}, &"shotgun": {power = .85, far = 6.0, fade = .6},
		&"carbine": {power = 1.15, near = 9.0, blunt = .55},
	},
	# B : tout porte, mais seule la carabine garde sa force au loin (60 % du terrain).
	&"distance": {
		&"revolver": {far = 14.4, fade = .5}, &"dual": {far = 14.4, fade = .5}, &"shotgun": {far = 14.4, fade = .5},
	},
}
## Jeu de réglages du jeu.
const CHOICE := &"roles"
static var used := CHOICE


static func reach(weapon: StringName) -> float:
	return SETS[used].get(weapon, {}).get("reach", INF)


## Facteur des dégâts à `away` mètres.
static func power(weapon: StringName, away: float) -> float:
	var arm: Dictionary = SETS[used].get(weapon, {})
	var bent: float = arm.get("fade", 1.0) if away > arm.get("far", INF) else arm.get("blunt", 1.0) if away < arm.get("near", 0.0) else 1.0
	return arm.get("power", 1.0) * bent
