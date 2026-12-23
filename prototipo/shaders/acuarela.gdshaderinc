// Cuerpo compartido por acuarela.gdshader (nivel) y personaje.gdshader.
#include "res://shaders/cortes.gdshaderinc"
global uniform vec4 mapa_caja;        // rectángulo jugable (xmin, zmin, xmax, zmax)
global uniform float lluvia;
global uniform float dia;
global uniform sampler2D mapa_orilla : filter_linear, repeat_disable;
global uniform float moderno;         // 1: Forward+ (reflejos y rebotes de verdad); 0: navegador
global uniform sampler2D mapa_cielo : filter_nearest, repeat_disable;
global uniform sampler2D mapa_luz : filter_linear, repeat_disable;
global uniform sampler2D macro : repeat_enable, filter_linear_mipmap;

uniform vec4 color : source_color = vec4(1.0);
uniform bool usar_color_vertice = false;
uniform float es_nivel = 1.0;        // 1: se corta y queda en plano; 0: personajes y objetos
uniform float emision = 0.0;
uniform float sombra_pie = 1.0;      // humedad y salpicaduras al pie de los muros
// 0 liso · 1 revoque a la cal · 2 material con textura · 4 calle de barro · 8 tejas (siguen la pendiente) · 16 usa las UV (ropa) · 17 pieza escaneada
uniform int patron = 0;
uniform sampler2D tex_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_relieve : repeat_enable, filter_linear_mipmap_anisotropic;
global uniform sampler2D tex_ladrillo_muro : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_rugosidad : hint_default_white, repeat_enable, filter_linear_mipmap;   // solo piezas escaneadas (canal verde)
uniform float metros = 4.0;          // cuánto mide un azulejo de textura
uniform float relieve = 1.0;
uniform float piel = 0.0;           // la luz se mete en la piel y sale rojiza
uniform float pliegues = 0.0;        // ropa: cuánto se arruga la tela
uniform bool bajo_tierra = false;    // piezas del sótano: no se esconden al mirar el subsuelo
uniform bool doble_cara = false;     // barcos y utilería abierta: se ven las dos caras
uniform bool aparejo = false;       // barcos: los palos y las velas que se meten delante de la cámara se deshacen
global uniform float foco_dist;
global uniform float cine;
uniform vec4 surcos = vec4(12.1, 13.4, 10.8, 15.2);  // surcos de carreta: z1, z2, desde z, hasta z

