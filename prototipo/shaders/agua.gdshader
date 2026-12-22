// El Río de la Plata de noche: agua marrón-verdosa ("color de león"), olas cortas,
// espuma contra la tosca, anillos de garúa y los reflejos de la luna y los faroles de los barcos.
shader_type spatial;
render_mode cull_back;

global uniform float lluvia;
uniform vec3 hondo : source_color = vec3(0.16, 0.27, 0.36);
uniform vec3 bajo : source_color = vec3(0.46, 0.42, 0.34);
uniform vec3 cielo : source_color = vec3(0.16, 0.2, 0.33);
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

void vertex() {
	pm = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME;
	vec2 p = pm.xz;
	float e = 0.06;
	float h0 = olas(p, t);
	float hx = olas(p + vec2(e, 0.0), t);
	float hz = olas(p + vec2(0.0, e), t);
	vec3 nm = normalize(vec3(-(hx - h0) / e * 0.12, 1.0, -(hz - h0) / e * 0.12));
	// anillos de garúa
	vec2 celda = floor(p / 0.9);
	vec2 c0 = (celda + vec2(hash(celda), hash(celda + 3.1))) * 0.9;
	float ft = fract(t * 0.9 + hash(celda + 7.0));
	float r = length(p - c0);
	float anillo = smoothstep(0.03, 0.0, abs(r - ft * 0.4)) * (1.0 - ft) * lluvia;
	nm.xz += (p - c0) / max(r, 0.001) * anillo * 0.6;
	nm = normalize(nm);
	NORMAL = normalize((VIEW_MATRIX * vec4(nm, 0.0)).xyz);
	// color: más barroso cerca de la orilla, más oscuro mar adentro
	float lejos = smoothstep(orilla, orilla + 40.0, pm.x);
	vec3 base = mix(bajo, hondo, lejos);
	base *= mix(0.80, 1.18, smoothstep(0.35, 0.65, h0));   // la ola, a dos aguadas
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	// espuma contra la tosca: franjas que van y vienen
	float d = pm.x - orilla + (ruido(p * 0.6) - 0.5) * 1.4;
	float franja = sin(d * 5.0 - t * 1.6) * 0.5 + 0.5;
	float espuma = smoothstep(1.6, 0.0, d) * smoothstep(0.35, 0.9, franja * ruido(p * 3.0 + t * 0.3) * 1.6);
	espuma = max(espuma, smoothstep(0.35, 0.0, d));
	// camino de luna: destellos donde la ola inclinada refleja la luna (detrás de la vista)
	vec3 vw = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	// la luna se refleja en la ola grande: manchas alargadas, no puntitos
	vec2 der = normalize(INV_VIEW_MATRIX[0].xz);
	vec2 pl = vec2(dot(p, der) * 0.55, dot(p, vec2(-der.y, der.x)) * 2.6);
	float g0 = ruido(pl + vec2(t * 0.30, t * 0.22)) * 0.65 + ruido(pl * vec2(2.0, 1.7) - vec2(t * 0.4, t * 0.3)) * 0.35;
	vec3 rw = reflect(-vw, nm);
	vec3 luna = normalize(vec3(-vw.x, vw.y, -vw.z) + vec3(0.0, 0.16, 0.0));
	float destello = smoothstep(0.72, 0.80, g0) * 0.30 + pow(max(dot(rw, luna), 0.0), 1400.0) * 0.12;
	float camino = smoothstep(0.55, 0.92, ruido(p * 0.035 + vec2(t * 0.01, 0.0)));
	ALBEDO = mix(base, vec3(0.75, 0.74, 0.68), espuma * 0.7);
	EMISSION = cielo * fres * 0.5 + vec3(0.5, 0.55, 0.7) * anillo * 0.08
			+ vec3(0.85, 0.9, 1.0) * destello * 0.9 * camino * (1.0 - espuma);
	ROUGHNESS = mix(0.08, 0.9, espuma);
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
