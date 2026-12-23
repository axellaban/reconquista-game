class_name Obra
extends Node3D
## Un lugar donde los vecinos pueden armar algo para frenar a la columna: zanja, barricada, caldero, gente en la
## azotea o una mina. Se arma con tiempo, manos y materiales; en la batalla, un clic la usa.

enum { LIBRE, LISTA, PERDIDA }

## dura: segundos para quien sabe; lento: cuánto más tarda otro
const DATOS := {
	"zanja": {"nombre": "Zanja", "icono": "cavar", "costo": {}, "dura": 24.0, "quien": "pocero", "lento": 2.2, "anim": "Palear_Loop", "alto": 0.5},
	"barricada": {"nombre": "Barricada", "icono": "barricada", "costo": {"madera": 2}, "dura": 15.0, "quien": "", "lento": 1.0, "anim": "PickUp_Table", "alto": 1.5},
	"caldero": {"nombre": "Caldero", "icono": "caldero", "costo": {"leña": 1}, "dura": 9.0, "quien": "aguatero", "lento": 1.8, "anim": "Fixing_Kneeling", "alto": 1.1},
	"vecinos": {"nombre": "Vecinos", "icono": "vecinos", "costo": {"vecinos": 1}, "dura": 4.0, "quien": "pulpera", "lento": 2.6, "anim": "Idle_Talking_Loop", "alto": 1.2},
	"mina": {"nombre": "Mina", "icono": "plantar", "costo": {"pólvora": 1}, "dura": 14.0, "quien": "pocero", "lento": 0.0, "anim": "Palear_Loop", "alto": 0.5},
}
const ALCANCE_VECINOS := 8.5
const ALCANCE_AGUA := 3.2
const ESPERA_SALVA := 13.0
const ESPERA_AGUA := 26.0
const RADIO_MINA := 3.4

var juego: Node
var guion: Guion
var clase := ""
var id := ""
var celda := Vector3i.ZERO
var estado := LIBRE
var avance := 0.0                   # 0 a 1 mientras se arma
var pagada := false
var vida := 1.0                     # la barricada: cuánto le falta para ceder
var espera := 0.0                   # segundos hasta poder usarla de nuevo
var espera_max := 1.0
var cubiertos := 0.0                # los vecinos, cuerpo a tierra
var gente: Array[Vecino] = []
var frente := Vector3(0, 0, 1)      # hacia la calle
var cosa := {}                      # lo que ve juego.gd para el clic
var _piezas: Array = []             # [nodo, a qué altura del avance aparece]
var _partes: Array = []
var _t_golpe := 0.0
var _t_solos := 0.0
var _tapa: Node3D
var _monte: Node3D
var _olla: Node3D
var _fuego: OmniLight3D
var _vapor: CPUParticles3D
var _faroles: Array = []
var _mecha := -1.0
var _a_lo_ancho := true             # la calle corre de oeste a este


func preparar(g: Guion, d: Dictionary) -> void:
	guion = g
	juego = g.juego
	clase = d.clase
	id = d.id
	celda = d.celda
	process_mode = Node.PROCESS_MODE_PAUSABLE
	juego.add_child(self)
	_a_lo_ancho = celda.y >= 10 and celda.y <= 15
	global_position = Mision.celda_a_mundo(celda)
	if clase in ["vecinos", "caldero"]:
		frente = Vector3(0, 0, 1) if celda.y == 9 else (Vector3(0, 0, -1) if celda.y == 16 else Vector3(1 if celda.x < 23 else -1, 0, 0))
	match clase:
		"zanja":
			global_position = Vector3(celda.x + (1.0 if _a_lo_ancho else 2.0), 0, celda.y + (2.0 if _a_lo_ancho else 1.0))
			_tapa = juego.find_child("tapa_" + id + "*", true, false)
			for n in juego.find_children("tapa_%s*" % id, "Node3D", true, false):
				_tapa = n
			for n in juego.find_children("monte_%s*" % id, "MeshInstance3D", true, false):
				_monte = n
				n.visible = false
		"barricada":
			global_position = Vector3(celda.x + 0.5, 0, 12.65) if _a_lo_ancho else Vector3(22.7, 0, celda.y + 0.5)
			rotation.y = 0.0 if _a_lo_ancho else PI * 0.5
			_armar_barricada()
	var dat: Dictionary = DATOS[clase]
	cosa = {"nodo": self, "obra": self, "celda": Vector2i(celda.x, celda.y), "alto": dat.alto, "texto": String(dat.nombre).to_lower(), "anim": dat.anim, "dura": dat.dura,
			"haciendo": {"zanja": "cava la zanja", "barricada": "levanta la barricada", "caldero": "prepara el caldero", "vecinos": "habla con los vecinos", "mina": "entierra la mina"}[clase],
			"parados": _parados(), "puede": puede, "avanza": avanza, "hacer": func(_c): pass, "directa": directa, "orden": orden}


