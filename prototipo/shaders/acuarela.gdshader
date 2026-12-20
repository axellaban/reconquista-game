// Acuarela: pigmento granulado, bordes que acumulan color y luz en bandas suaves.
// Lo usan el nivel, los personajes y el subsuelo.
shader_type spatial;
render_mode cull_disabled;

// Corte estilo Commandos 2/3:
//  · "ojo de buey": lo que tapa a cada comando (muros, techos) se calcula en pantalla y se abre;
//  · corte de edificio: con un comando adentro, todo lo que pasa de cierta altura en la caja
//    del edificio desaparece y los muros cortados muestran su sección rayada.
global uniform vec4 corte_a;          // xyz: comando 1 · w: radio del ojo de buey (0 = apagado)
global uniform vec4 corte_b;          // ídem comando 2
global uniform vec4 corte_c;          // bajo el cursor del mouse
global uniform vec4 corte_caja;       // xmin, zmin, xmax, zmax del edificio cortado
global uniform float corte_altura;    // altura del corte (alto = sin corte)
global uniform float vista_subsuelo;  // 1 = mostrar el subsuelo, la superficie queda como fantasma

uniform vec4 color : source_color = vec4(1.0);
uniform bool usar_color_vertice = false;
uniform float es_nivel = 1.0;        // 1: se corta y se vuelve fantasma; 0: personajes
uniform float emision = 0.0;
uniform float sombra_pie = 1.0;      // oscurece el pie de los muros (oclusión falsa)
// Textura dibujada con matemática según el material (ver estilo.gd):
// 0 liso, 1 revoque a la cal, 2 ladrillo, 3 baldosa, 4 barro con charcos, 5 madera,
// 6 piedra, 7 azotea de ladrillo, 8 tejas coloniales.
uniform int patron = 0;
uniform float relieve = 1.0;        // fuerza del relieve falso
uniform bool doble_cara = false;    // barcos y utilería abierta: se ven las dos caras
uniform vec4 surcos = vec4(12.1, 13.4, 10.8, 15.2);  // surcos de carreta: z1, z2, desde z, hasta z
global uniform float lluvia;

varying vec3 pos_mundo;
varying vec3 normal_mundo;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * ruido(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int i = x + y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0,
			3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[i] + 0.5) / 16.0;
}

vec2 hash2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

// 1 en las juntas, 0 en el ladrillo; devuelve además el id del ladrillo en .yz
vec3 aparejo(vec2 uv, vec2 tam) {
	float fila = floor(uv.y / tam.y);
	float x = uv.x / tam.x + mod(fila, 2.0) * 0.5;
	vec2 f = vec2(fract(x), fract(uv.y / tam.y));
	float junta = max(step(f.x, 0.07), step(f.y, 0.13));
	return vec3(junta, floor(x), fila);
}

// distancia al borde de la piedra más cercana (empedrado irregular)
vec2 voronoi(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = hash2(i + g);
			float d = length(g + o - f);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				id = hash(i + g);
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return vec2(d2 - d1, id);
}

