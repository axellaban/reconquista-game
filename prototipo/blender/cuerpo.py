"""Cuerpo humano de los personajes: parte de la malla CC0 de MakeHuman, le da la complexión y la cara
que se piden, y lo calza en el esqueleto de las animaciones (en T, mirando a -Y, en metros)."""
import json
import os

import numpy as np

DATOS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "fuente", "humano_cc0.npz")
DEDOS = {1: "thumb", 2: "f_index", 3: "f_middle", 4: "f_ring", 5: "f_pinky"}


def destino(h):
    """Hueso de MakeHuman -> hueso de la librería de animaciones."""
    l = h[-2:] if h[-2:] in (".L", ".R") else ""
    n = h[:-2] if l else h
    if n.startswith("upperarm"):
        return "DEF-upper_arm" + l
    if n.startswith("lowerarm"):
        return "DEF-forearm" + l
    if n.startswith("finger"):
        return f"DEF-{DEDOS[int(n[6])]}.0{n[8]}{l}"
    if n.startswith(("wrist", "metacarpal")):
        return "DEF-hand" + l
    if n.startswith(("clavicle", "shoulder")):
        return "DEF-shoulder" + l
    if n.startswith("upperleg"):
        return "DEF-thigh" + l
    if n.startswith("lowerleg"):
        return "DEF-shin" + l
    if n.startswith("foot"):
        return "DEF-foot" + l
    if n.startswith("toe"):
        return "DEF-toe" + l
    if n.startswith("neck"):
        return "DEF-neck"
    if n.startswith("breast"):
        return "DEF-spine.003"
    return {"root": "DEF-hips", "pelvis": "DEF-hips", "spine05": "DEF-hips", "spine04": "DEF-spine.001", "spine03": "DEF-spine.002",
            "spine02": "DEF-spine.003", "spine01": "DEF-spine.003"}.get(n, "DEF-head")


def girar(a, b):
    """Rotación mínima que lleva la dirección a sobre la b."""
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    v, c = np.cross(a, b), a @ b
    k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + k + k @ k / (1 + c)