## Dónde se para quien trabaja.
func _parados() -> Array[Vector3i]:
	var r: Array[Vector3i] = []
	var S := Mision.Capa.SUPERFICIE
	var x := celda.x
	var y := celda.y
	match clase:
		"zanja":
			if _a_lo_ancho:
				for k in [2, 1, 3, 0]:
					r.append(Vector3i(x + 2, y + k, S))
				for k in [2, 1]:
					r.append(Vector3i(x - 1, y + k, S))
			else:
				for k in [1, 2, 0, 3]:
					r.append(Vector3i(x + k, y + 2, S))
				r.append(Vector3i(x + 1, y - 1, S))
		"barricada":
			for k in [1, 2, 0, 3]:
				r.append(Vector3i(x + 2, y + k, S) if _a_lo_ancho else Vector3i(x + k, y + 2, S))
		"caldero":
			for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -int(signf(frente.z)))]:
				r.append(Vector3i(x + d.x, y + d.y, Mision.Capa.AZOTEA))
		"vecinos":
			var f := Vector3i(int(frente.x), int(frente.z), 0)
			var lado := Vector3i(f.y, f.x, 0)
			for k in [0, 1, -1]:
				r.append(Vector3i(x, y, S) + f + lado * k)
		"mina":
			for d: Vector2i in [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(1, -1), Vector2i(0, -1)]:
				r.append(Vector3i(x + d.x, y + d.y, S))
	return r


func lista() -> bool:
	return estado == LISTA


## Segundos que le lleva a `c` hacerla entera.
func dura_para(c: Comando) -> float:
	var d: Dictionary = DATOS[clase]
	return float(d.dura) * (1.0 if String(d.quien).is_empty() or c.perfil == d.quien else float(d.lento))


func costo_texto() -> String:
	var r: Array = []
	for k: String in DATOS[clase].costo:
		r.append("%d %s" % [DATOS[clase].costo[k], {"madera": "tablones", "leña": "carga de leña", "vecinos": "familia", "pólvora": "barril de pólvora"}[k]])
	return ", ".join(r)


# ------------------------------------------------------------------ armarla
func puede(c: Comando) -> String:
	if estado == PERDIDA:
		return "Esa barricada ya cedió." if clase == "barricada" else "Ya se usó."
	if estado == LISTA:
		if clase == "barricada" and vida < 0.98:
			return ""
		return "Ya está lista."
	if clase == "mina" and c.perfil != "pocero":
		return "La mina la entierra Bautista, que sabe de pólvora."
	if clase == "caldero" and c.capa() == Mision.Capa.SUPERFICIE and juego.nav.camino(c.perfil, c.celda(), _parados()[0]).is_empty():
		return "%s no puede subir hasta ahí." % c.nombre
	if not pagada:
		for k: String in DATOS[clase].costo:
			if guion.materiales.get(k, 0) < DATOS[clase].costo[k]:
				return {"madera": "No quedan tablones para otra barricada.", "leña": "No queda leña para otro caldero.",
						"vecinos": "No quedan familias que se animen a subir.", "pólvora": "No queda pólvora."}[k]
	return ""


