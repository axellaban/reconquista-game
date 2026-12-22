"""Deja el export web de Godot listo para publicarse como artifact.

El artifact acepta archivos de hasta 32 MB, de tipos conocidos, y godot.wasm
pesa ~40 MB; el .pck no es un tipo que sirva. Los dos viajan comprimidos con
gzip y en base64 (index.wasm.gz.b64.txt ~13 MB, juego-<huella>.gz.b64.txt) y el
navegador junta las partes (si hay más de una) y los rearma con DecompressionStream antes de dárselos a Godot.

Uso:  python3 web/preparar_web.py ../web
"""
import base64
import gzip
import hashlib
import pathlib
import sys

PARCHE = """<script>
// El servidor de artifacts no sirve .pck ni binarios de más de 32 MB: index.wasm e
// index.pck viajan comprimidos con gzip y en base64 dentro de .txt. Acá se rearman.
(() => {
	const original = window.fetch.bind(window);
	const empaquetados = { 'index.wasm': 'application/wasm', 'index.pck': 'application/octet-stream' };
	window.fetch = async (recurso, opciones) => {
		const url = typeof recurso === 'string' ? recurso : recurso.url;
		const nombre = url.split('?')[0].split('/').pop();
		if (!(nombre in empaquetados)) {
			return original(recurso, opciones);
		}
		const partes = nombre === 'index.pck' ? PARTES_PCK : 1;
		const textos = await Promise.all([...Array(partes).keys()].map(async (i) => {
			const r = await original(url.replace(nombre, (nombre === 'index.pck' ? 'NOMBRE_PCK' : nombre) + (i ? '.' + (i + 1) : '') + '.gz.b64.txt'), opciones);
			if (!r.ok) {
				throw new Error('No se pudo bajar ' + nombre + ': ' + r.status);
			}
			return (await r.text()).trim();
		}));
		const binario = textos.map(atob).join('');
		const bytes = new Uint8Array(binario.length);
		for (let i = 0; i < binario.length; i++) {
			bytes[i] = binario.charCodeAt(i);
		}
		const cuerpo = new Blob([bytes]).stream().pipeThrough(new DecompressionStream('gzip'));
		return new Response(cuerpo, { status: 200, headers: { 'content-type': empaquetados[nombre] } });
	};
})();
</script>
"""

GESTOS = """<script>
// Trackpad como en un mapa. El navegador avisa todo como "wheel": acá se separa el gesto de los dedos de la rueda
// de un mouse (que sigue su camino de siempre) y se le pasa al juego. En Safari el pellizco y el giro llegan aparte.
(() => {
	let ctrl = false, ultimo = -1e9, era = false, escala = 1, grados = 0, torcio = false;
	const tecla = (e) => { if (e.key === 'Control') { ctrl = e.type === 'keydown'; } };
	addEventListener('keydown', tecla, true);
	addEventListener('keyup', tecla, true);
	addEventListener('blur', () => { ctrl = false; });
	addEventListener('mousemove', (e) => { ctrl = e.ctrlKey; }, true);
	const teclas = (e) => (ctrl ? 1 : 0) | (e.altKey ? 2 : 0) | (e.shiftKey ? 4 : 0);
	const dedos = (e) => {
		if (e.deltaMode !== 0) { return false; }
		if (e.timeStamp - ultimo < 350) { return era; }
		if (e.deltaX !== 0 && !e.shiftKey) { return true; }
		const y = Math.abs(e.deltaY || e.deltaX), w = Math.abs(e.wheelDeltaY || e.wheelDeltaX || 0);
		if (Math.abs(y % 4.000244140625) < 1e-6) { return false; }      // muesca de un mouse en macOS
		return w ? Math.abs(w - 3 * y) <= 3 : y < 50;
	};
	const cortar = (e) => { e.preventDefault(); e.stopImmediatePropagation(); };
	addEventListener('wheel', (e) => {
		if (!window.gestoDelMapa) { return; }
		const pellizco = e.ctrlKey && !ctrl;
		if (!pellizco) {
			era = dedos(e);
			ultimo = e.timeStamp;
			if (!era) { return; }
			cortar(e);
			window.gestoDelMapa('mover', e.deltaX / innerHeight, e.deltaY / innerHeight, teclas(e));
			return;
		}
		cortar(e);
		window.gestoDelMapa('pellizco', Math.exp(-Math.max(-40, Math.min(40, e.deltaY)) * 0.01), 0, 0);
	}, { capture: true, passive: false });
	addEventListener('gesturestart', (e) => { cortar(e); escala = 1; grados = 0; torcio = false; }, { capture: true, passive: false });
	addEventListener('gesturechange', (e) => {
		cortar(e);
		if (!window.gestoDelMapa || !e.scale) { return; }
		if (!torcio && Math.abs(e.rotation) > 7) { torcio = true; grados = e.rotation; }      // un pellizco no gira sin querer
		window.gestoDelMapa('pellizco', e.scale / escala, torcio ? e.rotation - grados : 0, 0);
		escala = e.scale;
		if (torcio) { grados = e.rotation; }
	}, { capture: true, passive: false });
	addEventListener('gestureend', cortar, { capture: true, passive: false });
})();
</script>
<style>html, body { overscroll-behavior: none; }</style>
"""

BUSCAR = """<meta name="claude:search" content="Prototipo jugable de un juego de sigilo y tácticas en tiempo real con vista isométrica, ambientado en Buenos Aires durante las Invasiones Inglesas de 1806. Se dirige a dos personajes que cavan un túnel bajo un cuartel sin que los vean los centinelas, cuyos conos de visión se dibujan en el suelo. Gráficos realistas de noche y con lluvia, al modo de los juegos de comandos tácticos.">
"""


POR_PARTE = 15_000_000   # bytes comprimidos por archivo: en base64 quedan en 20 MB


def main(carpeta: str) -> None:
    d = pathlib.Path(carpeta)
    partes_pck = 1
    nombre_pck = "juego"      # lleva la huella del contenido: se puede subir por tandas sin romper la versión que está en línea
    for viejo in d.glob("juego-*.txt"):
        viejo.unlink()
    for nombre in ("index.wasm", "index.pck"):
        binario = d / nombre
        if binario.exists():
            datos = gzip.compress(binario.read_bytes(), compresslevel=9, mtime=0)
            trozos = [datos[i:i + POR_PARTE] for i in range(0, len(datos), POR_PARTE)]
            base = nombre
            if nombre == "index.pck":
                base = nombre_pck = "juego-" + hashlib.sha256(datos).hexdigest()[:8]
            for i, trozo in enumerate(trozos):
                sufijo = f".{i + 1}" if i else ""
                (d / f"{base}{sufijo}.gz.b64.txt").write_bytes(base64.b64encode(trozo))
            if nombre == "index.pck":
                partes_pck = len(trozos)
            binario.unlink()
    html = (d / "index.html").read_text(encoding="utf-8")
    html = html.replace('<html lang="en">', '<html lang="es">')
    if "claude:search" not in html:
        html = html.replace("</title>", "</title>\n" + BUSCAR, 1)
    if "gz.b64.txt" not in html:
        html = html.replace('<script src="index.js"></script>', PARCHE.replace("PARTES_PCK", str(partes_pck)).replace("NOMBRE_PCK", nombre_pck) + GESTOS + '<script src="index.js"></script>', 1)
    html = html.replace("background-color: #242424;", "background-color: #141a2b;")
    (d / "index.html").write_text(html, encoding="utf-8")
    print("WEB OK:", sorted(p.name for p in d.iterdir()))


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "../web")
