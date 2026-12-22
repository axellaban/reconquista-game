// Paloma: posada pliega las alas contra el cuerpo; en vuelo las bate.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert;
#include "res://shaders/cortes.gdshaderinc"

varying float ala;
varying float en_vuelo;
varying vec3 lugar;

void vertex() {
	float vuela = INSTANCE_CUSTOM.x;
	float fase = INSTANCE_CUSTOM.y;
	ala = UV.x;
	en_vuelo = vuela;
	lugar = MODEL_MATRIX[3].xyz;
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
	if (en_vuelo < 0.5 && (corte_nivel(lugar, 0.0) || (en_caja(corte_caja, lugar.xz, 0.0) && lugar.y > corte_altura))) {
		discard;          // se abrió el techo donde dormía
	}
	ALBEDO = mix(vec3(0.17, 0.18, 0.21), vec3(0.24, 0.25, 0.28), ala);
	ROUGHNESS = 0.85;
}
