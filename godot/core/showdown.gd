class_name Showdown
extends RefCounted
## Effet du Duel selon l'arme tenue quand il s'achève, dans les niveaux dessinés.
## Tous les réglages sont ici ; les distances sont en mètres. `marked` : part du tir
## critique d'origine que reçoit chaque ennemi marqué.

const EFFECTS := {
	# Verdict : le Duel d'origine, un tir critique par ennemi marqué.
	&"revolver": {name = "Verdict", marked = 1.0},
	# Rafale : pendant `time` secondes, il ne vise que les ennemis marqués, à cadence
	# multipliée par `rate`, sans limite de portée et sans toucher les autres. Les couverts l'arrêtent.
	&"dual": {name = "Rafale", marked = 0.0, time = 3.0, rate = 2.0},
	# Décharge : à moins de `reach`, chacun prend `damage` fois le tir de base et recule
	# de `push` ; les couverts à moins de `cover` sont détruits. Baron et Marshal ne reculent pas.
	&"shotgun": {name = "Décharge", marked = .5, reach = 12.0, damage = 5.0, push = 4.0, cover = 7.0},
	# Percée : un trait par ennemi marqué. Il traverse tout, et ceux qu'il croise à
	# moins de `width` prennent `through` fois le tir critique.
	# Ensuite, pendant `time` secondes, ses balles traversent les couverts.
	&"carbine": {name = "Percée", marked = 1.0, width = .8, through = .6, time = 4.0},
}
## Faux : le Duel d'origine pour toutes les armes.
static var varied := true


static func of(weapon: StringName) -> Dictionary:
	return EFFECTS[weapon if varied else &"revolver"]