vec3 texturar(vec3 base, vec2 uv, vec3 n, vec3 p, out vec3 brillo, out float alto, out float moja) {
	brillo = vec3(0.0);
	alto = 0.0;
	moja = 0.0;
	vec3 ladrillo = vec3(0.62, 0.34, 0.24);
	vec3 mortero = vec3(0.74, 0.7, 0.62);
	if (patron == 1) {
		// revoque: manchas de humedad, chorreaduras y ladrillo que asoma donde se cayó la cal
		if (n.y < 0.5) {
			float chorro = fbm(vec2(uv.x * 3.5, p.y * 0.25 + 7.0));
			base *= 1.0 - 0.13 * smoothstep(0.45, 0.75, chorro) * smoothstep(4.2, 2.0, p.y);
			float caida = fbm(uv * 0.55 + vec2(13.1, 4.7));
			float zona = smoothstep(0.66, 0.7, caida);
			if (zona > 0.0) {
				vec3 a = aparejo(uv, vec2(0.3, 0.11));
				vec3 lad = ladrillo * mix(0.85, 1.1, hash(a.yz));
				vec3 expuesto = mix(lad, mortero * 0.85, a.x);
				float borde = smoothstep(0.66, 0.68, caida) - smoothstep(0.68, 0.7, caida);
				base = mix(base, expuesto, zona);
				base *= 1.0 - borde * 0.35;
				alto = -zona * 0.6 - a.x * zona * 0.4;
			}
			alto += (fbm(uv * 9.0) - 0.5) * 0.25;
		}
	} else if (patron == 2) {
		vec3 a = aparejo(uv, vec2(0.3, 0.11));
		base *= mix(0.84, 1.1, hash(a.yz));
		base = mix(base, mortero * 0.9, a.x * 0.75);
		alto = -a.x + (hash(a.yz) - 0.5) * 0.2;
		moja = n.y > 0.6 ? lluvia * 0.35 * (1.0 - a.x) : 0.0;
		if (n.y < 0.5) {
			// chorreaduras de agua y hollín bajo los bordes
			float chorro = fbm(vec2(uv.x * 4.0, p.y * 0.3));
			base *= 1.0 - 0.15 * smoothstep(0.5, 0.75, chorro) * smoothstep(1.0, 3.8, p.y);
		}
	} else if (patron == 3 || patron == 7) {
		float t = patron == 3 ? 2.0 : 3.0;
		vec2 g = fract(uv * t);
		vec2 id = floor(uv * t);
		float junta = max(step(g.x, 0.05), step(g.y, 0.05));
		base *= mix(0.86, 1.08, hash(id));
		if (patron == 7) {
			base *= mix(1.0, 0.82, smoothstep(0.55, 0.75, fbm(uv * 0.4 + 2.0)));
		}
		base = mix(base, base * 0.62, junta);
		alto = -junta + (hash(id) - 0.5) * 0.15;
		moja = patron == 7 ? lluvia * (0.25 + 0.5 * smoothstep(0.5, 0.7, fbm(uv * 0.5 + 9.0))) * (1.0 - junta) : 0.12 * (1.0 - junta);
	} else if (patron == 4) {
		// barro: surcos de carreta, charcos que reflejan y anillos de garúa
		float dentro = step(surcos.z, p.z) * step(p.z, surcos.w);
		float surco = exp(-pow((p.z - surcos.x) / 0.22, 2.0)) + exp(-pow((p.z - surcos.y) / 0.22, 2.0));
		base *= 1.0 - 0.22 * surco * dentro;
		float pd = fbm(p.xz * 0.32 + vec2(3.1, 8.7));
		float charco = smoothstep(0.57, 0.61, pd + surco * dentro * 0.05);
		base = mix(base, vec3(0.13, 0.15, 0.21), charco * 0.82);
		vec2 celda = floor(p.xz / 0.8);
		vec2 c0 = (celda + hash2(celda)) * 0.8;
		float t = fract(TIME * 0.8 + hash(celda));
		float anillo = smoothstep(0.025, 0.0, abs(length(p.xz - c0) - t * 0.35)) * (1.0 - t);
		brillo = vec3(0.05, 0.06, 0.09) * charco + vec3(0.35, 0.4, 0.5) * anillo * charco * lluvia;
		base *= mix(0.92, 1.0, fbm(p.xz * 2.7));
		alto = (1.0 - charco) * (fbm(p.xz * 3.3) * 0.8 - surco * dentro * 0.5) + anillo * charco * 0.6;
		moja = mix(lluvia * 0.2, 1.0, charco);
	} else if (patron == 5) {
		float tabla = n.y > 0.6 ? p.x : uv.x;
		float id = floor(tabla * 5.0);
		float veta = fbm(vec2(tabla * 26.0, (n.y > 0.6 ? p.z : uv.y) * 1.4 + id * 7.0));
		base *= mix(0.82, 1.08, hash(vec2(id, 3.0))) * mix(0.88, 1.06, veta);
		base *= 1.0 - 0.3 * step(fract(tabla * 5.0), 0.06);
		alto = veta * 0.35 - step(fract(tabla * 5.0), 0.06);
	} else if (patron == 6) {
		vec2 v = voronoi(uv * 2.6);
		base *= mix(0.8, 1.1, v.y);
		base = mix(base * 0.45, base, smoothstep(0.04, 0.12, v.x));
		alto = smoothstep(0.0, 0.18, v.x) - 0.5;
		moja = n.y > 0.6 ? lluvia * 0.4 * smoothstep(0.1, 0.0, v.x) : 0.0;
	} else if (patron == 8) {
		// tejas españolas: canales y cobijas que bajan con la pendiente, liquen y verdín
		bool a_lo_x = n.x > n.z;
		float u = (a_lo_x ? p.z : p.x) / 0.24;
		float v = (a_lo_x ? p.x : p.z) / 0.4 + p.y * 0.6;
		float col = floor(u);
		float fila = floor(v + hash(vec2(col, 1.0)) * 0.3);
		float perfil = sin(fract(u) * PI);
		float solapa = smoothstep(0.0, 0.16, fract(v + hash(vec2(col, 1.0)) * 0.3));
		vec3 tierra = vec3(0.6, 0.31, 0.2) * mix(0.78, 1.12, hash(vec2(col, fila)));
		float liquen = smoothstep(0.55, 0.75, fbm(p.xz * 0.9 + vec2(4.0, 2.0)));
		tierra = mix(tierra, vec3(0.42, 0.44, 0.33), liquen * 0.55);
		base = tierra * mix(0.55, 1.0, perfil) * mix(0.6, 1.0, solapa);
		alto = perfil * 0.8 + solapa * 0.4;
		moja = lluvia * 0.55 * perfil;
	}
	return base;
}