varying vec3 pos_mundo;
varying vec3 normal_mundo;
varying vec2 uv_real;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	uv_real = UV;
	normal_mundo = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	if (aparejo && cine < 0.5 && !IN_SHADOW_PASS && pos_mundo.y > 2.4) {
		float cerca = smoothstep(foco_dist * 0.78, foco_dist * 0.94, distance(pos_mundo, CAMERA_POSITION_WORLD));
		if (cerca < fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))))) {
			discard;
		}
	}
	bool caja_sel = es_nivel > 0.5 && pos_mundo.x > corte_caja.x && pos_mundo.x < corte_caja.z
			&& pos_mundo.z > corte_caja.y && pos_mundo.z < corte_caja.w;
	bool cortado = caja_sel;
	if (es_nivel > 0.5) {
		cortado = cortado || en_caja(corte_ed_a, pos_mundo.xz, 0.78) || en_caja(corte_ed_b, pos_mundo.xz, 0.78);
		if ((caja_sel && pos_mundo.y > corte_altura) || corte_nivel(pos_mundo, 0.0)) {
			discard;
		}
		if (vista_subsuelo > 0.5 && en_caja(mapa_caja, pos_mundo.xz, 0.05)) {
			discard;        // bajo tierra no queda nada de la superficie: el plano de las casas lo dibuja tierra_corte
		}
		if (!FRONT_FACING && !doble_cara && !cortado) {
			discard;
		}
	} else if ((!FRONT_FACING && !doble_cara) || (vista_subsuelo > 0.5 && !bajo_tierra && NODE_POSITION_WORLD.y > -1.5 && en_caja(mapa_caja, pos_mundo.xz, 0.0))) {
		discard;
	}
	if (!FRONT_FACING && !doble_cara) {
		// sección del muro: se ve el ladrillo y la argamasa del corte, no el hueco de la cáscara
		float tope = min(caja_sel ? corte_altura : 100.0, min(en_caja(corte_ed_a, pos_mundo.xz, 0.78) ? corte_ed_alt.x : 100.0,
				en_caja(corte_ed_b, pos_mundo.xz, 0.78) ? corte_ed_alt.y : 100.0));
		tope = min(tope, min(en_caja(corte_ed_a, pos_mundo.xz, -0.77) ? corte_ed_alt.z : 100.0, en_caja(corte_ed_b, pos_mundo.xz, -0.77) ? corte_ed_alt.w : 100.0));
		vec3 haz = normalize(pos_mundo - CAMERA_POSITION_WORLD);
		vec3 q = tope < 50.0 ? pos_mundo + haz * ((tope - pos_mundo.y) / min(haz.y, -0.05)) : pos_mundo;
		// ladrillo asentado en barro: hiladas a lo largo de cada muro, junta clara y revoque en los bordes
		vec2 fc = abs(fract(q.xz) - 0.5);
		bool a_lo_z = fc.y > fc.x;                 // la celda sigue de norte a sur
		vec2 l = a_lo_z ? q.zx : q.xz;
		float hil = floor(l.y / 0.125);
		vec2 lad = vec2(fract(l.x / 0.27 + 0.5 * mod(hil, 2.0)), fract(l.y / 0.125));
		vec2 id = vec2(floor(l.x / 0.27 + 0.5 * mod(hil, 2.0)), hil);
		float nitido = clamp(1.4 - fwidth(l.y) * 14.0, 0.0, 1.0);       // de lejos se funde en un color parejo
		float junta = max(smoothstep(0.42, 0.49, abs(lad.x - 0.5)), smoothstep(0.36, 0.48, abs(lad.y - 0.5)));
		float tono = fract(sin(dot(id, vec2(12.9898, 78.233))) * 43758.5453);
		float gr = texture(macro, q.xz * 0.21).g;
		vec3 lc = mix(vec3(0.135, 0.070, 0.046), vec3(0.215, 0.120, 0.078), mix(0.5, tono, nitido)) * mix(0.75, 1.2, gr);
		lc = mix(lc, vec3(0.27, 0.215, 0.155), mix(0.22, junta * 0.75, nitido));
		ALBEDO = vec3(0.0);
		EMISSION = lc * mix(1.25, 0.26, moderno) * mix(1.0, 2.2, dia);
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
		NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
		LIGHT_VERTEX = (VIEW_MATRIX * vec4(q + vec3(0.0, 0.10, 0.0), 1.0)).xyz;     // despegado: sin sombra en peine
	} else {
		vec3 nw = normal_mundo;
		if (!FRONT_FACING) {
			NORMAL = -NORMAL;
			nw = -nw;
		}
		vec3 base = color.rgb;
		if (usar_color_vertice) {
			base *= COLOR.rgb;
		}
		vec3 brillo = vec3(0.0);
		float moja = 0.0;       // agua sobre la superficie
		float lisura = 0.12;    // de la textura: 1 = pulido
		float hueco = 1.0;
		if (patron > 0 && patron < 18) {
			vec3 n = abs(nw);
			vec2 uv;
			vec3 T;
			vec3 B;
			if (patron >= 16) {
				uv = uv_real;
				T = vec3(0.0);
				B = vec3(0.0);
			} else if (patron == 8 && n.y < 0.97 && n.y > 0.2) {
				// las tejas bajan con la pendiente del techo
				vec2 abajo = normalize(nw.xz);
				vec2 perp = vec2(-abajo.y, abajo.x);
				uv = vec2(dot(pos_mundo.xz, perp), dot(pos_mundo.xz, abajo) / n.y);
				T = vec3(perp.x, 0.0, perp.y);
				B = vec3(abajo.x * n.y, -sqrt(1.0 - n.y * n.y), abajo.y * n.y);
			} else if (n.y > 0.6) {
				uv = pos_mundo.xz;
				T = vec3(1.0, 0.0, 0.0);
				B = vec3(0.0, 0.0, 1.0);
			} else if (n.x > n.z) {
				uv = vec2(pos_mundo.z, -pos_mundo.y);
				T = vec3(0.0, 0.0, 1.0);
				B = vec3(0.0, -1.0, 0.0);
			} else {
				uv = vec2(pos_mundo.x, -pos_mundo.y);
				T = vec3(1.0, 0.0, 0.0);
				B = vec3(0.0, -1.0, 0.0);
			}
			vec4 tc = texture(tex_color, uv / metros);
			vec3 tr = texture(tex_relieve, uv / metros).rgb;
			// variación grande: la repetición del azulejo no se nota
			vec4 mg = texture(macro, uv * 0.041);
			vec4 mc = texture(macro, uv * 0.13 + 0.37);
			if (patron == 1 || patron == 4) {
				// segunda pasada girada y a otra escala: las manchas no se repiten en fila
				vec2 u2 = mat2(vec2(0.83, 0.56), vec2(-0.56, 0.83)) * uv / (metros * 1.37) + 0.31;
				float k = smoothstep(0.40, 0.60, mc.g);
				if (patron == 1) {
					u2 = uv / (metros * 1.31) + 0.43;
				}
				tc = mix(tc, texture(tex_color, u2), k);
				tr = mix(tr, texture(tex_relieve, u2).rgb, k);
			}
			vec2 nt = (tr.rg * 2.0 - 1.0) * relieve;
			vec3 pig = max(vec3(0.03), tc.rgb * 2.0);
			lisura = tr.b;
			if (patron == 17) {
				if (tc.a < 0.5) {
					discard;
				}
				pig = tc.rgb;
				nt = vec2(tr.r * 2.0 - 1.0, 1.0 - tr.g * 2.0) * relieve;
				lisura = 1.0 - texture(tex_rugosidad, uv).g;
			}
			// bajo techo está seco: en los pisos y techos de afuera el agua se junta y brilla
			vec2 mc_ = (pos_mundo.xz - mapa_caja.xy) / (mapa_caja.zw - mapa_caja.xy);
			float seco = es_nivel > 0.5 && pos_mundo.y < 3.0 && mc_.x > 0.0 && mc_.x < 1.0 && mc_.y > 0.0 && mc_.y < 1.0 ? step(texture(mapa_cielo, mc_).r, 0.5) : 0.0;
			moja = lluvia * (n.y > 0.4 ? mix(0.25, 0.85, smoothstep(0.35, 0.70, mg.b)) * mix(1.0, 0.55, smoothstep(0.35, 0.75, tc.a)) : 0.16 * smoothstep(0.35, 0.75, mg.b)) * (1.0 - seco);
			if (patron == 1 && n.y < 0.5) {
				// ladrillo que asoma donde se cayó el revoque: sobre todo abajo y en las esquinas
				float h = pos_mundo.y;
				float caida = mc.b - 0.09 + 0.26 * smoothstep(1.7, 0.3, h) + (0.5 - tc.a) * 0.22;
				float zona = smoothstep(0.90, 0.93, caida);
				float labio = smoothstep(0.86, 0.90, caida) * (1.0 - zona);
				vec3 lc = texture(tex_ladrillo_muro, uv / 2.0).rgb * 2.0;
				base *= mix(vec3(1.0), pig, 0.62);
				base = mix(base * (1.0 - labio * 0.3), vec3(0.34, 0.185, 0.12) * mix(vec3(1.0), lc, 0.8), zona);
				nt = mix(nt, vec2(lc.r - 1.0) * 0.4, zona);
				// humedad que sube del piso, barro salpicado y chorreaduras del pretil
				float hum = smoothstep(1.7, 0.05, h + (mg.g - 0.5) * 2.0) * sombra_pie;
				base *= mix(vec3(1.0), vec3(0.62, 0.60, 0.52), hum * 0.75);
				float barro_ = smoothstep(0.6, 0.0, h + (mc.a - 0.5) * 0.9) * sombra_pie;
				base = mix(base, vec3(0.12, 0.09, 0.062), barro_ * 0.6);
				float chorro = smoothstep(0.52, 0.80, texture(macro, vec2(uv.x * 0.41, uv.y * 0.028)).g) * smoothstep(1.2, 4.0, h);
				base *= mix(vec3(1.0), vec3(0.52, 0.52, 0.47), chorro * 0.7);
				base *= mix(vec3(0.80, 0.79, 0.76), vec3(1.10), mg.r);
				lisura *= 0.5;
				moja += hum * 0.2 * lluvia;
			} else if (patron == 4) {
				// calle: huellas de carreta, charcos y anillos de garúa
				float dentro = step(surcos.z, pos_mundo.z) * step(pos_mundo.z, surcos.w);
				float mz = pos_mundo.z + (mg.r - 0.5) * 0.7;
				float surco = (exp(-pow((mz - surcos.x) / 0.16, 2.0)) + exp(-pow((mz - surcos.y) / 0.16, 2.0))) * dentro;
				float nivel_agua = smoothstep(0.55, 0.80, mg.g * 0.62 + mc.r * 0.38) * 0.50 + surco * 0.34 * smoothstep(0.35, 0.6, mg.b) + (lluvia - 1.0) * 0.06;
				float charco = smoothstep(0.02, 0.09, nivel_agua - tc.a * 0.62) * step(0.6, n.y);
				float orilla = smoothstep(-0.14, 0.02, nivel_agua - tc.a * 0.62) * (1.0 - charco);
				base *= pig * mix(0.75, 1.2, mg.r) * (1.0 - 0.3 * surco) * (1.0 - 0.45 * orilla);
				base = mix(base, base * 0.42 + vec3(0.020, 0.015, 0.010), charco);
				vec2 celda = floor(pos_mundo.xz / 0.7);
				vec2 c0 = (celda + 0.2 + 0.6 * vec2(hash(celda), hash(celda + 5.3))) * 0.7;
				float t = fract(TIME * 0.9 + hash(celda + 1.7));
				vec2 dc = pos_mundo.xz - c0;
				float rr = length(dc);
				float anillo = smoothstep(0.03, 0.0, abs(rr - t * 0.3)) * (1.0 - t) * charco * lluvia;
				// el agua nunca está quieta: rizos chicos que estiran el reflejo de los faroles
				vec2 riz = texture(macro, pos_mundo.xz * 0.55 + TIME * vec2(0.03, 0.021)).rg + texture(macro, pos_mundo.zx * 0.83 - TIME * 0.027).gb - 1.0;
				nt = mix(nt, dc / max(rr, 0.001) * anillo * 0.7 + riz * 0.16 * lluvia, charco);
				float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
				float lz = mc_.x > 0.0 && mc_.x < 1.0 && mc_.y > 0.0 && mc_.y < 1.0 ? texture(mapa_luz, mc_ + riz * 0.02).r : 0.1;
				vec3 cielo = mix(vec3(0.050, 0.066, 0.094), vec3(0.23, 0.145, 0.070), smoothstep(0.2, 0.95, lz));
				brillo = cielo * charco * (0.55 + 0.8 * mc.b + riz.x * 0.5 + fres * 1.6) + cielo * anillo * 1.4;
				// lo mojado sin agua encima brilla apenas: el brillo entero queda para el charco
				moja = mix(mix(moja * 0.75 + orilla * 0.45, moja * 0.42 + orilla * 0.18, moderno), 0.93, charco);
			} else {
				base *= pig;
				if (patron == 5) {
					// playa: seca y clara arriba, oscura y lisa donde llega la ola, con el borde comido por la resaca
					float o = texture(mapa_orilla, mc_).r * 16.0 - 8.0 + (mg.g - 0.5) * 2.6 + (mc.r - 0.5) * 0.9;
					float moj = smoothstep(-2.1, -0.7, o);
					base *= mix(vec3(1.0), vec3(0.56, 0.52, 0.47), moj) * mix(1.0, 1.06, smoothstep(-6.0, -3.0, -o));
					nt *= mix(1.0, 0.45, moj);
					lisura = mix(lisura, 0.62, moj * smoothstep(-1.3, 0.2, o));
				}
				if (patron < 16) {
					base *= mix(0.72, 1.2, mg.r) * mix(0.88, 1.08, mc.g);
				}
			}
			if (patron == 16) {
				// pliegues de la tela: crestas alargadas que tiran en diagonal, con su sombra en el valle
				vec2 pu = mat2(vec2(0.92, 0.38), vec2(-0.38, 0.92)) * uv_real * vec2(2.7, 1.05) + 0.17;
				float e = 0.012;
				float p0 = 1.0 - abs(texture(macro, pu).g * 2.0 - 1.0) * 2.2;
				float px = 1.0 - abs(texture(macro, pu + vec2(e, 0.0)).g * 2.0 - 1.0) * 2.2;
				float py = 1.0 - abs(texture(macro, pu + vec2(0.0, e)).g * 2.0 - 1.0) * 2.2;
				nt += clamp(vec2(p0 - px, p0 - py) * 1.9, -0.55, 0.55) * pliegues;
				base *= mix(1.0, mix(0.87, 1.05, smoothstep(-0.4, 0.9, p0)), pliegues);
			}
			if (patron == 16) {
				moja *= 0.35;      // lona, paja y madera de los barcos: chupan el agua, no espejan
			}
			base *= 1.0 - moja * 0.30;       // lo mojado se oscurece
			if (patron >= 16) {
				// ropa: la trama se arma con las derivadas de la pantalla (no hacen falta tangentes)
				vec3 dpx = dFdx(VERTEX);
				vec3 dpy = dFdy(VERTEX);
				vec2 dux = dFdx(uv_real);
				vec2 duy = dFdy(uv_real);
				vec3 p2 = cross(dpy, NORMAL);
				vec3 p1 = cross(NORMAL, dpx);
				vec3 tt = p2 * dux.x + p1 * duy.x;
				vec3 bb = p2 * dux.y + p1 * duy.y;
				float esc = inversesqrt(max(max(dot(tt, tt), dot(bb, bb)), 1e-12));
				NORMAL = normalize(NORMAL + (tt * nt.x + bb * nt.y) * esc);
			} else {
				vec3 rel = normalize(nw + T * nt.x + B * nt.y);
				NORMAL = normalize((VIEW_MATRIX * vec4(rel, 0.0)).xyz);
			}
		}
		float pen = penumbra_nivel(pos_mundo) * (es_nivel > 0.5 ? 1.0 : 0.55);
		base = mix(base, vec3(dot(base, vec3(0.33))) * vec3(0.19, 0.22, 0.31), pen * 0.88);
		brillo *= 1.0 - pen * 0.8;
		ALBEDO = base;
		AO = hueco;
		ROUGHNESS = clamp(mix(1.0 - lisura * 0.75, 0.14, clamp(moja, 0.0, 1.0)), 0.10, 1.0);
		EMISSION = base * emision + brillo * mix(1.0, 0.45, moderno);
		if (patron == 18) {
			// ventana encendida: la vela está adentro, no pintada en el vidrio
			float vel = texture(macro, vec2(pos_mundo.x + pos_mundo.z, pos_mundo.y * 0.7) * 0.31).g;
			EMISSION = vec3(1.0, 0.56, 0.22) * mix(0.55, 2.3, smoothstep(0.3, 0.75, vel)) * mix(1.0, 0.45, smoothstep(1.0, 2.3, pos_mundo.y));
			ALBEDO = vec3(0.02);
			ROUGHNESS = 0.2;
		}
		if (es_nivel < 0.5) {
			// luz de borde de luna y un relleno suave: de noche los personajes se despegan del fondo
			float canto = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
			float arriba = clamp((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y * 0.5 + 0.5, 0.0, 1.0);
			EMISSION += (vec3(0.16, 0.20, 0.27) * pow(canto, 3.0) * arriba + base * mix(0.06, 0.17, arriba)) * (1.0 - pen * 0.8) * mix(1.0, 0.55, moderno) * mix(1.0, 0.45, dia);
		}
	}
}

