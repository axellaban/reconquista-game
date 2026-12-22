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

varying vec3 pm;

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
	float lejos = smoothstep(orilla, orilla + 40.0, pm.x);
	vec3 base = mix(bajo, hondo, lejos);
	base *= mix(0.72, 1.16, smoothstep(0.45, 1.10, h0));
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	// espuma contra la tosca: franjas que van y vienen
	float d = pm.x - orilla + (ruido(p * 0.6) - 0.5) * 1.4;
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
}

void light() {
	float nl = max(dot(NORMAL, LIGHT), 0.0);
	DIFFUSE_LIGHT += nl * ATTENUATION * LIGHT_COLOR / PI * 0.6;
	float moja = 1.0 - ROUGHNESS;
	vec3 hv = normalize(LIGHT + VIEW);
	float e = LIGHT_IS_DIRECTIONAL ? 700.0 : 60.0;
	float spec = pow(max(dot(NORMAL, hv), 0.0), e) * moja * (LIGHT_IS_DIRECTIONAL ? 0.35 : 2.5);
	SPECULAR_LIGHT += spec * ATTENUATION * LIGHT_COLOR;
}