void vertex() {
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_mundo = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// Cuánto abre el ojo de buey de un comando a este fragmento (0 nada, 1 todo).
float ojo_de_buey(vec4 c, vec3 fv, mat4 vista, vec3 pm) {
	if (c.w <= 0.0 || pm.y < c.y + 0.3) {
		return 0.0;
	}
	vec3 cv = (vista * vec4(c.xyz, 1.0)).xyz;
	if (fv.z < cv.z + 0.35) {
		return 0.0;
	}
	float d = length(fv.xy - (cv.xy + vec2(0.0, 0.7)));
	return smoothstep(c.w, c.w * 0.82, d);
}

// Anillo de tinta en el borde de la lente del cursor: la abertura se lee como una lupa.
float anillo_lente(vec4 c, vec3 fv, mat4 vista, vec3 pm) {
	if (c.w <= 0.0 || pm.y < c.y + 0.3) {
		return 0.0;
	}
	vec3 cv = (vista * vec4(c.xyz, 1.0)).xyz;
	if (fv.z < cv.z + 0.35) {
		return 0.0;
	}
	float d = length(fv.xy - (cv.xy + vec2(0.0, 0.7)));
	float ancho = 0.035 * c.w;
	return 1.0 - smoothstep(0.0, ancho, abs(d - c.w * 1.0 - ancho));
}

void fragment() {
	float anillo = 0.0;
	bool cortado_edificio = es_nivel > 0.5 && pos_mundo.x > corte_caja.x && pos_mundo.x < corte_caja.z
			&& pos_mundo.z > corte_caja.y && pos_mundo.z < corte_caja.w;
	if (es_nivel > 0.5) {
		float umbral = bayer4(FRAGCOORD.xy);
		vec3 fv = (VIEW_MATRIX * vec4(pos_mundo, 1.0)).xyz;
		float ojo = max(ojo_de_buey(corte_a, fv, VIEW_MATRIX, pos_mundo), ojo_de_buey(corte_b, fv, VIEW_MATRIX, pos_mundo));
		ojo = max(ojo, ojo_de_buey(corte_c, fv, VIEW_MATRIX, pos_mundo));
		anillo = anillo_lente(corte_c, fv, VIEW_MATRIX, pos_mundo);
		if (!FRONT_FACING && !doble_cara) {
			// las caras de atrás solo se ven como sección de un muro cortado
			if (!cortado_edificio || pos_mundo.y > corte_altura || ojo > 0.0 || vista_subsuelo > 0.5) {
				discard;
			}
		} else {
			if (ojo > 0.0 && umbral < ojo * 0.97) {
				discard;
			}
			if (cortado_edificio && pos_mundo.y > corte_altura) {
				discard;
			}
		}
		if (vista_subsuelo > 0.5 && pos_mundo.y > -0.25) {
			if (umbral < 0.8) {
				discard;
			}
		}
	} else if (!FRONT_FACING) {
		discard;
	}
	if (!FRONT_FACING && doble_cara) {
		NORMAL = -NORMAL;
	}
	if (!FRONT_FACING && !doble_cara) {
		// sección del muro: rayado de tinta, como un plano de arquitecto
		// color plano, sin luz: el ojo lo lee como la tapa horizontal del corte
		float raya = step(0.6, fract((FRAGCOORD.x + FRAGCOORD.y) / 6.0));
		ALBEDO = vec3(0.0);
		EMISSION = mix(vec3(0.2, 0.12, 0.09), vec3(0.34, 0.2, 0.14), raya);
		ROUGHNESS = 1.0;
		NORMAL = -NORMAL;
	} else {
	vec3 base = color.rgb;
	if (usar_color_vertice) {
		base *= COLOR.rgb;
	}
	vec3 n = abs(normal_mundo);
	vec2 uv = n.y > 0.6 ? pos_mundo.xz : (n.x > n.z ? pos_mundo.zy : pos_mundo.xy);
	float grano = fbm(uv * 3.1);
	float manchas = fbm(uv * 0.33 + vec2(7.3, 1.1));
	base *= mix(0.86, 1.08, grano) * mix(0.88, 1.07, manchas);
	vec3 brillo = vec3(0.0);
	float alto = 0.0;
	float moja = 0.0;
	if (patron > 0) {
		base = texturar(base, uv, n, pos_mundo, brillo, alto, moja);
		// relieve falso: la altura procedural inclina la normal (derivadas de pantalla)
		vec3 dpx = dFdx(VERTEX);
		vec3 dpy = dFdy(VERTEX);
		float dhx = dFdx(alto);
		float dhy = dFdy(alto);
		vec3 r1 = cross(dpy, NORMAL);
		vec3 r2 = cross(NORMAL, dpx);
		float det = dot(dpx, r1);
		float hondo = relieve * (patron == 4 ? 0.02 : (patron == 8 ? 0.05 : 0.025));   // metros
		vec3 grad = sign(det) * (dhx * r1 + dhy * r2) * hondo;
		NORMAL = normalize(abs(det) * NORMAL - grad);
	}
	if (es_nivel > 0.5 && n.y < 0.5) {
		base *= mix(1.0, mix(0.72, 1.0, smoothstep(0.0, 1.4, pos_mundo.y)), sombra_pie);
	}
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	base *= 1.0 - 0.25 * fres;
	ALBEDO = base;
	ROUGHNESS = 1.0 - clamp(moja, 0.0, 1.0);
	EMISSION = base * emision + brillo;
	if (es_nivel < 0.5) {
		// luz de borde de luna: los personajes se despegan del fondo de noche
		float borde = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
		EMISSION += vec3(0.3, 0.36, 0.52) * borde * 0.32;
	}
	if (anillo > 0.0) {
		ALBEDO = mix(ALBEDO, vec3(0.05, 0.035, 0.03), anillo * 0.85);
		EMISSION = mix(EMISSION, vec3(0.95, 0.78, 0.45) * 0.35, anillo * 0.6);
	}
	}
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float banda = smoothstep(-0.1, 0.45, nl) * 0.75 + smoothstep(0.5, 0.9, nl) * 0.25;
	DIFFUSE_LIGHT += banda * ATTENUATION * LIGHT_COLOR / PI;
	// brillo mojado: charcos, tejas y ladrillos con la garúa reflejan faroles y luna
	float moja = 1.0 - ROUGHNESS;
	if (moja > 0.01) {
		vec3 h = normalize(LIGHT + VIEW);
		float e = mix(10.0, 90.0, moja);
		float spec = pow(max(dot(NORMAL, h), 0.0), e) * moja * moja * (e + 2.0) / 40.0;
		SPECULAR_LIGHT += spec * ATTENUATION * LIGHT_COLOR * (LIGHT_IS_DIRECTIONAL ? 0.18 : 0.6);
	}
}
