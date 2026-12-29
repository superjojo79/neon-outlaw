class_name Route
extends RefCounted
## La carte : 15 lieux de l'histoire et 5 quêtes optionnelles.
## Données seules ; `Campaign` en tire le déroulé, `view/carte.gd` le dessin.

## Marchand de chaque arc : il s'installe dans le décor du niveau fini.
const ARCS := [
	["Le camp de Jonas", "Jonas", "« Prends. Tu me paieras en restant vivant. »"],
	["Red Mesa", "Odile", "« Le verre est offert. Le reste se paie. »"],
	["La Ligne", "Rivet", "« J’ai réparé pire. Montrez-moi ce qui grince. »"],
	["Le Canyon de verre", "Salomé", "« Tout ce que je vends est tombé d’un drone. »"],
	["La Citadelle", "Docteur Abel", "« Je soigne et je facture, dans cet ordre. »"],
	["Le relais et le toit", "Nine", "« Voilà enfin le visage du shérif. »"],
]

## Dans l'ordre de l'histoire. `level` : niveau dont les règles sont reprises (Level.ALL),
## en attendant des règles propres à chaque lieu. `rules` les retouche, `decor` remplace
## le décor du modèle, `after` désigne le lieu qui ouvre une quête, `reward` un trophée,
## `spot` la place sur l'image de la carte (756 × 1344).
## Difficulté d'un lieu, dans `rules` : `types` (menaces), `total`, `cap` (présents à la fois),
## `spawn_rate` (arrivées par seconde), `wave_size`, `lull` (secondes en plus entre deux vagues).
## `gear` : équipement attendu à l'arrivée ; absent, le lieu doit se gagner sans aucun achat.
const PLACES: Array[Dictionary] = [
	{id = "P", code = "P", arc = 0, level = 0, title = "Le camp", spot = Vector2(160, 1235),
		decor = "res://niveaux/arc1-camp.json",
		tip = "Pouce gauche : bouger. Touche un ennemi : Vesper tire dessus. Balaie d’un coup sec : esquiver.",
		text = "« Ton bras obéit. Ta tête, pas encore. Montre-moi trois cibles. »"},
	{id = "1.1", code = "1.1", arc = 1, level = 0, title = "Couvre-feu", spot = Vector2(330, 1120),
		decor = "res://niveaux/arc1-couvre-feu.json",
		tip = "Bouton d’arme : prends les pistolets jumeaux contre un groupe. Près d’une caisse, Vesper se baisse tant qu’il n’a pas de cible.",
		text = "Trois ans après, Vesper rentre à Red Mesa. La ville n’a plus le droit de sortir la nuit."},
	{id = "1.2", code = "1.2", arc = 1, level = 0, title = "Le Dernier Saloon", spot = Vector2(440, 1010),
		decor = "res://niveaux/arc1-saloon.json",
		tip = "L’homme au bouclier craint le fusil à pompe. Jauge pleine : attaque spéciale.",
		text = "Odile cache encore des armes. Les hommes du Syndicat viennent les chercher."},
	{id = "1.3", code = "1.3", arc = 1, level = 0, title = "La prison", spot = Vector2(560, 925),
		decor = "res://niveaux/arc1-prison.json",
		tip = "Ils peuvent maintenant arriver dans ton dos. Garde ta jauge pour Cole.",
		reward = &"star",
		text = "Cole occupe l’ancien bureau du shérif. Il porte toujours l’étoile de Vesper."},
	{id = "2.1", code = "2.1", arc = 2, level = 1, title = "Le Triage", spot = Vector2(150, 790),
		decor = "res://niveaux/arc2-triage.json",
		tip = "Les tireurs d’élite restent au loin : la carabine les atteint. Serrés de près, ils tirent en éventail.",
		text = "Les batteries de la ville partent par le rail. Il faut savoir où."},
	{id = "2.2", code = "2.2", arc = 2, level = 1, title = "Le Dépôt", spot = Vector2(300, 700),
		decor = "res://niveaux/arc2-depot.json",
		tip = "La grenade à gaz force à quitter l’abri. Sors du cercle dès qu’il est marqué.",
		text = "Vane garde ses convois au dépôt. Sans aiguillage, ils ne partiront pas."},
	{id = "2.3", code = "2.3", arc = 2, level = 1, title = "Providence", spot = Vector2(500, 785),
		decor = "res://niveaux/arc2-providence.json", reward = &"spurs",
		tip = "La gatling broie les caisses, pas l’acier. Frappe quand le servant recharge.",
		text = "Le convoi s’arrête à Providence. Plus une lampe, et un puits scellé à l’acier."},
	{id = "3.1", code = "3.1", arc = 3, level = 2, title = "Les portes de verre", spot = Vector2(640, 620),
		decor = "res://niveaux/arc3-portes.json",
		tip = "Touche une paroi de verre : tes balles y rebondissent vers l’ennemi caché et frappent plus fort. Ne reste pas dans le cercle du drone.",
		text = "Les drones du canyon suivent tout ce qui dégage de la chaleur."},
	{id = "3.2", code = "3.2", arc = 3, level = 2, title = "La mine", spot = Vector2(430, 585),
		decor = "res://niveaux/arc3-mine.json",
		tip = "Tirer sans pause chauffe l’arme et attire les drones. La vapeur te refroidit et te cache.",
		text = "Quelqu’un tire de très loin, et manque Vesper exprès."},
	{id = "3.3", code = "3.3", arc = 3, level = 2, title = "Le nid", spot = Vector2(230, 490),
		reward = &"scope", decor = "res://niveaux/arc3-nid.json",
		tip = "Elle reste derrière les rochers. Atteins-la par le verre, ou quand elle sort tirer.",
		text = "La Veuve porte les mêmes cicatrices que lui."},
	{id = "4.1", code = "4.1", arc = 4, level = 3, title = "Les remparts", spot = Vector2(440, 460),
		decor = "res://niveaux/arc4-remparts.json",
		tip = "Quand les gardes se regroupent, touche un transformateur cerclé de jaune. Change de place : ils tirent là où tu étais.",
		text = "La radio grésille : « Ici Nine, aux pompes. Il me reste une nuit d’eau. »"},
	{id = "4.2", code = "4.2", arc = 4, level = 3, title = "Le bloc", spot = Vector2(560, 370),
		decor = "res://niveaux/arc4-bloc.json",
		tip = "Chaque transformateur ne sert qu’une fois. Dans le noir, touche un Recousu au boîtier orange : il se battra pour toi.",
		text = "Vesper reconnaît la table. Sur les plans, la signature de Jonas."},
	{id = "4.3", code = "4.3", arc = 4, level = 3, title = "Sloane", spot = Vector2(645, 290),
		reward = &"sloane_arm", decor = "res://niveaux/arc4-sloane.json",
		tip = "Touche un transformateur jaune pour ouvrir la vitre. Vise Sloane dans le noir et sors des cercles rouges.",
		outro = "« Le Baron meurt. Il lui faut ton cœur. Demande à ton vieil ami qui l’a dessiné. »",
		text = "« Mon meilleur travail revient tout seul à l’atelier. »"},
	{id = "F.1", code = "F.1", arc = 5, level = 4, title = "Le relais", spot = Vector2(330, 290),
		decor = "res://niveaux/arc5-relais.json", decor_alone = "res://niveaux/arc5-relais-seul.json",
		rewards = {"pardonne": &"jonas_revolver", "seul": &"wild_heart"},
		tip = "Crève une citerne, puis touche le transformateur voisin : tout ce qui patauge grille. Toi aussi.",
		text = "Le relais protège le Baron. Il faut passer.",
		text_pardon = "« J’ai dessiné ton cœur. Je sais aussi ouvrir sa porte. »",
		text_alone = "« La porte est fermée. Tant pis pour elle. »"},
	{id = "F.2", code = "F.2", arc = 5, level = 5, title = "Le toit", spot = Vector2(230, 145),
		decor = "res://niveaux/arc5-toit.json",
		tip = "Casse les trois batteries. Quand il te tire à lui, sa poitrine s’ouvre. La roulade rompt le lien.",
		outro = "« Providence n’a pas voulu payer. J’ai fermé la vanne moi-même. »",
		text = "Le Baron tend la main : « Rends-moi mon cœur. »"},
	{id = "Q1", code = "?", arc = 1, level = 0, title = "La cloche", spot = Vector2(190, 1035), after = "1.1",
		reward = &"heavy_rounds", decor = "res://niveaux/arc1-cloche.json",
		tip = "Touche un baril : il saute. Il blesse aussi Vesper.",
		text = "Le pasteur veut reprendre la cloche que le Syndicat fond pour ses douilles."},
	{id = "Q2", code = "?", arc = 2, level = 1, title = "La dette de Rivet", spot = Vector2(695, 725), after = "2.1",
		reward = &"long_barrel", decor = "res://niveaux/arc2-dette.json",
		text = "Des chasseurs de primes viennent encaisser. Rivet n’a pas un sou."},
	{id = "Q3", code = "?", arc = 3, level = 2, title = "Le puits sec", spot = Vector2(100, 600), after = "3.1",
		reward = &"ceramic", decor = "res://niveaux/arc3-puits.json",
		tip = "Les mineurs sont avec toi. Une balle sur eux coûte des crédits ; trois, et c’est perdu.",
		text = "Une famille de mineurs tient son dernier puits contre les drones."},
	{id = "Q4", code = "?", arc = 4, level = 3, title = "Le prisonnier 7", spot = Vector2(690, 490), after = "4.1",
		reward = &"trigger", decor = "res://niveaux/arc4-prisonnier.json",
		tip = "Il est enchaîné au sol. Dans le noir, les gardes tirent au jugé : coupe loin de lui. Trois balles et c’est perdu.",
		outro = "« Dis à ma femme que je suis vivant. » La Veuve n’était pas veuve : le Syndicat la tenait avec ce mensonge.",
		text = "Un autre cobaye appelle depuis les cellules."},
	{id = "Q5", code = "?", arc = 5, level = 4, title = "La tombe", spot = Vector2(600, 1210), after = "F.1",
		reward = &"medallion", decor = "res://niveaux/arc5-tombe.json",
		tip = "Ils ne tirent pas : ils vont droit à la tombe. Trois pilleurs qui la touchent et c’est perdu.",
		text = "Vesper retourne à sa maison brûlée. Des pilleurs ont trouvé la tombe."},
]
const LAST := "F.2"
## Dernier arc jouable : prologue, arcs 1 à 4. L’arc 5 est écrit mais masqué tant qu’il n’est pas fini. La suite s'affiche « à venir », puis reste
## masquée. Monter ce nombre à chaque arc livré.
static var shipped := 4
const EPILOGUE := "Les fenêtres de Red Mesa s’allument. Vesper raccroche son étoile à la porte d’une maison vide."
## Selon le choix sur Jonas, et la quête du prisonnier.
const EPILOGUE_JONAS := {"pardonne": "Aux pompes, Jonas tient la clé pendant que Nine ouvre les vannes.",
	"seul": "Au camp, le feu de Jonas est éteint. Vesper reste seul devant l’étoile."}
