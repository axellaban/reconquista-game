// Salpicaduras de lluvia: cada tarjeta salta a otro lugar en cada ciclo, sin que la CPU haga nada.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_add;

global uniform sampler2D mapa_cielo : filter_nearest, repeat_disable;   // R: ¿le llueve? · G: altura del techo / 8
global uniform vec4 mapa_caja;
global uniform float vista_azotea;
global uniform float vista_subsuelo;
global uniform float lluvia;
uniform vec3 centro;
uniform float radio = 22.0;

varying float vida;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	float s = INSTANCE_CUSTOM.x;
	float t = TIME * (2.2 + INSTANCE_CUSTOM.y) + s * 17.0;
	float ciclo = floor(t);
	vida = t - ciclo;
	vec2 r = vec2(hash(vec2(s * 91.7, ciclo)), hash(vec2(ciclo * 1.31, s * 47.3)));
	vec2 p = centro.xz + (r * 2.0 - 1.0) * radio;
	vec2 m = (p - mapa_caja.xy) / (mapa_caja.zw - mapa_caja.xy);
	float y = 0.03;
	float vale = step(p.x, 49.0) * (1.0 - vista_subsuelo);
	if (m.x > 0.0 && m.x < 1.0 && m.y > 0.0 && m.y < 1.0) {
		vec4 c = textureLod(mapa_cielo, m, 0.0);
		if (c.r < 0.5) {
			vale *= step(0.5, vista_azotea);
			y = c.g * 8.0 + 0.03;
		}
	}
	vale *= step(INSTANCE_CUSTOM.z, lluvia * 0.55);
	float tam = (0.05 + 0.13 * vida) * vale;
	vec3 der = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 pos = vec3(p.x, y, p.y) + der * VERTEX.x * tam + vec3(0.0, (VERTEX.y + 0.5) * tam * 1.1, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(pos, 1.0);
}

void fragment() {
	// coronita: gotas que se abren en abanico y se apagan
	vec2 q = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float arco = abs(length(vec2(q.x, q.y * 1.1)) - 0.75);
	float g = smoothstep(0.24, 0.05, arco) * step(0.35, fract(atan(q.y, q.x) * 2.4)) + smoothstep(0.35, 0.0, length(q)) * 0.8;
	ALBEDO = vec3(0.55, 0.63, 0.78);
	ALPHA = clamp(g, 0.0, 1.0) * (1.0 - vida) * (1.0 - vida) * 0.42;
}
