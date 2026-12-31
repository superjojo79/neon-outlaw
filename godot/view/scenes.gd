class_name Scenes
extends RefCounted
## Scènes en bande dessinée de la campagne, jouées par `Prologue`. Mêmes champs que
## `Prologue.PANELS`, plus : `fx` (retouche animée), `smoke` (filets de fumée, pixels
## de la planche) et `guard` (secondes pendant lesquelles un toucher est ignoré,
## pour qu'un doigt resté en jeu ne ferme pas la scène).

## Néons et avis holographique qui grésillent, faisceau du drone qui balaie.
## `t` suit la case (et s'arrête avec elle), `motion` vaut 0 en images fixes.
const STREET := "shader_type canvas_item;
uniform float t = 0.0;
uniform float motion = 1.0;
const vec2 SIZE = vec2(756.0, 1344.0);
const vec2 LAMP = vec2(495.0, 228.0);

// COLOR arrive dans fragment() déjà multipliée par la texture : garder le fondu à part.
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

float inside(vec2 p, vec4 box) {
	vec2 a = smoothstep(box.xy - 3.0, box.xy + 3.0, p) * (1.0 - smoothstep(box.zw - 3.0, box.zw + 3.0, p));
	return a.x * a.y;
}

float rnd(float x) {
	return fract(sin(x * 91.7) * 4375.5);
}

// Surtout allumé, avec de brèves chutes irrégulières.
float buzz(float seed) {
	float step_ = floor(t * 14.0 + seed * 7.0);
	float burst = step(.72, rnd(floor(t * 1.3 + seed) + seed * 3.0));
	return 1.0 - motion * burst * step(.45, rnd(step_ + seed * 11.0)) * .7;
}

void fragment() {
	vec2 p = UV * SIZE;
	vec2 uv = UV;
	float holo = inside(p, vec4(184.0, 272.0, 254.0, 372.0));
	float line = floor(p.y / 4.0);
	float torn = step(.93, rnd(line + floor(t * 11.0) * 13.0)) * step(.6, rnd(floor(t * 2.2)));
	uv.x += holo * torn * motion * 5.0 / SIZE.x;
	vec4 base = texture(TEXTURE, uv);
	float lit = smoothstep(.3, .6, max(base.g, base.b)) * smoothstep(.02, .15, base.g - base.r);
	float scan = .5 + .5 * sin((p.y - t * 26.0 * motion) * .9);
	base.rgb *= mix(1.0, (.4 + .6 * buzz(1.0)) * (.9 + .22 * scan), holo);
	float neon = inside(p, vec4(184.0, 578.0, 209.0, 613.0)) * (1.0 - buzz(2.0))
		+ inside(p, vec4(577.0, 459.0, 596.0, 510.0)) * (1.0 - buzz(3.0))
		+ inside(p, vec4(495.0, 514.0, 512.0, 533.0)) * (1.0 - buzz(5.0));
	base.rgb *= 1.0 - neon * lit;
	// Faisceau : un cône depuis le phare, qui oscille.
	vec2 d = p - LAMP;
	float aim = -.2 + .17 * sin(t * .9) * motion;
	float off = atan(d.x, d.y) - aim;
	float cone = 1.0 - smoothstep(.09, .2, abs(off));
	float reach = smoothstep(0.0, 14.0, d.y) * (1.0 - smoothstep(230.0, 500.0, length(d)));
	float rays = .85 + .15 * sin(off * 90.0 + t * 1.7 * motion);
	base.rgb += vec3(1.0, .6, .3) * cone * reach * rays * .27;
	COLOR = base * tint;
}"

## Le retour de Vesper, avant Couvre-feu.
const RETOUR := {folder = "arc1", image = "retour", fx = STREET, cue = "crepuscule", time = 9.0, guard = 1.5,
	camera = [[0, 1.55, .42, .26], [2.6, 1.55, .46, .27], [6.6, 1.0, .5, .5], [9, 1.04, .5, .52]],
	text = [["La nuit appartient au Syndicat.", .8, 4.4], ["Quelqu’un l’attendait.", 4.6, 99]], dust = 22,
	glow = [[495, 228, 34, 30, Color(1, .66, .3), .5, .12, 7.0], [219, 322, 70, 80, Color(.3, .95, 1), .14, .06, 23.0],
		[390, 640, 16, 14, Color(1, .66, .25), .5, .12, 9.0]]}