void light() {
	// Lambert y GGX, como cualquier motor moderno: la noche se modela con luz y sombra, sin bandas
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float nv = clamp(dot(NORMAL, VIEW), 0.001, 1.0);
	if (patron == 16 || piel > 0.5) {
		// la tela y la piel se apagan antes de llegar al borde de la sombra propia: tapa el dentado del mapa
		nl *= smoothstep(0.02, 0.42, nl);
	}
	vec3 dif = vec3(nl);
	if (piel > 0.5) {
		float w = dot(NORMAL, LIGHT);
		dif = max(vec3(0.0), (vec3(w) + vec3(0.34, 0.14, 0.09)) / (vec3(1.0) + vec3(0.34, 0.14, 0.09)));
		dif *= mix(vec3(1.0), vec3(1.04, 0.98, 0.95), 1.0 - nl);
	}
	DIFFUSE_LIGHT += dif * ATTENUATION * LIGHT_COLOR / PI;
	if (nl > 0.0) {
		vec3 h = normalize(LIGHT + VIEW);
		float nh = clamp(dot(NORMAL, h), 0.0, 1.0);
		float lh = clamp(dot(LIGHT, h), 0.0, 1.0);
		float a = max(ROUGHNESS * ROUGHNESS, 0.02);
		float a2 = a * a;
		float d = nh * nh * (a2 - 1.0) + 1.0;
		float D = a2 / (PI * d * d);
		float V = 0.5 / max(mix(2.0 * nl * nv, nl + nv, a), 0.001);
		float F = 0.04 + 0.96 * pow(1.0 - lh, 5.0);
		SPECULAR_LIGHT += min(D * V * F * nl, 6.0) * ATTENUATION * LIGHT_COLOR;
	}
}
