// La tierra sin cavar, vista en corte: cerca del túnel se ve el terrón iluminado por las velas;
// lejos se pierde en la oscuridad. Los cimientos muestran el ladrillo y la zona de la carga, su contorno.
shader_type spatial;
render_mode cull_disabled;
stencil_mode write, compare_always, 1;

global uniform sampler2D macro : repeat_enable, filter_linear_mipmap;
global uniform sampler2D tex_ladrillo_muro : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D celdas : filter_nearest, repeat_disable;      // r: hueco · g: cimiento · b: objetivo
uniform sampler2D celdas_suave : filter_linear, repeat_disable;
uniform sampler2D cercania : filter_linear, repeat_disable;     // 1 junto al hueco, 0 lejos
uniform sampler2D tex_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_relieve : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 tamano = vec2(36.0, 26.0);
varying vec3 pos;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 m = pos.xz / tamano;
	vec4 c = texture(celdas, m);
	if (c.r > 0.5) {
		discard;
	}
	vec4 mg = texture(macro, pos.xz * 0.045);
	vec4 mc = texture(macro, pos.xz * 0.21 + 0.3);
	float cerca = texture(cercania, m).r;
	cerca = smoothstep(0.0, 1.0, cerca + (mc.g - 0.5) * 0.22 * step(0.01, cerca));
	vec2 u2 = mat2(vec2(0.83, 0.56), vec2(-0.56, 0.83)) * pos.xz / 2.3 + 0.31;
	float k = smoothstep(0.42, 0.58, mc.r);
	vec3 t = mix(texture(tex_color, pos.xz / 1.7).rgb, texture(tex_color, u2).rgb, k) * 2.0;
	vec3 r = mix(texture(tex_relieve, pos.xz / 1.7).rgb, texture(tex_relieve, u2).rgb, k);
	vec3 base = vec3(0.27, 0.205, 0.150) * t * mix(0.7, 1.2, mg.r);
	float cascote = smoothstep(0.80, 0.84, texture(macro, pos.xz * 0.9).b);      // piedras y huesos de la basura vieja
	base = mix(base, vec3(0.33, 0.27, 0.21) * t, cascote * 0.5);
	vec2 nt = (r.rg * 2.0 - 1.0) * 1.3;
	if (c.g > 0.5) {
		vec3 l = texture(tex_ladrillo_muro, pos.xz * 0.42).rgb * 2.0;
		base = vec3(0.36, 0.25, 0.19) * mix(vec3(1.0), l, 0.9) * mix(0.8, 1.15, mc.r);
		nt = vec2(l.r - 1.0) * 0.5;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(nt.x, 1.0, nt.y)), 0.0)).xyz);
	ALBEDO = base * mix(0.20, 1.0, cerca);
	ROUGHNESS = 0.95;
	EMISSION = base * mix(vec3(0.050, 0.058, 0.075), vec3(0.12, 0.10, 0.08), cerca) * (c.g > 0.5 ? 1.6 : 1.0);
	// la zona donde va la pólvora: contorno que late y un rayado apenas insinuado
	float z = texture(celdas_suave, m).b;
	float late = 0.72 + 0.28 * sin(TIME * 2.4);
	float borde = smoothstep(0.16, 0.0, abs(z - 0.5));
	float raya = smoothstep(0.62, 0.70, abs(fract((pos.x + pos.z) * 1.15) * 2.0 - 1.0));
	EMISSION += vec3(0.85, 0.10, 0.05) * (borde * 0.75 * late + smoothstep(0.5, 0.75, z) * (0.055 + raya * 0.13));
}