func avanza(c: Comando, delta: float) -> bool:
	if estado == PERDIDA:
		return true
	if not pagada and estado == LIBRE:
		if not puede(c).is_empty():
			return true
		pagada = true
		for k: String in DATOS[clase].costo:
			guion.materiales[k] -= DATOS[clase].costo[k]
	_t_golpe -= delta
	if _t_golpe <= 0.0:
		_golpecito(c)
	if estado == LISTA:             # reparar
		vida = minf(1.0, vida + delta / 9.0)
		_mostrar_barricada(vida)
		return vida >= 1.0
	avance = minf(1.0, avance + delta / dura_para(c))
	_mostrar_avance()
	if avance >= 1.0:
		terminar(c)
		return true
	return false


func _golpecito(c: Comando) -> void:
	match clase:
		"zanja", "mina":
			_t_golpe = 1.15
			var p := c.global_position + (global_position - c.global_position).normalized() * 0.8
			juego.sonido.efecto("pala", p, 0.0, 0.1)
			juego.efectos.polvo(p + Vector3(0, 0.25, 0))
		"barricada":
			_t_golpe = 1.4
			juego.sonido.efecto(["cuerpo", "pico", "polvora"].pick_random(), global_position, -7.0, 0.2)
		"caldero":
			_t_golpe = 2.2
			juego.sonido.efecto("agua", global_position, -2.0, 0.1)
		"vecinos":
			_t_golpe = 99.0
			juego.sonido.efecto("puerta_abre", c.global_position, -4.0, 0.1)


func _mostrar_avance() -> void:
	match clase:
		"zanja":
			if _tapa:
				_tapa.position.y = -1.12 * avance
			if _monte:
				_monte.visible = avance > 0.12
				_monte.scale.y = clampf(avance, 0.05, 1.0)
		"barricada":
			_mostrar_barricada(avance)
		"mina":
			if _piezas.is_empty():
				_armar_mina()
			(_piezas[0] as Node3D).scale = Vector3.ONE * maxf(avance, 0.05)


## La termina `c` (o el guion, al cargar una partida: null).
func terminar(c: Comando = null) -> void:
	avance = 1.0
	pagada = true
	estado = LISTA
	vida = 1.0
	_mostrar_avance()
	match clase:
		"zanja":
			if _tapa:
				_tapa.visible = false
			juego.nav.estorbo(self, global_position, Vector2(0.95, 1.9) if _a_lo_ancho else Vector2(1.9, 0.95))
			_farol(Vector3(1.35, 0.42, -1.72) if _a_lo_ancho else Vector3(-1.72, 0.42, 1.35))
		"barricada":
			juego.nav.estorbo(self, global_position, Vector2(0.75, 2.3), rotation.y)
			_farol(Vector3(0.12, 0.98, -1.6))
		"caldero":
			_armar_caldero()
			_calentar(ESPERA_AGUA * 0.6)
			_subir_gente(1)
		"vecinos":
			_subir_gente(2)
			_armar_pila()
	if c:
		juego.sonido.efecto("papel", null, -8.0)
		guion.obra_lista(self, c)


# ------------------------------------------------------------------ lo que se ve
static var _mallas := {}


