class_name Navegacion
extends RefCounted
## Búsqueda de caminos en dos pasos.
##  1. Por celdas de 1 m, en las tres capas (AStar3D): decide por qué puertas y escaleras se va. Cada perfil tiene su
##     grafo, porque no todos pueden ir a todos lados: por las escaleras suben los dos, pero al túnel baja solo el pocero.
##  2. Dentro de cada nivel, al centímetro (AStarGrid2D de 20 cm sobre la huella real de las cosas): rodea mesas, sillas,
##     cañones, aljibes, árboles y postes con el ancho del cuerpo de quien pasa.

const PERFILES := {
	"pocero": [Mision.Capa.SUPERFICIE, Mision.Capa.SUBSUELO, Mision.Capa.AZOTEA],
	"aguatero": [Mision.Capa.SUPERFICIE, Mision.Capa.AZOTEA],
	"pulpera": [Mision.Capa.SUPERFICIE, Mision.Capa.AZOTEA],
	"guardia_superficie": [Mision.Capa.SUPERFICIE],
	"guardia_azotea": [Mision.Capa.AZOTEA],
	"carro": [Mision.Capa.SUPERFICIE],
	"jinete": [Mision.Capa.SUPERFICIE],
	"bote": [Mision.Capa.SUPERFICIE],
}
const VECINOS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
const RADIOS := {"persona": 0.26, "jinete": 0.42, "carro": 0.60, "bote": 0.85}
const FINO := 0.2                 # lado de la grilla fina
const POR_CELDA := 5

var mision: Mision
var hay_agua := false             # sin botes no hace falta la grilla del agua
var grafos := {}
var _pisable := {}                # "perfil|capa" -> bytes por celda
var _finas := {}                  # "perfil|capa" -> AStarGrid2D
var _estorbos := {}               # cosas que se mueven: clave -> {c, h, r} (centro, medias medidas, rumbo)
var _puntas := {}                 # celdas de escalera: ahí siempre se para en el centro


func _init(m: Mision) -> void:
	mision = m
	hay_agua = not mision.botes.is_empty()
	for s: Array in mision.subidas:
		_puntas[s[0]] = true
		_puntas[s[1]] = true
	for s: Array in mision.sogas:
		_puntas[s[0]] = true
		_puntas[s[1]] = true
	for perfil in PERFILES:
		if perfil == "bote" and not hay_agua:
			continue
		grafos[perfil] = _construir(perfil)
	for i in mision.sogas.size():
		unir_soga("pocero", i)          # la soga la lleva Bautista: si va para allá, la tira


func id_de(c: Vector3i) -> int:
	return ((c.z + 1) * mision.alto + c.y) * mision.ancho + c.x


static func cuerpo(perfil: String) -> String:
	return perfil if RADIOS.has(perfil) else "persona"


func _construir(perfil: String) -> AStar3D:
	var a := AStar3D.new()
	var capas: Array = PERFILES[perfil]
	for capa in capas:
		var b := PackedByteArray()
		b.resize(mision.ancho * mision.alto)
		for y in mision.alto:
			for x in mision.ancho:
				b[y * mision.ancho + x] = 1 if mision.transitable(capa, x, y, perfil) else 0
		_pisable["%s|%d" % [perfil, capa]] = b
		for y in mision.alto:
			for x in mision.ancho:
				_poner_punto(a, perfil, Vector3i(x, y, capa))
	for capa in capas:
		for y in mision.alto:
			for x in mision.ancho:
				_conectar_vecinos(a, perfil, Vector3i(x, y, capa))
	for s: Array in mision.subidas:
		if s[0].z in capas and s[1].z in capas:
			_unir(a, s[0], s[1])
	return a


func unir_soga(perfil: String, i: int) -> void:
	_unir(grafos[perfil], mision.sogas[i][0], mision.sogas[i][1])


func _poner_punto(a: AStar3D, perfil: String, c: Vector3i) -> void:
	var p: Variant = _lugar_en(perfil, c)
	if p != null:
		a.add_point(id_de(c), p)


