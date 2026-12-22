// Follaje: tarjetas recortadas que se mecen con el viento y dejan pasar la luz.
// Color de vértice: R = sombra interior de la copa, G = cuánto se mueve.
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
stencil_mode write, compare_always, 3;   // la tinta no raya adentro de la copa, solo el contorno

#include "res://shaders/cortes.gdshaderinc"
global uniform vec4 mapa_caja;
global uniform float viento;
global uniform float dia;
global uniform float foco_dist;       // de la cámara al punto que mira

uniform vec4 color : source_color = vec4(0.3, 0.4, 0.2, 1.0);
uniform sampler2D tex : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform float mecido = 1.0;

varying vec3 pos_mundo;
varying float tono;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float f = COLOR.g * mecido * viento;
	float rafaga = 0.6 + 0.4 * sin(TIME * 0.45 + p.x * 0.07 + p.z * 0.05);
	vec3 d = vec3(sin(TIME * 1.3 + p.x * 0.8 + p.z * 0.5), 0.35 * sin(TIME * 2.1 + p.x * 1.7), cos(TIME * 1.05 + p.z * 0.9 + p.x * 0.3));
	d += 0.35 * vec3(sin(TIME * 4.7 + p.x * 3.1 + p.y * 2.0), 0.0, cos(TIME * 5.3 + p.z * 3.7));
	VERTEX += (d * 0.085 + vec3(0.06, 0.0, 0.03)) * f * rafaga;
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tono = COLOR.r;
}

void fragment() {
	bool cortado = pos_mundo.x > corte_caja.x && pos_mundo.x < corte_caja.z && pos_mundo.z > corte_caja.y && pos_mundo.z < corte_caja.w;
	bool en_mapa = pos_mundo.x > mapa_caja.x && pos_mundo.x < mapa_caja.z && pos_mundo.z > mapa_caja.y && pos_mundo.z < mapa_caja.w;
	if ((cortado && pos_mundo.y > corte_altura) || (vista_subsuelo > 0.5 && en_mapa)
			|| corte_nivel(pos_mundo, 2.3)) {
		discard;
	}
	// de cerca, la copa que queda entre la cámara y la escena se deshace (la sombra no)
	if (!IN_SHADOW_PASS) {
		float cerca = smoothstep(foco_dist * 0.70, foco_dist * 0.84, distance(pos_mundo, CAMERA_POSITION_WORLD));
		if (cerca < fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))))) {
			discard;
		}
	}
	vec4 t = texture(tex, UV);
	// el recorte se afina con la distancia: los mipmaps no pelan el árbol
	vec2 lod = fwidth(UV) * 1024.0;
	float a = t.a * (1.0 + max(0.0, log2(max(max(lod.x, lod.y), 1.0))) * 0.28);
	ALPHA = clamp(a, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;      // la normal es la de la copa, no la de la tarjeta
	}
	t.rgb = mix(vec3(dot(t.rgb, vec3(0.3, 0.6, 0.1))), t.rgb, mix(0.62, 1.0, dia));      // de noche el verde se apaga
	ALBEDO = color.rgb * t.rgb * 2.0 * mix(0.30, 1.25, tono);
	ALBEDO = mix(ALBEDO, vec3(dot(ALBEDO, vec3(0.33))) * vec3(0.19, 0.22, 0.31), penumbra_nivel(pos_mundo) * 0.85);
	ROUGHNESS = 0.6;
	NORMAL = normalize(NORMAL + (t.rgb - 0.5) * vec3(0.5, 0.5, 0.0));
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float banda = smoothstep(-0.55, 0.75, nl);
	// contraluz: la hoja se enciende cuando la lámpara está detrás
	float tras = pow(clamp(dot(-LIGHT, VIEW), 0.0, 1.0), 3.0) * 0.5;
	DIFFUSE_LIGHT += (banda + tras) * ATTENUATION * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	SPECULAR_LIGHT += pow(max(dot(NORMAL, h), 0.0), 30.0) * 0.022 * ATTENUATION * LIGHT_COLOR;
}
