class_name Luces
extends Node
## Luz y sombra como regla de juego. Arma un mapa de cuánta luz llega a cada punto de la
## calle (faroles, antorchas, ventanas, la linterna del sereno y un resto de luna) y lo
## comparte con los guardias (en la oscuridad ven menos y más tarde) y con los conos.

const POR_METRO := 4
const LUNA_CALLE := 0.10
const LUNA_AZOTEA := 0.42
const SOL := 0.85                      # de día no hay dónde esconderse, salvo atrás de algo
const INTERIOR := 0.50
const RADIO_FAROL := 7.0
const RADIO_ANTORCHA := 6.0
const ALCANCE_VENTANA := 3.0
## Umbrales que ve el jugador: debajo está "a oscuras", arriba "a la luz".
const OSCURO := 0.24
const CLARO := 0.52

var juego: Node
var ancho := 0
var alto := 0
var _fijo := PackedFloat32Array()
var _por_farol: Array[PackedFloat32Array] = []
var _estatico := PackedFloat32Array()
var _bytes := PackedByteArray()
var _img: Image
var _tex: ImageTexture
var _t := 0.0


func preparar(j: Node) -> void:
	juego = j
	var m: Mision = juego.mision
	ancho = m.ancho * POR_METRO
	alto = m.alto * POR_METRO
	_fijo.resize(ancho * alto)
	for y in alto:
		for x in ancho:
			var c := Vector2i(x / POR_METRO, y / POR_METRO)
			_fijo[y * ancho + x] = INTERIOR if m.sup(c.x, c.y) in "_kmualroT" else (SOL if Entorno.de_dia else LUNA_CALLE)
	for a in juego._antorchas:
		var p: Vector3 = (a[0] as Node3D).position
		_sumar(_fijo, Vector2(p.x, p.z), RADIO_ANTORCHA, 0.75)
	for v in juego.ventanas_luz:
		_ventana(v[0], v[1])
	for f in juego.faroles:
		var capa := PackedFloat32Array()
		capa.resize(ancho * alto)
		_sumar(capa, Vector2(f.celda.x + 0.5, f.celda.y + 0.5), RADIO_FAROL, 1.0)
		_por_farol.append(capa)
	_img = Image.create(ancho, alto, false, Image.FORMAT_L8)
	_tex = ImageTexture.create_from_image(_img)
	RenderingServer.global_shader_parameter_set("mapa_luz", _tex)
	RenderingServer.global_shader_parameter_set("mapa_caja", Vector4(0, 0, m.ancho, m.alto))
	recalcular()


func _sumar(capa: PackedFloat32Array, centro: Vector2, radio: float, fuerza: float) -> void:
	var m: Mision = juego.mision
	for y in range(maxi(0, int((centro.y - radio) * POR_METRO)), mini(alto, int((centro.y + radio) * POR_METRO) + 1)):
		for x in range(maxi(0, int((centro.x - radio) * POR_METRO)), mini(ancho, int((centro.x + radio) * POR_METRO) + 1)):
			var p := Vector2((x + 0.5) / POR_METRO, (y + 0.5) / POR_METRO)
			var d := p.distance_to(centro)
			if d >= radio or m.sup(int(p.x), int(p.y)) in "_kmualroT":
				continue
			if not Geometria.visible(m, Mision.Capa.SUPERFICIE, centro, p, false):
				continue
			var k := 1.0 - d / radio
			capa[y * ancho + x] += fuerza * (k * k * (3.0 - 2.0 * k))


func _ventana(p: Vector2, dir: Vector2) -> void:
	var lado := Vector2(-dir.y, dir.x)
	for y in range(maxi(0, int((p.y - 4) * POR_METRO)), mini(alto, int((p.y + 4) * POR_METRO))):
		for x in range(maxi(0, int((p.x - 4) * POR_METRO)), mini(ancho, int((p.x + 4) * POR_METRO))):
			var q := Vector2((x + 0.5) / POR_METRO, (y + 0.5) / POR_METRO) - p
			var l := q.dot(dir)
			if l <= 0.0 or l > ALCANCE_VENTANA or absf(q.dot(lado)) > 0.45 + l * 0.35:
				continue
			_fijo[y * ancho + x] += 0.42 * (1.0 - l / ALCANCE_VENTANA)


## Se llama cuando un farol se apaga o se enciende.
func recalcular() -> void:
	_estatico = _fijo.duplicate()
	for i in _por_farol.size():
		var n: float = juego.faroles[i].nivel
		if n <= 0.01:
			continue
		var capa := _por_farol[i]
		for k in _estatico.size():
			_estatico[k] += capa[k] * n
	_bytes.resize(_estatico.size())
	for k in _estatico.size():
		_bytes[k] = int(clampf(_estatico[k], 0.0, 1.0) * 255.0)
	_subir()


func _subir() -> void:
	var b := _bytes
	var s: Sereno = juego.sereno
	if s and s.farol.visible:
		b = _bytes.duplicate()
		var c := Vector2(s.global_position.x, s.global_position.z)
		var r := Sereno.RADIO_FAROL + 0.8
		for y in range(maxi(0, int((c.y - r) * POR_METRO)), mini(alto, int((c.y + r) * POR_METRO) + 1)):
			for x in range(maxi(0, int((c.x - r) * POR_METRO)), mini(ancho, int((c.x + r) * POR_METRO) + 1)):
				var d := Vector2((x + 0.5) / POR_METRO, (y + 0.5) / POR_METRO).distance_to(c)
				if d < r:
					var k := y * ancho + x
					b[k] = mini(255, b[k] + int(200.0 * (1.0 - d / r)))
	_img.set_data(ancho, alto, false, Image.FORMAT_L8, b)
	_tex.update(_img)


func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0 and juego.sereno and DisplayServer.get_name() != "headless":
		_t = 0.15
		_subir()


## Luz (0 a 1) que recibe un punto. En la azotea, la luna; bajo tierra, nada.
func en(p: Vector3) -> float:
	var c := Mision.mundo_a_celda(p)
	if c.z == Mision.Capa.SUBSUELO:
		return 0.0
	if c.z == Mision.Capa.AZOTEA:
		return SOL if Entorno.de_dia else LUNA_AZOTEA
	var x := clampi(int(p.x * POR_METRO), 0, ancho - 1)
	var y := clampi(int(p.z * POR_METRO), 0, alto - 1)
	var l := _estatico[y * ancho + x]
	var s: Sereno = juego.sereno
	if s:
		var d := Vector2(p.x - s.global_position.x, p.z - s.global_position.z).length()
		if d < Sereno.RADIO_FAROL + 0.8 and not juego.mision.sup(c.x, c.y) == "_":
			l += 0.78 * (1.0 - d / (Sereno.RADIO_FAROL + 0.8))
	return clampf(l, 0.0, 1.0)


## Cuánto se achica el alcance de la vista cuando el blanco está en la oscuridad.
static func alcance(luz: float) -> float:
	return lerpf(0.55, 1.0, smoothstep(0.10, 0.42, luz))


## Cuán rápido se convencen de lo que ven.
static func rapidez(luz: float) -> float:
	return lerpf(0.5, 1.25, smoothstep(0.10, 0.70, luz))


static func nombre(luz: float) -> String:
	return "a oscuras" if luz < OSCURO else ("a la luz" if luz > CLARO else "en penumbra")