const EPILOGUE_WIDOW := "Sur la route du canyon, la Veuve retrouve son mari."


const SLOTS := {&"arm": "Bras", &"eye": "Œil", &"legs": "Jambes", &"torso": "Torse"}
## Composants du corps (un seul porté par emplacement), ajouts d'armes et souvenir.
## Sans `gain`, l'effet reste à écrire : la pièce est gardée mais ne change rien.
## Sans `price`, elle ne se gagne que sur la carte.
const ITEMS := {
	&"heart": {name = "Cœur bionique", detail = "+25 PV max", slot = &"torso", price = 100, gain = {max_hp = 25.0}},
	&"plating": {name = "Armure Neon", detail = "+3 armure", slot = &"torso", price = 150, gain = {armor = 3.0}},
	&"boots": {name = "Bottes Neon", detail = "+50 vitesse", slot = &"legs", price = 100, gain = {speed = 50.0}},
	&"star": {name = "Étoile de shérif", detail = "+10 PV max, +1 armure", slot = &"torso", gain = {max_hp = 10.0, armor = 1.0}},
	&"spurs": {name = "Éperons à impulsion", detail = "Roulade : protection de retour 1 s plus tôt", slot = &"legs", gain = {recovery = 1.0}},
	&"scope": {name = "Lunette de la Veuve", detail = "Les ricochets frappent bien plus fort", slot = &"eye", gain = {bounce = true}},
	&"sloane_arm": {name = "Bras de Sloane", detail = "Après un spécial, un tiers de la jauge reste", slot = &"arm", gain = {keep = .33}},
	&"ceramic": {name = "Peau de céramique", detail = "+2 armure", slot = &"torso", gain = {armor = 2.0}},
	&"trigger": {name = "Détente réflexe", detail = "Recharge 25 % plus rapide", slot = &"arm", gain = {reload = .75}},
	&"heavy_rounds": {name = "Munitions lourdes", detail = "Revolver : +20 % de dégâts", gain = {power = {&"revolver": .2}}},
	&"long_barrel": {name = "Canon long", detail = "Carabine : +20 % de dégâts", gain = {power = {&"carbine": .2}}},
	&"medallion": {name = "Médaillon de June", detail = "Une fois par niveau, un coup mortel laisse 1 PV", gain = {lifeline = true}},
	&"jonas_revolver": {name = "Revolver de Jonas", detail = "Revolver : +25 % de dégâts", gain = {power = {&"revolver": .25}}},
	&"wild_heart": {name = "Cœur débridé", detail = "La jauge spéciale monte 25 % plus vite", gain = {charge = 1.25}},
}


