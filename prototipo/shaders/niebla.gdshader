// Niebla baja: capas de bruma que corren por la calle y no entran en las casas.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

global uniform sampler2D mapa_cielo : filter_nearest, repeat_disable;
global uniform sampler2D mapa_luz : filter_linear, repeat_disable;
global uniform sampler2D macro : repeat_enable, filter_linear_mipmap;
global uniform vec4 mapa_caja;
global uniform float vista_subsuelo;
global uniform float vista_azotea;
uniform float densidad = 0.16;
uniform float capa = 0.0;

varying vec3 p;

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 m = (p.xz - mapa_caja.xy) / (mapa_caja.zw - mapa_caja.xy);
	bool dentro = m.x > 0.0 && m.x < 1.0 && m.y > 0.0 && m.y < 1.0;
	if (vista_subsuelo > 0.5 || (dentro && texture(mapa_cielo, m).r < 0.5)) {
		discard;
	}
	vec2 v = vec2(TIME * 0.012, TIME * 0.004);
	float a = texture(macro, p.xz * 0.035 + v + capa * 0.37).g;
	float b = texture(macro, p.xz * 0.09 - v * 2.3 + capa).b;
	float n = smoothstep(0.42, 0.85, a * 0.65 + b * 0.45);
	float luz = dentro ? texture(mapa_luz, m).r : 0.1;
	ALBEDO = mix(vec3(0.17, 0.21, 0.29), vec3(0.62, 0.44, 0.25), smoothstep(0.15, 0.9, luz) * 0.75);
	ALPHA = n * densidad * (1.0 - vista_azotea * 0.5);
}
