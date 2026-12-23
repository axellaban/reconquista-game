class_name Mision
extends RefCounted
## Lee el archivo de misión (texto legible) y responde preguntas sobre el mapa.
## Es la misma fuente que usa Blender para construir el arte del nivel.

enum Capa { SUBSUELO = -1, SUPERFICIE = 0, AZOTEA = 1 }

const ALTURA := {Capa.SUBSUELO: -3.0, Capa.SUPERFICIE: 0.0, Capa.AZOTEA: 4.02}
const NOMBRES_CAPA := {"subsuelo": Capa.SUBSUELO, "superficie": Capa.SUPERFICIE, "azotea": Capa.AZOTEA}

const SUP_TRANSITABLE := "._PDGT"
const SUP_AGUA := "~j"                         # por acá solo se anda en bote (la j es juncal)
const SUP_BLOQUEA_VISION := "#WX"             # la X es el casco de un barco grande
const SUP_COBERTURA_BAJA := "cbpnAkmualrojq"      # tapa a quien va agachado detrás (también los muebles)
const SUP_MUEBLES := "kmualro"
const SUP_TECHADA := "_TDG#Wkmualro"         # celdas con techo encima (nadie las ve desde arriba)

var ancho := 0
var alto := 0
var superficie: PackedStringArray = []
var azotea: PackedStringArray = []
var subsuelo: Array = []              # Array de PackedByteArray editable (se cava)
var comandos: Array = []              # [{id, x, y, capa}]
var guardias: Array = []              # [{id, capa, tipo, puntos|centro, ...}]
var escaleras: Array = []             # [[Vector2i base, Vector2i tope]]
var trampillas: Array = []            # [Vector2i]
var subidas: Array = []               # [[Vector3i base, Vector3i tope]]: escaleras de mano, también la del sótano
var faroles: Array = []               # [Vector2i]
var zona_inicio := Rect2i()
var objetivo: Array = []              # celdas del subsuelo marcadas con !
var puertas_cerradas := {}            # celda -> true mientras la hoja está cerrada (tapa la vista)
var obras: Array = []                 # [{clase, id, celda: Vector3i}] lo que se puede armar en la defensa
var bichos: Array = []                # [especie, Vector3i]
var cornisas: Array = []              # [desde, hasta] en el mundo: donde duermen las palomas
var perros: Array = []                # [Vector2i]
var chimeneas: Array = []             # [Vector2i]
var banderas: Array = []              # [Vector2i]
var sogas: Array = []                 # [Vector3i de donde se tira, Vector3i adonde llega]: de techo a techo
var claraboya := Rect2i()             # por acá se baja la pólvora a la cuadra
var cuartel := Rect2i()               # adentro del cuartel: el carro del aguatero también entra
var sereno: Array[Vector3i] = []      # recorrido del sereno
var botes: Array = []                 # [{id, pos, angulo}]
var barcos := {}                      # barcos grandes fondeados: nombre -> {pos, angulo}
var libro := Vector2i(-1, -1)         # el libro de señales
var senal := Vector2i(-1, -1)         # el mástil de señales
var llegada := Rect2i()               # adonde hay que llevar el bote


static func cargar(ruta: String) -> Mision:
	var m := Mision.new()
	var texto := FileAccess.get_file_as_string(ruta)
	if texto.is_empty():
		push_error("No se pudo leer la misión: %s" % ruta)
		return m
	m._parsear(texto)
	m._leer_huella("res://assets/niveles/%s_huella.json" % ruta.get_file().get_basename())
	return m


## Lo que ocupa de verdad cada cosa (lo mide blender/construir_nivel.py sobre las mallas), en cuadraditos de 10 cm
## y engordado con el cuerpo de quien pasa. huella[capa][quién] = bytes, 1 = no entra.
var huella := {}
const PASO_HUELLA := 0.1


func _leer_huella(ruta: String) -> void:
	if not FileAccess.file_exists(ruta):
		return
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ruta))
	if int(d.ancho) != ancho * 10 or int(d.alto) != alto * 10:
		push_error("La huella no es de este mapa: hay que reconstruir el nivel")
		return
	for par: Array in [["calle", Capa.SUPERFICIE], ["azotea", Capa.AZOTEA]]:
		huella[par[1]] = {}
		for quien: String in d.radios:
			huella[par[1]][quien] = Marshalls.base64_to_raw(d[par[0]][quien])


