shader_type spatial;
// Vánoční světýlka a ozdoby, které svítí: barva z vertex color, večer a v noci
// září naplno, přes den jen jemně. Každá žárovka pomalu „dýchá“ (podle polohy).
render_mode cull_disabled;

global uniform float night_amount;
uniform float day_glow = 0.35;
uniform float night_glow = 3.2;
uniform float twinkle = 1.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec3 p) {
	return fract(sin(dot(floor(p * 3.3), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void fragment() {
	float h = hash(wpos);
	float breathe = mix(1.0, 0.55 + 0.45 * sin(TIME * (0.8 + h * 1.6) + h * 40.0), twinkle);
	ALBEDO = COLOR.rgb * 0.6;
	ROUGHNESS = 0.3;
	EMISSION = COLOR.rgb * mix(day_glow, night_glow, night_amount) * breathe;
}
