// Lo que un bote le hace al agua: la V de la estela cuando avanza y un cerco oscuro cuando está quieto.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

global uniform sampler2D macro : repeat_enable, filter_linear_mipmap;
global uniform float dia;
uniform float fuerza = 0.0;
uniform float quieto = 0.0;
uniform vec2 medio = vec2(3.0, 0.9);      // medio largo y media manga del casco: adentro del bote no hay agua
varying vec3 pm;
varying vec2 loc;

void vertex() {
	loc = vec2(VERTEX.x - 0.75 * medio.x / 0.47, VERTEX.z);
	pm = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// UV.x: 0 a popa, lejos; 1 en la proa
	float atras = 1.0 - UV.x;
	float lado = abs(UV.y - 0.5) * 2.0;
	float e = texture(macro, pm.xz * 0.62 + vec2(TIME * 0.02, 0.0)).b * 0.6 + texture(macro, pm.xz * 1.4 - TIME * 0.015).g * 0.4;
	float abre = 0.16 + atras * 0.72;
	float bigote = smoothstep(0.16, 0.0, abs(lado - abre)) * smoothstep(1.0, 0.25, atras) * smoothstep(0.0, 0.16, atras);
	float surco = smoothstep(0.30 + atras * 0.2, 0.0, lado) * smoothstep(0.40, 0.52, atras) * smoothstep(1.0, 0.5, atras) * 0.8;
	float k = max(bigote, surco) * smoothstep(0.34, 0.62, e + 0.10 * fuerza) * fuerza;
	ALBEDO = mix(vec3(0.30, 0.32, 0.34), vec3(0.80, 0.78, 0.71), dia);
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
	vec2 c = loc / medio;
	k *= loc.x > medio.x ? 0.0 : smoothstep(0.96, 1.10, max(abs(c.y) / sqrt(max(1.0 - pow(max(c.x, 0.0), 2.6), 0.001)), -c.x));
	ALPHA = clamp(k * 0.85, 0.0, 0.85);
}
