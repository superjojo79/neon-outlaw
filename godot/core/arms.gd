class_name Arms
extends RefCounted
## Effet de la distance sur les armes de Vesper, dans les niveaux dessinés. Tout se
## règle ici. `reach` : portée en mètres, au-delà de laquelle la balle s'éteint.
## `power` : facteur des dégâts. `far` et `fade` : au-delà de `far` mètres, les dégâts
## sont multipliés par `fade`. Une arme absente garde ses valeurs de World.WEAPONS.

const SETS := {
	# Avant la 0.24.0 : rien ne change avec la distance.
	&"actuel": {},
	# A : chaque arme a sa portée, la carabine frappe plus fort.
	&"portees": {
		&"dual": {reach = 14.0}, &"revolver": {reach = 19.0}, &"carbine": {power = 1.4},
	},
	# C, en vigueur : comme A, mais le revolver, arme de départ, porte partout, et la carabine
	# reste moins forte que les jumeaux de près.
	&"mesure": {
		&"dual": {reach = 14.0}, &"carbine": {power = 1.15},
	},
	# B : tout porte, mais seule la carabine garde sa force au loin (60 % du terrain).
	&"distance": {
		&"revolver": {far = 14.4, fade = .5}, &"dual": {far = 14.4, fade = .5}, &"shotgun": {far = 14.4, fade = .5},
	},
}
## Jeu de réglages du jeu.
const CHOICE := &"mesure"
static var used := CHOICE


static func reach(weapon: StringName) -> float:
	return SETS[used].get(weapon, {}).get("reach", INF)


## Facteur des dégâts à `away` mètres.
static func power(weapon: StringName, away: float) -> float:
	var arm: Dictionary = SETS[used].get(weapon, {})
	return arm.get("power", 1.0) * (arm.get("fade", 1.0) if away > arm.get("far", INF) else 1.0)