## L'étoile volée, avant la prison. La légende change sur le coup de timbale (5,2 s).
const ETOILE := {folder = "arc1", image = "etoile", cue = "trahison", time = 9.5, guard = 1.5,
	camera = [[0, 1.0, .5, .5], [1.8, 1.03, .5, .5], [8.2, 2.15, .48, .48]],
	text = [["Il n’y a qu’une étoile.", .9, 5.0], ["Cole ne l’a jamais rendue.", 5.2, 99]], dust = 14,
	glow = [[288, 503, 34, 30, Color(1, .55, .1), .4, .2, 5.0], [576, 712, 40, 30, Color(1, .6, .2), .3, .12, 11.0],
		[366, 653, 46, 46, Color(1, .82, .4), .05, .05, 2.2]]}

## La chute de Cole, après la prison.
const CHUTE := {folder = "arc1", image = "chute", cue = "maison", time = 11.0, guard = 1.5,
	camera = [[0, 2.3, .68, .515], [2.4, 2.3, .68, .515], [7.5, 1.0, .5, .5], [11, 1.04, .5, .5]],
	text = [["Cole la lui rend.", 1.0, 5.2], ["Cole : « D’abord la dette.\nEnsuite, il suffit d’un homme. »", 5.6, 99]], dust = 40,
	smoke = [[447, 632], [582, 612]],
	glow = [[600, 560, 210, 260, Color(1, .8, .55), .11, .04, .9], [515, 690, 34, 34, Color(1, .82, .4), .05, .05, 2.4]]}

## Les wagons de nuit, avant le triage : lueurs sous les wagons, phare du drone, hélices.
const WAGONS := {folder = "arc2", image = "wagons", cue = "syndicat", time = 8.5, guard = 1.5,
	camera = [[0, 1.7, .38, .2], [2.2, 1.7, .4, .24], [6.6, 1.0, .5, .5], [8.5, 1.04, .5, .52]],
	text = [["Chaque nuit, on charge le convoi.", .8, 4.4], ["En ville, les lampes restent éteintes.", 4.6, 99]], dust = 18,
	glow = [[268, 262, 26, 22, Color(1, .82, .45), .55, .12, 6.0], [318, 430, 80, 190, Color(1, .75, .4), .1, .04, 1.4],
		[390, 885, 90, 30, Color(1, .84, .25), .35, .12, 4.0], [300, 875, 60, 24, Color(1, .84, .25), .3, .1, 5.3],
		[118, 715, 60, 20, Color(1, .84, .25), .3, .1, 4.6], [690, 765, 66, 22, Color(1, .84, .25), .3, .1, 3.7],
		[145, 182, 38, 9, Color(.8, .85, 1), .12, .1, 41.0], [283, 156, 38, 9, Color(.8, .85, 1), .12, .1, 47.0],
		[358, 214, 36, 9, Color(.8, .85, 1), .12, .1, 43.0]]}

## Providence, avant le 2.3 : la ville morte et son puits scellé.
const PROVIDENCE := {folder = "arc2", image = "providence", cue = "ruines", time = 9.5, guard = 1.5,
	camera = [[0, 1.0, .5, .5], [1.6, 1.05, .52, .48], [7.5, 1.9, .36, .73], [9.5, 1.95, .36, .73]],
	text = [["Providence.\nPlus une lampe.", .9, 5.0], ["Et un puits scellé à l’acier.", 5.4, 99]], dust = 40,
	glow = [[640, 545, 80, 40, Color(1, .84, .25), .22, .1, 2.6]]}

## La chute de Vane, après le 2.3.
const VANE := {folder = "arc2", image = "vane", cue = "maison", time = 11.0, guard = 1.5,
	camera = [[0, 1.9, .68, .52], [2.6, 1.9, .68, .52], [7.5, 1.0, .5, .5], [11, 1.04, .5, .5]],
	text = [["Le courant de toute une ville.", 1.0, 5.2], ["Vane : « Tout ce courant\npour un seul homme. »", 5.6, 99]], dust = 40,
	glow = [[545, 545, 190, 50, Color(1, .86, .25), .2, .08, 2.4], [515, 640, 100, 22, Color(1, .84, .25), .25, .1, 3.6],
		[385, 810, 50, 18, Color(1, .84, .25), .2, .15, 9.0]]}

