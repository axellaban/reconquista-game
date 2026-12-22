#!/usr/bin/env python3
"""Íconos y cursores de la interfaz: glifos planos de un solo color sobre una grilla de 48.
   python3 assets/ui/fuente/iconos.py assets/ui"""
import os, sys
W = "#ffffff"
def L(d, w=3.2): return f'<path d="{d}" fill="none" stroke="{W}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>'
def F(d, o=1): return f'<path d="{d}" fill="{W}"' + (f' fill-opacity="{o}"' if o < 1 else '') + '/>'
def C(x, y, r, o=1): return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{W}"' + (f' fill-opacity="{o}"' if o < 1 else '') + '/>'
def A(x, y, r, w=3.2): return f'<circle cx="{x}" cy="{y}" r="{r}" fill="none" stroke="{W}" stroke-width="{w}"/>'
BARRIL = F("M14 9 H34 Q40 24 34 41 H14 Q8 24 14 9 Z", .28) + L("M14 9 H34 Q40 24 34 41 H14 Q8 24 14 9 Z", 3) + L("M11.5 17 H36.5 M11.5 33 H36.5", 2.6)
I = {
 "postura": C(22, 9, 4.6) + L("M22 16 L19 27 L28 32 L25 42 M19 27 L12 34 L7 34 M21 19 L31 24") + L("M39 12 V30 M34.5 25.5 L39 30 L43.5 25.5", 2.8),
 "cavar": L("M39 8 L24 23 M34 4.5 L43.5 14") + F("M20.5 19.5 L28.5 27.5 L23 38 Q15 42.5 6 42 Q5.500 33 10 25 Z"),
 "plantar": BARRIL + L("M24 9 Q24 3.500 31 4") + C(35, 4.5, 2.6),
 "mecha": L("M8 40 Q20 42 20 32 Q20 22 30 24 Q38 25 36 16") + F("M36 16 Q29 11 35 3 Q36 8 40 9 Q43 14 36 16 Z"),
 "golpear": F("M12 20 Q12 14 17 14 H31 Q37 14 37 20 V28 Q37 38 27 38 H20 Q12 38 12 30 Z") + '<path d="M19 14 V22 M25 14 V22 M31 14 V22 M12 25 H26 Q29 25 29 28" fill="none" stroke="#000" stroke-opacity=".55" stroke-width="2.2" stroke-linecap="round"/>' + L("M8 8 L11 11 M24 4 V8 M40 8 L37 11", 2.8),
 "cargar": C(18, 9, 4.6) + L("M18 17 V30 L13 42 M18 30 L25 42") + F("M12 15 Q24 11 36 17 Q43 21 42 29 Q36 23 26 22 Q17 21 12 20 Z") + C(41, 32.5, 3.4),
 "soltar": C(34, 34, 4.2) + L("M7 36 H27") + L("M22 7 V25 M15.500 18.500 L22 25 L28.500 18.500"),
 "acechar": F("M27 5 H42 V43 H27 Z", .3) + L("M27 5 V43", 3) + L("M27 15 H42 M27 26 H42 M34 5 V15 M37 15 V26 M33 26 V43", 2) + C(15, 12, 4.8) + L("M15 20 V31 L11 42 M15 31 L19 42 M15 23 L22 26"),
 "esconder": F("M11 22 H37 Q40 32 36 42 H12 Q8 32 11 22 Z", .28) + L("M11 22 H37 Q40 32 36 42 H12 Q8 32 11 22 Z", 3) + F("M12 21 Q12 7 24 7 Q36 7 36 21 Z") + '<path d="M18.500 15.500 H20.500 M27.500 15.500 H29.500" stroke="#000" stroke-width="3" stroke-linecap="round"/>',
 "silbar": C(15, 19, 9.500, 1) + L("M22 14 L32 11", 0.1) + L("M30 19 Q34 24 30 29 M35.500 15 Q42 24 35.500 33 M24 30 Q21 35 14 35", 3),
 "piedra": F("M8 34 L12 24 L22 21 L30 27 L28 37 L15 40 Z") + L("M22 13 Q31 5 40 12", 2.8) + L("M40 4.500 V12 H32.500", 2.8),
 "agua": F("M24 4 Q38 21 38 30 A14 14 0 0 1 10 30 Q10 21 24 4 Z") + '<path d="M17 30 Q17.500 37 24 38" fill="none" stroke="#000" stroke-opacity=".5" stroke-width="2.800" stroke-linecap="round"/>',
 "atar": A(24, 24, 13, 5.5) + '<path d="M13 17 L18 21 M21 9 L22.500 16 M32 11 L29 17 M38 22 L32 23 M36 32 L30 28.500 M25 39 L24.500 32 M14 34 L18 29" stroke="#000" stroke-opacity=".5" stroke-width="2"/>' + L("M33 34 L42 43", 4.5),
 "apagar": L("M17 40 H31 M15 14 H33 L30 32 H18 Z M24 14 V7 M20 7 H28", 3) + F("M24 18 Q29 24 24 29 Q19 24 24 18 Z", .5) + L("M7 7 L41 41", 3.4),
 "carro": A(17, 32, 9) + C(17, 32, 2.4) + L("M5 20 H30 L43 11", 3.6) + F("M10 8 H26 Q29 13 26 18 H10 Q7 13 10 8 Z"),
 "canon": F("M5 20 L38 11 Q42 14 40.500 19 L12 32 Q4 29 5 20 Z") + A(18, 34, 8) + C(18, 34, 2.2),
 "revisar": F("M9 18 H39 V38 Q39 41 36 41 H12 Q9 41 9 38 Z", .28) + L("M9 18 H39 V38 Q39 41 36 41 H12 Q9 41 9 38 Z", 3) + L("M17 18 V13 Q17 7 24 7 Q31 7 31 13 V18", 3) + F("M9 18 H39 V24 Q31 30 24 30 Q17 30 9 24 Z"),
 "ginebra": F("M20 4 H28 V14 Q35 18 35 25 V40 Q35 43 32 43 H16 Q13 43 13 40 V25 Q13 18 20 14 Z", .28) + L("M20 4 H28 V14 Q35 18 35 25 V40 Q35 43 32 43 H16 Q13 43 13 40 V25 Q13 18 20 14 Z", 3) + F("M14 27 H34 V40 Q34 42 32 42 H16 Q14 42 14 40 Z"),
 "tabaco": F("M4 26 H22 V34 Q22 41 14 41 Q5 41 4 34 Z") + L("M21 37 L43 26", 3.8) + L("M10 20 Q15 16 11 11 Q8 7 12 4 M19 19 Q23 15 20 11", 2.6),
 "orden": F("M11 5 H31 L38 12 V43 H11 Z", .28) + L("M11 5 H31 L38 12 V43 H11 Z M31 5 V12 H38", 3) + L("M17 20 H31 M17 27 H31 M17 34 H25", 2.6),
 "ojo": L("M4 24 Q24 4 44 24 Q24 44 4 24 Z", 3) + C(24, 24, 7),
 "oido": L("M14 21 Q12 6 25 6 Q37 7 36 19 Q35 26 30 29 Q28 31 27 36 Q26 42 20 41 Q16 40 16 36 M20 20 Q20 13 25.500 13 Q31 14 29 21 Q27 24 23.500 25", 3),
 "campana": F("M24 6 Q35 7 35 21 Q35 30 40 35 H8 Q13 30 13 21 Q13 7 24 6 Z") + C(24, 40.500, 4) + L("M24 3 V7"),
 "luz": C(24, 24, 8.500) + L("M24 5 V9 M24 39 V43 M5 24 H9 M39 24 H43 M10.500 10.500 L13.500 13.500 M34.500 34.500 L37.500 37.500 M37.500 10.500 L34.500 13.500 M13.500 34.500 L10.500 37.500"),
 "sombra": F("M31 6 A19 19 0 1 0 42 31 A16 16 0 0 1 31 6 Z"),
 "mapa": F("M6 11 L18 6 V37 L6 42 Z M30 11 L42 6 V37 L30 42 Z", .4) + L("M6 11 L18 6 L30 11 L42 6 V37 L30 42 L18 37 L6 42 Z M18 6 V37 M30 11 V42", 2.800),
 "pausa": F("M12 8 H20 V40 H12 Z M28 8 H36 V40 H28 Z"),
 "ayuda": L("M15 17 Q15 8 24 8 Q33 8 33 16 Q33 22 27 24 Q24 25.500 24 30", 4) + C(24, 39, 2.9),
 "musica": L("M17 37 V10 L38 6 V32", 3.2) + C(12.500, 37, 5) + C(33.500, 32, 5),
 "casilla": A(24, 24, 15, 3),
 "casilla_ok": C(24, 24, 17) + '<path d="M15.500 24.500 L22 31 L33 18.500" fill="none" stroke="#0b0f14" stroke-width="4.200" stroke-linecap="round" stroke-linejoin="round"/>',
 "azotea": F("M5 40 V22 H11 V28 H18 V22 H30 V28 H37 V22 H43 V40 Z") + L("M24 16 V5 M19 10 L24 5 L29 10", 3),
 "superficie": F("M24 5 L43 20 V42 H30 V29 H18 V42 H5 V20 Z"),
 "subsuelo": L("M5 9 H43", 3.6) + F("M8 14 H40 V42 H30 V32 Q30 25 24 25 Q18 25 18 32 V42 H8 Z"),
 "subir": L("M14 6 V42 M34 6 V42 M14 14 H34 M14 24 H34 M14 34 H34", 3.4),
 "no": A(24, 24, 16, 4) + L("M13 13 L35 35", 4),
 "corazon": F("M24 41 L8 25 Q3 16 10 10 Q18 5 24 14 Q30 5 38 10 Q45 16 40 25 Z"),
}
SVG = '<svg xmlns="http://www.w3.org/2000/svg" width="{0}" height="{0}" viewBox="0 0 {1} {1}">{2}</svg>'
sal = sys.argv[1]
for k, g in I.items():
    open(os.path.join(sal, "iconos", k + ".svg"), "w").write(SVG.format(128, 48, g))
FLECHA = '<path d="M4 3 V27.500 L10 22 L14 31.500 L18.500 29.600 L14.500 20.300 H22.500 Z" fill="#ffffff" stroke="#0b0f14" stroke-width="2.200" stroke-linejoin="round"/>'
COL = {"golpear": "#f0593e", "canon": "#f0593e", "mecha": "#f0593e", "no": "#59616b"}
for k in "apagar atar canon cargar carro cavar esconder ginebra golpear mecha no piedra revisar soltar subir tabaco normal".split():
    g = FLECHA
    if k != "normal":
        g += f'<circle cx="37" cy="36" r="14.500" fill="{COL.get(k, "#f2b04a")}" stroke="#0b0f14" stroke-width="2.200"/>'
        g += f'<g transform="translate(27.400 26.400) scale(.4)">{I[k]}</g>'.replace('"#ffffff"', '"#0b0f14"' if k not in COL else '"#ffffff"')
    open(os.path.join(sal, "cursores", k + ".svg"), "w").write(SVG.format(54, 54, g))
