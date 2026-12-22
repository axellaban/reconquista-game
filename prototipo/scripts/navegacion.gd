class_name Navegacion
extends RefCounted
## Búsqueda de caminos en tres capas con el AStar3D de Godot.
## Cada perfil (pocero, aguatero, guardias) tiene su propio grafo, porque no todos
## pueden ir a todos lados: el pocero no trepa, el aguatero no cava.

const PERFILES := {
	"pocero": [Mision.Capa.SUPERFICIE, Mision.Capa.SUBSUELO],
	"aguatero": [Mision.Capa.SUPERFICIE, Mision.Capa.AZOTEA],
	"guardia_superficie": [Mision.Capa.SUPERFICIE],
	"guardia_azotea": [Mision.Capa.AZOTEA],
	"carro": [Mision.Capa.SUPERFICIE],
	"jinete": [Mision.Capa.SUPERFICIE],
}
const VECINOS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]

var mision: Mision
var grafos := {}


func _init(m: Mision) -> void:
	mision = m
	for perfil in PERFILES:
		grafos[perfil] = _construir(perfil)


func id_de(c: Vector3i) -> int:
	return ((c.z + 1) * mision.alto + c.y) * mision.ancho + c.x


func _construir(perfil: String) -> AStar3D:
	var a := AStar3D.new()
	var capas: Array = PERFILES[perfil]
	for capa in capas:
		for y in mision.alto:
			for x in mision.ancho:
				if mision.transitable(capa, x, y, perfil):
					var c := Vector3i(x, y, capa)
					a.add_point(id_de(c), Mision.celda_a_mundo(c))
	for capa in capas:
		for y in mision.alto:
			for x in mision.ancho:
				_conectar_vecinos(a, perfil, Vector3i(x, y, capa))
	if Mision.Capa.AZOTEA in capas and Mision.Capa.SUPERFICIE in capas:
		for e in mision.escaleras:
			_unir(a, Vector3i(e[0].x, e[0].y, Mision.Capa.SUPERFICIE), Vector3i(e[1].x, e[1].y, Mision.Capa.AZOTEA))
	if Mision.Capa.SUBSUELO in capas and Mision.Capa.SUPERFICIE in capas:
		for t in mision.trampillas:
			_unir(a, Vector3i(t.x, t.y, Mision.Capa.SUPERFICIE), Vector3i(t.x, t.y, Mision.Capa.SUBSUELO))
	return a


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
				continue
		a.connect_points(id, idn, true)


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
	var c := Vector3i(x, y, Mision.Capa.SUPERFICIE)
	for perfil: String in PERFILES:
		if not Mision.Capa.SUPERFICIE in PERFILES[perfil]:
			continue
		var a: AStar3D = grafos[perfil]
		if mision.transitable(c.z, x, y, perfil):
			if not a.has_point(id_de(c)):
				a.add_point(id_de(c), Mision.celda_a_mundo(c))
			_conectar_vecinos(a, perfil, c)
			for d in VECINOS:
				if d.x == 0 or d.y == 0:
					_conectar_vecinos(a, perfil, c + Vector3i(d.x, d.y, 0))
		elif a.has_point(id_de(c)):
			a.remove_point(id_de(c))
			# las diagonales que rozaban la esquina ya no pasan
			for sx: int in [-1, 1]:
				for sy: int in [-1, 1]:
					var p := id_de(c + Vector3i(sx, 0, 0))
					var q := id_de(c + Vector3i(0, sy, 0))
					if a.has_point(p) and a.has_point(q) and a.are_points_connected(p, q):
						a.disconnect_points(p, q)


func transitable_para(perfil: String, c: Vector3i) -> bool:
	return grafos[perfil].has_point(id_de(c))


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
	if puntos.size() > 0:
		puntos.remove_at(0)
	return puntos
