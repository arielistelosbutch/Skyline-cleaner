shader_type spatial;
// Dekorativní sklo (domy, mrakodrapy). V noci se náhodná okna rozsvítí –
// u sloučených fasád podle buněk světové pozice (patro × okno).
render_mode cull_disabled, specular_schlick_ggx;

global uniform float night_amount;

uniform bool use_vertex_color = false;
uniform vec4 base_color : source_color = vec4(0.32, 0.42, 0.46, 0.55);
uniform float metallic = 0.1;
uniform float roughness = 0.08;
uniform float metallic_specular = 0.5;
// true = jedno okno na instanci (pozice uzlu), false = buňky fasády
uniform bool per_node = true;
uniform bool transparent = true;
uniform bool night_lights = true;

varying vec3 wpos;
varying vec3 wnrm;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 c = use_vertex_color ? COLOR.rgb : base_color.rgb;
	ALBEDO = c;
	METALLIC = metallic;
	ROUGHNESS = roughness;
	SPECULAR = metallic_specular;
	if (transparent) {
		float ndv = abs(dot(NORMAL, VIEW));
		ALPHA = clamp(base_color.a + pow(1.0 - ndv, 4.0) * 0.4, 0.0, 1.0);
	}
	if (night_lights && night_amount > 0.01) {
		vec2 cell;
		float detail = 1.0;
		float frame = 1.0;
		float side = 1.0;
		vec2 big = vec2(0.0);
		float lit;
		if (per_node) {
			cell = NODE_POSITION_WORLD.xz * 0.37 + vec2(NODE_POSITION_WORLD.y);
			lit = step(0.5, hash(cell));
		} else {
			// souřadnice podél stěny (ne x+z – na natočených věžích to dělalo šikmé pruhy)
			vec2 t = normalize(vec2(-wnrm.z, wnrm.x) + vec2(1e-4, 0.0));
			vec2 cc = vec2(dot(wpos.xz, t) / 1.9, wpos.y / 3.4);
			cell = floor(cc);
			// okenní rámy a meziokenní pás, ať jsou svítící okna oddělená
			vec2 f = fract(cc);
			frame = step(0.12, f.x) * step(f.x, 0.88) * step(0.18, f.y) * step(f.y, 0.82);
			// kanceláře svítí po skupinách oken v jednom patře, ne jako náhodný šum
			float grp = hash(vec2(floor(cc.x / 4.0), cell.y) + 5.1);
			lit = step(0.62, grp) * step(0.15, hash(cell));
			// detail = 1 blízko; 0 když je okno jen pár pixelů – pak se jas plynule
			// slije v průměr, jinak by vzdálené věže jiskřily
			float fw = max(fwidth(cc.x), fwidth(cc.y));
			detail = 1.0 - smoothstep(0.15, 0.4, fw);
			big = floor(cc / vec2(8.0, 4.0));
			side = 1.0 - smoothstep(0.5, 0.8, abs(wnrm.y));
		}
		float pick = hash(cell + 3.7);
		vec3 warm = mix(vec3(1.0, 0.72, 0.42), vec3(0.95, 0.92, 0.85), pick);
		// tu a tam televize nebo barevná lampička (Etapa 8)
		if (pick > 0.8 && pick < 0.9) {
			warm = vec3(0.45, 0.6, 1.0) * (0.6 + 0.25 * sin(TIME * 3.1 + pick * 50.0) + 0.15 * sin(TIME * 7.7));
		} else if (pick >= 0.9) {
			warm = mix(vec3(1.0, 0.5, 0.55), vec3(0.75, 0.55, 1.0), fract(pick * 13.0));
		}
		lit *= frame;
		if (detail < 1.0) {
			float avg = 0.12 + 0.16 * hash(big + 11.3);
			warm = mix(vec3(0.98, 0.8, 0.58), warm, detail);
			lit = mix(avg, lit, detail);
		}
		lit *= side;
		EMISSION = warm * lit * night_amount * 0.6;
	}
}
