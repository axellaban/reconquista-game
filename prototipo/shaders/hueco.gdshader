// El hueco de la trampilla: el quad es la boca y adentro se ve el pozo con su escalera, calculado por rayo.
shader_type spatial;
render_mode unshaded;

global uniform float vista_subsuelo;
global uniform float moderno;
uniform sampler2D tex_ladrillo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
const float M = 0.45;
const float HONDO = 3.0;
varying vec3 pl;

void vertex() {
	pl = VERTEX;
}

void fragment() {
	if (vista_subsuelo > 0.5) {
		discard;
	}
	vec3 ojo = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 d = normalize(pl - ojo);
	vec3 t3 = (sign(d) * vec3(M, HONDO, M) - vec3(pl.x, 0.0, pl.z)) / (d + step(abs(d), vec3(1e-5)) * 1e-5);
	float t = min(t3.x, min(t3.y, t3.z));
	vec3 q = vec3(pl.x, 0.0, pl.z) + d * t;
	vec2 uv = t == t3.x ? q.zy : (t == t3.z ? q.xy : q.xz);
	vec3 c = texture(tex_ladrillo, uv * 0.55).rgb * vec3(0.42, 0.33, 0.26);
	// la escalera, apoyada en el borde por donde se sale
	float tx = (0.28 - pl.x) / d.x;
	if (d.x > 0.0 && tx < t) {
		vec3 e = vec3(pl.x, 0.0, pl.z) + d * tx;
		float larguero = step(abs(abs(e.z) - 0.22), 0.035);
		float peldano = step(abs(fract(-e.y / 0.34) - 0.5), 0.09) * step(abs(e.z), 0.22);
		if (larguero + peldano > 0.5 && e.y > -HONDO) {
			c = vec3(0.36, 0.25, 0.16);
			q = e;
		}
	}
	float luz = mix(0.62, 0.05, smoothstep(0.0, 2.2, -q.y));
	ALBEDO = (c * luz + vec3(0.10, 0.055, 0.02) * smoothstep(1.2, 3.0, -q.y)) * mix(1.0, 0.38, moderno);      // la vela del sótano, al fondo
}
