shader_type canvas_item;
// Pose un élément du kit dans la perspective du jeu, pixel par pixel, comme
// generateur/assembler.py. Les deux autres modes de mélange viennent de kit.gd.
render_mode blend_premul_alpha, unshaded;

const int GROUND = 0, TRACK = 1, SIDE = 2, FRONT = 3, FLAT = 4, SHADE = 5, POOL = 6, HALO = 7, SPILL = 8;
const float HEIGHT = 5.85, FOCAL = 730.0, HORIZON = 262.0;
uniform sampler2D image : filter_linear_mipmap, repeat_enable;
uniform int mode = 0;
uniform float grain = 2.7;               // pixels par unité de scène
uniform vec2 axis = vec2(205.0, 0.0717); // point de fuite, décalage de l'axe en mètres
uniform vec4 span = vec4(0.0);           // x0, x1, z0, z1
uniform vec2 rise = vec2(0.0);           // bas, haut
uniform vec4 crop = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 extra = vec4(0.0);
uniform vec3 mist = vec3(0.0);
uniform vec4 tint = vec4(1.0, 1.0, 1.0, 0.0);
uniform bool tint_all = false;
uniform bool veil = false;               // calque transparent : ce qui recouvre, à part
uniform bool live = false;               // élément animé, glissé sous `cover`
uniform sampler2D cover : filter_linear;
uniform vec4 frame = vec4(0.0, 0.0, 1.0, 1.0);   // place de `cover` dans la scène
uniform float power = 1.0;
varying vec2 scene;

void vertex() {
	scene = VERTEX;
}

vec3 dye(vec3 c) {
	vec3 v = c * 255.0;
	float l = dot(v, vec3(0.3, 0.59, 0.11));
	float pull = tint_all ? clamp((165.0 - (max(v.r, max(v.g, v.b)) - min(v.r, min(v.g, v.b)))) / 40.0, 0.0, 1.0)
		: clamp(((v.g + v.b) / 2.0 - v.r + 14.0) / 30.0, 0.0, 1.0);
	pull *= clamp((150.0 - l) / 60.0, 0.0, 1.0) * tint.a;
	return mix(c, min(vec3(1.0), l * 1.15 / 255.0 * tint.rgb), pull);
}

// Textures à alpha prémultiplié. `foot` : pixels de l'image par pixel d'écran.
vec4 read(vec2 at, float foot, bool wrap) {
	float level = log2(max(foot, 1.0));
	vec2 edge = 0.5 * exp2(level) / vec2(textureSize(image, 0));
	vec2 uv = wrap ? at : clamp(crop.xy + at * crop.zw, crop.xy + edge, crop.xy + crop.zw - edge);
	vec4 c = textureLod(image, uv, level);
	if (tint.a > 0.0 && c.a > 0.0) {
		c.rgb = dye(c.rgb / c.a) * c.a;
	}
	return c;
}

vec4 place(vec4 c, float z, float shade) {
	float f = clamp((z - 16.0) / 190.0, 0.0, 0.45);
	return vec4(c.rgb * shade * (1.0 - f) + mist * 0.62 * f * c.a, c.a);
}