## Una pieza suelta del mismo mobiliario que usan las casas.
static func pieza(nombre: String) -> MeshInstance3D:
	if not _mallas.has(nombre):
		var escena: Node = (load("res://assets/piezas/%s.glb" % nombre) as PackedScene).instantiate()
		var malla := (escena.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.duplicate() as Mesh
		for i in malla.get_surface_count():
			var mo := malla.surface_get_material(i) as BaseMaterial3D
			malla.surface_set_material(i, Estilo.material_foto(mo) if mo.albedo_texture else Estilo.material_acuarela((Estilo.COLOR_REAL.get(mo.resource_name, mo.albedo_color) as Color).darkened(0.30), true, false, 0.0, mo.resource_name))
		_mallas[nombre] = malla
		escena.free()
	var mi := MeshInstance3D.new()
	mi.mesh = _mallas[nombre]
	return mi


static func tabla(largo: float, ancho := 0.24, grueso := 0.045, tono := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(ancho, grueso, largo)
	mi.mesh = b
	mi.material_override = Estilo.material_acuarela(Color(0.30, 0.205, 0.135).lightened(tono), true, false, 0.0, "madera")
	return mi


## Lo que sacaron de las casas, trabado de lado a lado: de acá para allá se pasa de a uno, por la vereda.
func _armar_barricada() -> void:
	var q := [      # pieza, dónde, giros (grados), tamaño
		["aparador", Vector3(0.10, 0.30, -1.35), Vector3(-90, 90, 0), 1.0], ["barril", Vector3(-0.15, 0, 0.35), Vector3(0, 20, 0), 1.0],
		["barril", Vector3(0.05, 0, 1.15), Vector3(0, 70, 0), 1.05], ["cajon", Vector3(0.35, 0, -0.30), Vector3(0, 84, 0), 1.1],
		["arcon", Vector3(0.0, 0, 2.0), Vector3(0, 82, 0), 1.05], ["mesa", Vector3(-0.42, 0.62, -1.0), Vector3(90, 90, 0), 1.0],
		["cama", Vector3(0.28, 0.35, 0.75), Vector3(-62, 90, 0), 0.85], ["cajon", Vector3(0.12, 0.62, -1.75), Vector3(4, 70, 0), 1.0],
		["barril", Vector3(0.05, 1.18, -0.55), Vector3(90, 12, 0), 0.8], ["sillon", Vector3(-0.05, 0.62, 1.85), Vector3(-104, 60, 14), 1.0],
		["cajon", Vector3(0.02, 0.86, 0.55), Vector3(-6, 98, 5), 0.95], ["banco", Vector3(-0.30, 0.92, 1.25), Vector3(170, 30, 8), 1.1],
		["rueca", Vector3(0.12, 0.86, -1.30), Vector3(0, 75, 72), 0.8],
	]
	for i in q.size():
		var p := pieza(q[i][0])
		p.position = q[i][1]
		p.rotation_degrees = q[i][2]
		p.scale = Vector3.ONE * float(q[i][3])
		_agregar_parte(p, (i + 0.6) / 18.0)
	for i in 5:
		var t := tabla([2.3, 2.7, 2.1, 2.5, 1.9][i], 0.25, 0.05, i * 0.03)
		t.position = [Vector3(-0.62, 0.62, -0.9), Vector3(-0.55, 0.85, 0.7), Vector3(-0.70, 0.42, 1.4), Vector3(0.55, 0.70, 0.2), Vector3(-0.60, 1.02, -0.1)][i]
		t.rotation_degrees = [Vector3(14, 3, 62), Vector3(-17, -4, 74), Vector3(9, 6, 58), Vector3(-10, 0, -66), Vector3(4, -7, 80)][i]
		_agregar_parte(t, (13.6 + i) / 18.0)
	_mostrar_barricada(0.0)


func _agregar_parte(n: Node3D, cuando: float) -> void:
	add_child(n)
	n.visible = false
	_partes.append([n, cuando, n.transform])


func _mostrar_barricada(k: float) -> void:
	for p: Array in _partes:
		var n: Node3D = p[0]
		var va: bool = k >= p[1]
		if va and not n.visible:          # cae en su lugar
			n.visible = true
			var fin: Transform3D = p[2]
			n.transform = fin.translated(Vector3(0, 0.35, 0))
			n.create_tween().tween_property(n, "position", fin.origin, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		elif not va and n.visible:
			n.visible = false
			if estado == LISTA:
				juego.efectos.polvo(n.global_position + Vector3(0, 0.2, 0))


## Un farol de mano arriba de la obra: marca el lugar y deja ver a los que llegan.
func _farol(donde: Vector3) -> void:
	var f := pieza("farol")
	f.position = donde
	add_child(f)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.70, 0.40)
	l.light_energy = 2.2
	l.omni_range = 7.5
	l.omni_attenuation = 1.1
	l.position = donde + Vector3(0, 0.75, 0)
	add_child(l)
	_faroles = [f, l]


func _armar_mina() -> void:
	var m := Node3D.new()
	add_child(m)
	var tierra := Estilo.material_acuarela(Color(0.30, 0.215, 0.145), true, false, 0.0, "tierra")
	for d: Array in [[Vector3(0, -0.02, 0), Vector3(1.15, 0.34, 0.95)], [Vector3(0.45, -0.03, 0.30), Vector3(0.62, 0.22, 0.55)], [Vector3(-0.42, -0.03, -0.26), Vector3(0.58, 0.20, 0.62)]]:
		var mi := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.5
		s.height = 1.0
		mi.mesh = s
		mi.material_override = tierra
		mi.position = d[0]
		mi.scale = d[1]
		m.add_child(mi)
	var b := pieza("barril")
	b.position = Vector3(0.04, -0.42, 0.02)
	b.rotation_degrees = Vector3(12, 0, 9)
	b.scale = Vector3.ONE * 0.75
	m.add_child(b)
	_piezas.append(m)


func _armar_caldero() -> void:
	var c := (load("res://assets/piezas_obra/caldero.glb") as PackedScene).instantiate() as Node3D
	Estilo.aplicar(c, true)
	c.position = frente * 0.02
	c.rotation.y = atan2(frente.x, frente.z)
	add_child(c)
	_olla = c.find_child("olla*", true, false)
	_fuego = OmniLight3D.new()
	_fuego.light_color = Color(1.0, 0.55, 0.22)
	_fuego.omni_range = 4.5
	_fuego.light_energy = 1.6
	_fuego.position = Vector3(0, 0.35, 0)
	add_child(_fuego)
	var llama := juego.efectos._particulas(14, 0.30, Color(1.0, 0.55, 0.18, 0.9), true) as CPUParticles3D
	llama.lifetime = 0.55
	llama.position = Vector3(0, 0.18, 0)
	llama.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	llama.emission_sphere_radius = 0.17
	llama.direction = Vector3.UP
	llama.spread = 14.0
	llama.gravity = Vector3(0, 1.2, 0)
	llama.initial_velocity_min = 0.3
	llama.initial_velocity_max = 0.7
	add_child(llama)
	_vapor = juego.efectos._particulas(12, 0.55, Color(0.90, 0.92, 0.95, 0.40))
	_vapor.lifetime = 1.8
	_vapor.position = Vector3(0, 1.0, 0)
	_vapor.direction = Vector3.UP
	_vapor.spread = 16.0
	_vapor.gravity = Vector3(0.12, 0.15, 0)
	_vapor.initial_velocity_min = 0.35
	_vapor.initial_velocity_max = 0.65
	add_child(_vapor)


## Lo que juntaron para tirar: tejas y cascotes contra el pretil.
func _armar_pila() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash(id)
	for i in 26:
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		var teja := i % 3 != 0
		b.size = Vector3(0.30, 0.045, 0.20) if teja else Vector3(0.17, 0.13, 0.15)
		mi.mesh = b
		mi.material_override = Estilo.material_acuarela(Color(0.56, 0.32, 0.21) if teja else Color(0.42, 0.39, 0.34), true, false, 0.0, "teja" if teja else "piedra")
		var lado := Vector3(frente.z, 0, frente.x)
		mi.position = frente * r.randf_range(-0.02, 0.22) + lado * r.randf_range(-0.42, 0.42) + Vector3(0, 0.03 + 0.05 * int(i / 6.0), 0)
		mi.rotation = Vector3(r.randf_range(-0.2, 0.2), r.randf() * TAU, r.randf_range(-0.2, 0.2))
		add_child(mi)


func _subir_gente(n: int) -> void:
	var lado := Vector3(frente.z, 0, frente.x)
	for i in n:
		var v := Vecino.new()
		v.process_mode = Node.PROCESS_MODE_PAUSABLE
		juego.add_child(v)
		var mujer := clase == "caldero" or (i + absi(hash(id))) % 2 == 0
		v.preparar(juego, "res://assets/personajes/%s.glb" % ("vecina" if mujer else "vecino"), 0.95 if mujer else 1.0)
		v.frente = frente
		v.meta = global_position + lado * (0.95 if clase == "caldero" else (0.85 if i == 0 else -0.85)) + frente * (0.10 if clase == "caldero" else 0.0)
		v.global_position = v.meta - frente * 3.2 + lado * randf_range(-0.5, 0.5)
		gente.append(v)


# ------------------------------------------------------------------ usarla
## ¿Se usa con un clic, sin mandar a nadie?
func directa() -> bool:
	return estado == LISTA and clase in ["vecinos", "caldero", "mina"]


func _calentar(seg: float) -> void:
	espera = seg
	espera_max = seg


## Da la orden. Devuelve por qué no, o vacío.
func orden() -> String:
	if guion.fase != "combate":
		return {"vecinos": "Están listos en la azotea. Cuando pase la columna, un clic y tiran todos juntos.",
				"caldero": "El agua se está calentando. Cuando pasen por abajo, un clic la vuelca.",
				"mina": "La mecha está puesta. Cuando la columna pise la bocacalle, un clic la enciende."}[clase]
	if espera > 0.0:
		return {"vecinos": "Están juntando más tejas (%d s).", "caldero": "El agua todavía no hierve (%d s).", "mina": "Ya está encendida (%d s)."}[clase] % ceili(espera)
	match clase:
		"vecinos":
			return salva()
		"caldero":
			return volcar()
	_mecha = 1.3
	_calentar(1.3)
	juego.sonido.efecto("cebar", global_position, 2.0)
	juego.sonido.efecto("sospecha", null, -6.0)
	return ""


func salva() -> String:
	if gente.is_empty():
		return "Ahí ya no queda nadie."
	if cubiertos > 0.0:
		return "Les están tirando: que asomen cuando pare."
	var blancos: Array = guion.a_tiro(global_position, ALCANCE_VECINOS)
	if blancos.is_empty():
		return "Todavía no hay nadie a tiro."
	_calentar(ESPERA_SALVA)
	for i in gente.size():
		gente[i].tirar([blancos[i % blancos.size()], blancos[(i + gente.size()) % blancos.size()]], i * 0.12, func(f): guion.golpe(f, 0.46, 3.0, self))
	return ""


func volcar() -> String:
	if gente.is_empty():
		return "Ahí ya no queda nadie."
	var p := global_position + frente * 2.3
	p.y = 0.0
	if guion.a_tiro(p, ALCANCE_AGUA).is_empty():
		return "Esperá a que pasen por debajo."
	_calentar(ESPERA_AGUA)
	gente[0].volcar()
	juego.stats["calderos"] = juego.stats.get("calderos", 0) + 1
	var tw := create_tween()
	var eje := Vector3(1, 0, 0)
	tw.tween_interval(0.45)
	tw.tween_property(_olla, "rotation", eje * 1.9, 0.35)
	tw.tween_callback(func():
		_chorro(p)
		juego.sonido.efecto("agua", global_position, 6.0, 0.05)
		juego.sonido.efecto("chapuzon", p, 0.0, 0.1))
	tw.tween_interval(0.32)
	tw.tween_callback(func():
		for f in guion.a_tiro(p, ALCANCE_AGUA):
			guion.golpe(f, 0.62, 6.0, self))
	tw.tween_interval(0.5)
	tw.tween_property(_olla, "rotation", Vector3.ZERO, 0.8)
	return ""


func _chorro(p: Vector3) -> void:
	var c := juego.efectos._particulas(70, 0.11, Color(0.80, 0.86, 0.92, 0.75)) as CPUParticles3D
	c.one_shot = true
	c.explosiveness = 0.35
	c.lifetime = 0.85
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	c.emission_sphere_radius = 0.28
	c.direction = frente
	c.spread = 20.0
	c.initial_velocity_min = 1.6
	c.initial_velocity_max = 3.4
	c.gravity = Vector3(0, -9.8, 0)
	juego.efectos.add_child(c)
	c.global_position = global_position + frente * 0.75 + Vector3(0, 0.75, 0)
	c.emitting = true
	var v := juego.efectos._particulas(34, 1.5, Color(0.92, 0.94, 0.97, 0.5)) as CPUParticles3D
	v.one_shot = true
	v.explosiveness = 0.7
	v.lifetime = 2.6
	v.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	v.emission_sphere_radius = 1.3
	v.direction = Vector3.UP
	v.spread = 50.0
	v.initial_velocity_min = 0.4
	v.initial_velocity_max = 1.5
	v.gravity = Vector3(0.1, 0.3, 0)
	juego.efectos.add_child(v)
	v.global_position = p + Vector3(0, 0.3, 0)
	v.emitting = true
	get_tree().create_timer(4.0).timeout.connect(func():
		for n: Node in [c, v]:
			if is_instance_valid(n):
				n.queue_free())


## Les tiran desde la calle: se agachan atrás del pretil; si asomaban, alguno sale lastimado.
func recibir_descarga() -> void:
	if gente.is_empty():
		return
	if cubiertos <= 0.0 and randf() < guion.riesgo_vecinos():
		var v: Vecino = gente.pop_back()
		v.lastimar()
		guion.vecino_herido(self)
	cubiertos = 5.0
	for v in gente:
		v.cubierto = 5.0


## Golpes de culata (o un barril que estalla al lado).
func castigar(cuanto: float) -> void:
	if clase != "barricada" or estado != LISTA:
		return
	vida -= cuanto
	_mostrar_barricada(clampf(vida, 0.0, 1.0))
	if vida <= 0.0:
		estado = PERDIDA
		juego.nav.estorbo(self)
		juego.escombros.volar(global_position, 0.45)
		juego.escombros.volar(global_position + (Vector3(0, 0, 1.2) if _a_lo_ancho else Vector3(1.2, 0, 0)), 0.3)
		juego.sonido.efecto("cuerpo", global_position, 5.0, 0.1)
		juego.sonido.efecto("explosion", global_position, -14.0, 0.2)
		juego.camara.sacudir(0.25)
		_mostrar_barricada(-1.0)
		for n: Node3D in _faroles:
			n.visible = false
		guion.barricada_rota(self)


func _process(delta: float) -> void:
	espera = maxf(0.0, espera - delta)
	cubiertos = maxf(0.0, cubiertos - delta)
	if _fuego:
		var t := Time.get_ticks_msec() * 0.001 + celda.x
		_fuego.light_energy = 1.6 + sin(t * 11.0) * 0.25 + sin(t * 27.0) * 0.18
		_vapor.emitting = espera < 6.0
	if _mecha > 0.0:
		_mecha -= delta
		if _mecha <= 0.0:
			_mecha = -1.0
			estado = PERDIDA
			for n: Node3D in _piezas:
				n.visible = false
			guion.reventar_mina(self, RADIO_MINA)
	# mientras no hay orden, cada tanto tiran por su cuenta y casi nunca aciertan
	if clase == "vecinos" and estado == LISTA and guion.fase == "combate" and cubiertos <= 0.0 and not gente.is_empty():
		_t_solos -= delta
		if _t_solos <= 0.0:
			_t_solos = randf_range(4.0, 7.0)
			var b: Array = guion.a_tiro(global_position, ALCANCE_VECINOS)
			var v: Vecino = gente.pick_random()
			if not b.is_empty() and v.libre():
				v.tirar([b[0]], 0.0, func(f): guion.golpe(f, 0.16, 1.5, self))


func guardado() -> Dictionary:
	return {"id": id, "estado": estado, "avance": avance, "pagada": pagada}


func restaurar(d: Dictionary) -> void:
	pagada = d.pagada
	if int(d.estado) == LISTA:
		terminar()
	else:
		avance = d.avance
		if avance > 0.0:
			_mostrar_avance()
