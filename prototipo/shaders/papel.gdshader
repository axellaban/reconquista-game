// Posproceso: la imagen se "imprime" sobre papel de acuarela.
shader_type canvas_item;

uniform sampler2D pantalla : hint_screen_texture, filter_linear;
uniform float intensidad = 1.0;
uniform float tinta = 0.75;          // trazo de tinta en los bordes (como los grabados de Vidal)

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * ruido(p);
		p *= 2.1;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 desv = (vec2(fbm(uv * 9.0), fbm(uv * 9.0 + 3.7)) - 0.5) * 0.003 * intensidad;
	vec3 c = texture(pantalla, uv + desv).rgb;
	// tinta: bordes donde cambia mucho el tono, con el pulso irregular de una pluma
	vec2 px = SCREEN_PIXEL_SIZE * (1.1 + fbm(uv * 40.0) * 0.8);
	float l0 = dot(texture(pantalla, uv + desv + vec2(px.x, 0.0)).rgb, vec3(0.3, 0.59, 0.11));
	float l1 = dot(texture(pantalla, uv + desv - vec2(px.x, 0.0)).rgb, vec3(0.3, 0.59, 0.11));
	float l2 = dot(texture(pantalla, uv + desv + vec2(0.0, px.y)).rgb, vec3(0.3, 0.59, 0.11));
	float l3 = dot(texture(pantalla, uv + desv - vec2(0.0, px.y)).rgb, vec3(0.3, 0.59, 0.11));
	float borde = length(vec2(l0 - l1, l2 - l3));
	float trazo = smoothstep(0.07, 0.2, borde) * tinta;
	// sangrado leve: mezcla con vecinos según el ruido (bordes húmedos)
	vec3 c2 = texture(pantalla, uv + desv * 2.5 + vec2(0.0015, 0.0)).rgb;
	c = mix(c, c2, 0.25 * intensidad);
	c = mix(c, c * 0.3 + vec3(0.05, 0.035, 0.03), trazo * 0.7);
	// noche: los tonos medios y oscuros se enfrían; lo que ilumina un farol conserva su calidez
	// etalonaje de noche "mágica": sombras índigo, medios neutros, luces de farol en ámbar
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	float sombra = 1.0 - smoothstep(0.04, 0.4, lum);
	float luz = smoothstep(0.3, 0.85, lum);
	c *= mix(vec3(1.0), vec3(0.84, 0.86, 1.06), sombra * 0.75);
	c *= mix(vec3(1.0), vec3(1.1, 0.99, 0.82), luz * 0.55);
	// lo cálido (faroles, velas, cal ocre, tejas) gana saturación; lo gris queda gris
	float calidez = clamp((c.r - c.b) * 3.0, 0.0, 1.0);
	float gris = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(gris), c, 1.0 + 0.3 * calidez);
	c = max(c, vec3(0.0));
	float papel = fbm(FRAGCOORD.xy * 0.45) * 0.6 + fbm(FRAGCOORD.xy * 0.06) * 0.4;
	c *= mix(1.0, mix(0.9, 1.04, papel), intensidad);
	c = mix(c, c * vec3(1.04, 1.0, 0.93), 0.6 * intensidad);
	float v = smoothstep(0.95, 0.3, distance(uv, vec2(0.5)));
	c *= mix(1.0, mix(0.8, 1.0, v), intensidad);
	COLOR = vec4(c, 1.0);
}