void fragment() {
	vec2 p = scene - vec2(axis.x, HORIZON);
	vec2 size = vec2(textureSize(image, 0)) * crop.zw;
	float k = max(p.y, 0.5) / HEIGHT;
	float x = p.x / k + axis.y;
	float z = FOCAL / k;
	vec4 ink = vec4(0.0, 0.0, 0.0, mode >= POOL ? 1.0 : 0.0);
	if (mode == GROUND || mode == TRACK) {
		float fog = max(pow(clamp((z - 16.0) / 150.0, 0.0, 1.0), 0.8) * 0.8, 0.95 * exp(-max(p.y, 0.0) / 7.0));
		if (mode == GROUND) {
			vec3 c = read(vec2(x, z) / extra.x, size.y / extra.x * sqrt(z / HEIGHT) / (k * grain), true).rgb;
			vec3 far = mist * (0.5 + 0.45 * exp(-max(p.y, 0.0) / 9.0));
			ink = vec4(mix(c, far, fog), step(0.0, p.y));
			ink.rgb *= ink.a;
		} else if (p.y > 5.0 && abs(x - span.x) < extra.x / 2.0) {
			vec2 at = vec2((x - span.x) / extra.x + 0.5, (z + extra.z) / extra.y);
			vec4 c = read(at, size.y / extra.y * sqrt(z / HEIGHT) / (k * grain), true);
			ink = vec4(c.rgb * (1.0 - fog), c.a * (1.0 - fog * 0.7));
		}
	} else if (mode == SIDE) {
		float wall = span.x - axis.y;
		if (p.x * sign(wall) > 1.0) {
			float m = p.x / wall;
			float d = FOCAL / m;
			float y = HEIGHT - p.y / m;
			if (d >= span.z && d <= span.w && y >= 0.0 && y <= rise.y) {
				float u = fract((d - span.z) / extra.x);
				u = wall > 0.0 ? 1.0 - u : u;
				float foot = sqrt(size.y / rise.y / (m * grain) * (size.x / extra.x * d / abs(p.x) / grain));
				ink = place(read(vec2(u, 1.0 - y / rise.y), foot, false), d, 1.0);
			}
		}
	} else if (mode == FRONT) {
		float m = FOCAL / span.z;
		vec2 at = vec2(p.x / m + axis.y, HEIGHT - p.y / m);
		if (at.x >= span.x && at.x <= span.y && at.y >= rise.x && at.y <= rise.y) {
			float tall = rise.y - rise.x;
			vec2 uv = vec2((at.x - span.x) / (span.y - span.x), 1.0 - (at.y - rise.x) / tall);
			ink = place(read(uv, size.y / tall / (m * grain), false), span.z, extra.x);
		}
	} else if (mode == FLAT) {
		float m = p.y / (HEIGHT - rise.y);
		float a = p.x / m + axis.y;
		float d = FOCAL / m;
		if (p.y > 0.5 && a >= span.x && a <= span.y && d >= span.z && d <= span.w) {
			vec4 c = vec4(dye(extra.rgb) * (fract(d) < 0.07 ? 0.6 : 1.0), 1.0);
			if (extra.a > 0.5) {
				vec2 uv = vec2((a - span.x) / (span.y - span.x), 1.0 - (d - span.z) / (span.w - span.z));
				c = read(uv, size.y * span.z / FOCAL / grain * 2.0, false) * vec4(1.25, 1.25, 1.25, 1.0);
			}
			ink = place(c, d, 1.0);
		}
	} else if (mode == SHADE) {
		vec2 off = max(vec2(0.0), max(span.xz - vec2(x, z), vec2(x, z) - span.yw)) / vec2(extra.y, extra.y * 1.6);
		ink = vec4(vec3(p.y > 2.0 ? 1.0 - extra.x * exp(-dot(off, off)) : 1.0), 1.0);
	} else if (mode == POOL) {
		vec2 off = (vec2(x, z) - span.xz) / rise.y;
		ink.rgb = p.y > 2.0 ? extra.rgb * exp(-dot(off, off)) : vec3(0.0);
	} else if (mode == HALO) {
		vec2 off = (scene - span.xy) / rise.y;
		ink.rgb = extra.rgb * pow(clamp(1.0 - dot(off, off), 0.0, 1.0), 2.0);
	} else if (mode == SPILL) {
		float g = exp(-max(0.0, (x - span.x) * sign(-span.x)) / 1.8) * clamp((z - span.z + 1.5) / 3.0, 0.0, 1.0) * clamp((span.w + 1.5 - z) / 3.0, 0.0, 1.0);
		ink.rgb = p.y > 2.0 ? extra.rgb * g : vec3(0.0);
	}
	if (veil && mode == SHADE) {
		ink = vec4(0.0, 0.0, 0.0, 1.0 - ink.r);
	} else if (veil && mode >= POOL) {
		ink.a = 0.0;
	}
	if (live) {
		// Même résultat que si l'élément avait été peint avant ce qui le recouvre.
		vec4 over = textureLod(cover, (scene - frame.xy) / frame.zw, 0.0);
		ink *= power;
		ink.rgb = ink.rgb * (1.0 - over.a) + over.rgb * ink.a;
	}
	COLOR = ink;
}
