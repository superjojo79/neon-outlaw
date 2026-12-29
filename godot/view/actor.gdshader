shader_type canvas_item;
// Case de la planche, liseré, pas alternés et éclat d'impact.
uniform vec4 cell = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 rim : source_color = vec4(0.0);
uniform vec3 ambient = vec3(1.0);
uniform float gain = 1.0;
uniform float stride = 0.0;
uniform bool premultiplied = false;
uniform float flash = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.85, 0.6, 1.0);

// La texture est lue dans fragment() : la passer en argument (TEXTURE) fait échouer le compilateur de Godot.
vec2 sheet_uv(vec2 at) {
	return cell.xy + clamp(at, 0.0, 1.0) * cell.zw;
}

vec4 inside(vec4 ink, vec2 at) {
	vec2 box = step(vec2(0.004), at) * step(at, vec2(0.996));
	ink *= box.x * box.y;
	if (premultiplied && ink.a > 0.0) {
		ink.rgb /= ink.a;
	}
	return ink;
}

void fragment() {
	vec2 at = (UV - cell.xy) / cell.zw;
	float side = at.x < 0.5 ? -1.0 : 1.0;
	at.y += max(0.0, side * stride) * smoothstep(0.62, 0.86, at.y);
	vec4 ink = inside(texture(TEXTURE, sheet_uv(at)), at);
	float edge = 0.0;
	if (rim.a > 0.0 && ink.a < 0.95) {
		edge = max(max(inside(texture(TEXTURE, sheet_uv(at + vec2(0.014, 0.0))), at + vec2(0.014, 0.0)).a, inside(texture(TEXTURE, sheet_uv(at - vec2(0.014, 0.0))), at - vec2(0.014, 0.0)).a),
			max(inside(texture(TEXTURE, sheet_uv(at + vec2(0.0, 0.014))), at + vec2(0.0, 0.014)).a, inside(texture(TEXTURE, sheet_uv(at - vec2(0.0, 0.007))), at - vec2(0.0, 0.007)).a)) * rim.a;
	}
	float alpha = ink.a + edge * (1.0 - ink.a);
	vec3 body = ink.rgb * gain * ambient;
	vec3 color = mix(rim.rgb, body, alpha > 0.0 ? ink.a / alpha : 0.0);
	COLOR = vec4(mix(color, flash_color.rgb, flash * ink.a), alpha * COLOR.a);
}
