// El Río de la Plata de noche: agua marrón-verdosa ("color de león"), olas cortas,
// espuma contra la tosca, anillos de garúa y los reflejos de la luna y los faroles de los barcos.
shader_type spatial;
render_mode cull_back;

global uniform float lluvia;
global uniform float moderno;
global uniform sampler2D macro : repeat_enable, filter_linear_mipmap;
uniform sampler2D olas : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D contacto : hint_default_white, repeat_disable, filter_linear;     // a cuánto está el casco o la roca más cercana (0 a 1,6 m)
uniform vec3 hondo : source_color = vec3(0.215, 0.205, 0.175);
uniform vec3 bajo : source_color = vec3(0.40, 0.335, 0.245);
uniform vec3 cielo : source_color = vec3(0.15, 0.18, 0.25);
uniform float orilla = 51.0;
uniform bool con_mapa = false;          // la costa sigue el mapa de la misión (mapa_orilla) y no una línea recta
global uniform float dia;
global uniform vec4 mapa_caja;
global uniform sampler2D mapa_orilla : filter_linear, repeat_disable;
global uniform float vista_subsuelo;

varying vec3 pm;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ruido(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
// oleaje corto del río (herramientas/olas.py): tres tamaños de ola que se cruzan. xy = pendiente · z = altura · w = cresta que rompe
vec4 mar(vec2 p, float t) {
	const mat2 g1 = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	const mat2 g2 = mat2(vec2(0.42, -0.907), vec2(0.907, 0.42));
	vec4 a = texture(olas, g1 * p / 11.0 + vec2(-t * 0.028, t * 0.006));
	vec4 b = texture(olas, p / 4.7 + vec2(-t * 0.052, -t * 0.021));
	vec4 c = texture(olas, g2 * p / 1.9 + vec2(-t * 0.075, t * 0.047));
	vec2 pend = (a.xy * 2.0 - 1.0) * g1 * 0.62 + (b.xy * 2.0 - 1.0) * 0.48 + (c.xy * 2.0 - 1.0) * g2 * 0.30;
	return vec4(pend, (a.z - 0.5) * 0.95 + (b.z - 0.5) * 0.50 + (c.z - 0.5) * 0.18, a.w * smoothstep(0.42, 0.62, b.z));
}

void vertex() {
	pm = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME;
	vec2 p = pm.xz;
	vec4 m0 = mar(p, t);
	// la brisa pega por manchas: unas se rizan, otras quedan mansas
	float brisa = mix(0.62, 1.12, smoothstep(0.30, 0.70, texture(macro, p * 0.017 + t * 0.002).g));
	vec2 pend = m0.xy * brisa;
	float h0 = 0.78 + m0.z * 1.05;
	vec3 nm = normalize(vec3(-pend.x * 0.42, 1.0, -pend.y * 0.42));
	// anillos de garúa
	vec2 celda = floor(p / 0.9);
	vec2 c0 = (celda + vec2(hash(celda), hash(celda + 3.1))) * 0.9;
	float ft = fract(t * 0.9 + hash(celda + 7.0));
	float r = length(p - c0);
	float anillo = smoothstep(0.03, 0.0, abs(r - ft * 0.34)) * (1.0 - ft) * smoothstep(0.0, 0.25, ft) * lluvia;
	vec3 ola = nm;
	nm.xz += (p - c0) / max(r, 0.001) * anillo * 0.35;
	nm = normalize(nm);
	NORMAL = normalize((VIEW_MATRIX * vec4(nm, 0.0)).xyz);
	// color: más barroso cerca de la orilla, más oscuro mar adentro
	float a_tierra = pm.x - orilla;
	if (con_mapa) {
		// la distancia a la playa viene del mapa; más allá del borde sigue creciendo hacia el este
		vec2 m = (p - mapa_caja.xy) / (mapa_caja.zw - mapa_caja.xy);
		a_tierra = texture(mapa_orilla, m).r * 16.0 - 8.0 - 0.75 + max(p.x - mapa_caja.z, 0.0);
	}
	float toca = 1.6;
	if (con_mapa) {
		vec2 m = (p - mapa_caja.xy) / (mapa_caja.zw - mapa_caja.xy);
		toca = m == clamp(m, vec2(0.0), vec2(1.0)) ? texture(contacto, m).r * 1.6 : 1.6;
	}
	float lejos = con_mapa ? smoothstep(0.5, 13.0, a_tierra) : smoothstep(0.0, 40.0, a_tierra);
	vec3 base = mix(bajo, hondo, lejos);
	base *= mix(0.86, 1.10, smoothstep(0.35, 1.20, h0));
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	// espuma contra la tosca: franjas que van y vienen
	float d = a_tierra + (ruido(p * 0.6) - 0.5) * mix(1.4, 0.8, dia);
	float franja = sin(d * 5.0 - t * 1.6) * 0.5 + 0.5;
	float espuma = smoothstep(1.6, 0.0, d) * smoothstep(0.35, 0.9, franja * ruido(p * 3.0 + t * 0.3) * 1.6);
	// la resaca deja encaje, no una banda pareja
	float encaje = texture(macro, p * 0.55 + vec2(t * 0.012, -t * 0.006)).b * 0.6 + texture(macro, p * 1.30 - t * 0.011).g * 0.4;
	espuma = max(espuma * 0.8, smoothstep(1.3, -0.3, d) * smoothstep(0.50, 0.62, encaje));
	// y contra cascos y rocas, un cerco que sube y baja con la ola
	float fino = texture(macro, p * 1.9 + pend * 0.05 + vec2(t * 0.014, -t * 0.010)).g * 0.55 + texture(macro, p * 4.3 - t * 0.017).b * 0.45;
	float borde = toca + 0.06 * sin(t * 1.5 + p.x * 0.8 + p.y * 1.1);
	float cerco = smoothstep(0.17, 0.03, borde) * mix(0.25, 0.75, smoothstep(0.35, 0.62, encaje)) + smoothstep(0.62, 0.08, borde) * smoothstep(0.50, 0.66, fino) * 0.65;
	espuma = max(espuma, clamp(cerco, 0.0, 0.85));
	// la luna se quiebra en las caras de las olas: chispas donde la cara la devuelve hacia la vista
	vec3 vw = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 rw = reflect(-vw, ola);
	vec3 luna = normalize(vec3(-vw.x, vw.y, -vw.z) + vec3(0.0, 0.10, 0.0));
	float cl = max(dot(rw, luna), 0.0);
	float destello = pow(cl, 150.0) * 0.16 + pow(cl, 24.0) * 0.050;
	// el cielo encapotado en las caras que miran lejos
	float cara = clamp(dot(normalize(vec3(-vw.x, 0.0, -vw.z)), vec3(nm.x, 0.0, nm.z)) * 2.4 + 0.5, 0.0, 1.0);
	float camino = smoothstep(0.55, 0.92, ruido(p * 0.035 + vec2(t * 0.01, 0.0)));
	ALBEDO = mix(base, vec3(0.55, 0.54, 0.49), espuma * 0.75);
	EMISSION = cielo * (fres * 0.5 + cara * cara * 0.20) + vec3(0.5, 0.55, 0.7) * anillo * 0.08
			+ vec3(0.85, 0.9, 1.0) * destello * mix(0.9, 0.55, moderno) * camino * (1.0 - espuma);
	EMISSION *= mix(1.0, 0.55, moderno);
	// el barro en suspensión devuelve la poca luz del cielo: color de león también de noche
	EMISSION += moderno * mix(base * vec3(0.20, 0.185, 0.17), vec3(0.030, 0.034, 0.042), espuma) * (0.75 + 0.5 * smoothstep(0.35, 1.2, h0));
	ROUGHNESS = mix(mix(0.08, 0.20, moderno), 0.9, espuma);
	if (dia > 0.5) {
		// de día manda el color del barro en suspensión, y arriba el celeste del cielo en las caras que lo miran
		float playo = 1.0 - smoothstep(0.0, 3.0, a_tierra);
		vec3 leon = mix(vec3(0.250, 0.190, 0.118), vec3(0.165, 0.142, 0.104), lejos);
		leon = mix(leon, vec3(0.400, 0.315, 0.205), playo * 0.80);
		leon *= mix(0.72, 1.32, smoothstep(0.35, 1.25, h0));                  // el lomo de la ola se trasluce, el valle no
		leon *= 1.0 - 0.38 * smoothstep(0.55, 0.0, toca);
		float de_frente = clamp(dot(nm, vw), 0.0, 1.0);
		float refl = clamp(0.055 + 1.25 * pow(1.0 - de_frente, 3.2), 0.0, 0.90) * mix(1.0, 0.45, playo);
		vec3 rb = reflect(-vw, nm);
		vec3 arriba = mix(vec3(0.76, 0.78, 0.76), vec3(0.24, 0.40, 0.58), pow(clamp(rb.y, 0.0, 1.0), 0.6));
		float nube = smoothstep(0.42, 0.68, texture(macro, p * 0.010 + rb.xz * 0.22 + t * 0.0015).r);
		arriba = mix(arriba, vec3(0.80, 0.79, 0.76), nube * 0.65);
		espuma = max(espuma, m0.w * smoothstep(3.0, 9.0, a_tierra) * smoothstep(0.46, 0.60, encaje) * 0.55);
		ALBEDO = mix(leon * (1.0 - refl), vec3(0.74, 0.72, 0.66), espuma * 0.88);
		EMISSION = arriba * refl * (1.0 - espuma) * mix(0.95, 0.60, moderno);
		ROUGHNESS = mix(mix(0.06, 0.22, moderno), 0.9, espuma);
		// en Forward+ el cielo ya se refleja solo y el sol llega más fuerte: sin esto el río sale quemado
		ALBEDO *= mix(1.0, 0.23, moderno);
		EMISSION *= mix(1.0, 0.35, moderno);
		SPECULAR = mix(0.5, 0.22, moderno);
	}
}

void light() {
	float nl = max(dot(NORMAL, LIGHT), 0.0);
	// el agua turbia devuelve luz desde adentro: la sombra de un casco se ve, pero no es un pozo negro
	DIFFUSE_LIGHT += mix(nl * ATTENUATION * 0.6, 0.95 * mix(0.62, 1.0, ATTENUATION), dia) * LIGHT_COLOR / PI;
	float moja = 1.0 - ROUGHNESS;
	vec3 hv = normalize(LIGHT + VIEW);
	float e = LIGHT_IS_DIRECTIONAL ? mix(700.0, 620.0, dia) : 60.0;
	float spec = pow(max(dot(NORMAL, hv), 0.0), e) * moja * (LIGHT_IS_DIRECTIONAL ? mix(0.35, 0.13, dia) : 2.5);
	SPECULAR_LIGHT += spec * ATTENUATION * LIGHT_COLOR;
}
