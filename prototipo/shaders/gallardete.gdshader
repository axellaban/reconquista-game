// Banderas de señas: dos colores y un dibujo simple (dos paños, cruz o cuadro), flameando.
shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform vec3 uno : source_color = vec3(0.8, 0.1, 0.1);
uniform vec3 dos : source_color = vec3(0.9);
uniform int dibujo = 0;

void vertex() {
	float k = UV.x;
	float o = sin(k * 7.0 - TIME * 6.5 + float(dibujo) * 1.3) * 0.13 * k;
	VERTEX.z += o;
	VERTEX.y += sin(k * 4.0 - TIME * 4.0) * 0.05 * k - k * k * 0.08;
	NORMAL = normalize(vec3(-cos(k * 7.0 - TIME * 6.5 + float(dibujo) * 1.3) * 0.7 * k, 0.0, 1.0));
}

void fragment() {
	vec2 p = abs(UV - 0.5) * 2.0;
	float f = dibujo == 0 ? step(0.5, UV.x) : (dibujo == 1 ? 1.0 - step(0.22, min(p.x, p.y)) : 1.0 - step(0.42, max(p.x, p.y)));
	vec3 c = mix(uno, dos, f);
	c *= 0.92 + 0.08 * sin(UV.x * 420.0) * sin(UV.y * 260.0);
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	BACKLIGHT = c * 0.35;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
