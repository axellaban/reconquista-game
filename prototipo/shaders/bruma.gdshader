// Aire húmedo: más denso a ras del piso y sobre el río, con jirones que corren despacio.
shader_type fog;

global uniform float lluvia;
global uniform float vista_subsuelo;
global uniform float vista_azotea;
global uniform sampler2D macro : repeat_enable, filter_linear_mipmap;

void fog() {
	vec3 p = WORLD_POSITION;
	float suelo = exp(-max(p.y, 0.0) * 0.55);
	float n = textureLod(macro, p.xz * 0.021 + TIME * vec2(0.0035, 0.0012), 1.0).g * 0.65 + textureLod(macro, p.xz * 0.063 - TIME * 0.004 + p.y * 0.05, 1.0).b * 0.35;
	float jiron = smoothstep(0.34, 0.74, n);
	float rio = smoothstep(46.0, 58.0, p.x) * exp(-max(p.y + 3.2, 0.0) * 0.6);
	DENSITY = (0.010 + 0.040 * suelo * jiron + 0.007 * rio) * (0.75 + 0.35 * lluvia) * (1.0 - vista_subsuelo) * (1.0 - 0.5 * vista_azotea);
	ALBEDO = vec3(0.86, 0.90, 1.0);
}
