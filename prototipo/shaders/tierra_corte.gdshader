// La tierra sin cavar, vista en corte: una tapa oscura y tranquila que se entibia junto a lo cavado, para que
// el sótano y el túnel sean lo que se lee primero. Encima, apenas dibujado, el plano de las casas de arriba.
// Va sin luces: así ninguna vela la quema ni le inventa dunas, y se ve igual en escritorio y en el navegador.
shader_type spatial;
render_mode unshaded, cull_disabled;
stencil_mode write, compare_always, 1;

global uniform float moderno;
global uniform sampler2D macro : repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_ladrillo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D celdas : filter_nearest, repeat_disable;      // r: hueco · g: cimiento · b: objetivo
uniform sampler2D plano : filter_nearest, repeat_disable;       // r: muro de la casa de arriba
uniform sampler2D cercania : filter_linear, repeat_disable;     // 1 junto al hueco, 0 lejos
uniform sampler2D tex_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_relieve : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 tamano = vec2(36.0, 26.0);
uniform vec4 sotano = vec4(0.0);                                // xmin, zmin, xmax, zmax
varying vec3 pos;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float a_caja(vec2 p, vec2 a, vec2 b) {
	return length(max(max(a - p, p - b), vec2(0.0)));
}

void fragment() {
	vec2 m = pos.xz / tamano;
	vec4 c = texture(celdas, m);
	if (c.r > 0.5) {
		discard;
	}
	// distancias exactas a lo cavado y al borde de la zona de la carga, mirando las celdas vecinas
	vec2 ce = floor(pos.xz);
	float dh = 9.0;
	float dz = 9.0;
	float eje = 9.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 q = ce + vec2(float(i), float(j));
			if (q.x < 0.0 || q.y < 0.0 || q.x >= tamano.x || q.y >= tamano.y) {
				continue;
			}
			float d = a_caja(pos.xz, q, q + 1.0);
			vec4 v = texelFetch(celdas, ivec2(q), 0);
			if (v.r > 0.5) {
				dh = min(dh, d);
			}
			if ((v.b > 0.5) != (c.b > 0.5)) {
				dz = min(dz, d);
			}
			// los muros de arriba, por su eje: del centro de cada celda al de la vecina
			if (texelFetch(plano, ivec2(q), 0).r > 0.5) {
				vec2 e = q + 0.5;
				vec2 l = vec2(q.x + 1.0 < tamano.x && texelFetch(plano, ivec2(q) + ivec2(1, 0), 0).r > 0.5 ? 1.0 : 0.0, 0.0);
				vec2 k = vec2(0.0, q.y + 1.0 < tamano.y && texelFetch(plano, ivec2(q) + ivec2(0, 1), 0).r > 0.5 ? 1.0 : 0.0);
				vec2 v1 = abs(pos.xz - clamp(pos.xz, e, e + l));
				vec2 v2 = abs(pos.xz - clamp(pos.xz, e, e + k));
				eje = min(eje, min(max(v1.x, v1.y), max(v2.x, v2.y)));
			}
		}
	}
	float px = max(fwidth(pos.x), fwidth(pos.z));
	float muro = eje < 0.25 ? 1.0 : 0.0;
	float dm = abs(0.25 - eje);
	vec4 mg = texture(macro, pos.xz * 0.045);
	vec4 mc = texture(macro, pos.xz * 0.21 + 0.3);
	float cerca = texture(cercania, m).r;
	cerca = smoothstep(0.0, 1.0, cerca);
	cerca *= cerca;
	vec3 t = mix(vec3(1.0), texture(tex_color, pos.xz / 2.1).rgb * 2.0, 0.55);
	vec2 r = texture(tex_relieve, pos.xz / 2.1).rg * 2.0 - 1.0;
	vec3 base = vec3(0.250, 0.195, 0.150) * t * mix(0.80, 1.12, mg.r);
	float cascote = smoothstep(0.80, 0.84, texture(macro, pos.xz * 0.9).b);
	base = mix(base, vec3(0.34, 0.29, 0.23) * t, cascote * 0.35);
	if (c.g > 0.5) {
		vec3 l = texture(tex_ladrillo, pos.xz * 0.42).rgb * 2.0;
		base = vec3(0.34, 0.25, 0.20) * mix(vec3(1.0), l, 0.75) * mix(0.85, 1.12, mc.r);
		r *= 0.0;
	}
	base *= 1.0 + dot(r, vec2(-0.55, -0.75)) * 0.28;
	vec3 luz = mix(vec3(0.105, 0.120, 0.150), vec3(0.50, 0.375, 0.265), cerca);
	vec3 col = base * luz;
	// el plano de arriba: línea fina y pareja, como en un plano de obra
	float linea = 1.0 - smoothstep(0.018, 0.018 + px * 1.5, dm);
	col = mix(col, vec3(0.115, 0.125, 0.145), linea * 0.55 * (muro > 0.5 ? 1.0 : 0.0));
	col *= muro > 0.5 ? 1.18 : 1.0;
	// el sótano tiene su muro de ladrillo: el grosor visto desde arriba
	float ds = a_caja(pos.xz, sotano.xy, sotano.zw);
	float coronado = 1.0 - smoothstep(0.30, 0.30 + px, ds);
	if (coronado > 0.0) {
		vec2 w = max(sotano.xy - pos.xz, pos.xz - sotano.zw);
		vec2 u = w.x > w.y ? pos.zx : pos.xz;
		vec3 l = texture(tex_ladrillo, u * vec2(0.42, 0.42)).rgb * 2.0;
		vec3 lad = vec3(0.40, 0.285, 0.215) * mix(vec3(1.0), l, 0.8) * 0.42;
		lad *= mix(0.55, 1.0, smoothstep(0.30, 0.20, ds));
		col = mix(col, lad, coronado);
	}
	// el filo del corte: una arista clara separa la tapa del hueco
	col += vec3(0.115, 0.085, 0.055) * (1.0 - smoothstep(0.030, 0.030 + px * 1.5, dh));
	// la zona donde va la pólvora
	float late = 0.72 + 0.28 * sin(TIME * 2.4);
	float adentro = c.b > 0.5 ? 1.0 : 0.0;
	float raya = smoothstep(0.5 - px * 3.0, 0.5 + px * 3.0, abs(fract((pos.x + pos.z) * 1.4) * 2.0 - 1.0));
	col += vec3(0.85, 0.12, 0.07) * adentro * (0.040 + raya * 0.055 + 0.16 * exp(-dz * 7.0) * late + (1.0 - smoothstep(0.045, 0.045 + px * 1.5, dz)) * 0.75 * late);
	// el navegador no tiene la exposición del modo moderno: se compensa acá
	ALBEDO = col * mix(2.6, 1.0, moderno);
}