## Le canyon de verre, avant 3.1 : les drones balaient.
const PORTES := {folder = "arc3", image = "portes", cue = "syndicat", time = 8.5, guard = 1.5,
	camera = [[0, 1.6, .5, .2], [2.2, 1.6, .5, .26], [6.6, 1.0, .5, .5], [8.5, 1.04, .5, .52]],
	text = [["Le canyon a été fondu en verre.", .8, 4.4], ["Ici, tout ce qui chauffe est suivi.", 4.6, 99]], dust = 24,
	glow = [[189, 838, 40, 30, Color(1, .62, .24), .35, .2, 2.0], [520, 838, 34, 26, Color(1, .62, .24), .3, .2, 2.7],
		[380, 270, 260, 200, Color(1, .8, .5), .1, .04, .8]]}

## La mine, avant 3.2 : Vesper n'était pas le premier.
const MINE := {folder = "arc3", image = "mine", cue = "ruines", time = 9.5, guard = 1.5,
	camera = [[0, 1.0, .5, .5], [1.8, 1.04, .5, .52], [7.5, 1.8, .46, .68], [9.5, 1.85, .46, .68]],
	text = [["Sous la roche, des tables.\nDes sangles. Des dossiers.", .9, 5.0], ["Vesper n’était pas le premier.", 5.4, 99]], dust = 30,
	glow = [[154, 343, 30, 36, Color(1, .76, .35), .45, .14, 7.0], [418, 370, 24, 30, Color(1, .76, .35), .4, .14, 9.0],
		[568, 366, 20, 26, Color(1, .76, .35), .35, .14, 11.0], [462, 476, 80, 50, Color(1, .62, .2), .18, .1, 23.0]]}

## La chute de la Veuve, après 3.3.
const VEUVE := {folder = "arc3", image = "chute", cue = "maison", time = 11.0, guard = 1.5,
	camera = [[0, 2.3, .66, .54], [2.6, 2.3, .66, .54], [7.5, 1.0, .5, .5], [11, 1.04, .5, .5]],
	text = [["Son mari était l’un d’eux.", 1.0, 5.2], ["« Avant toi, il y en a eu d’autres.\nIls n’ont pas tenu. »", 5.6, 99]], dust = 34,
	glow = [[521, 697, 26, 26, Color(.72, 1, .3), .4, .25, 2.2], [380, 380, 260, 180, Color(1, .66, .3), .12, .04, .9]]}

## La Citadelle, avant les remparts.
const CITADELLE := {folder = "arc4", image = "citadelle", cue = "syndicat", time = 9.0, guard = 1.5,
	camera = [[0, 1.8, .5, .2], [2.4, 1.75, .5, .25], [7.0, 1.0, .5, .5], [9, 1.04, .5, .52]],
	text = [["Toute l’électricité de la vallée dort ici.", .8, 4.6], ["Nine tient les pompes. Il lui reste une nuit d’eau.", 4.8, 99]], dust = 30,
	glow = [[250, 90, 40, 120, Color(.95, .95, 1), .12, .05, 1.1], [505, 90, 40, 120, Color(.95, .95, 1), .12, .05, 1.7],
		[200, 440, 80, 30, Color(1, .3, .9), .2, .1, 9.0], [560, 750, 90, 30, Color(1, .3, .9), .2, .1, 6.0]]}

## Les plans, avant le bloc : la signature.
const PLANS := {folder = "arc4", image = "plans", cue = "trahison", time = 9.5, guard = 1.5,
	camera = [[0, 1.0, .5, .5], [2.0, 1.05, .48, .48], [8.0, 2.0, .3, .63]],
	text = [["Il reconnaît la table. Les sangles.", .9, 4.8], ["En bas des plans : Jonas.", 5.2, 99]], dust = 14,
	glow = [[80, 190, 60, 60, Color(1, .75, .35), .3, .1, 5.0]]}

## La chute de Sloane, après le 4.3.
const SLOANE := {folder = "arc4", image = "chute", cue = "maison", time = 12.0, guard = 1.5,
	camera = [[0, 2.0, .68, .4], [3.0, 1.9, .66, .42], [8.0, 1.0, .5, .5], [12, 1.04, .5, .5]],
	text = [["« Le Baron meurt.\nIl lui faut ton cœur. »", 1.0, 5.8], ["« Demande à ton vieil ami\nqui l’a dessiné. »", 6.2, 99]], dust = 30,
	smoke = [[420, 330]],
	glow = [[395, 350, 60, 40, Color(1, .65, .25), .4, .15, 8.0], [490, 395, 20, 20, Color(1, .6, .2), .35, .1, 3.0]]}