# ------------------------------------------------------------------ lo que ocupa cada cosa
## ¿Entra el cuerpo de quien pasa, parado justo ahí? (coordenadas del mapa)
func libre(perfil: String, capa: int, p: Vector2) -> bool:
	var x := floori(p.x)
	var y := floori(p.y)
	if not mision.dentro(x, y):
		return false
	var b: Variant = _pisable.get("%s|%d" % [perfil, capa])
	if b == null or (b as PackedByteArray)[y * mision.ancho + x] == 0:
		return capa == Mision.Capa.SUBSUELO and mision.transitable(capa, x, y, perfil)
	return _sin_cosas(cuerpo(perfil), capa, p)


func _sin_cosas(quien: String, capa: int, p: Vector2) -> bool:
	if mision.huella.has(capa):
		var h: PackedByteArray = mision.huella[capa][quien]
		if h[int(p.y * 10.0 + 0.001) * mision.ancho * 10 + int(p.x * 10.0 + 0.001)] != 0:
			return false
	if capa == Mision.Capa.SUPERFICIE:
		for e: Dictionary in _estorbos.values():
			var q := (p - (e.c as Vector2)).rotated(e.r)
			var d := Vector2(maxf(absf(q.x) - e.h.x, 0.0), maxf(absf(q.y) - e.h.y, 0.0))
			if d.length() < RADIOS[quien]:
				return false
	return true


## El lugar libre de la celda más cercano a su centro, o null si no entra nadie.
func _lugar_en(perfil: String, c: Vector3i) -> Variant:
	var centro := Mision.celda_a_mundo(c)
	var b: Variant = _pisable.get("%s|%d" % [perfil, c.z])
	if b == null or (b as PackedByteArray)[c.y * mision.ancho + c.x] == 0:
		return null
	if c.z == Mision.Capa.SUBSUELO or _puntas.has(c):
		return centro
	var quien := cuerpo(perfil)
	if _sin_cosas(quien, c.z, Vector2(centro.x, centro.z)):
		return centro
	var mejor: Variant = null
	var dist := INF
	for j in POR_CELDA:
		for i in POR_CELDA:
			var p := Vector2(c.x, c.y) + Vector2(i + 0.5, j + 0.5) * FINO
			var d := Vector2(centro.x, centro.z).distance_to(p)
			if d < dist and _sin_cosas(quien, c.z, p):
				dist = d
				mejor = Vector3(p.x, centro.y, p.y)
	return mejor


## Dónde pararse sin quedar metido adentro de nada, lo más cerca posible de `p`.
func acomodar(perfil: String, p: Vector3) -> Vector3:
	var c := Mision.mundo_a_celda(p)
	if c.z == Mision.Capa.SUBSUELO or libre(perfil, c.z, Vector2(p.x, p.z)):
		return p
	var n := _nodo_cerca(_fina(perfil, c.z), Vector2(p.x, p.z), 8)
	return p if n.x < 0 else _punto_fino(n, p.y)


## Una cosa que se mueve (cañón, carro) ocupa un rectángulo; `medias` null la saca.
func estorbo(clave: Variant, centro := Vector3.ZERO, medias: Variant = null, rumbo := 0.0) -> void:
	var zona := Rect2()
	if _estorbos.has(clave):
		var v: Dictionary = _estorbos[clave]
		zona = Rect2(v.c, Vector2.ZERO).grow((v.h as Vector2).length() + 1.0)
		_estorbos.erase(clave)
	if medias != null:
		var c := Vector2(centro.x, centro.z)
		_estorbos[clave] = {"c": c, "h": medias, "r": rumbo}
		var nueva := Rect2(c, Vector2.ZERO).grow((medias as Vector2).length() + 1.0)
		zona = nueva if zona.size == Vector2.ZERO else zona.merge(nueva)
	if zona.size == Vector2.ZERO:
		return
	var desde := Vector2i(zona.position.floor())
	rehacer_zona(Rect2i(desde, Vector2i(zona.end.ceil()) - desde))


