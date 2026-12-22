// Retrato con esquinas redondas; apagado cuando no está elegido.
shader_type canvas_item;
uniform float radio = 0.13;
uniform float vida = 1.0;       // 0: gris

void fragment() {
	vec2 q = abs(UV - 0.5) - (0.5 - radio);
	float d = length(max(q, 0.0)) - radio;
	vec4 c = texture(TEXTURE, UV);
	float g = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	float f = max(fwidth(d), 0.004);        // en el centro d no cambia: sin esto, 0 / 0 y un agujero en algunas placas
	COLOR = vec4(mix(vec3(g) * 0.72, c.rgb, vida), c.a * (1.0 - smoothstep(-f, f, d)));
}
