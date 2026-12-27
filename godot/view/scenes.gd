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
	text = [["Cole la lui rend.", 1.0, 5.2], ["« D’abord la dette.\nEnsuite, il suffit d’un homme. »", 5.6, 99]], dust = 40,
	smoke = [[447, 632], [582, 612]],
	glow = [[600, 560, 210, 260, Color(1, .8, .55), .11, .04, .9], [515, 690, 34, 34, Color(1, .82, .4), .05, .05, 2.4]]}

const BEFORE := {"1.1": [RETOUR], "1.3": [ETOILE]}
const AFTER := {"1.3": [CHUTE]}


## Scènes qu'on peut revoir depuis le récit d'un lieu : la suite seulement s'il est gagné.
static func seen_at(place: String, done: Array) -> Array:
	return BEFORE.get(place, []) + (AFTER.get(place, []) if place in done else [])