# ------------------------------------------------------------------ grilla fina
func _fina(perfil: String, capa: int) -> AStarGrid2D:
	var clave := "%s|%d" % [perfil, capa]
	if _finas.has(clave):
		return _finas[clave]
	var g := AStarGrid2D.new()
	g.region = Rect2i(0, 0, mision.ancho * POR_CELDA, mision.alto * POR_CELDA)
	g.cell_size = Vector2.ONE * FINO
	g.offset = Vector2.ONE * FINO * 0.5
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.update()
	_finas[clave] = g
	for y in mision.alto:
		for x in mision.ancho:
			_pintar_fina(g, perfil, capa, x, y)
	return g


func _pintar_fina(g: AStarGrid2D, perfil: String, capa: int, x: int, y: int) -> void:
	var zona := Rect2i(x * POR_CELDA, y * POR_CELDA, POR_CELDA, POR_CELDA)
	if (_pisable["%s|%d" % [perfil, capa]] as PackedByteArray)[y * mision.ancho + x] == 0:
		g.fill_solid_region(zona, true)
		return
	for j in POR_CELDA:
		for i in POR_CELDA:
			var n := Vector2i(x * POR_CELDA + i, y * POR_CELDA + j)
			g.set_point_solid(n, not libre(perfil, capa, (Vector2(n) + Vector2(0.5, 0.5)) * FINO))


func _nodo_cerca(g: AStarGrid2D, p: Vector2, radio := 5) -> Vector2i:
	var n := Vector2i((p / FINO).floor())
	var mejor := Vector2i(-1, -1)
	var dist := INF
	for j in range(-radio, radio + 1):
		for i in range(-radio, radio + 1):
			var q := n + Vector2i(i, j)
			if g.region.has_point(q) and not g.is_point_solid(q):
				var d := ((Vector2(q) + Vector2(0.5, 0.5)) * FINO).distance_to(p)
				if d < dist:
					dist = d
					mejor = q
	return mejor


func _punto_fino(n: Vector2i, alto: float) -> Vector3:
	return Vector3((n.x + 0.5) * FINO, alto, (n.y + 0.5) * FINO)


## ¿Se puede ir en línea recta sin rozar nada?
func tramo_libre(perfil: String, a: Vector3, b: Vector3) -> bool:
	var capa := Mision.mundo_a_celda(a).z
	var p := Vector2(a.x, a.z)
	var q := Vector2(b.x, b.z)
	var pasos := maxi(1, ceili(p.distance_to(q) / 0.1))
	for n in range(1, pasos + 1):
		if not libre(perfil, capa, p.lerp(q, float(n) / pasos)):
			return false
	return true


## De un punto a otro del mismo nivel, rodeando las cosas. Vacío si no se llega.
func rodear(perfil: String, a: Vector3, b: Vector3) -> PackedVector3Array:
	if tramo_libre(perfil, a, b):
		return PackedVector3Array([b])
	var g := _fina(perfil, Mision.mundo_a_celda(a).z)
	var n1 := _nodo_cerca(g, Vector2(a.x, a.z))
	var n2 := _nodo_cerca(g, Vector2(b.x, b.z), 2)
	if n1.x < 0 or n2.x < 0:
		return PackedVector3Array()
	var crudo := g.get_point_path(n1, n2)
	if crudo.is_empty():
		return PackedVector3Array()
	# tirar del hilo: solo quedan los quiebres que hacen falta
	var r := PackedVector3Array()
	var desde := Vector3(crudo[0].x, a.y, crudo[0].y)
	if desde.distance_to(a) > 0.03:
		r.append(desde)
	var i := 1
	while i < crudo.size():
		var j := i
		var salto := 16
		while salto > 0:
			while j + salto < crudo.size() and tramo_libre(perfil, desde, Vector3(crudo[j + salto].x, a.y, crudo[j + salto].y)):
				j += salto
			salto = salto >> 1
		desde = Vector3(crudo[j].x, a.y, crudo[j].y)
		r.append(desde)
		i = j + 1
	if r.is_empty() or r[-1].distance_to(b) > 0.12:
		r.append(b)
	else:
		r[-1] = b
	return r


