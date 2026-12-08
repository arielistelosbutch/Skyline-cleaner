// Společné tělo shaderu zeleně (foliage.gdshader = oboustranné, foliage_trees.gdshader = koruny stromů).

global uniform float season_spring;
global uniform float season_autumn;
global uniform float season_winter;
global uniform float wind_strength;

// 0 = strom/keř, 1 = tráva, 2 = květiny (v zimě zmizí pod sněhem), 3 = kopce v dálce
uniform int kind = 0;
uniform float sway = 0.0;
// houpání korun stromů (jen kind 0; keře jsou nízko, takže se nehýbou)
uniform float crown_sway = 0.09;

// flat: pozice instance se nesmí interpolovat – ve městě (x = −2200) by drobné
// rozdíly mezi pixely v hashi dělaly zrnité problikávání koruny
varying flat vec3 inst_pos;
varying float leaf;
varying float conifer;
varying float fruit;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	inst_pos = MODEL_MATRIX[3].xyz;
	vec3 c = COLOR.rgb;
	leaf = smoothstep(0.02, 0.1, c.g - max(c.r, c.b));
	conifer = smoothstep(0.58, 0.66, c.b / max(c.g, 0.01)) * leaf;
	fruit = step(0.7, c.r) * step(c.g, 0.3) * step(c.b, 0.3);
	if (kind == 2) {
		// květiny v zimě pod sněhem, na podzim jich ubývá
		VERTEX *= max(0.0, 1.0 - season_winter * 1.2 - season_autumn * 0.4);
	}
	if (kind == 1) {
		VERTEX.y *= 1.0 - season_winter * 0.55;
	}
	if (sway > 0.0) {
		float h = max(VERTEX.y, 0.0);
		float ph = inst_pos.x * 0.37 + inst_pos.z * 0.23;
		float w = sin(TIME * 1.6 + ph) * 0.6 + sin(TIME * 2.9 + ph * 1.7) * 0.4;
		VERTEX.x += w * sway * h * h * (0.6 + wind_strength);
		VERTEX.z += w * sway * h * h * 0.4 * (0.6 + wind_strength);
	}
	if (kind == 0 && crown_sway > 0.0) {
		// koruna se pomalu kolébá, kmen dole stojí; každý strom má jinou fázi
		float k = smoothstep(1.0, 4.0, VERTEX.y);
		float ph = inst_pos.x * 0.29 + inst_pos.z * 0.41;
		float gust = 0.55 + wind_strength * 1.6;
		float wx = sin(TIME * 0.9 + ph) * 0.7 + sin(TIME * 1.7 + ph * 1.3 + VERTEX.y * 0.6) * 0.3;
		float wz = sin(TIME * 0.7 + ph * 0.8 + 1.3) * 0.6 + sin(TIME * 2.1 + ph) * 0.2;
		VERTEX.x += wx * crown_sway * k * gust;
		VERTEX.z += wz * crown_sway * k * gust * 0.7;
	}
}

void fragment() {
	vec3 c = COLOR.rgb;
	float r = hash(inst_pos.xz);
	// jablka dozrávají v létě a na podzim, v zimě a na jaře na stromě nejsou
	if (fruit > 0.5 && season_winter + season_spring > 0.35 + r * 0.3) {
		discard;
	}
	float decid = leaf * (1.0 - conifer);
	// jaro: svěží světlejší zeleň
	c = mix(c, c * vec3(1.05, 1.12, 0.9) + vec3(0.03, 0.04, 0.0), season_spring * leaf);
	// podzim: listnaté stromy a keře žloutnou a rudnou, tráva hnědne
	vec3 autumn = mix(vec3(0.85, 0.55, 0.12), vec3(0.78, 0.28, 0.1), smoothstep(0.35, 0.85, r));
	autumn = mix(autumn, vec3(0.9, 0.75, 0.2), step(0.8, r));
	float grass_k = kind == 1 ? 1.0 : 0.0;
	vec3 autumn_c = mix(autumn * (0.8 + 0.4 * c.g), mix(c, vec3(0.62, 0.58, 0.3), 0.55), grass_k);
	c = mix(c, autumn_c, season_autumn * decid);
	// zima: holé koruny šedohnědé, na horních plochách sníh
	vec3 bare = vec3(0.56, 0.5, 0.45);
	c = mix(c, mix(bare, c * 0.8, grass_k * 0.4), season_winter * decid * (1.0 - grass_k * 0.5));
	float up = clamp((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y, 0.0, 1.0);
	float snow = season_winter * smoothstep(0.25, 0.7, up);
	c = mix(c, vec3(0.93, 0.95, 0.98), snow * mix(0.85, 0.6, grass_k));
	if (kind == 3) {
		// vzdálené kopce: podzimní hnědozelená, v zimě zasněžené
		c = COLOR.rgb;
		c = mix(c, c * vec3(1.05, 1.1, 0.9), season_spring);
		c = mix(c, vec3(0.6, 0.55, 0.3) * (0.8 + 0.4 * COLOR.g), season_autumn * 0.6);
		c = mix(c, vec3(0.9, 0.92, 0.96) * (0.92 + 0.1 * up), season_winter * 0.85);
	}
	ALBEDO = c;
	ROUGHNESS = 0.9;
	SPECULAR = 0.25;
}