## Una cosa que voló o se corrió deja libre su lugar.
func borrar_huella(c: Vector2i) -> void:
	for quien: String in huella.get(Capa.SUPERFICIE, {}):
		var b: PackedByteArray = huella[Capa.SUPERFICIE][quien]
		for y in 10:
			for x in 10:
				b[(c.y * 10 + y) * ancho * 10 + c.x * 10 + x] = 0
		huella[Capa.SUPERFICIE][quien] = b


func _parsear(texto: String) -> void:
	var seccion := ""
	var crudo_sub: PackedStringArray = []
	for linea_bruta in texto.split("\n"):
		var linea := linea_bruta.strip_edges(false, true)
		if linea.begins_with("[") and linea.ends_with("]"):
			seccion = linea.substr(1, linea.length() - 2)
			continue
		if linea.strip_edges().is_empty() or seccion.is_empty():
			continue
		match seccion:
			"superficie":
				superficie.append(linea)
			"azotea":
				azotea.append(linea)
			"subsuelo":
				crudo_sub.append(linea)
			"entidades":
				if not linea.begins_with("#"):
					_entidad(linea.split(" ", false))
	alto = superficie.size()
	ancho = superficie[0].length() if alto > 0 else 0
	for y in crudo_sub.size():
		var fila := crudo_sub[y].to_ascii_buffer()
		subsuelo.append(fila)
		for x in fila.size():
			if fila[x] == 33:   # "!"
				objetivo.append(Vector2i(x, y))
	for y in alto:
		for x in ancho:
			if superficie[y][x] == "T":
				trampillas.append(Vector2i(x, y))
			elif superficie[y][x] == "L":
				faroles.append(Vector2i(x, y))
	for e in escaleras:
		subidas.append([Vector3i(e[0].x, e[0].y, Capa.SUPERFICIE), Vector3i(e[1].x, e[1].y, Capa.AZOTEA)])
	for t: Vector2i in trampillas:
		# la escalera se apoya en una pared del sótano y arriba se sale por ese mismo lado
		for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var l := t + d
			if not sub(l.x, l.y) in "o_" and sup(l.x, l.y) in SUP_TRANSITABLE:
				subidas.append([Vector3i(t.x, t.y, Capa.SUBSUELO), Vector3i(l.x, l.y, Capa.SUPERFICIE)])
				break