# ------------------------------------------------------------------ grafo por celdas
func _conectar_vecinos(a: AStar3D, perfil: String, c: Vector3i) -> void:
	var id := id_de(c)
	if not a.has_point(id):
		return
	for d in VECINOS:
		var n := Vector3i(c.x + d.x, c.y + d.y, c.z)
		var idn := id_de(n)
		if not mision.dentro(n.x, n.y) or not a.has_point(idn):
			continue
		# en diagonal no se cortan esquinas
		if d.x != 0 and d.y != 0:
			if not (mision.transitable(c.z, c.x + d.x, c.y, perfil) and mision.transitable(c.z, c.x, c.y + d.y, perfil)):
				if a.are_points_connected(id, idn):
					a.disconnect_points(id, idn)
				continue
		if _pasa(perfil, a.get_point_position(id), a.get_point_position(idn)):
			a.connect_points(id, idn, true)
		elif a.are_points_connected(id, idn):
			a.disconnect_points(id, idn)


## ¿Entre dos celdas vecinas pasa un cuerpo? Derecho, o rodeando lo que haya sin alejarse más de una celda.
func _pasa(perfil: String, a: Vector3, b: Vector3) -> bool:
	if a.y < -0.5:
		return true
	# en escuadra, que es como lo mira la grilla fina (en diagonal podría colarse por una rendija)
	for esquina: Vector3 in [Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, a.z)]:
		if tramo_libre(perfil, a, esquina) and tramo_libre(perfil, esquina, b):
			return true
	var g := _fina(perfil, Mision.mundo_a_celda(a).z)
	var n1 := _nodo_cerca(g, Vector2(a.x, a.z), 3)
	var n2 := _nodo_cerca(g, Vector2(b.x, b.z), 3)
	if n1.x < 0 or n2.x < 0:
		return false
	var zona := Rect2i(n1, Vector2i.ONE).merge(Rect2i(n2, Vector2i.ONE)).grow(POR_CELDA).intersection(g.region)
	var vistos := {n1: true}
	var cola: Array[Vector2i] = [n1]
	while not cola.is_empty():
		var n: Vector2i = cola.pop_back()
		if n == n2:
			return true
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q := n + d
			if zona.has_point(q) and not vistos.has(q) and not g.is_point_solid(q):
				vistos[q] = true
				cola.append(q)
	return false


func _unir(a: AStar3D, c1: Vector3i, c2: Vector3i) -> void:
	if a.has_point(id_de(c1)) and a.has_point(id_de(c2)):
		a.connect_points(id_de(c1), id_de(c2), true)


## Agrega al grafo del pocero una celda recién cavada.
func abrir_subsuelo(x: int, y: int) -> void:
	var a: AStar3D = grafos["pocero"]
	var c := Vector3i(x, y, Mision.Capa.SUBSUELO)
	if not a.has_point(id_de(c)):
		a.add_point(id_de(c), Mision.celda_a_mundo(c))
	_conectar_vecinos(a, "pocero", c)


## Una celda de la calle se liberó o se ocupó (el carro, un barril que voló): se rehacen sus uniones.
func rehacer_calle(x: int, y: int) -> void:
	rehacer_zona(Rect2i(x, y, 1, 1))