## Le relais, avant F.1.
const RELAIS := {folder = "arc5", image = "relais", cue = "syndicat", time = 8.5, guard = 1.5,
	camera = [[0, 1.6, .5, .3], [2.2, 1.6, .5, .32], [6.6, 1.0, .5, .5], [8.5, 1.04, .5, .52]],
	text = [["Tous les écrans de l’Ouest parlent par ici.", .8, 4.4], ["Le Baron regarde.", 4.6, 99]], dust = 24}

## Le toit, avant le duel.
const TOIT := {folder = "arc5", image = "toit", cue = "trahison", time = 9.5, guard = 1.5,
	camera = [[0, 2.0, .5, .25], [2.6, 2.0, .5, .27], [7.5, 1.0, .5, .5], [9.5, 1.04, .5, .52]],
	text = [["« Rends-moi mon cœur. »", .8, 4.6], ["« J’ai donné l’eau à ces gens.\nJe peux la reprendre. »", 5.0, 99]], dust = 24}

## La chute du Baron.
const BARON := {folder = "arc5", image = "chute", cue = "ruines", time = 9.5, guard = 1.5,
	camera = [[0, 1.8, .45, .38], [2.6, 1.8, .45, .4], [7.5, 1.0, .5, .5], [9.5, 1.04, .5, .52]],
	text = [["« Providence n’a pas voulu payer. »", .8, 4.6], ["« J’ai fermé la vanne moi-même. »", 5.0, 99]], dust = 24}

## L’épilogue : Red Mesa.
const AUBE := {folder = "arc5", image = "aube", cue = "maison", time = 11.0, guard = 1.5,
	camera = [[0, 1.7, .72, .34], [2.6, 1.7, .72, .36], [8.0, 1.0, .5, .5], [11, 1.04, .5, .5]],
	text = [["Les fenêtres de Red Mesa s’allument.", .8, 5.2], ["Vesper raccroche son étoile\nà la porte d’une maison vide.", 5.6, 99]], dust = 24}

## Jonas pardonné.
const POMPES := {folder = "arc5", image = "pompes", cue = "crepuscule", time = 9.0, guard = 1.5,
	camera = [[0, 1.4, .4, .35], [6.6, 1.0, .5, .5], [9, 1.04, .5, .52]],
	text = [["Aux pompes, Jonas tient la clé.", .8, 4.4], ["Nine ouvre les vannes.", 4.6, 99]], dust = 24}

## Vesper parti seul.
const CAMP := {folder = "arc5", image = "camp", cue = "maison", time = 11.0, guard = 1.5,
	camera = [[0, 1.0, .5, .5], [2.0, 1.02, .5, .5], [9.0, 1.6, .64, .46], [11, 1.65, .64, .46]],
	text = [["Au camp, le feu de Jonas est éteint.", .8, 5.2], ["Vesper reste seul devant l’étoile.", 5.6, 99]], dust = 24}

## Le prisonnier 7 rentré.
const RETROUVAILLES := {folder = "arc5", image = "veuve", cue = "crepuscule", time = 9.0, guard = 1.5,
	camera = [[0, 1.6, .45, .65], [6.6, 1.0, .5, .5], [9, 1.04, .5, .52]],
	text = [["Sur la route du canyon,", .8, 4.4], ["la Veuve retrouve son mari.", 4.6, 99]], dust = 24}

const BEFORE := {"1.1": [RETOUR], "1.3": [ETOILE], "2.1": [WAGONS], "2.3": [PROVIDENCE], "3.1": [PORTES], "3.2": [MINE], "4.1": [CITADELLE], "4.2": [PLANS], "F.1": [RELAIS], "F.2": [TOIT]}
const AFTER := {"1.3": [CHUTE], "2.3": [VANE], "3.3": [VEUVE], "4.3": [SLOANE]}


## Scènes qu'on peut revoir depuis le récit d'un lieu : la suite seulement s'il est gagné.
static func seen_at(place: String, done: Array, choices := {}) -> Array:
	return BEFORE.get(place, []) + (after(place, done, choices) if place in done else [])


## Les scènes qui suivent une victoire. Après le duel, l'épilogue dépend du choix sur Jonas et de la
## quête du prisonnier.
static func after(place: String, done: Array, choices: Dictionary) -> Array:
	var panels: Array = AFTER.get(place, []).duplicate()
	if place == Route.LAST:
		panels.append_array([BARON, AUBE])
		var made: String = choices.get("jonas", "")
		if made:
			panels.append(POMPES if made == "pardonne" else CAMP)
		if "Q4" in done:
			panels.append(RETROUVAILLES)
	return panels
