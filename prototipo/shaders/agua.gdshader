// El Río de la Plata de noche: agua marrón-verdosa ("color de león"), olas cortas,
// espuma contra la tosca, anillos de garúa y los reflejos de la luna y los faroles de los barcos.
shader_type spatial;
render_mode cull_back;

global uniform float lluvia;
global uniform float moderno;
global uniform sampler2D macro : repeat_enable, filter_linear_mipmap;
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
varying float chispa;                   // de día: puntitos de sol, chicos y movedizos

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ruido(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float olas(vec2 p, float t) {
	float h = 0.0;
	h += ruido(p * 0.45 + vec2(t * 0.25, t * 0.11)) * 0.5;
	h += ruido(p * 1.1 - vec2(t * 0.4, -t * 0.2)) * 0.3;
	h += ruido(p * 2.7 + vec2(-t * 0.7, t * 0.5)) * 0.15;
	h += ruido(p * 6.0 + vec2(t * 1.3, t * 0.9)) * 0.05;
	return h;
}

// oleaje corto del río: crestas alargadas que corren con el viento
float mar(vec2 p, float t) {
	vec2 q = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * p;
	float h = texture(macro, q * vec2(0.075, 0.150) + vec2(0.0, t * 0.020)).r;
	h += texture(macro, q * vec2(0.22, 0.50) + vec2(t * 0.012, t * 0.045)).g * 0.40;
	h += texture(macro, p * vec2(0.86, 0.74) + vec2(-t * 0.05, t * 0.06)).b * 0.17;
	return h;
}

void vertex() {
	pm = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME;
	vec2 p = pm.xz;
	chispa = 0.0;
	float e = 0.09;
	float h0 = mar(p, t);
	vec2 pend = vec2(mar(p + vec2(e, 0.0), t) - h0, mar(p + vec2(0.0, e), t) - h0) / e;
	// de lejos las olas entran varias por píxel: se aplanan para que no chispeen
	float porpx = max(length(dFdx(p)), length(dFdy(p)));
	pend /= 1.0 + porpx * 9.0;
	vec3 nm = normalize(vec3(-pend.x * 0.62, 1.0, -pend.y * 0.62));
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
	float lejos = con_mapa ? smoothstep(0.5, 13.0, a_tierra) : smoothstep(0.0, 40.0, a_tierra);
	vec3 base = mix(bajo, hondo, lejos);
	base *= mix(0.72, 1.16, smoothstep(0.45, 1.10, h0));
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	// espuma contra la tosca: franjas que van y vienen
	float d = a_tierra + (ruido(p * 0.6) - 0.5) * mix(1.4, 0.8, dia);
	float franja = sin(d * 5.0 - t * 1.6) * 0.5 + 0.5;
	float espuma = smoothstep(1.6, 0.0, d) * smoothstep(0.35, 0.9, franja * ruido(p * 3.0 + t * 0.3) * 1.6);
	// la resaca deja encaje, no una banda pareja
	float encaje = texture(macro, p * 0.55 + vec2(t * 0.012, -t * 0.006)).b * 0.6 + texture(macro, p * 1.30 - t * 0.011).g * 0.4;
	espuma = max(espuma * 0.8, smoothstep(1.3, -0.3, d) * smoothstep(0.50, 0.62, encaje));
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
	EMISSION += moderno * mix(base * vec3(0.20, 0.185, 0.17), vec3(0.030, 0.034, 0.042), espuma) * (0.55 + 0.9 * smoothstep(0.5, 1.1, h0));
	ROUGHNESS = mix(mix(0.08, 0.20, moderno), 0.9, espuma);
	if (dia > 0.5) {
		// de día manda el color del barro en suspensión, y arriba el celeste del cielo en las caras que lo miran
		float playo = 1.0 - smoothstep(0.0, 3.2, a_tierra);
		vec3 leon = mix(vec3(0.360, 0.285, 0.185), vec3(0.255, 0.218, 0.160), lejos);
		leon = mix(leon, vec3(0.430, 0.345, 0.230), playo * 0.75);
		leon *= mix(0.74, 1.20, smoothstep(0.45, 1.10, h0));
		vec3 arriba = mix(vec3(0.62, 0.70, 0.76), vec3(0.26, 0.42, 0.62), clamp(vw.y * 1.1, 0.0, 1.0));
		float rizo = smoothstep(0.35, 0.75, texture(macro, p * 0.021 + t * 0.002).g);      // manchas donde pega la brisa
		float suave = smoothstep(0.0, 1.0, 0.5 + 0.5 * (cara - 0.5) + pend.x * 0.25 - pend.y * 0.18);
		float refl = clamp(0.045 + fres * 0.85 + suave * suave * mix(0.03, 0.13, rizo), 0.0, 1.0);
		float c1 = texture(macro, p * vec2(3.4, 5.6) + vec2(t * 0.050, t * 0.018)).b;
		float c2 = texture(macro, p * vec2(4.6, 7.4) - vec2(t * 0.031, -t * 0.044)).g;
		chispa = pow(smoothstep(0.38, 0.72, c1 * c2), 2.0) * smoothstep(0.62, 1.0, h0) * (1.0 - espuma) / (1.0 + porpx * 22.0);
		// el brillo ancho va sobre un agua más mansa
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-pend.x * 0.20, 1.0, -pend.y * 0.20)), 0.0)).xyz);
		ALBEDO = mix(leon * (1.0 - refl * 0.6), vec3(0.72, 0.70, 0.64), espuma * 0.85);
		EMISSION = arriba * refl * (1.0 - espuma) * mix(0.75, 0.55, moderno);
		ROUGHNESS = mix(mix(0.10, 0.28, moderno), 0.9, espuma);
		// en Forward+ el cielo ya se refleja solo y el sol llega más fuerte: sin esto el río sale quemado
		ALBEDO *= mix(1.0, 0.31, moderno);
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
	float e = LIGHT_IS_DIRECTIONAL ? mix(700.0, 130.0, dia) : 60.0;
	float spec = pow(max(dot(NORMAL, hv), 0.0), e) * moja * (LIGHT_IS_DIRECTIONAL ? mix(0.35, 0.05, dia) : 2.5);
	if (LIGHT_IS_DIRECTIONAL && dia > 0.5) {
		spec += chispa * pow(max(dot(NORMAL, hv), 0.0), 22.0) * 0.9;
	}
	SPECULAR_LIGHT += spec * ATTENUATION * LIGHT_COLOR;
}
