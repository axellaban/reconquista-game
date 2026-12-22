// Paloma: posada pliega las alas contra el cuerpo; en vuelo las bate.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert;

varying float ala;

void vertex() {
	float vuela = INSTANCE_CUSTOM.x;
	float fase = INSTANCE_CUSTOM.y;
	ala = UV.x;
	float k = UV2.x, lado = UV2.y;
	if (UV.x > 0.5) {
		float g = sin((TIME * 8.5 + fase * 13.0) * 6.2831 * 0.95);
		float ang = mix(0.0, g * 0.95 + 0.18, vuela) * (0.7 + 0.5 * k);
		float x = abs(VERTEX.x) - 0.03;
		vec3 abierta = vec3(lado * (0.03 + x * cos(ang)), VERTEX.y + x * sin(ang), VERTEX.z);
		vec3 plegada = vec3(lado * (0.036 + x * 0.05), 0.072 - k * 0.018, VERTEX.z * 0.55 - k * 0.12);
		VERTEX = mix(plegada, abierta, vuela);
	}
}

void fragment() {
	ALBEDO = mix(vec3(0.17, 0.18, 0.21), vec3(0.24, 0.25, 0.28), ala);
	ROUGHNESS = 0.85;
}
