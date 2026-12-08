shader_type spatial;
// Etapa 9+ (vánoční dům): cihlové zdivo v souřadnicích objektu. Barvu cihel dává
// barva vrcholů, spáry jsou světlé, každá cihla má lehce jiný odstín.

varying vec3 obj_pos;
varying vec3 obj_nrm;

uniform vec3 mortar = vec3(0.78, 0.75, 0.7);
uniform float brick_w = 0.225;
uniform float brick_h = 0.075;

float hash(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }

void vertex() {
	obj_pos = VERTEX;
	obj_nrm = NORMAL;
}

void fragment() {
	vec3 n = abs(obj_nrm);
	vec2 p = n.x > n.z ? obj_pos.zy : obj_pos.xy;
	if (n.y > 0.7) { p = obj_pos.xz; }
	float row = floor(p.y / brick_h);
	float x = p.x / brick_w + 0.5 * mod(row, 2.0);
	vec2 cell = vec2(floor(x), row);
	vec2 f = vec2(fract(x) * brick_w, fract(p.y / brick_h) * brick_h);
	float gap = 0.011;
	float m = step(f.x, gap) + step(f.y, gap);
	float h = hash(cell + vec2(13.0, 7.0));
	vec3 c = COLOR.rgb * (0.82 + h * 0.3);
	c = mix(c, c * vec3(1.05, 0.85, 0.8), step(0.85, hash(cell * 1.7)));
	// vyhlazené spáry: z dálky (cihla jen pár pixelů) se zdivo slije v průměrnou
	// barvu, jinak na stěnách vznikal moaré vzor
	vec2 fw = fwidth(p / vec2(brick_w, brick_h));
	float far = smoothstep(0.12, 0.35, max(fw.x, fw.y));
	vec3 avg = mix(COLOR.rgb * 0.97, mortar, 0.16);
	ALBEDO = mix(mix(c, mortar, clamp(m, 0.0, 1.0)), avg, far);
	ROUGHNESS = 0.9;
}
