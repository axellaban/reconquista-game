// Union Flag de 1801 flameando al viento: la tela se ondula más lejos del mástil.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform bool ensena = false;      // pabellón rojo de la marina, con la Union Flag en el cantón
varying float onda;

void vertex() {
	float lejos = UV.x;
	float t = TIME * 3.2;
	onda = sin(UV.x * 7.0 - t) * 0.5 + 0.5;
	VERTEX.z += sin(UV.x * 7.0 - t) * 0.16 * lejos + sin(UV.x * 13.0 - t * 1.7 + UV.y * 3.0) * 0.04 * lejos;
	VERTEX.y -= lejos * lejos * 0.12;
}

void fragment() {
	bool canton = UV.x < 0.5 && UV.y < 0.5;
	vec2 p = ((ensena ? UV * 2.0 : UV) - 0.5) * vec2(2.0, 1.0);
	vec3 azul = vec3(0.04, 0.12, 0.36);
	vec3 rojo = vec3(0.68, 0.1, 0.1);
	vec3 blanco = vec3(0.9, 0.88, 0.82);
	vec3 c = azul;
	float diag = min(abs(p.x * 0.5 - p.y), abs(p.x * 0.5 + p.y));
	if (diag < 0.1) c = blanco;
	if (diag < 0.035) c = rojo;
	if (abs(p.x) < 0.18 || abs(p.y) < 0.18) c = blanco;
	if (abs(p.x) < 0.11 || abs(p.y) < 0.11) c = rojo;
	if (ensena && !canton) c = rojo * 0.8;
	c *= mix(0.72, 1.05, onda);
	ALBEDO = c;
}
