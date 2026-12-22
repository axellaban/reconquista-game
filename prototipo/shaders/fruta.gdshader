// Fruta en la copa de un árbol: se deshace junto con las hojas que la rodean, así nunca queda flotando.
shader_type spatial;
render_mode cull_back;

#include "res://shaders/cortes.gdshaderinc"
global uniform vec4 mapa_caja;
global uniform float foco_dist;       // de la cámara al punto que mira

uniform vec4 color : source_color = vec4(0.8, 0.4, 0.1, 1.0);

varying vec3 pos_mundo;

void vertex() {
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	bool cortado = pos_mundo.x > corte_caja.x && pos_mundo.x < corte_caja.z && pos_mundo.z > corte_caja.y && pos_mundo.z < corte_caja.w;
	bool en_mapa = pos_mundo.x > mapa_caja.x && pos_mundo.x < mapa_caja.z && pos_mundo.z > mapa_caja.y && pos_mundo.z < mapa_caja.w;
	if ((cortado && pos_mundo.y > corte_altura) || (vista_subsuelo > 0.5 && en_mapa) || corte_nivel(pos_mundo, 2.3)) {
		discard;
	}
	if (!IN_SHADOW_PASS) {
		float cerca = smoothstep(foco_dist * 0.70, foco_dist * 0.84, distance(pos_mundo, CAMERA_POSITION_WORLD));
		if (cerca < fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))))) {
			discard;
		}
	}
	ALBEDO = mix(color.rgb, vec3(dot(color.rgb, vec3(0.33))) * vec3(0.19, 0.22, 0.31), penumbra_nivel(pos_mundo) * 0.85);
	ROUGHNESS = 0.55;
	SPECULAR = 0.35;
}
