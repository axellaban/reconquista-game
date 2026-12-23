"""Cabeza de cada personaje: malla del cuerpo CC0 con pelo y barba levantados de la propia piel,
y su textura (piel, labios, cejas, barba, canas, iris) pintada texel por texel en 3D."""
import os

import bpy
import numpy as np

AQUI = os.path.join(os.path.dirname(os.path.abspath(__file__)), "fuente")
_tabla = np.random.default_rng(5).random((64, 64, 64))
_masc = {}


def ruido(p, f):
    """Ruido de valor en 3D, 0..1; f puede ser un número o una frecuencia por eje."""
    q = np.asarray(p, float) * np.asarray(f, float) + 1000.0
    i = np.floor(q).astype(int)
    t = q - i
    t = t * t * (3 - 2 * t)
    i &= 63
    j = (i + 1) & 63
    r = 0.0
    for a, wa in ((i[..., 0], 1 - t[..., 0]), (j[..., 0], t[..., 0])):
        for b, wb in ((i[..., 1], 1 - t[..., 1]), (j[..., 1], t[..., 1])):
            for c, wc in ((i[..., 2], 1 - t[..., 2]), (j[..., 2], t[..., 2])):
                r = r + _tabla[a, b, c] * wa * wb * wc
    return r


def fbm(p, f, n=4):
    s, k, t = 0.0, 0.5, 0.0
    for _ in range(n):
        s = s + ruido(p, f) * k
        t += k
        f = np.asarray(f) * 2.03
        k *= 0.5
    return s / t