func _entidad(p: PackedStringArray) -> void:
	match p[0]:
		"comando":
			comandos.append({"id": p[1], "x": int(p[2]), "y": int(p[3]), "capa": NOMBRES_CAPA[p[4]]})
		"escalera":
			escaleras.append([Vector2i(int(p[1]), int(p[2])), Vector2i(int(p[3]), int(p[4]))])
		"soga":
			sogas.append([Vector3i(int(p[1]), int(p[2]), Capa.AZOTEA), Vector3i(int(p[3]), int(p[4]), Capa.AZOTEA)])
		"bote":
			botes.append({"id": p[1], "pos": Vector3(float(p[2]), 0, float(p[3])), "angulo": deg_to_rad(float(p[4]))})
		"sumaca", "bergantin":
			barcos[p[0]] = {"pos": Vector3(float(p[1]), 0, float(p[2])), "angulo": deg_to_rad(float(p[3]))}
		"libro", "senal":
			set(p[0], Vector2i(int(p[1]), int(p[2])))
		"claraboya", "cuartel", "llegada":
			var a := Vector2i(int(p[1]), int(p[2]))
			set(p[0], Rect2i(a, Vector2i(int(p[3]) + 1, int(p[4]) + 1) - a))
		"gallina", "gato", "rata":
			bichos.append([p[0], Vector3i(int(p[1]), int(p[2]), NOMBRES_CAPA[p[3]] if p.size() > 3 else Capa.SUPERFICIE)])
		"palomas":          # xa,ya xb,yb altura
			var a := p[1].split(",")
			var b := p[2].split(",")
			cornisas.append([Vector3(float(a[0]), float(p[3]), float(a[1])), Vector3(float(b[0]), float(p[3]), float(b[1]))])
		"perro":
			perros.append(Vector2i(int(p[1]), int(p[2])))
		"chimenea":
			chimeneas.append(Vector2i(int(p[1]), int(p[2])))
		"obra":            # lo que se puede preparar en la defensa: clase, nombre, celda y nivel
			obras.append({"clase": p[1], "id": p[2], "celda": Vector3i(int(p[3]), int(p[4]), NOMBRES_CAPA[p[5]] if p.size() > 5 else Capa.SUPERFICIE)})
		"bandera":
			banderas.append(Vector2i(int(p[1]), int(p[2])))
		"sereno":
			for i in range(1, p.size()):
				var xy := p[i].split(",")
				sereno.append(Vector3i(int(xy[0]), int(xy[1]), Capa.SUPERFICIE))
		"inicio":
			zona_inicio = Rect2i(int(p[1]), int(p[2]), int(p[3]) - int(p[1]) + 1, int(p[4]) - int(p[2]) + 1)
		"guardia", "oficial", "dragon", "lancha":
			var g := {"id": p[1], "capa": NOMBRES_CAPA[p[2]], "tipo": p[3], "oficial": p[0] == "oficial",
					"jinete": p[0] == "dragon", "lancha": p[0] == "lancha"}
			if p[3] == "patrulla":
				var puntos: Array = []
				for i in range(4, p.size()):
					var partes := p[i].split(":")
					var xy := partes[0].split(",")
					puntos.append({"celda": Vector2i(int(xy[0]), int(xy[1])),
							"espera": float(partes[1]) if partes.size() > 1 else 0.0})
				g["puntos"] = puntos
			else:
				var xy := p[4].split(",")
				g["centro"] = Vector2i(int(xy[0]), int(xy[1]))
				g["angulo"] = float(p[5])
				g["barrido"] = float(p[6])
			guardias.append(g)