class Cuerpo:
    def __init__(self, huesos, formas, cabeza=1.0, manos=1.0, grosor=1.0):
        """huesos: {nombre: (cabeza, cola)} del esqueleto destino; formas: {nombre: cuánto}."""
        d = np.load(DATOS)
        self.d = d
        v = d["v"].astype(float)
        for n, k in formas.items():
            for q in ([n] if "ti_" + n in d else ["l-" + n, "r-" + n]):
                if len(d["ti_" + q]):
                    v[d["ti_" + q]] += d["td_" + q] / 1000.0 * k
        v = np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1) * 0.1
        grupos = list(d["grupos"])
        self.caras = {g: d["f"][d["g"] == i] for i, g in enumerate(grupos)}
        self.uvs = {g: d["ft"][d["g"] == i] for i, g in enumerate(grupos)}
        self.vt = d["vt"]
        rig = json.loads(str(d["rig"]))

        def junta(h, cual=0):
            e = rig[h][cual]
            if e["strategy"] == "CUBE":
                return v[np.unique(self.caras[e["cube_name"]])].mean(0)
            if e["strategy"] == "VERTEX":
                return v[e["vertex_index"]]
            return v[e["vertex_indices"]].mean(0)
        self.junta = junta
        # pesos por hueso de destino
        nombres = sorted({destino(str(h)) for h in d["huesos"]})
        ix = np.array([nombres.index(destino(str(h))) for h in d["huesos"]])
        W = np.zeros((len(v), len(nombres)))
        np.add.at(W, (d["wi"], ix[d["wh"]]), d["wx"])
        # los ojos, pestañas y dientes van con la cabeza
        W[W.sum(1) < 1e-6, nombres.index("DEF-head")] = 1.0
        W /= W.sum(1, keepdims=True)
        self.nombres, self.W = nombres, W

        cad0 = (junta("upperleg01.L") + junta("upperleg01.R")) / 2
        cad1 = np.array([0, 0.0, huesos["DEF-thigh.L"][0][2]])
        piso = v[:13380, 2].min()
        k = cad1[2] / (cad0[2] - piso)
        self.k = k
        cue0, cue1 = junta("neck01"), np.array(huesos["DEF-neck"][0])
        cab0, cab1 = junta("head"), np.array(huesos["DEF-head"][0]) + [0, 0.004, 0.052]      # la nuca del esqueleto está baja

        M = {}

        def hueso(n, a0, b0, uniforme=None, base=None, g=grosor):
            """Lleva el segmento a0-b0 al hueso n: estira a lo largo y escala a lo ancho."""
            a1, b1 = np.array(huesos[n][0]), np.array(huesos[n][1])
            if uniforme is not None:
                R = base if base is not None else np.eye(3)
                A = R * uniforme
            else:
                e = (b0 - a0) / np.linalg.norm(b0 - a0)
                s = np.linalg.norm(b1 - a1) / np.linalg.norm(b0 - a0)
                E = np.eye(3) * k * g + np.outer(e, e) * (s - k * g)
                R = girar(b0 - a0, b1 - a1)
                A = R @ E
            M[n] = (A, a1 - A @ a0)
            return R
        for l in (".L", ".R"):
            hueso("DEF-upper_arm" + l, junta("upperarm01" + l), junta("lowerarm01" + l))
            hueso("DEF-forearm" + l, junta("lowerarm01" + l), junta("wrist" + l))
            huesos_mano = dict(huesos)
            huesos_mano["DEF-hand" + l] = (huesos["DEF-hand" + l][0], huesos["DEF-f_middle.01" + l][0])
            viejo, huesos = huesos, huesos_mano
            hueso("DEF-hand" + l, junta("wrist" + l), junta("finger3-1" + l), g=manos)
            huesos = viejo
            for j, q in DEDOS.items():
                for s in (1, 2, 3):
                    hueso(f"DEF-{q}.0{s}{l}", junta(f"finger{j}-{s}{l}"), junta(f"finger{j}-{s}{l}", 1), g=manos)
            hueso("DEF-thigh" + l, junta("upperleg01" + l), junta("lowerleg01" + l))
            hueso("DEF-shin" + l, junta("lowerleg01" + l), junta("foot" + l))
            # el pie: apoyado en el piso, sin estirarlo hasta la punta del hueso
            a0, b0 = junta("foot" + l), junta("toe2-1" + l)
            y0 = np.array([b0[0] - a0[0], b0[1] - a0[1], 0]); y1 = np.array([0.10 * (1 if l == ".L" else -1), -1, 0])
            R = girar(y0, y1)
            a1 = np.array(huesos["DEF-foot" + l][0])
            A = R @ np.diag([k * 1.02, k * 1.06, a1[2] / (a0[2] - piso)])
            M["DEF-foot" + l] = M["DEF-toe" + l] = (A, a1 - A @ a0)

        # el tronco se acomoda por alturas, siguiendo la curva de la columna
        zs = np.array([cad0[2], cue0[2], cab0[2]])
        zd = np.array([cad1[2], cue1[2], cab1[2]])
        ys = np.array([cad0[1], cue0[1], cab0[1]])
        yd = np.array([cad1[1] + 0.012, cue1[1], cab1[1]])

        def tronco(p):
            z = np.interp(p[:, 2], zs, zd)
            z = np.where(p[:, 2] < zs[0], zd[0] + (p[:, 2] - zs[0]) * k, z)
            dy = np.interp(p[:, 2], zs, yd - ys * k)
            return np.stack([p[:, 0] * k * grosor, p[:, 1] * k * grosor + dy, z], 1)
        kc = k * cabeza
        out = np.zeros_like(v)
        t = tronco(v)
        for i, n in enumerate(nombres):
            w = W[:, i:i + 1]
            if n == "DEF-head":
                q = (v - cab0) * kc + cab1
            elif n == "DEF-neck":
                # el cuello pasa del tronco a la cabeza sin escalón
                f = np.clip((v[:, 2:3] - cue0[2]) / (cab0[2] - cue0[2]), 0, 1)
                q = t * (1 - f) + ((v - cab0) * kc + cab1) * f
            elif n in M:
                A, b = M[n]
                q = v @ A.T + b
            else:
                q = t
            out += w * q
        self.v = out
        self.ojos = {}
        for g in ("helper-l-eye", "helper-r-eye"):
            self.ojos[g] = np.unique(self.caras[g])

    def pesos(self, idx):
        w = self.W[idx]
        return {n: w[:, i] for i, n in enumerate(self.nombres) if w[:, i].max() > 0.01}

    def region(self, prueba, grupo="body"):
        """Caras del grupo cuyo centro cumple la prueba; devuelve vértices, caras reindexadas e índices."""
        f = self.caras[grupo]
        f = f[prueba(self.v[f].mean(1))]
        idx, inv = np.unique(f, return_inverse=True)
        return idx, inv.reshape(f.shape)
