// Cuerpo compartido por acuarela.gdshader (nivel) y personaje.gdshader.
#include "res://shaders/cortes.gdshaderinc"
global uniform vec4 mapa_caja;        // rectángulo jugable (xmin, zmin, xmax, zmax)
global uniform float lluvia;
global uniform sampler2D macro : repeat_enable, filter_linear_mipmap;

uniform vec4 color : source_color = vec4(1.0);
uniform bool usar_color_vertice = false;
uniform float es_nivel = 1.0;        // 1: se corta y queda en plano; 0: personajes y objetos
uniform float emision = 0.0;
uniform float sombra_pie = 1.0;      // humedad y salpicaduras al pie de los muros
// 0 liso · 1 revoque a la cal · 2 material con textura · 4 calle de barro · 8 tejas (siguen la pendiente)
uniform int patron = 0;
uniform sampler2D tex_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_relieve : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_ladrillo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float metros = 4.0;          // cuánto mide un azulejo de textura
uniform float relieve = 1.0;
uniform bool doble_cara = false;     // barcos y utilería abierta: se ven las dos caras
uniform vec4 surcos = vec4(12.1, 13.4, 10.8, 15.2);  // surcos de carreta: z1, z2, desde z, hasta z

varying vec3 pos_mundo;
varying vec3 normal_mundo;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_mundo = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float filo = 100.0;
	float lupa = 100.0;
	bool cortado = es_nivel > 0.5 && pos_mundo.x > corte_caja.x && pos_mundo.x < corte_caja.z
			&& pos_mundo.z > corte_caja.y && pos_mundo.z < corte_caja.w;
	bool plano = false;
	if (es_nivel > 0.5) {
		vec3 fv = (VIEW_MATRIX * vec4(pos_mundo, 1.0)).xyz;
		filo = min(ojo_de_buey(corte_a, fv, VIEW_MATRIX, pos_mundo), ojo_de_buey(corte_b, fv, VIEW_MATRIX, pos_mundo));
		lupa = ojo_de_buey(corte_c, fv, VIEW_MATRIX, pos_mundo);
		if (filo < 0.0 || lupa < 0.0 || (cortado && pos_mundo.y > corte_altura)) {
			discard;
		}
		if (vista_subsuelo > 0.5 && pos_mundo.y > -0.5) {
			// de la superficie queda el plano: muros a ras del piso, rayados a tinta
			bool en_mapa = pos_mundo.x > mapa_caja.x && pos_mundo.x < mapa_caja.z && pos_mundo.z > mapa_caja.y && pos_mundo.z < mapa_caja.w;
			if (en_mapa && (pos_mundo.y > 0.22 || (FRONT_FACING && normal_mundo.y > 0.5))) {
				discard;
			}
			plano = en_mapa;
		} else if (!FRONT_FACING && !doble_cara && !cortado) {
			discard;
		}
	} else if (!FRONT_FACING && !doble_cara) {
		discard;
	}
	if (plano) {
		ALBEDO = vec3(0.0);
		EMISSION = FRONT_FACING ? vec3(0.13, 0.11, 0.095) : vec3(0.34, 0.27, 0.19);
		ROUGHNESS = 1.0;
	} else if (!FRONT_FACING && !doble_cara) {
		// sección del muro: adobe y ladrillo cortados, rayado de tinta como un plano de arquitecto
		float raya = smoothstep(0.5, 0.62, fract((FRAGCOORD.x + FRAGCOORD.y) / 7.0));
		ALBEDO = vec3(0.0);
		EMISSION = mix(vec3(0.11, 0.05, 0.04), vec3(0.22, 0.105, 0.07), raya);
		ROUGHNESS = 1.0;
		NORMAL = -NORMAL;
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
		float moja = 0.0;
		float hueco = 1.0;
		if (patron > 0) {
			vec3 n = abs(nw);
			vec2 uv;
			vec3 T;
			vec3 B;
			if (patron == 8 && n.y < 0.97 && n.y > 0.2) {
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
			vec2 nt = (tr.rg * 2.0 - 1.0) * relieve;
			vec3 pig = max(vec3(0.05), vec3(1.0) + (tc.rgb * 2.0 - 1.0) * 1.3);
			moja = tr.b * lluvia * (n.y > 0.4 ? 1.0 : 0.45);
			if (patron == 1 && n.y < 0.5) {
				// ladrillo que asoma donde se cayó la cal: poco, y sobre todo abajo y en las esquinas
				float h = pos_mundo.y;
				float caida = mc.b - 0.10 + 0.26 * smoothstep(1.5, 0.3, h) + (tc.a - 0.55) * 0.12;
				float zona = smoothstep(0.90, 0.915, caida);
				float labio = smoothstep(0.86, 0.90, caida) * (1.0 - zona);
				vec4 lc = texture(tex_ladrillo, uv / 3.0);
				base = mix(base * pig * (1.0 - labio * 0.35), vec3(0.72, 0.50, 0.38) * lc.rgb * 2.0 * 0.85, zona);
				nt = mix(nt, vec2(0.0), zona);
				// humedad que sube del piso, salpicaduras de barro y chorreaduras del pretil
				float hum = smoothstep(1.5, 0.1, h + (mg.g - 0.5) * 1.6) * sombra_pie;
				base *= mix(vec3(1.0), vec3(0.66, 0.66, 0.56), hum * 0.75);
				float barro_ = smoothstep(0.55, 0.0, h + (mc.a - 0.5) * 0.7) * sombra_pie;
				base = mix(base, vec3(0.13, 0.085, 0.05), barro_ * 0.6);
				float chorro = smoothstep(0.56, 0.78, texture(macro, vec2(uv.x * 0.33, uv.y * 0.028)).g) * smoothstep(1.4, 4.0, h);
				base *= mix(vec3(1.0), vec3(0.6, 0.6, 0.56), chorro * 0.7);
				base *= 0.9 + 0.2 * mg.r;
				moja += hum * 0.25 * lluvia;
			} else if (patron == 4) {
				// calle: huellas de carreta, charcos y anillos de garúa
				float dentro = step(surcos.z, pos_mundo.z) * step(pos_mundo.z, surcos.w);
				float mz = pos_mundo.z + (mg.r - 0.5) * 0.7;
				float surco = (exp(-pow((mz - surcos.x) / 0.16, 2.0)) + exp(-pow((mz - surcos.y) / 0.16, 2.0))) * dentro;
				float nivel_agua = smoothstep(0.52, 0.72, mg.g * 0.75 + mc.r * 0.25) * 0.62 + surco * 0.3 * smoothstep(0.35, 0.6, mg.b);
				float charco = smoothstep(0.02, 0.09, nivel_agua - tc.a * 0.62) * step(0.6, n.y);
				float orilla = smoothstep(-0.14, 0.02, nivel_agua - tc.a * 0.62) * (1.0 - charco);
				base *= pig * mix(0.82, 1.12, mg.r) * (1.0 - 0.3 * surco) * (1.0 - 0.38 * orilla);
				base = mix(base, vec3(0.018, 0.021, 0.03), charco * 0.9);
				vec2 celda = floor(pos_mundo.xz / 0.7);
				vec2 c0 = (celda + 0.2 + 0.6 * vec2(hash(celda), hash(celda + 5.3))) * 0.7;
				float t = fract(TIME * 0.9 + hash(celda + 1.7));
				vec2 dc = pos_mundo.xz - c0;
				float rr = length(dc);
				float anillo = smoothstep(0.03, 0.0, abs(rr - t * 0.3)) * (1.0 - t) * charco * lluvia;
				nt = mix(nt, dc / max(rr, 0.001) * anillo * 0.7, charco);
				float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
				brillo = vec3(0.085, 0.115, 0.19) * charco * (0.6 + 0.5 * mc.b + fres) + vec3(0.12, 0.15, 0.22) * anillo;
				moja = mix(moja + orilla * 0.4, 1.0, charco);
			} else {
				base *= pig * mix(0.8, 1.16, mg.r) * mix(0.93, 1.05, mc.g);
			}
			hueco = mix(0.72, 1.0, smoothstep(0.1, 0.5, tc.a));
			vec3 rel = normalize(nw + T * nt.x + B * nt.y);
			NORMAL = normalize((VIEW_MATRIX * vec4(rel, 0.0)).xyz);
		}
		ALBEDO = base;
		AO = hueco;
		ROUGHNESS = 1.0 - clamp(moja, 0.0, 1.0);
		EMISSION = base * emision + brillo;
		if (es_nivel < 0.5) {
			// luz de borde de luna: los personajes se despegan del fondo de noche
			float borde = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
			EMISSION += vec3(0.3, 0.36, 0.52) * borde * 0.22 + base * 0.07;
		} else {
			// filo del corte: canto claro del muro recortado; en la lente del mouse, dorado
			float f = 1.0 - smoothstep(0.0, 0.05 + 0.004 * corte_a.w, filo);
			EMISSION += vec3(0.34, 0.27, 0.2) * f * 0.5;
			float fl = 1.0 - smoothstep(0.0, 0.016 * corte_c.w, lupa);
			EMISSION = mix(EMISSION, vec3(0.95, 0.72, 0.36) * 0.5, fl * 0.75);
		}
	}
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float banda = smoothstep(-0.06, 0.5, nl) * 0.7 + smoothstep(0.45, 0.95, nl) * 0.3;
	DIFFUSE_LIGHT += banda * ATTENUATION * LIGHT_COLOR / PI;
	// brillo mojado: charcos, tejas y ladrillos con la garúa reflejan faroles y luna
	float moja = 1.0 - ROUGHNESS;
	if (moja > 0.01) {
		vec3 h = normalize(LIGHT + VIEW);
		float e = mix(12.0, 110.0, moja);
		float spec = pow(max(dot(NORMAL, h), 0.0), e) * moja * moja * (e + 2.0) / 40.0;
		SPECULAR_LIGHT += spec * ATTENUATION * LIGHT_COLOR * (LIGHT_IS_DIRECTIONAL ? 0.12 : 0.75);
	}
}