# ------------------------------------------------------------------ consultas
func dentro(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < ancho and y < alto


func sup(x: int, y: int) -> String:
	return superficie[y][x] if dentro(x, y) else "#"


func az(x: int, y: int) -> String:
	return azotea[y][x] if dentro(x, y) else "~"


func sub(x: int, y: int) -> String:
	if not dentro(x, y):
		return "#"
	return char(subsuelo[y][x])


func techada(x: int, y: int) -> bool:
	return az(x, y) in "=R"


const MEDIO_MURO := 0.25             # los muros miden 50 cm y van centrados en su celda


## Los pedazos de pared de una celda: el centro y un brazo hacia cada muro vecino.
func partes_de_muro(x: int, y: int) -> Array[Rect2]:
	var r: Array[Rect2] = []
	if not sup(x, y) in "#W":
		return r
	var c := Vector2(x + 0.5, y + 0.5)
	var m := MEDIO_MURO
	r.append(Rect2(c - Vector2(m, m), Vector2(m, m) * 2.0))
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if dentro(x + d.x, y + d.y) and sup(x + d.x, y + d.y) in "#WDG":
			var a := c + Vector2(d) * m
			var b := c + Vector2(d) * 0.5
			r.append(Rect2(a, Vector2.ZERO).expand(b).grow_individual(m * absi(d.y), m * absi(d.x), m * absi(d.y), m * absi(d.x)))
	return r


func hay_muro(p: Vector2) -> bool:
	for r in partes_de_muro(floori(p.x), floori(p.y)):
		if r.has_point(p):
			return true
	return false


func transitable(capa: int, x: int, y: int, perfil: String = "") -> bool:
	if not dentro(x, y):
		return false
	match capa:
		Capa.SUPERFICIE:
			if perfil == "bote":
				return sup(x, y) in SUP_AGUA
			if perfil == "carro" or perfil == "jinete":          # los caballos no salen de la calle; el carro entra al cuartel
				return sup(x, y) == "." or (perfil == "carro" and cuartel.has_point(Vector2i(x, y)) and sup(x, y) in "_PGD")
			# la casa alquilada es el refugio: los soldados no entran a las casas de los vecinos
			if perfil.begins_with("guardia") and sup(x, y) != "." and zona_inicio.grow(1).has_point(Vector2i(x, y)):
				return false
			return sup(x, y) in SUP_TRANSITABLE
		Capa.AZOTEA:
			var c := az(x, y)
			return c == "=" or c == "R"          # entre los techos de las casas y el del cuartel solo se pasa por la soga
		Capa.SUBSUELO:
			return sub(x, y) in "o_"
	return false


func bloquea_vision(capa: int, x: int, y: int) -> bool:
	if not dentro(x, y):
		return true
	if capa == Capa.SUPERFICIE:
		return sup(x, y) in SUP_BLOQUEA_VISION or puertas_cerradas.get(Vector2i(x, y), false)
	return false


func portones() -> Array[Vector2i]:
	var r: Array[Vector2i] = []
	for y in alto:
		for x in ancho:
			if sup(x, y) == "G":
				r.append(Vector2i(x, y))
	return r


## La cuadra: donde duermen, adentro del cuartel y bajo techo.
func en_cuadra(c: Vector2i) -> bool:
	return cuartel.has_point(c) and (sup(c.x, c.y) == "_" or az(c.x, c.y) == "R")


## La soga que une esas dos celdas de techo (en cualquier orden), o -1.
func soga_entre(a: Vector3i, b: Vector3i) -> int:
	for i in sogas.size():
		if (sogas[i][0] == a and sogas[i][1] == b) or (sogas[i][0] == b and sogas[i][1] == a):
			return i
	return -1


func es_agua(x: int, y: int) -> bool:
	return sup(x, y) in SUP_AGUA


## La calle pública: ahí un aguatero no llama la atención.
func es_calle(x: int, y: int) -> bool:
	return sup(x, y) in ".Lcpn" and not techada(x, y)


## Las celdas de la calle con esa letra (carro suelto, pólvora, cañón).
func celdas_con(letra: String) -> Array[Vector2i]:
	var r: Array[Vector2i] = []
	for y in alto:
		for x in ancho:
			if sup(x, y) == letra:
				r.append(Vector2i(x, y))
	return r


func cambiar_superficie(c: Vector2i, letra: String) -> void:
	var fila := superficie[c.y]
	superficie[c.y] = fila.substr(0, c.x) + letra + fila.substr(c.x + 1)


## Barriles y carretas: ahí se esconde un comando o un cuerpo (uno por celda).
func escondites() -> Array[Vector2i]:
	var r: Array[Vector2i] = []
	for y in alto:
		for x in ancho:
			if sup(x, y) in "bc":
				r.append(Vector2i(x, y))
	return r


func cobertura_baja(x: int, y: int) -> bool:
	return sup(x, y) in SUP_COBERTURA_BAJA


## Tiempo que lleva cavar una celda (0 = no se puede).
func tiempo_cavar(x: int, y: int) -> float:
	match sub(x, y):
		"x", "!":
			return 2.4
		"#":
			return 6.5
	return 0.0


func cavar(x: int, y: int) -> void:
	var fila: PackedByteArray = subsuelo[y]
	fila[x] = 95    # "_" = túnel cavado
	subsuelo[y] = fila


func es_objetivo(x: int, y: int) -> bool:
	return Vector2i(x, y) in objetivo


func en_inicio(c: Vector3i) -> bool:
	var xy := Vector2i(c.x, c.y)
	if c.z == Capa.SUBSUELO:
		return sub(c.x, c.y) == "o"
	return c.z == Capa.SUPERFICIE and zona_inicio.has_point(xy)


## La escalera que une esas dos celdas (en cualquier orden) o vacío.
func subida_entre(a: Vector3i, b: Vector3i) -> Array:
	for s: Array in subidas:
		if (s[0] == a and s[1] == b) or (s[0] == b and s[1] == a):
			return s
	return []


static func celda_a_mundo(c: Vector3i) -> Vector3:
	return Vector3(c.x + 0.5, ALTURA[c.z], c.y + 0.5)


static func mundo_a_celda(p: Vector3) -> Vector3i:
	var capa := Capa.SUPERFICIE
	if p.y > 2.0:
		capa = Capa.AZOTEA
	elif p.y < -1.5:
		capa = Capa.SUBSUELO
	return Vector3i(floori(p.x), floori(p.z), capa)