## Primero se vuelve a mirar qué está libre en toda la zona y recién después se rehacen puntos y uniones,
## porque una unión puede depender de lo que pasó dos celdas más allá.
func rehacer_zona(zona: Rect2i) -> void:
	var mapa := Rect2i(0, 0, mision.ancho, mision.alto)
	zona = zona.intersection(mapa)
	var capa := Mision.Capa.SUPERFICIE
	for perfil: String in PERFILES:
		if not capa in PERFILES[perfil] or not grafos.has(perfil):
			continue
		var a: AStar3D = grafos[perfil]
		var clave := "%s|%d" % [perfil, capa]
		var b: PackedByteArray = _pisable[clave]
		for y in range(zona.position.y, zona.end.y):
			for x in range(zona.position.x, zona.end.x):
				b[y * mision.ancho + x] = 1 if mision.transitable(capa, x, y, perfil) else 0
		_pisable[clave] = b
		var fina := _fina(perfil, capa)
		for y in range(zona.position.y, zona.end.y):
			for x in range(zona.position.x, zona.end.x):
				_pintar_fina(fina, perfil, capa, x, y)
				var id := id_de(Vector3i(x, y, capa))
				if a.has_point(id):
					a.remove_point(id)
				_poner_punto(a, perfil, Vector3i(x, y, capa))
		var borde := zona.grow(1).intersection(mapa)
		for y in range(borde.position.y, borde.end.y):
			for x in range(borde.position.x, borde.end.x):
				_conectar_vecinos(a, perfil, Vector3i(x, y, capa))
		for s: Array in mision.subidas:
			for c: Vector3i in s:
				if c.z == capa and zona.has_point(Vector2i(c.x, c.y)) and s[0].z in PERFILES[perfil] and s[1].z in PERFILES[perfil]:
					_unir(a, s[0], s[1])


func transitable_para(perfil: String, c: Vector3i) -> bool:
	return mision.dentro(c.x, c.y) and grafos[perfil].has_point(id_de(c))


## Celda transitable más cercana a `c` dentro de la misma capa (o null si no hay).
func mas_cercana(perfil: String, c: Vector3i, radio: int = 6) -> Variant:
	if transitable_para(perfil, c):
		return c
	var mejor: Variant = null
	var mejor_d := INF
	for r in range(1, radio + 1):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var n := Vector3i(c.x + dx, c.y + dy, c.z)
				if transitable_para(perfil, n):
					var d := Vector2(dx, dy).length()
					if d < mejor_d:
						mejor_d = d
						mejor = n
		if mejor != null:
			return mejor
	return null


## Camino en coordenadas de mundo (sin el punto de partida). Vacío si no hay.
func camino(perfil: String, desde: Vector3i, hasta: Vector3i) -> PackedVector3Array:
	var a: AStar3D = grafos[perfil]
	var origen: Variant = mas_cercana(perfil, desde, 2)
	var destino: Variant = mas_cercana(perfil, hasta, 4)
	if origen == null or destino == null:
		return PackedVector3Array()
	var puntos := a.get_point_path(id_de(origen), id_de(destino))
	if puntos.is_empty():
		# un rincón al que no entra nadie (atrás de una mesa): lo más cerca que se pueda
		var dist := INF
		for y in range(-2, 3):
			for x in range(-2, 3):
				var otra: Vector3i = destino + Vector3i(x, y, 0)
				var d := Vector2(x, y).length()
				if d < dist and transitable_para(perfil, otra):
					var p := a.get_point_path(id_de(origen), id_de(otra))
					if not p.is_empty():
						dist = d
						puntos = p
	if puntos.size() < 2:
		return PackedVector3Array()
	# cada tramo dentro de un mismo nivel se rehace al centímetro; las escaleras quedan como están
	var r := PackedVector3Array()
	var i := 0
	while i < puntos.size() - 1:
		var j := i
		while j + 1 < puntos.size() and absf(puntos[j + 1].y - puntos[i].y) < 0.05 and not _por_soga(puntos[j], puntos[j + 1]):
			j += 1
		if j > i:
			var fino := PackedVector3Array()
			if puntos[i].y > -0.5:
				fino = rodear(perfil, puntos[i], puntos[j])
				if fino.is_empty():
					return fino         # por ahí no pasa un cuerpo: mejor decir que no se llega
			r.append_array(puntos.slice(i + 1, j + 1) if fino.is_empty() else fino)
			i = j
		if i + 1 < puntos.size():
			r.append(puntos[i + 1])
			i += 1
	return r


func _por_soga(a: Vector3, b: Vector3) -> bool:
	return a.y > 1.0 and mision.soga_entre(Mision.mundo_a_celda(a), Mision.mundo_a_celda(b)) >= 0
