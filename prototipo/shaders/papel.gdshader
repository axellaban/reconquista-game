// Etalonaje final: contraste de cine, sombras frías, luces cálidas, nitidez, viñeta y grano fino.
shader_type canvas_item;

uniform sampler2D pantalla : hint_screen_texture, filter_linear;
uniform float intensidad = 1.0;
global uniform float moderno;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 c = texture(pantalla, uv).rgb;
	// nitidez: recupera el detalle de las texturas a distancia
	vec3 v = texture(pantalla, uv + vec2(px.x, 0.0)).rgb + texture(pantalla, uv - vec2(px.x, 0.0)).rgb
			+ texture(pantalla, uv + vec2(0.0, px.y)).rgb + texture(pantalla, uv - vec2(0.0, px.y)).rgb;
	c = max(c + clamp((c * 4.0 - v) * 0.09, -0.03, 0.03) * intensidad, vec3(0.0));
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	c *= mix(vec3(1.0), vec3(0.90, 0.97, 1.06), (1.0 - smoothstep(0.0, 0.35, lum)) * 0.6);
	c *= mix(vec3(1.0), vec3(1.05, 1.0, 0.92), smoothstep(0.35, 0.9, lum) * 0.5);
	// curva en S suave
	c = mix(c, c * c * (3.0 - 2.0 * c), mix(0.10, 0.34, moderno));
	c = mix(vec3(dot(c, vec3(0.299, 0.587, 0.114))), c, mix(0.94, 1.03, moderno));
	float vin = smoothstep(1.0, 0.35, distance(uv, vec2(0.5)));
	c *= mix(1.0, mix(0.72, 1.0, vin), intensidad);
	c += (hash(FRAGCOORD.xy + fract(TIME) * 61.0) - 0.5) * 0.012 * intensidad;
	COLOR = vec4(c, 1.0);
}
