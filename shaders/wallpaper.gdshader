shader_type spatial;
// Tapeta s drobným květinovým vzorem (vánoční dům). Podklad = barva vrcholů,
// vzor je její tmavší a teplejší odstín. Pod 0,9 m je bílý obklad (lamperie).

varying vec3 obj_pos;
varying vec3 obj_nrm;
uniform float dado = 0.95;
uniform float floor_y = 0.0;

void vertex() {
	obj_pos = VERTEX;
	obj_nrm = NORMAL;
}

void fragment() {
	vec3 n = abs(obj_nrm);
	vec2 p = (n.x > n.z ? obj_pos.zy : obj_pos.xy) * 5.0;
	vec2 g = fract(p) - 0.5;
	vec2 g2 = fract(p + 0.5) - 0.5;
	// kosočtverečná mřížka a kvítky v uzlech
	float lattice = smoothstep(0.06, 0.0, abs(abs(g.x) + abs(g.y) - 0.5));
	float flower = smoothstep(0.17, 0.11, length(g2)) - smoothstep(0.07, 0.03, length(g2)) * 0.5;
	vec3 base = COLOR.rgb;
	vec3 pat = base * vec3(0.78, 0.5, 0.5);
	vec3 c = mix(base, pat, clamp(lattice * 0.55 + flower * 0.8, 0.0, 1.0));
	ALBEDO = c;
	ROUGHNESS = 0.85;
}
