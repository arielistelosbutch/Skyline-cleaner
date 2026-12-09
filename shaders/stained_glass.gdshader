shader_type spatial;
// Barevná vitráž (Etapa 11): barvy z vrcholů, světlo „prosvítá" skrz sklo.
// glow nastavuje SpaTown podle denní doby – v noci je kostel osvětlený zevnitř.
render_mode cull_disabled;

uniform float glow = 0.4;

void fragment() {
	vec3 c = COLOR.rgb;
	ALBEDO = c * 0.55;
	ROUGHNESS = 0.22;
	SPECULAR = 0.6;
	EMISSION = c * glow;
}