def paso(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mascara(nombre, uv):
    if nombre not in _masc:
        im = bpy.data.images.load(os.path.join(AQUI, f"mascara_{nombre}.webp"))
        im.colorspace_settings.name = "Non-Color"
        a = np.empty(im.size[0] * im.size[1] * 4, np.float32)
        im.pixels.foreach_get(a)
        _masc[nombre] = a.reshape(im.size[1], im.size[0], 4)[..., 0].copy()
        bpy.data.images.remove(im)
    a = _masc[nombre]
    h, w = a.shape
    x = np.clip((uv[..., 0] * w).astype(int), 0, w - 1)
    y = np.clip((uv[..., 1] * h).astype(int), 0, h - 1)
    return a[y, x]


class Cabeza:
    def __init__(self, c, *, piel, pelo, labios=None, barba=0.0, sombra_barba=0.5, cano=0.0, iris=(0.20, 0.12, 0.06), arrugas=0.0, largo_pelo=0.011,
                 patillas=1.0, recogido=False, cejas=1.0, tapa=9.0, bigote=0.0, hoyuelo=0.0, semilla=0, rojo=1.0):
        self.c, self.op = c, dict(piel=np.array(piel), pelo=np.array(pelo), labios=labios, barba=barba, sombra=sombra_barba, cano=cano, iris=np.array(iris),
                                  arrugas=arrugas, largo=largo_pelo, patillas=patillas, tapa=tapa, bigote=bigote, rojo=rojo, recogido=recogido, cejas=cejas)
        self.semilla = np.array([semilla * 3.7, semilla * 1.3, semilla * 7.1])
        e = [c.v[i] for i in c.ojos.values()]
        self.centros = [(q.min(0) + q.max(0)) / 2 for q in e]
        self.radio = (e[0][:, 0].max() - e[0][:, 0].min()) / 2
        self.ye, self.ze = np.mean([q[1] for q in self.centros]), np.mean([q[2] for q in self.centros])
        self.u = self.radio / 0.0143      # tamaño de esta cabeza respecto de una de medida real
        self.z0 = 1.44

    # ------------------------------------------------------------ zonas (en metros desde el entrecejo)
    def rel(self, p):
        return np.stack([p[..., 0], p[..., 1] - self.ye, p[..., 2] - self.ze], -1) / self.u

    def zona_pelo(self, p):
        r = self.rel(p)
        y, z = r[..., 1], r[..., 2]
        n = (fbm(p + self.semilla, 60, 3) - 0.5) * 0.016
        if self.op["recogido"]:
            # tirante hacia atrás: nace parejo en la frente, tapa la sien y la nuca
            borde = np.interp(y, [-0.02, 0.012, 0.034, 0.050, 0.062, 0.074, 0.082, 0.100, 0.112, 0.150], [0.059, 0.058, 0.046, 0.021, 0.002, -0.006, 0.014, 0.010, -0.050, -0.066])
            self.adentro = np.clip((z - borde) / 0.034, 0, 1)      # cuánto se metió en el pelo: arranca al ras de la frente
            return paso(-0.003, 0.005, z - borde + n * 0.22)
        pat = -0.034 * self.op["patillas"]
        borde = np.interp(y, [-0.02, 0.015, 0.040, 0.054, 0.060, 0.074, 0.080, 0.100, 0.108, 0.150], [0.060, 0.062, 0.056, 0.020, pat, pat, 0.022, 0.022, -0.045, -0.062])
        return paso(-0.004, 0.006, z - borde + n)

    def zona_barba(self, p, labio):
        r = self.rel(p)
        x, y, z = np.abs(r[..., 0]), r[..., 1], r[..., 2]
        n = (fbm(p - self.semilla, 90, 3) - 0.5) * 0.014
        alto = np.interp(y, [-0.030, -0.010, 0.010, 0.040, 0.066, 0.080], [-0.049, -0.058, -0.060, -0.044, -0.012, -0.012])
        b = paso(-0.004, 0.006, alto - z + n) * paso(0.074, 0.060, y + n) * paso(-0.138, -0.118, z + n + 0.25 * np.clip(y - 0.02, 0, 1))
        # alrededor de la boca queda piel, salvo el bigote
        lab = paso(0.15, 0.7, labio)
        boca = np.exp(-((x / 0.026) ** 4)) * np.exp(-(((z + 0.0715) / 0.0070) ** 4)) * paso(0.02, 0.0, y)
        big = paso(0.036, 0.026, x) * paso(-0.0655, -0.0625, z) * paso(-0.047, -0.051, z) * paso(0.012, 0.002, y)
        return np.clip(np.maximum(b * (1 - boca), big) * (1 - lab), 0, 1), big * (1 - lab)

    # ------------------------------------------------------------ malla
    def malla(self, caras=6400):
        c = self.c
        op = self.op
        f, ft = c.caras["body"], c.uvs["body"]
        cen = c.v[f].mean(1)
        uvc = c.vt[ft].mean(1)
        # sin el interior de la boca (es otra isla de la UV) y hasta debajo del cuello de la ropa
        ok = (cen[:, 2] > self.z0) & (np.abs(cen[:, 0]) < 0.135) & ~((uvc[:, 0] > 0.74) & (uvc[:, 1] < 0.14))
        f, ft = f[ok], ft[ok]
        idx, inv = np.unique(f, return_inverse=True)
        m = bpy.data.meshes.new("cab")
        m.from_pydata(c.v[idx].tolist(), [], inv.reshape(f.shape).tolist())
        l = m.uv_layers.new(name="mh")
        l.data.foreach_set("uv", c.vt[ft].astype(np.float32).ravel())
        o = bpy.data.objects.new("cab", m)
        bpy.context.scene.collection.objects.link(o)
        s = o.modifiers.new("s", "SUBSURF")
        s.levels = 1
        me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
        bpy.data.objects.remove(o)
        n = len(me.vertices)
        p = np.empty(n * 3); me.vertices.foreach_get("co", p); p = p.reshape(-1, 3)
        no = np.empty(n * 3); me.vertices.foreach_get("normal", no); no = no.reshape(-1, 3)
        nl = len(me.loops)
        lv = np.empty(nl, int); me.loops.foreach_get("vertex_index", lv)
        lu = np.empty(nl * 2, np.float32); me.uv_layers["mh"].data.foreach_get("uv", lu); lu = lu.reshape(-1, 2)
        vu = np.zeros((n, 2)); vu[lv] = lu
        labio = mascara("lips", vu)
        pelo = self.zona_pelo(p) * (1 - mascara("ears", vu) * 0.9)
        barba, big = self.zona_barba(p, labio)
        mech = paso(0.25, 0.78, fbm(p * [1, 1, 0.45] + self.semilla, 95, 3))
        alto = op["largo"] * pelo ** 0.8 * (0.45 + 1.1 * mech) * paso(op["tapa"], op["tapa"] - 0.012, p[:, 2])
        if op["recogido"]:
            r = self.rel(p)
            # mechones peinados hacia el rodete, con raya al medio
            lin = np.sin(np.arctan2(r[:, 0], r[:, 2] - 0.030) * 34 + 2.2 * fbm(p + self.semilla, 30, 2))
            raya = np.exp(-(r[:, 0] / 0.0035) ** 2) * paso(0.075, 0.045, r[:, 1])
            alto = op["largo"] * pelo * (0.12 + 0.88 * self.adentro ** 0.7) * (0.92 + 0.10 * lin) * (1 - 0.45 * raya)
        alto = np.maximum(alto, op["barba"] * barba ** 0.8 * (0.80 + 0.42 * mech))
        alto = np.maximum(alto, op["bigote"] * big * (0.7 + 0.6 * mech))
        q = p + no * alto[:, None]
        q[:, 2] -= alto * 0.35 * (barba > pelo)          # la barba cae
        me.vertices.foreach_set("co", q.ravel())
        me.update()
        fs = [tuple(x.vertices) for x in me.polygons]
        self.fina = (q, np.array([t for t in fs if len(t) == 4]), vu, pelo, barba, labio)
        o = bpy.data.objects.new("cab", me)
        bpy.context.scene.collection.objects.link(o)
        d = o.modifiers.new("d", "DECIMATE")
        d.ratio = min(1.0, caras / (len(fs) * 2))
        ev = o.evaluated_get(bpy.context.evaluated_depsgraph_get())
        mm = ev.to_mesh()
        vs = np.array([tuple(v.co) for v in mm.vertices])
        cs = [tuple(x.vertices) for x in mm.polygons]
        ev.to_mesh_clear()
        bpy.data.objects.remove(o)
        self.z1 = q[:, 2].max() + 0.004
        return vs, cs, [self.uv_cara(vs[list(t)]) for t in cs]

    def uv(self, p):
        """Desarrollo cilíndrico con más lugar para el frente. Abajo queda una franja para los ojos."""
        t = np.arctan2(p[..., 0], -(p[..., 1] - self.ye - 0.075 * self.u)) / np.pi
        u = 0.5 + 0.5 * t * (1.3 - 0.3 * t * t)
        v = 0.125 + 0.870 * (p[..., 2] - self.z0 + 0.02) / (self.z1 - self.z0 + 0.02)
        return np.stack([u, v], -1)

    def uv_cara(self, ps):
        q = self.uv(ps)
        if q[:, 0].max() - q[:, 0].min() > 0.5:      # cruza la nuca
            q[:, 0] = np.where(q[:, 0] < 0.5, q[:, 0] + 1, q[:, 0])
        return q

    # ------------------------------------------------------------ textura
    def textura(self, nombre, N=1024):
        p, fs, vu, pelo, barba, labio = self.fina
        op = self.op
        at = np.concatenate([p, vu, pelo[:, None], barba[:, None]], 1)
        T = np.zeros((N, N, at.shape[1])); R = np.full((N, N), -1.0)
        tri = np.concatenate([fs[:, [0, 1, 2]], fs[:, [0, 2, 3]]])
        eje = np.array([0, self.ye + 0.075 * self.u])
        rad = np.linalg.norm(p[:, :2] - eje, axis=1)
        for t in tri:
            q = self.uv_cara(p[t]) * N
            lo, hi = np.floor(q.min(0)).astype(int) - 1, np.ceil(q.max(0)).astype(int) + 1
            X, Y = np.meshgrid(np.arange(lo[0], hi[0]) + 0.5, np.arange(lo[1], hi[1]) + 0.5)
            d = (q[1, 0] - q[0, 0]) * (q[2, 1] - q[0, 1]) - (q[2, 0] - q[0, 0]) * (q[1, 1] - q[0, 1])
            if abs(d) < 1e-6:
                continue
            b = ((X - q[0, 0]) * (q[2, 1] - q[0, 1]) - (q[2, 0] - q[0, 0]) * (Y - q[0, 1])) / d
            c = ((q[1, 0] - q[0, 0]) * (Y - q[0, 1]) - (X - q[0, 0]) * (q[1, 1] - q[0, 1])) / d
            a = 1 - b - c
            ok = (a > -0.15) & (b > -0.15) & (c > -0.15)
            if not ok.any():
                continue
            xs, ys = (X[ok] - 0.5).astype(int) % N, np.clip((Y[ok] - 0.5).astype(int), 0, N - 1)
            w = np.stack([a[ok], b[ok], c[ok]], 1)
            r = w @ rad[t]
            m = r > R[ys, xs]
            R[ys[m], xs[m]] = r[m]
            T[ys[m], xs[m]] = w[m] @ at[t]
        lleno = R > 0
        P, UV, H, B = T[..., :3], T[..., 3:5], T[..., 5], T[..., 6]
        r = self.rel(P)
        x, y, z = np.abs(r[..., 0]), r[..., 1], r[..., 2]
        s = P + self.semilla
        # piel: tono general, zonas con más sangre, poros y manchas de sol
        base = op["piel"]
        col = np.ones((N, N, 3)) * base
        man = fbm(s, 38, 4)
        col *= (0.86 + 0.28 * man)[..., None]
        sangre = np.exp(-((x - 0.040) / 0.020) ** 2 - ((z + 0.034) / 0.020) ** 2) * 0.26 + np.exp(-(x / 0.014) ** 2 - ((z + 0.040) / 0.014) ** 2) * paso(-0.01, -0.03, y) * 0.42
        sangre += mascara("ears", UV) * 0.6 + np.exp(-(x / 0.03) ** 2 - ((z + 0.105) / 0.016) ** 2) * 0.25
        sangre *= (0.5 + man) * op["rojo"]
        col *= 1 + sangre[..., None] * (np.array([1.10, 0.74, 0.70]) - 1)
        amar = paso(0.03, 0.055, z) * (1 - H)
        col *= 1 + amar[..., None] * (np.array([1.03, 1.01, 0.93]) - 1)
        # ojeras, párpados y pliegues
        ex = np.abs(self.centros[0][0]) / self.u
        ojo = np.exp(-((x - ex) / 0.021) ** 2 - ((z + 0.002) / 0.015) ** 2)
        col *= 1 - ojo[..., None] * np.array([0.26, 0.34, 0.34])
        parp = mascara("eyelids", UV)
        col *= 1 - parp[..., None] * np.array([0.12, 0.22, 0.20])
        # surco de la nariz a la boca, debajo del labio y arrugas de la frente
        sn = np.exp(-((x - (0.0205 + (-0.045 - z) * 0.42)) / 0.0028) ** 2) * paso(-0.076, -0.060, z) * paso(-0.036, -0.046, z)
        sb = np.exp(-(x / 0.018) ** 2 - ((z + 0.0865) / 0.0035) ** 2)
        fr = (0.5 + 0.5 * np.cos((z + 0.004 * np.sin(x * 90)) * 2 * np.pi / 0.0105)) ** 5 * paso(0.028, 0.036, z) * paso(0.062, 0.054, z) * paso(0.05, 0.03, x)
        pg = (0.5 + 0.5 * np.cos((z + (x - 0.052) * 0.15) * 2 * np.pi / 0.0065)) ** 4 * np.exp(-((x - 0.056) / 0.008) ** 2 - ((z + 0.002) / 0.012) ** 2)
        surco = np.clip(sn * (0.30 + 0.4 * op["arrugas"]) + sb * 0.25 + (fr * 0.55 + pg * 0.6) * op["arrugas"], 0, 1)
        col *= 1 - surco[..., None] * np.array([0.34, 0.42, 0.42])
        # labios
        lab = mascara("lips", UV)
        cl = np.array(op["labios"]) if op["labios"] is not None else base * np.array([0.86, 0.60, 0.58])
        lin = 0.85 + 0.3 * ruido(s, [900, 200, 60])
        col = col * (1 - 0.8 * lab[..., None]) + cl * lin[..., None] * 0.8 * lab[..., None]
        boca = np.exp(-((z + 0.0715) / 0.0011) ** 2) * paso(0.029, 0.024, x) * paso(0.0, -0.01, y)
        col *= 1 - 0.0 * boca[..., None]
        poro = ruido(s, 1500) * 0.6 + ruido(s, 800) * 0.4
        col *= (0.94 + 0.12 * poro)[..., None]
        alt = poro * 0.25 - surco * 1.2
        # barba de días: sombra azulada y pelitos
        pelito = paso(0.62, 0.78, ruido(s, [1500, 1500, 620]))
        ts = B * op["sombra"]
        col = col * (1 - ts[..., None] * 0.42) + op["pelo"] * 0.9 * (ts * 0.42)[..., None] + (ts * 0.03)[..., None]
        col = col * (1 - (ts * pelito * 0.65)[..., None]) + op["pelo"] * (ts * pelito * 0.65)[..., None]
        # pelo, barba crecida y cejas: hebras
        heb = ruido(s + np.stack([z * 0.25, z * 0.1, z * 0], -1), [1300, 1300, 90]) * 0.55 + ruido(s, [520, 520, 40]) * 0.45
        can = op["cano"] * paso(0.30, 0.62, ruido(s + 9, [700, 700, 50]) * 0.5 + 0.5 * fbm(s, 40, 2))
        ch = op["pelo"] * (0.45 + 1.15 * heb)[..., None]
        ch = ch * (1 - can[..., None]) + np.array([0.62, 0.60, 0.57]) * (0.55 + 0.75 * heb)[..., None] * can[..., None]
        cx = (x - 0.012) / 0.040
        arco = 0.0115 + 0.0085 * np.sin(np.clip(cx, 0, 1) * 2.2) - 0.010 * np.clip(cx - 0.55, 0, 1)
        gr = 0.0052 * op["cejas"] * paso(-0.12, 0.10, cx) * (1 - 0.65 * np.clip(cx, 0, 1))
        dce = np.abs(z - arco) - gr
        rayce = ruido(np.stack([x * 0.55 + z * 0.84, z * 0, x * 0.1], -1) + self.semilla, [1500, 1, 160])
        ceja = paso(0.0022, -0.0022, dce + (rayce - 0.5) * 0.006) * paso(1.06, 0.90, cx) * paso(-0.10, 0.02, cx) * paso(0.05, 0.02, y)
        grande = B * min(1.0, op["barba"] / 0.004)
        big = np.zeros_like(B)
        if op["bigote"]:
            big = self.zona_barba(P, lab)[1]
        cub = np.maximum.reduce([H * paso(0.10, 0.45, H + (heb - 0.5) * 0.7), grande * paso(0.10, 0.5, grande + (heb - 0.5) * 0.8), big, ceja * 0.80])
        col = col * (1 - cub[..., None]) + ch * cub[..., None]
        alt = alt * (1 - cub) + heb * 1.0 * cub
        rug = 0.60 - 0.12 * np.exp(-(x / 0.02) ** 2) * (z > -0.05) - 0.10 * lab + 0.10 * man
        rug = rug * (1 - cub) + 0.80 * cub
        # ojos: esclerótica con venitas, iris y pupila, en la franja de abajo
        M = int(N * 0.12)
        yy, xx = np.mgrid[0:M, 0:M]
        a, b = (xx + 0.5) / M * 2 - 1, (yy + 0.5) / M * 2 - 1
        rr, an = np.hypot(a, b), np.arctan2(b, a)
        fib = ruido(np.stack([np.cos(an) * 6, np.sin(an) * 6, rr * 1.5], -1), 2.2)
        e = np.ones((M, M, 3)) * np.array([0.70, 0.66, 0.60]) * (1 - 0.35 * paso(0.55, 1.0, rr))[..., None]
        ri = 0.44
        i = op["iris"] * (0.55 + 1.3 * fib)[..., None] * (1 - 0.75 * paso(ri * 0.80, ri, rr))[..., None]
        k = paso(ri + 0.02, ri - 0.02, rr)[..., None]
        e = e * (1 - k) + i * k
        k = paso(0.20, 0.16, rr)[..., None]
        e = e * (1 - k) + 0.012 * k
        e *= (1 - 0.55 * paso(0.10, 0.55, b))[..., None]              # sombra del párpado de arriba
        k = paso(0.075, 0.045, np.hypot(a + 0.15, b - 0.17))[..., None]       # el brillo que da vida
        e = e * (1 - k) + 0.95 * k
        # dilatar hacia lo vacío
        for _ in range(6):
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                l2 = np.roll(lleno, (dy, dx), (0, 1))
                m = l2 & ~lleno
                col[m] = np.roll(col, (dy, dx), (0, 1))[m]
                alt[m] = np.roll(alt, (dy, dx), (0, 1))[m]
                lleno = lleno | m
        col[~lleno] = base
        alt[~lleno] = 0
        gx = (np.roll(alt, -1, 1) - np.roll(alt, 1, 1)) * 0.55
        gy = (np.roll(alt, -1, 0) - np.roll(alt, 1, 0)) * 0.55
        nz = 1 / np.sqrt(1 + gx * gx + gy * gy)
        nor = np.stack([-gx * nz, -gy * nz, nz], -1) * 0.5 + 0.5
        col[:M + 4, :M + 4] = np.pad(e, ((0, 4), (0, 4), (0, 0)), "edge"); nor[:M + 4, :M + 4] = (0.5, 0.5, 1.0)
        rug[:M + 4, :M + 4] = 0.12
        orm = np.stack([np.ones_like(rug), np.clip(rug, 0.1, 1), np.zeros_like(rug)], -1)
        res = []
        for q, a, dato, tam in (("color", col, False, N), ("normal", nor, True, N), ("orm", orm, True, N // 4)):
            im = bpy.data.images.new(f"{nombre}_{q}", N, N)
            if dato:
                im.colorspace_settings.name = "Non-Color"
            im.pixels.foreach_set(np.concatenate([np.clip(a, 0, 1), np.ones((N, N, 1))], -1).astype(np.float32).ravel())
            if tam != N:
                im.scale(tam, tam)
            im.pack()
            res.append(im)
        return res

    def material(self, nombre):
        col, nor, orm = self.textura(nombre)
        m = bpy.data.materials.new("cara")
        m.use_nodes = True
        t = m.node_tree
        b = t.nodes["Principled BSDF"]
        n = [t.nodes.new("ShaderNodeTexImage") for _ in range(3)]
        for q, im in zip(n, (col, nor, orm)):
            q.image = im
        t.links.new(n[0].outputs["Color"], b.inputs["Base Color"])
        nm = t.nodes.new("ShaderNodeNormalMap")
        t.links.new(n[1].outputs["Color"], nm.inputs["Color"])
        t.links.new(nm.outputs["Normal"], b.inputs["Normal"])
        s = t.nodes.new("ShaderNodeSeparateColor")
        t.links.new(n[2].outputs["Color"], s.inputs["Color"])
        t.links.new(s.outputs["Green"], b.inputs["Roughness"])
        return m

    def globos(self, seg=12, an=7):
        """Los ojos: casquetes que miran al frente, con la UV en la franja de abajo de la textura."""
        vs, cs, uvs = [], [], []
        for c in self.centros:
            base = len(vs)
            loc = []
            for i in range(an):
                f = i / (an - 1) * 1.35
                for j in range(seg):
                    a = j / seg * 2 * np.pi
                    d = np.array([np.sin(f) * np.cos(a), -np.cos(f), np.sin(f) * np.sin(a)])
                    vs.append(c + d * self.radio * 0.985)
                    loc.append((0.06 + d[0] * 0.057, 0.06 + d[2] * 0.057))
            for i in range(an - 1):
                for j in range(seg):
                    q = [i * seg + j, i * seg + (j + 1) % seg, (i + 1) * seg + (j + 1) % seg, (i + 1) * seg + j]
                    if i == 0:
                        q = [q[0], q[2], q[3]]
                    cs.append(tuple(base + k for k in q))
                    uvs.append(np.array([loc[k] for k in q]))
        return np.array(vs), cs, uvs
