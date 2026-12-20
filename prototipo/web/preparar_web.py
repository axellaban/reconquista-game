"""Deja el export web de Godot listo para publicarse como artifact.

El artifact acepta archivos de hasta 32 MB, de tipos conocidos, y godot.wasm
pesa ~40 MB; el .pck no es un tipo que sirva. Los dos viajan comprimidos con
gzip y en base64 (index.wasm.gz.b64.txt ~13 MB, index.pck.gz.b64.txt) y el
navegador los rearma con DecompressionStream antes de dárselos a Godot.

Uso:  python3 web/preparar_web.py ../web
"""
import base64
import gzip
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
		const r = await original(url.replace(nombre, nombre + '.gz.b64.txt'), opciones);
		if (!r.ok) {
			return r;
		}
		const binario = atob((await r.text()).trim());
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

BUSCAR = """<meta name="claude:search" content="Prototipo jugable de un juego de sigilo y tácticas en tiempo real con vista isométrica, ambientado en Buenos Aires durante las Invasiones Inglesas de 1806. Se dirige a dos personajes que cavan un túnel bajo un cuartel sin que los vean los centinelas, cuyos conos de visión se dibujan en el suelo. Estilo de acuarela nocturna, al modo de los juegos de comandos tácticos.">
"""


def main(carpeta: str) -> None:
    d = pathlib.Path(carpeta)
    for nombre in ("index.wasm", "index.pck"):
        binario = d / nombre
        if binario.exists():
            datos = base64.b64encode(gzip.compress(binario.read_bytes(), compresslevel=9))
            (d / (nombre + ".gz.b64.txt")).write_bytes(datos)
            binario.unlink()
    html = (d / "index.html").read_text(encoding="utf-8")
    html = html.replace('<html lang="en">', '<html lang="es">')
    if "claude:search" not in html:
        html = html.replace("</title>", "</title>\n" + BUSCAR, 1)
    if "gz.b64.txt" not in html:
        html = html.replace('<script src="index.js"></script>', PARCHE + '<script src="index.js"></script>', 1)
    html = html.replace("background-color: #242424;", "background-color: #141a2b;")
    (d / "index.html").write_text(html, encoding="utf-8")
    print("WEB OK:", sorted(p.name for p in d.iterdir()))


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "../web")