static func find(id: String) -> Dictionary:
	for place in PLACES:
		if place.id == id:
			return place
	return {}


static func mains() -> Array[Dictionary]:
	return PLACES.filter(func(place: Dictionary) -> bool: return not place.has("after"))


static func is_quest(id: String) -> bool:
	return find(id).has("after")


## Lieu à terminer avant de pouvoir jouer celui-ci, ou "" au départ.
static func before(id: String) -> String:
	if is_quest(id):
		return find(id).after
	var last := ""
	for place in mains():
		if place.id == id:
			return last
		last = place.id
	return ""


static func is_open(id: String, done: Array) -> bool:
	var needed := before(id)
	return not find(id).is_empty() and (needed == "" or needed in done)


static func is_ready(id: String) -> bool:
	return find(id).arc <= shipped


## Ouvert et livré. Un lieu déjà terminé (ancienne campagne reprise) se rejoue toujours.
static func is_playable(id: String, done: Array) -> bool:
	return is_open(id, done) and (is_ready(id) or id in done)


## Le tracé se dévoile arc par arc ; une quête n'apparaît qu'en passant à côté.
static func is_shown(id: String, done: Array) -> bool:
	if id in done:
		return true
	# Au-delà du premier arc à venir, rien ; et aucune quête non livrée.
	if find(id).arc > shipped + (0 if is_quest(id) else 1):
		return false
	if is_quest(id):
		return is_open(id, done)
	var arc: int = find(id).arc
	for place in mains():
		if place.arc == arc:
			return is_open(place.id, done)
	return false


## Prochain lieu de l'histoire, ou "" quand elle est finie.
static func next(done: Array) -> String:
	for place in mains():
		if place.id not in done:
			return place.id
	return ""
