extends Node3D
## Orquesta la misión: arma el mundo desde el archivo de misión, maneja las fases
## (título, intro, briefing, juego, final), recibe las órdenes del jugador y decide
## victoria o derrota.

const ALTURA_CORTE := 1.55       # a esta altura se cortan los muros del edificio donde está el comando
const LUZ_FAROL := 4.6
const DUR_CAMPANAS := 8.0
const ENTRE_CAMPANAS := 38.0
const TAPA_CAMPANAS := 0.3          # el ruido de cavar se oye a esta fracción con campanas
const COLORES_RUIDO := {
	"cavar": Color(0.95, 0.75, 0.35), "plantar": Color(0.95, 0.45, 0.25),
	"silbido": Color(0.7, 0.85, 1.0), "piedra": Color(0.85, 0.85, 0.8),
	"perro": Color(1.0, 0.55, 0.4), "gallina": Color(1.0, 0.75, 0.45), "grito": Color(1.0, 0.4, 0.3),
	"explosion": Color(1.0, 0.62, 0.25), "remo": Color(0.55, 0.85, 0.95),
	"golpe": Color(0.95, 0.6, 0.45), "disparo": Color(1.0, 0.3, 0.2),
}
const DUR_ALARMA := 45.0
const RUTA_GUARDADO := "user://partida.json"
## Fácil, Normal, Difícil
const DIFICULTADES := [
	{"nombre": "Fácil", "vision": 0.7, "oido": 0.85, "heridas": 3, "inconsciente": 60.0, "apuntar": 1.9, "refuerzos": 1},
	{"nombre": "Normal", "vision": 1.0, "oido": 1.0, "heridas": 2, "inconsciente": 40.0, "apuntar": 1.3, "refuerzos": 2},
	{"nombre": "Difícil", "vision": 1.35, "oido": 1.15, "heridas": 1, "inconsciente": 28.0, "apuntar": 0.95, "refuerzos": 3},
]

static var dificultad := 1
static var cual := "las_minas"          # la misión que se juega
static var _directo := false            # viene de ganar la anterior: sin pasar por el título
const MISIONES := ["las_minas", "el_rio", "la_defensa"]
static var _pendiente := {}            # partida a restaurar después de recargar la escena

var guion: Guion
var rendimiento: Rendimiento
var cuadrilla: Cuadrilla
var guia: Guia
var via := ""                         # por dónde entró la pólvora: mina, techo o carro
var sogas: Array = []                 # [{a, b, tendida, malla}]
var mision: Mision
var nav: Navegacion
var comandos: Array[Comando] = []
var guardias: Array[Guardia] = []
var sereno: Sereno
var seleccionado: Comando
var modo := ""
var fase := "titulo"                 # titulo, intro, briefing, juego, final
var vista_sub := false
var nivel_vista := Mision.Capa.SUPERFICIE as int
var _capa_elegido := 0
var _edificios: Array = []
var _azotea := 0.0
var luz_ambiente := 0.40               # de noche; en la defensa va amaneciendo
var penumbra_azotea := 1.0       # cuánto se apaga la calle al mirar los techos
var brillo_faroles := 1.0
var _humos: Array[Node3D] = []
var _ocultos := {}
var _t_ocultos := 0.0
var llego_objetivo := false
var carga_lista := false
var terminado := false
var victoria := false
var empezado := false
var veces_oido := 0
var t_juego := 0.0
var campanas := 0.0                  # segundos que le quedan sonando
var t_campana := 18.0                # hasta la próxima
var celdas_con_campanas := 0
var camara: CamaraTactica
var hud: Hud
var sonido: Sonido
var subsuelo: Subsuelo
var efectos: Efectos
var clima: Clima
var _env: Environment
var _luna: DirectionalLight3D
var _faroles: Array[OmniLight3D] = []
var faroles: Array = []               # [{celda, luz, vidrio, halo, encendido, roto, nivel}]
var luces: Luces                       # cuánta luz llega a cada punto de la calle
var ventanas_luz: Array = []          # [[posición xz, dirección xz]]
var _ruidos_sub: Array = []
var _ultimo_clic := -10.0
var _t_aviso_oido := 0.0
var _t_confirmar := 0.0
var _t_voz_aviso := 0.0
var _saltar := false
var _primera_campana := true
var pos_carga := Vector3.ZERO
var _consejos := {}
var _t := 0.0
## sistemas al estilo Commandos
var grupo: Array[Comando] = []         # selección múltiple (el primero es `seleccionado`)
var alarma_activa := false
var t_alarma := 0.0
var refuerzos_llamados := 0
var campana_pedida := false
var stats := {"noqueados": 0, "atados": 0, "cuerpos_escondidos": 0, "cuerpos_descubiertos": 0,
		"heridas": 0, "alarmas": 0, "guardados": 0, "distracciones": 0, "senuelos": 0, "revisados": 0, "faroles": 0, "explosiones": 0,
		"llamados": 0, "dormidos": 0, "escuchados": 0}
var carros: Array[Carro] = []
var botes: Array[Bote] = []
var polvorines: Array[Polvora] = []
var canones: Array[Canon] = []
var t_aturdidos := 0.0                # después de una explosión zumban los oídos: se oye la mitad
var escondites := {}                   # Vector2i -> Node (o null si está libre)
var huellas: Array = []                # [{id, pos, edad, hondas}]
var trampas := {}                     # celda -> Trampilla
var senuelos: Array = []               # [{tipo, pos, nodo, reservado, tomado}]
var orden_leida := false               # la orden de guardia del oficial: se ven todas las rondas
var plan := {}                         # Comando -> {tipo, arg, marca}
var guardia_hover: Guardia = null
var guardia_fijado: Guardia = null      # el último que se miró: su cono queda un rato
var _t_fijado := 0.0
var mostrar_todo := false              # Alt: escondites, trampillas, rutas
var _id_huella := 0
var _arrastre_desde := Vector2.ZERO
var _arrastrando := false
var _ruta_mi: MeshInstance3D
var _ruta_malla := ImmediateMesh.new()
var _ruta_mat: StandardMaterial3D
var _marcas: Node3D
var _caminos_patrulla := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mision = Mision.cargar("res://misiones/%s.txt" % cual)
	guion = Guion.de(cual)
	guion.juego = self
	Entorno.de_dia = guion.de_dia()
	RenderingServer.global_shader_parameter_set("dia", 1.0 if Entorno.de_dia else 0.0)
	cuadrilla = Cuadrilla.new(self)
	nav = Navegacion.new(mision)
	sonido = Sonido.new()
	add_child(sonido)
	_entorno()
	var nivel: Node3D = (load(ruta_nivel()) as PackedScene).instantiate()
	Estilo.aplicar(nivel, true)
	add_child(nivel)
	_piezas_del_nivel()
	# las casas de alrededor: solo muros y techos hacen sombra; rejas, molduras y marcos no se notan y cuestan
	for n in nivel.find_children("ciudad_*", "MeshInstance3D", true, false):
		if not (n.name.begins_with("ciudad_cal") or n.name.begins_with("ciudad_teja")):
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_resplandores(nivel)
	subsuelo = Subsuelo.new()
	subsuelo.preparar(mision)
	subsuelo.visible = false
	_preparar_edificios()
	add_child(subsuelo)
	efectos = Efectos.new()
	efectos.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(efectos)
	camara = CamaraTactica.new()
	camara.limites = guion.limites()
	add_child(camara)
	camara.hay_panel = func() -> bool: return hud != null and (hud.menu.visible or hud.plano_caja != null or hud.ayuda_visible)
	var gestos := Gestos.new()
	gestos.camara = camara
	add_child(gestos)
	var oyente := AudioListener3D.new()
	camara.add_child(oyente)
	oyente.make_current()
	_crear_unidades()
	for e in mision.escondites():
		escondites[e] = null
	_preparar_sogas()
	_cosas_de_la_calle()
	_vecindario()
	luces = Luces.new()
	add_child(luces)
	luces.preparar(self)
	_preparar_marcas()
	_posproceso()
	rendimiento = Rendimiento.new()
	add_child(rendimiento)
	calidad = Ajustes.leer("video", "calidad", calidad)
	calidad_auto = Ajustes.leer("video", "auto", calidad_auto)
	rendimiento.preparar(self)
	poner_calidad(calidad)
	hud = Hud.new()
	add_child(hud)
	hud.construir(self)
	guia = Guia.new()
	add_child(guia)
	guia.preparar(self)
	hud.seleccionar.connect(func(id): _elegir(_comando(id)))
	hud.habilidad.connect(usar_habilidad)
	hud.alternar_vista.connect(_siguiente_nivel)
	hud.alternar_pausa.connect(alternar_pausa)
	hud.empezar.connect(_empezar)
	hud.reintentar.connect(reiniciar)
	hud.jugar.connect(_jugar)
	hud.continuar.connect(_cerrar_menu)
	seleccionar(comandos[0])
	camara.centrar_en(guion.centro_inicio())
	sonido.juego_ambiente = guion.ambiente()
	sonido.ambiente()
	clima = Clima.new()
	add_child(clima)
	clima.preparar(self)
	clima.cambio.connect(_cambio_de_clima)
	if not guion.hay_lluvia():
		clima.fuerza = 0.0
		clima.escampar()
	if not _pendiente.is_empty():
		_aplicar_guardado.call_deferred(_pendiente)
		_pendiente = {}
	elif OS.get_environment("RECONQUISTA_SIN_INTRO") == "1":
		_empezar()
	else:
		_modo_titulo()
		if _directo:
			_directo = false
			_jugar.call_deferred()


static func ruta_nivel() -> String:
	return "res://assets/niveles/%s.glb" % cual


## Piezas escaneadas (barriles, muebles, cañón, macetas): una MultiMesh por pieza y por sector.
func _piezas_del_nivel() -> void:
	var datos: Array = JSON.parse_string(FileAccess.get_file_as_string(ruta_nivel().get_basename() + "_piezas.json"))
	var grupos := {}
	for d: Dictionary in datos:
		var p: Array = d.p
		var clave := "%s|%d|%d" % [d.n, floori(p[0] / 18.0), floori(p[2] / 18.0)]
		if not grupos.has(clave):
			grupos[clave] = []
		var b := Basis(Vector3.UP, d.r).scaled_local(Vector3(d.e[0], d.e[1], d.e[0]))
		(grupos[clave] as Array).append(Transform3D(b, Vector3(p[0], p[1], p[2])))
	var mallas := {}
	for clave: String in grupos:
		var nombre := clave.get_slice("|", 0)
		if not mallas.has(nombre):
			var escena: Node = (load("res://assets/piezas/%s.glb" % nombre) as PackedScene).instantiate()
			var origen := escena.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
			var malla := origen.mesh.duplicate() as Mesh
			for i in malla.get_surface_count():
				var mo := malla.surface_get_material(i) as BaseMaterial3D
				# las modeladas acá usan la textura del mismo material que el nivel; las escaneadas traen la suya
				malla.surface_set_material(i, Estilo.material_foto(mo) if mo.albedo_texture else Estilo.material_acuarela((Estilo.COLOR_REAL.get(mo.resource_name, mo.albedo_color) as Color).darkened(0.30), true, false, 0.0, mo.resource_name))
			mallas[nombre] = malla
			escena.free()
		var ts: Array = grupos[clave]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mallas[nombre]
		mm.instance_count = ts.size()
		for i in ts.size():
			mm.set_instance_transform(i, ts[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		add_child(mi)


func _entorno() -> void:
	_env = Entorno.crear()
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	if Entorno.moderno():
		RenderingServer.global_shader_parameter_set("moderno", 1.0)
		if not Entorno.de_dia:
			Entorno.bruma(self)
	_luna = DirectionalLight3D.new()
	_luna.light_color = Color(0.70, 0.81, 1.0)
	_luna.light_energy = 0.72
	_luna.shadow_enabled = true
	_luna.shadow_opacity = 0.9
	_luna.shadow_bias = 0.09
	_luna.shadow_normal_bias = 3.4
	_luna.shadow_blur = 1.8
	_luna.directional_shadow_max_distance = 80.0
	if not Entorno.moderno():
		# en la web, una sola pasada de sombra y mallas livianas a la distancia
		_luna.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		get_viewport().mesh_lod_threshold = 3.0
	_luna.rotation_degrees = Vector3(-52, -35, 0)
	if Entorno.moderno():
		Entorno.luna(_luna)
	add_child(_luna)
	if Entorno.de_dia:
		Entorno.sol(_luna)
	for f in mision.faroles:
		_crear_farol(f)
	_velas_interiores()
	_antorchas_porton()


## Un farol de la calle: vidrio, llama, luz con sombras y halo. Se puede apagar (agua o piedrazo).
func _crear_farol(f: Vector2i) -> void:
	var base := Vector3(f.x + 0.5, 3.0, f.y + 0.5)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.70, 0.40)
	l.light_energy = LUZ_FAROL
	l.omni_range = 10.5
	l.omni_attenuation = 1.15
	l.shadow_enabled = true
	l.shadow_bias = 0.09
	l.shadow_normal_bias = 2.4
	l.shadow_blur = 2.2
	l.position = base + Vector3(0, 0.05, 0)
	if Entorno.moderno():
		Entorno.farol(l)
	add_child(l)
	var vidrio := MeshInstance3D.new()
	var caja := BoxMesh.new()
	caja.size = Vector3(0.24, 0.38, 0.24)
	vidrio.mesh = caja
	vidrio.position = base + Vector3(0, 0.05, 0)
	vidrio.material_override = _material_llama()
	vidrio.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(vidrio)
	var halo := _halo(base + Vector3(0, 0.05, 0), 3.4, 0.42)
	_faroles.append(l)
	faroles.append({"celda": f, "luz": l, "vidrio": vidrio, "halo": halo, "encendido": true, "roto": false, "nivel": 1.0})


func _material_llama() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.78, 0.42) * 2.2
	return m


func _halo(pos: Vector3, diametro: float, fuerza: float, color := Color(1.0, 0.66, 0.32)) -> MeshInstance3D:
	if Entorno.moderno():
		fuerza *= 0.45          # el resto del halo lo pone la bruma de verdad
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * diametro
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/halo.gdshader")
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("fuerza", fuerza)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	add_child(mi)
	return mi


## Las ventanas encendidas (marcadas en Blender) tiran su cuadro de luz sobre la calle.
func _resplandores(nivel: Node3D) -> void:
	var i := 0
	for n in nivel.find_children("resplandor_*", "Node3D", true, false):
		var p: Vector3 = (n as Node3D).position
		var d: Vector3 = (n as Node3D).basis.x
		ventanas_luz.append([Vector2(p.x, p.z), Vector2(d.x, d.z)])
		var mi := MeshInstance3D.new()
		var pl := PlaneMesh.new()
		pl.size = Vector2(2.6, 3.4)
		mi.mesh = pl
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/resplandor.gdshader")
		m.set_shader_parameter("fase", i * 1.3)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(p.x, 0.1, p.z) + d * 1.72
		mi.rotation.y = atan2(d.x, d.z)
		add_child(mi)
		i += 1


## Dos antorchas a los lados del portón del cuartel: la luz que más se ve en la cuadra.
func _antorchas_porton() -> void:
	var xs: Array[int] = []
	var yp := 0
	for y in mision.alto:
		for x in mision.ancho:
			if mision.sup(x, y) == "G":
				xs.append(x)
				yp = y
	if xs.is_empty():
		return
	for x in [xs.min() - 1, xs.max() + 1]:
		var pos := Vector3(x + 0.5, 2.3, yp + 0.5 + Mision.MEDIO_MURO + 0.15)
		var palo := MeshInstance3D.new()
		var cil := CylinderMesh.new()
		cil.top_radius = 0.05
		cil.bottom_radius = 0.035
		cil.height = 0.6
		palo.mesh = cil
		palo.position = pos + Vector3(0, -0.3, -0.05)
		palo.rotation_degrees.x = 20.0
		palo.material_override = Estilo.material_acuarela(Color(0.3, 0.2, 0.12), true)
		add_child(palo)
		var llama := MeshInstance3D.new()
		var lam := QuadMesh.new()
		lam.size = Vector2(0.34, 0.62)
		llama.mesh = lam
		llama.position = pos + Vector3(0, 0.2, 0.05)
		llama.material_override = _mat_llama()
		llama.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(llama)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.55, 0.22)
		l.light_energy = 1.8
		l.omni_range = 6.5
		l.omni_attenuation = 1.5
		l.position = pos + Vector3(0, 0.3, 0.35)
		if Entorno.moderno():
			Entorno.farol(l)
			l.shadow_enabled = true
		add_child(l)
		_halo(pos + Vector3(0, 0.15, 0.1), 2.6, 0.4, Color(1.0, 0.5, 0.2))
		_antorchas.append([l, llama])


var _antorchas: Array = []
var _llama: ShaderMaterial


func _mat_llama() -> ShaderMaterial:
	if _llama == null:
		_llama = ShaderMaterial.new()
		_llama.shader = preload("res://shaders/llama.gdshader")
	return _llama


## Una vela o un candil por casa: los interiores tibios se ven al abrir el corte.
var _velas: Array[OmniLight3D] = []


func _velas_interiores() -> void:
	var tomadas := {}
	for y in mision.alto:
		for x in mision.ancho:
			var ch := mision.sup(x, y)
			if ch != "m" and ch != "o":
				continue
			var casa := x / 9 + 100 * (y / 15)
			if tomadas.has(casa):
				continue
			tomadas[casa] = true
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.6, 0.28)
			l.light_energy = 1.5
			l.omni_range = 5.0
			l.omni_attenuation = 1.6
			l.position = Vector3(x + 1.0, 1.35, y + 0.5)
			if Entorno.moderno():
				Entorno.calida(l)
			add_child(l)
			_velas.append(l)


var _mat_tinta: ShaderMaterial


func _posproceso() -> void:
	# en el navegador la oclusión la hace un cuadrado que tapa la pantalla y lee la profundidad; en PC, el motor
	var cuad := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	cuad.mesh = q
	cuad.extra_cull_margin = 16384.0
	cuad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat_tinta = ShaderMaterial.new()
	_mat_tinta.shader = preload("res://shaders/tinta.gdshader")
	_mat_tinta.render_priority = Material.RENDER_PRIORITY_MIN      # antes que conos, humo y lluvia
	cuad.material_override = _mat_tinta
	camara.camara.add_child(cuad)
	cuad.position = Vector3(0, 0, -10)
	cuad.visible = not Entorno.moderno()
	var capa := CanvasLayer.new()
	capa.layer = 1
	add_child(capa)
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/papel.gdshader")
	r.material = mat
	capa.add_child(r)


func _crear_unidades() -> void:
	var modelos := {"bautista": "res://assets/personajes/pocero.glb", "benito": "res://assets/personajes/aguatero.glb",
			"rufina": "res://assets/personajes/pulpera.glb"}
	for d in mision.comandos:
		var c := Comando.new()
		c.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(c)
		c.configurar(d)
		c.preparar(self, modelos[d.id], {"benito": 0.86, "rufina": 0.94}.get(d.id, 1.0))
		Estilo.silueta(c.modelo, Color(0.45, 0.85, 1.0, 0.6))
		c.global_position = nav.acomodar(c.perfil, Mision.celda_a_mundo(Vector3i(d.x, d.y, d.capa)))
		c.fijar_heridas(dif("heridas"))
		comandos.append(c)
		c.add_child(_anillo_seleccion())
	for d in mision.botes:
		var b := Bote.new()
		b.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(b)
		b.configurar(self, d)
		b.casco.add_child(_anillo_seleccion())
		var aro := b.casco.get_node("Seleccion") as MeshInstance3D
		aro.mesh = _aro_de_bote()
		aro.scale = Vector3.ONE
		(aro.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
		aro.position.y = 0.06
		botes.append(b)
	for d in guion.dotacion(mision.guardias):
		_crear_guardia(d)


func _crear_guardia(d: Dictionary) -> Guardia:
	var g: Guardia = Lancha.new() if d.get("lancha", false) else (Dragon.new() if d.get("jinete", false) else Guardia.new())
	g.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(g)
	# dos infantes distintos que se alternan: la guarnición no es un ejército de clones
	var ruta := "res://assets/personajes/oficial.glb" if d.get("oficial", false) else ("res://assets/personajes/soldado_b.glb" if guardias.size() % 2 == 1 else "res://assets/personajes/soldado.glb")
	if g is Dragon:
		ruta = "res://assets/personajes/dragon.glb"
	g.preparar(self, ruta, 1.04 if d.get("oficial", false) else 1.0)
	Estilo.silueta(g.modelo, Color(1.0, 0.25, 0.18, 0.5))
	g.configurar(d)
	guardias.append(g)
	var cono := ConoVision.new()
	cono.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(cono)
	cono.preparar(g, mision)
	return g


## Lo que se puede usar en la calle: el carro del aguatero, la pólvora del regimiento y su cañón.
func _cosas_de_la_calle() -> void:
	for c in mision.celdas_con("c"):
		if mision.sup(c.x - 1, c.y) != "c" and mision.sup(c.x + 1, c.y) != "c":
			var carro := Carro.new()
			carro.process_mode = Node.PROCESS_MODE_PAUSABLE
			add_child(carro)
			carro.preparar(self, c)
			carros.append(carro)
	for c in mision.celdas_con("p"):
		var p := Polvora.new()
		p.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(p)
		p.preparar(self, c)
		polvorines.append(p)
	for c in mision.celdas_con("n"):
		var k := Canon.new()
		k.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(k)
		k.preparar(self, c)
		canones.append(k)


func _mas_cerca(cosas: Array, p: Vector3, radio: float) -> Node3D:
	var mejor: Node3D = null
	for n: Node3D in cosas:
		var d := Vector2(n.position.x - p.x, n.position.z - p.z).length()
		if d < radio:
			radio = d
			mejor = n
	return mejor


func carro_cerca(p: Vector3) -> Carro:
	return _mas_cerca(carros, p, 14.0) as Carro


## El carro parado al que Bautista le puede meter el barril.
func _carro_para_polvora(p: Vector3) -> Carro:
	if carga_lista:
		return null
	return _mas_cerca(carros.filter(func(x): return x.lleva == null and not x.polvora and not mision.cuartel.has_point(x.celda)), p, 9.0) as Carro


## La calle, frente al portón por donde se entró.
func salida_del_cuartel() -> Vector3i:
	return Vector3i(mision.portones()[0].x, mision.cuartel.end.y + 1, Mision.Capa.SUPERFICIE)


func carro_con_polvora() -> bool:
	return carros.any(func(x): return x.polvora)


func polvora_cerca(p: Vector3) -> Polvora:
	return _mas_cerca(polvorines.filter(func(x): return not x.encendida and not x.gastada), p, 12.0) as Polvora


func canon_cerca(p: Vector3) -> Canon:
	return _mas_cerca(canones.filter(func(x): return not x.gastado), p, 12.0) as Canon


## Una celda de la calle que se ocupa o se libera.
func cambiar_celda_calle(c: Vector2i, letra: String) -> void:
	mision.cambiar_superficie(c, letra)
	nav.rehacer_calle(c.x, c.y)


func tomo_el_carro(c: Carro) -> void:
	sonido.efecto("trampilla", c.position, -10.0, 0.2)
	if c.pasajero() != null:
		_consejo("carro_lleno_" + ("polvora" if c.polvora else "gente"), "La pólvora va adentro. Entrá por el portón caminando: para el centinela, sos el que trae el agua." if c.polvora else "Va cargado. Con el carro y caminando tranquilo, ni el oficial desconfía de Benito.", 5.0)
	else:
		_consejo("carro_vacio", "Con el carro ni el oficial desconfía de Benito. Soltalo (N) y escondé adentro a Bautista o a un soldado: viajan sin que los vean.", 6.5)


## Estalla la pólvora o cae una bala: aturde, apaga faroles y todos corren a ver.
func detonar(pos: Vector3, radio: float, k: float) -> void:
	stats.explosiones += 1
	efectos.explosion(pos, k * 0.55)
	efectos.quemado(pos, radio * 0.75)
	escombros.volar(pos, k)
	sonido.efecto("explosion", pos, 4.0 if k > 0.8 else 0.0, 0.08)
	camara.sacudir(1.2 * k)
	var resuelto := guion.estallo(pos, radio)
	for g in guardias:
		if not resuelto and g.activo() and absf(g.global_position.y - pos.y) < 1.5 and Vector2(g.global_position.x - pos.x, g.global_position.z - pos.z).length() <= radio:
			g.noquear()
			g.volar(pos, 2.4 * k)
			stats.noqueados += 1
	for c in comandos:
		if c.capa() == Mision.Capa.SUPERFICIE and Vector2(c.global_position.x - pos.x, c.global_position.z - pos.z).length() <= radio * 0.85:
			if c.escondido():
				c.salir_del_escondite()
			herir(c, null)
	if terminado:
		return
	for i in faroles.size():
		var f: Dictionary = faroles[i]
		if f.encendido and Vector2(f.celda.x + 0.5 - pos.x, f.celda.y + 0.5 - pos.z).length() <= radio + 2.5:
			f.encendido = false
			_animar_farol(i, 0.0, 0.05)
	for p in polvorines:
		if not p.gastada and p.position.distance_to(pos) <= radio and p.position.distance_to(pos) > 0.1:
			if not p.encendida:
				p.encender()
			p.t = minf(p.t, 0.35)
	emitir_ruido(pos, 26.0 if k > 0.8 else 20.0, "explosion", false)
	t_aturdidos = 14.0
	_consejo("explosion", "Todos corren a ver qué estalló, y por un rato les zumban los oídos: es el momento.", 5.0)


var bandada: Bandada = null
var escombros: Escombros = null


## El barrio: sereno, perro, humo de las chimeneas y la bandera inglesa.
func _vecindario() -> void:
	if mision.sereno.size() >= 2:
		sereno = Sereno.new()
		sereno.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(sereno)
		var ruta := "res://assets/personajes/sereno.glb"
		sereno.preparar(self, ruta if ResourceLoader.exists(ruta) else "res://assets/personajes/aguatero.glb")
		sereno.configurar(mision.sereno)
		Estilo.silueta(sereno.modelo, Color(1.0, 0.8, 0.3, 0.4))
	for p in mision.perros:
		var perro := Perro.new()
		perro.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(perro)
		perro.preparar(self, p)
	escombros = Escombros.new()
	escombros.mision = mision
	escombros.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(escombros)
	for y in mision.alto:
		for x in mision.ancho:
			if mision.sup(x, y) == "D":
				var hoja := Puerta.new()
				hoja.process_mode = Node.PROCESS_MODE_PAUSABLE
				add_child(hoja)
				hoja.preparar(self, Vector2i(x, y))
	for su: Array in mision.subidas:
		if su[0].z == Mision.Capa.SUBSUELO:
			var tapa := Trampilla.new()
			tapa.process_mode = Node.PROCESS_MODE_PAUSABLE
			add_child(tapa)
			tapa.preparar(self, su[0], Vector3(su[1].x - su[0].x, 0, su[1].y - su[0].y))
			trampas[Vector2i(su[0].x, su[0].y)] = tapa
	for b: Array in mision.bichos:
		var bicho := Bicho.new()
		bicho.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(bicho)
		bicho.preparar(self, b[0], b[1])
	if not mision.cornisas.is_empty():
		bandada = Bandada.new()
		bandada.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(bandada)
		bandada.preparar(self, mision.cornisas)
	for c in mision.chimeneas:
		_humos.append(efectos.humo(Vector3(c.x + 0.5, Mision.ALTURA[Mision.Capa.AZOTEA] + 1.25, c.y + 0.5)))
	for b in mision.banderas:
		_bandera(Vector3(b.x + 0.5, 0, b.y + 0.5))
	guion.armar_mundo()


const NIVEL_RIO := -3.25
var _barcos: Array = []          # [nodo, altura, fase]


## Un espejo de agua del tamaño y a la altura que pida la misión.
func poner_agua(centro: Vector3, tam: Vector2) -> ShaderMaterial:
	var agua := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = tam
	agua.mesh = plano
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/agua.gdshader")
	mat.set_shader_parameter("olas", preload("res://assets/texturas/olas.png"))
	agua.material_override = mat
	agua.position = centro
	agua.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(agua)
	return mat


## El Río de la Plata a pocas cuadras: agua, la flota británica fondeada y los botes.
func poner_rio() -> void:
	poner_agua(Vector3(46.0 + 150.0, NIVEL_RIO, 20.0), Vector2(300, 320))
	var flota := [
		["fragata", Vector3(104, 0, 4), 200.0, true],
		["fragata", Vector3(134, 0, 40), 190.0, true],
		["bergantin", Vector3(88, 0, 24), 212.0, true],
		["bergantin", Vector3(92, 0, -26), 170.0, false],
		["fragata", Vector3(160, 0, -14), 205.0, false],
		["bote", Vector3(58.5, 0, 9), 120.0, false],
		["bote", Vector3(61, 0, 21), 75.0, false],
		["bote", Vector3(57, 0, -3), 160.0, false],
	]
	for i in flota.size():
		var f: Array = flota[i]
		var b := poner_barco(f[0], f[1] + Vector3(0, NIVEL_RIO, 0), f[2], f[1].x < 110.0)
		if f[3]:
			# el farol de popa se refleja en el agua
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.7, 0.38)
			l.light_energy = 1.5
			l.omni_range = 14.0
			l.position = Vector3(-22.4, 7.6, 0) if f[0] == "fragata" else Vector3(-15.2, 5.2, 0)
			b.add_child(l)
			# y otro sobre la cubierta: la guardia de noche
			var g := l.duplicate() as OmniLight3D
			g.light_energy = 1.1
			g.omni_range = 11.0
			g.position = Vector3(-9.0, 7.4, 1.6) if f[0] == "fragata" else Vector3(-6.0, 4.8, 1.2)
			b.add_child(g)
	_carretas_del_rio()
	if Entorno.moderno():
		# la luz de cada farol cae de verdad sobre el paseo, las tablas y el agua (sin sombra: son muchos)
		for y in range(-40, mision.alto + 18, 8):
			if y > -34 and y < -10:
				continue
			_luz_de_costa(self, Vector3(39.6, 3.05, y + 2.0), 2.6, 9.0)
		for e in _barcos:
			if e[0].scene_file_path.ends_with("bote.glb"):
				_luz_de_costa(e[0], Vector3(-3.4, 2.0, 0), 2.4, 7.0)


func _luz_de_costa(donde: Node3D, pos: Vector3, fuerza: float, alcance: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.76, 0.50)
	l.light_energy = fuerza
	l.omni_range = alcance
	l.omni_attenuation = 1.1
	l.light_size = 0.1
	l.light_volumetric_fog_energy = 1.6
	l.distance_fade_enabled = true
	l.distance_fade_begin = 90.0
	l.distance_fade_length = 25.0
	l.position = pos
	donde.add_child(l)


## Un barco fondeado que se mece. Los de guerra llevan la enseña inglesa a popa.
func poner_barco(clase: String, pos: Vector3, giro: float, sombras := true) -> Node3D:
	var b: Node3D = (load("res://assets/barcos/%s.glb" % clase) as PackedScene).instantiate()
	b.position = pos
	b.rotation_degrees.y = giro
	add_child(b)
	Estilo.aplicar_barco(b, sombras)
	if clase == "fragata":
		_ensena(b, Vector3(-21.6, 11.4, -0.6), 3.6)
	elif clase == "bergantin":
		_ensena(b, Vector3(-15.1, 7.6, -0.5), 2.6)
	_barcos.append([b, b.position.y, _barcos.size() * 1.7])
	return b


## Lecho de la orilla: la tosca que baja mansa (la misma pendiente que en construir_nivel.py).
func _lecho(x: float) -> float:
	if x < 52.0:
		return lerpf(NIVEL_RIO + 0.32, NIVEL_RIO - 0.15, clampf((x - 47.6) / 4.4, 0.0, 1.0))
	return lerpf(NIVEL_RIO - 0.15, NIVEL_RIO - 1.2, clampf((x - 52.0) / 18.0, 0.0, 1.0))


## Las carretas de ruedas altas entraban al río a buscar gente y carga: los botes no llegaban a la orilla.
func _carretas_del_rio() -> void:
	for d in [[54.0, 4.0, 0.12], [56.5, 15.0, -0.2], [54.0, 27.0, 0.25]]:
		var c: Node3D = (load("res://assets/barcos/carreta.glb") as PackedScene).instantiate()
		var giro: float = PI + d[2]
		c.position = Vector3(d[0], _lecho(d[0]), d[1])
		c.rotation.y = giro
		add_child(c)
		Estilo.aplicar_barco(c)
		if Entorno.moderno():
			_luz_de_costa(c, Vector3(2.15, 2.3, 0.55), 2.0, 6.5)
		for s: float in [-1.0, 1.0]:
			var b: Node3D = (load("res://assets/barcos/buey_%s.glb" % ("a" if s < 0.0 else "b")) as PackedScene).instantiate()
			var p := c.position + Vector3(3.55 + s * 0.08, 0, s * 0.56).rotated(Vector3.UP, giro)
			b.position = Vector3(p.x, _lecho(p.x), p.z)
			b.rotation.y = giro + s * 0.03
			add_child(b)
			Estilo.aplicar_barco(b)


## El pabellón rojo de la marina británica, a popa.
func _ensena(barco: Node3D, pos: Vector3, largo: float) -> void:
	var tela := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = Vector2(largo, largo * 0.5)
	plano.orientation = PlaneMesh.FACE_Z
	plano.subdivide_width = 18
	plano.subdivide_depth = 9
	tela.mesh = plano
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/bandera.gdshader")
	mat.set_shader_parameter("ensena", true)
	tela.material_override = mat
	tela.position = pos + Vector3(-largo * 0.5, 0, 0)
	tela.rotation.y = PI
	barco.add_child(tela)


func _mecer_barcos(t: float) -> void:
	for e in _barcos:
		var b: Node3D = e[0]
		var fase: float = e[2]
		b.position.y = e[1] + sin(t * 0.7 + fase) * 0.09
		b.rotation.z = sin(t * 0.55 + fase) * 0.025
		b.rotation.x = sin(t * 0.43 + fase * 1.3) * 0.012


func _bandera(pos: Vector3) -> void:
	var mastil := MeshInstance3D.new()
	var cil := CylinderMesh.new()
	cil.top_radius = 0.05
	cil.bottom_radius = 0.07
	cil.height = 7.0
	mastil.mesh = cil
	mastil.material_override = Estilo.material_acuarela(Color(0.42, 0.28, 0.17), true)
	mastil.position = pos + Vector3(0, 3.5, 0)
	add_child(mastil)
	var tela := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = Vector2(1.8, 0.9)
	plano.orientation = PlaneMesh.FACE_Z
	plano.subdivide_width = 18
	plano.subdivide_depth = 9
	tela.mesh = plano
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/bandera.gdshader")
	tela.material_override = mat
	tela.position = pos + Vector3(0.95, 6.4, 0)
	add_child(tela)


func _anillo_seleccion() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.42
	t.outer_radius = 0.5
	t.rings = 24
	mi.mesh = t
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.85, 0.35)
	mi.material_override = mat
	mi.scale = Vector3(1, 0.15, 1)
	mi.position.y = 0.05
	mi.name = "Seleccion"
	mi.visible = false
	return mi


func aros_de_botes() -> void:
	for b in botes:
		if b.casco.has_node("Seleccion"):
			b.casco.get_node("Seleccion").visible = b.gente_a_bordo.any(func(q): return q in grupo)


## Una línea fina con la forma del bote, un poco más grande que el casco.
func _aro_de_bote() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 72
	for i in N:
		var q: Array[Vector3] = []
		for k: Vector2 in [Vector2(i, 0), Vector2(i + 1, 0), Vector2(i + 1, 1), Vector2(i, 1)]:
			var a := k.x / N * TAU
			var x := cos(a)
			var y := sin(a) * pow(maxf(1.0 - pow(maxf(x, 0.0), 2.6), 0.0), 0.35) if x > 0.0 else sin(a)
			q.append(Vector3(x * (3.44 + k.y * 0.10), 0, y * (1.18 + k.y * 0.10)))
		for t: int in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.add_vertex(q[t])
	return st.commit()


func _comando(id: String) -> Comando:
	for c in comandos:
		if c.id == id:
			return c
	return null


# ------------------------------------------------------------------ fases
func _modo_titulo() -> void:
	fase = "titulo"
	camara.bloqueada = true
	# a ras de la calle, con la ronda de a caballo pasando por delante; la cámara avanza muy despacio
	RenderingServer.global_shader_parameter_set("cine", 1.0)
	var p := guion.planos_titulo()
	camara.plano(p[0][0], p[0][1], p[0][2], 0.0, p[0][3])
	camara.tam = p[0][1]
	camara.giro = p[0][2]
	camara.plano(p[1][0], p[1][1], p[1][2], 0.022, p[1][3])
	hud.mostrar_titulo()
	sonido.musica("titulo", 1.5, -2.0)


func _jugar() -> void:
	if fase != "titulo":
		return
	fase = "intro"
	hud.ocultar_titulo()
	_saltar = false
	hud.modo_cine(true, true)
	var planos := guion.planos_intro()
	for p in planos:
		if _saltar:
			break
		# cada plano entra por corte y después respira: un avance lento
		camara.plano(p[1], p[2], p[3], 0.0, p[5])
		camara.tam = p[2] * 1.12
		camara.giro = p[3] - 5.0
		camara.suavidad = 0.16
		poner_vista(p[4])
		guion.entra_plano(p[0])
		var d := sonido.voz(p[0], "narrador")
		if p[0] == "intro_5":
			sonido.efecto("campanas", null, -5.0, 0.0)
		await _esperar(d + 0.9)
	guion.entra_plano("")
	sonido.callar()
	hud.modo_cine(false)
	poner_vista(false)
	_briefing()


func _esperar(seg: float) -> void:
	var t := seg
	while t > 0.0 and not _saltar:
		await get_tree().process_frame
		t -= get_process_delta_time()


func _esperar_fijo(seg: float) -> void:
	await get_tree().create_timer(seg).timeout


func _briefing() -> void:
	fase = "briefing"
	var p := guion.plano_briefing()
	camara.plano(p[0], p[1], p[2], 0.0)
	camara.tam = p[1]
	camara.giro = p[2]
	camara.bloqueada = false
	get_tree().paused = true
	hud.mostrar_briefing()


func _empezar() -> void:
	if empezado:
		return
	fase = "juego"
	empezado = true
	camara.bloqueada = false
	get_tree().paused = false
	hud.capa_fin.visible = false
	sonido.musica(guion.musica(), 3.0, -3.0)
	if OS.get_environment("RECONQUISTA_SIN_INTRO") != "1":
		for v: Array in guion.voces_inicio():
			sonido.voz(v[0], v[1])
	guion.al_empezar()
	if OS.get_environment("RECONQUISTA_SIN_INTRO") != "1" and not _consejos.has("inicio"):
		guia.empezar()
	_consejos["inicio"] = true


func reiniciar() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


## Pasa a otra misión: se arma todo de nuevo desde el título (o directo al plan, si viene de ganar la anterior).
func ir_a_mision(otra: String, directo := false) -> void:
	cual = otra
	_directo = directo
	reiniciar()


func alternar_pausa() -> void:
	if fase != "juego" or terminado or hud.menu.visible:
		return
	get_tree().paused = not get_tree().paused


func _abrir_menu() -> void:
	get_tree().paused = true
	hud.mostrar_menu()


func _cerrar_menu() -> void:
	hud.ocultar_menu()
	get_tree().paused = false


func _consejo(clave: String, texto: String, dur := 5.0) -> void:
	if _consejos.has(clave):
		return
	_consejos[clave] = true
	hud.aviso(texto, dur)


# ------------------------------------------------------------------ selección y vista
## Elegir desde el retrato o el teclado: si quedó fuera de la vista, la cámara va; dos veces seguidas, lo centra igual.
func _elegir(c: Comando, sumar := false) -> void:
	if c == null:
		return
	var ahora := Time.get_ticks_msec()
	var doble := _ultimo_elegido == c and ahora - _t_tecla < 450
	_ultimo_elegido = c
	_t_tecla = ahora
	seleccionar(c, sumar)
	if doble or not camara.se_ve(c.global_position):
		camara.ir_a(c.global_position)


func ir_al_elegido() -> void:
	if seleccionado:
		poner_nivel(guion.nivel_para(seleccionado))
		camara.ir_a(seleccionado.global_position)


func seleccionar(c: Comando, sumar := false) -> void:
	if c == null:
		return
	if sumar and c in grupo and grupo.size() > 1:
		grupo.erase(c)
		c = grupo[0]
	elif sumar and not c in grupo:
		grupo.append(c)
	else:
		grupo = [c]
	seleccionado = c
	modo = ""
	aros_de_botes()
	for x in comandos:
		x.get_node("Seleccion").visible = x in grupo
	hud.refrescar_habilidades(c)
	_capa_elegido = guion.nivel_para(c)
	poner_nivel(_capa_elegido)
	if not guion.hay_sigilo():
		return
	if c.perfil == "aguatero" and empezado:
		_consejo("benito", "Benito pasa por aguatero en la calle si camina tranquilo. Acercate a un soldado y apretá H para ofrecerle agua.", 6.0)
	elif c.perfil == "pulpera" and empezado:
		_consejo("rufina", "A Rufina nadie la mira dos veces, ni el oficial. Cerca de un soldado, F lo llama y la sigue; adonde nadie los vea, G le sirve la caña que duerme.", 7.0)


func poner_vista(sub: bool) -> void:
	if sub:
		poner_nivel(Mision.Capa.SUBSUELO)
	else:
		poner_nivel(maxi(guion.nivel_para(seleccionado), Mision.Capa.SUPERFICIE) if seleccionado else Mision.Capa.SUPERFICIE)


## Qué nivel se mira: azoteas, calle (sin techos) o subsuelo. Sigue al comando elegido y se cambia con Tab.
func poner_nivel(n: int) -> void:
	if n != nivel_vista and empezado and hud:
		if guion.hay_sigilo():
			hud.marcas.anunciar(n)
	nivel_vista = n
	vista_sub = n == Mision.Capa.SUBSUELO
	subsuelo.visible = vista_sub
	if bandada:
		bandada.visible = not vista_sub
	RenderingServer.global_shader_parameter_set("vista_subsuelo", 1.0 if vista_sub else 0.0)
	if _luna:
		# bajo tierra no llega la luna: mandan las velas
		_luna.visible = not vista_sub
		if not Entorno.de_dia:
			_env.ambient_light_energy = 0.55 if vista_sub else luz_ambiente
		camara.bajo_tierra(vista_sub)


func _siguiente_nivel() -> void:
	poner_nivel(Mision.Capa.AZOTEA if nivel_vista == Mision.Capa.SUBSUELO else nivel_vista - 1)


## Los edificios jugables, en dos cajas: el shader los abre según el nivel y la cámara.
func _preparar_edificios() -> void:
	var visto := {}
	for y in mision.alto:
		for x in mision.ancho:
			var a := Vector2i(x, y)
			if visto.has(a) or not mision.techada(x, y):
				continue
			var pila: Array[Vector2i] = [a]
			visto[a] = true
			var r := Rect2i(a, Vector2i.ONE)
			while not pila.is_empty():
				var c: Vector2i = pila.pop_back()
				r = r.merge(Rect2i(c, Vector2i.ONE))
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var b: Vector2i = c + d
					if not visto.has(b) and mision.techada(b.x, b.y):
						visto[b] = true
						pila.append(b)
			_edificios.append({"caja": Rect2(r), "muro": 6.0, "techo": 6.0})
	if guion.manzanas_en_fila():
		_unir_por_vereda()
	_edificios.sort_custom(func(a, b): return a.caja.get_area() > b.caja.get_area())
	_edificios.resize(mini(_edificios.size(), 2))
	for i in _edificios.size():
		var c: Rect2 = _edificios[i].caja
		RenderingServer.global_shader_parameter_set("corte_ed_a" if i == 0 else "corte_ed_b", Vector4(c.position.x, c.position.y, c.end.x, c.end.y))


## Dos cuadras de cada lado de la calle: cada vereda se abre y se cierra entera.
func _unir_por_vereda() -> void:
	var veredas := {}
	for e: Dictionary in _edificios:
		var norte: bool = (e.caja as Rect2).get_center().y < mision.alto * 0.5
		if veredas.has(norte):
			veredas[norte].caja = (veredas[norte].caja as Rect2).merge(e.caja)
		else:
			veredas[norte] = e
	_edificios = veredas.values()


## La sombra de la luna llega hasta donde se ve y no más: entre la cámara y el piso no hay nada que dibujar.
func _alcance_de_sombra() -> void:
	if _luna == null:
		return
	var rasante := smoothstep(-32.0, -20.0, camara.inclinacion)
	_luna.directional_shadow_max_distance = lerpf(camara.distancia() + 24.0, 150.0 if Entorno.moderno() else 75.0, rasante)


func _actualizar_edificios(delta: float) -> void:
	var abrir := fase == "juego" and empezado and nivel_vista == Mision.Capa.SUPERFICIE
	var d := camara.rayo(get_viewport().get_visible_rect().size * 0.5)[1] as Vector3
	var hacia := -Vector2(d.x, d.z).normalized()
	var centro := Vector2(mision.ancho, mision.alto) * 0.5
	var v := Vector4(100, 100, 100, 100)
	for h in _humos:
		h.visible = nivel_vista == Mision.Capa.AZOTEA or fase != "juego"
	for i in _edificios.size():
		var e: Dictionary = _edificios[i]
		var cerca: float = ((e.caja as Rect2).get_center() - centro).normalized().dot(hacia)
		# el de enfrente muestra la fachada; el que quedaría tapando la calle se baja entero
		e.muro = move_toward(e.muro, ALTURA_CORTE if abrir and (cerca > -0.3 or mostrar_todo) else 6.0, delta * 11.0)
		e.techo = move_toward(e.techo, 3.12 if abrir else 6.0, delta * 7.0)
		v[i] = e.muro if e.muro < 5.9 else 100.0
		v[i + 2] = e.techo if e.techo < 5.9 else 100.0
	RenderingServer.global_shader_parameter_set("corte_ed_alt", v)
	_azotea = move_toward(_azotea, penumbra_azotea if nivel_vista == Mision.Capa.AZOTEA and fase == "juego" and empezado else 0.0, delta * 4.0)
	RenderingServer.global_shader_parameter_set("vista_azotea", _azotea)


## Hasta qué altura tapa hoy esta celda (los cortes por nivel bajan los muros).
func _tapa_hasta(cx: int, cz: int) -> float:
	for e in _edificios:
		if (e.caja as Rect2).has_point(Vector2(cx + 0.5, cz + 0.5)):
			return minf(e.muro, 4.6)
	return 4.6


func _actualizar_ocultos(delta: float) -> void:
	_t_ocultos -= delta
	var medir := _t_ocultos <= 0.0
	if medir:
		_t_ocultos = 0.15
	var unidades: Array[Node3D] = []
	unidades.append_array(comandos)
	unidades.append_array(guardias)
	if sereno:
		unidades.append(sereno)
	for u in unidades:
		var capa := Mision.mundo_a_celda(u.global_position).z
		var antes: bool = _ocultos.get(u, false)
		var o := false
		if fase == "juego" and empezado:
			if capa > nivel_vista:
				o = true
			elif capa < nivel_vista:
				o = capa == Mision.Capa.SUBSUELO or (_tapado(u.global_position) if medir else antes)
		if o != antes:
			_ocultos[u] = o
			_mostrar_unidad(u, not o)


## Se apaga por capa de dibujo: no toca la visibilidad propia (escondido en un barril, etc.).
func _mostrar_unidad(u: Node3D, si: bool) -> void:
	for m in u.find_children("*", "GeometryInstance3D", true, false):
		if not m is ConoVision:
			(m as GeometryInstance3D).layers = 1 if si else 0


func esta_oculto(u: Node3D) -> bool:
	return _ocultos.get(u, false)


## Para los carteles: quiénes están en otro nivel (los escondidos en un barril no se delatan).
func ocultos_por_nivel() -> Array:
	var r: Array = []
	for u in _ocultos:
		if _ocultos[u] and is_instance_valid(u) and (not u is Guardia or u.escondido_en.x < 0):
			r.append(u)
	return r


## Benito, en la calle y caminando tranquilo, es un aguatero más. Al oficial no lo engaña,
## y si lo vieron con la alarma dada ("quemado") tampoco sirve hasta que se calme.
func disfrazado(c: Comando, g: Guardia = null) -> bool:
	if g != null and g.oficial and c.carro == null and c.perfil != "pulpera":
		return false              # al oficial solo lo convence el carro
	if g != null and not guion.disfraz_sirve(g, c):
		return false
	return disfrazado_para_soldados(c)


func disfrazado_para_soldados(c: Comando) -> bool:
	if not c.perfil in ["aguatero", "pulpera"] or c.corriendo or c.agachado or c.cargando or c.escondido():
		return false
	if c.quemado and alarma_activa:
		return false
	var cc := c.celda()
	if c.perfil == "pulpera" and c.carro == null and cc.z == Mision.Capa.SUPERFICIE and guion.en_casa(c):
		return true               # está en su casa
	if cc.z == Mision.Capa.SUPERFICIE and (c.trae_agua or c.carro) and mision.cuartel.has_point(Vector2i(cc.x, cc.y)):
		return true               # entró con el carro: es el que trae el agua
	return cc.z == Mision.Capa.SUPERFICIE and mision.es_calle(cc.x, cc.y)


func dif(clave: String) -> Variant:
	return DIFICULTADES[dificultad][clave]


func usar_habilidad(nombre: String) -> void:
	if seleccionado == null or terminado or not empezado:
		return
	var error := ""
	var propio: Variant = guion.usar_habilidad(nombre, seleccionado)
	if propio != null:
		if not String(propio).is_empty():
			hud.aviso(propio)
		return
	match nombre:
		"agacharse":
			_agachar_grupo()
		"bote":
			for c in grupo.duplicate():
				if c.bote:
					error = c.saltar_a_tierra(null, false)
				else:
					error = _ordenar(c, "embarcar", bote_cerca(c.global_position))
		"cavar":
			if seleccionado.capa() != Mision.Capa.SUBSUELO:
				error = "Bautista tiene que bajar al sótano por la trampilla para cavar."
			else:
				modo = "cavar"
				poner_vista(true)
				hud.aviso("Clic en el subsuelo: Bautista cava en línea recta hasta ahí.")
		"plantar":
			var canon := canon_cerca(seleccionado.global_position)
			var barriles := polvora_cerca(seleccionado.global_position)
			if seleccionado.capa() == Mision.Capa.SUPERFICIE and canon and (barriles == null
					or canon.position.distance_to(seleccionado.global_position) < barriles.position.distance_to(seleccionado.global_position)):
				modo = "canon"
				poner_vista(false)
				hud.aviso("Clic en el blanco: Bautista carga el cañón, lo gira y dispara. Hay un solo tiro (hasta %d m)." % int(Canon.ALCANCE), 5.0)
			elif seleccionado.capa() == Mision.Capa.SUPERFICIE:
				var vacio := _carro_para_polvora(seleccionado.global_position)
				if vacio and (barriles == null or vacio.position.distance_to(seleccionado.global_position) < barriles.position.distance_to(seleccionado.global_position)):
					error = _ordenar(seleccionado, "polvora_carro", vacio)
				else:
					error = _ordenar(seleccionado, "mecha", barriles)
			else:
				error = seleccionado.ordenar_plantar()
		"acechar":
			error = _ordenar(seleccionado, "acechar", null)
			if error.is_empty() and seleccionado.accion == "acechar":
				_consejo("acechar", "Al acecho: al primer soldado que pase a mano, Bautista le da sin que se lo ordenes. También desde adentro de un barril.", 6.0)
		"carro":
			error = _ordenar(seleccionado, "carro", null)
		"silbar":
			error = _ordenar(seleccionado, "silbar", null)
		"piedra":
			modo = "piedra"
			poner_vista(false)
			hud.aviso("Clic donde querés que caiga la piedra (hasta %d metros)." % int(Comando.ALCANCE_PIEDRA))
		"agua", "llamar", "servir", "escuchar":
			error = _ordenar(seleccionado, nombre, null)
		"apagar":
			error = _ordenar(seleccionado, "apagar", _farol_cerca(seleccionado.global_position))
		"golpear":
			modo = "golpear"
			poner_vista(false)
			hud.aviso("Clic en el soldado: Bautista se le acerca y lo noquea. Mejor por la espalda.")
		"atar":
			var cerca := _cuerpo_cerca(seleccionado, 2.5, true)
			if cerca:
				error = _ordenar(seleccionado, "atar", cerca)
			else:
				modo = "atar"
				poner_vista(false)
				hud.aviso("Clic en un soldado desmayado: %s lo ata y lo amordaza." % seleccionado.nombre)
		"cargar":
			if seleccionado.cargando:
				seleccionado.soltar()
			else:
				var cerca := _cuerpo_cerca(seleccionado, 2.5, false)
				if cerca:
					error = _ordenar(seleccionado, "cargar", cerca)
				else:
					modo = "cargar"
					poner_vista(false)
					hud.aviso("Clic en un soldado desmayado o atado: Bautista se lo carga al hombro.")
		"esconder":
			error = _ordenar(seleccionado, "esconder", null)
		"revisar":
			var cuerpo := _cuerpo_cerca(seleccionado, 2.5, false)
			if cuerpo and not cuerpo.revisado:
				error = _ordenar(seleccionado, "revisar", cuerpo)
			else:
				modo = "revisar"
				poner_vista(false)
				hud.aviso("Clic en un soldado desmayado o atado: le revisan los bolsillos.")
		"ginebra", "tabaco":
			if seleccionado.inventario.get(nombre, 0) <= 0:
				error = "%s no tiene %s. Revisá los bolsillos de algún soldado (R)." % [seleccionado.nombre, nombre]
			else:
				modo = nombre
				poner_vista(false)
				hud.aviso("Clic donde dejar %s (hasta %d m). El primer soldado que %s vea va a ir a buscarl%s." % [
						"la ginebra" if nombre == "ginebra" else "el tabaco", int(Comando.ALCANCE_SENUELO),
						"la" if nombre == "ginebra" else "lo", "a" if nombre == "ginebra" else "o"])
	if not error.is_empty():
		hud.aviso(error)


## Los que van en el mismo bote se echan juntos: una sola orden por bote.
func _agachar_grupo() -> void:
	var vistos: Array = []
	for c in grupo:
		if c.bote:
			if c.bote in vistos:
				continue
			vistos.append(c.bote)
		c.alternar_agachado()


func bote_cerca(p: Vector3, radio := 14.0) -> Bote:
	return _mas_cerca(botes, p, radio) as Bote


func _bote_en(pos: Vector2) -> Bote:
	for b in botes:
		var f := b.casco.proa() * 2.4
		var a := camara.a_pantalla(b.casco.global_position - f + Vector3(0, 0.4, 0))
		var z := camara.a_pantalla(b.casco.global_position + f + Vector3(0, 0.4, 0))
		if Geometry2D.get_closest_point_to_segment(pos, a, z).distance_to(pos) < 26.0:
			return b
	return null


## Lo propio de la misión que se puede tocar (el libro, el mástil), bajo el mouse.
func _cosa_en(pos: Vector2) -> Dictionary:
	var propia := guion.cosa_en(pos)
	if not propia.is_empty():
		return propia
	for u: Dictionary in guion.cosas():
		if camara.a_pantalla((u.nodo as Node3D).global_position + Vector3(0, u.get("alto", 0.2), 0)).distance_to(pos) < 34.0:
			return u
	return {}


func confirmar(c: Comando) -> void:
	if _t_confirmar > 0.0 or sonido.hablando() or randf() > 0.5:
		return
	_t_confirmar = 6.0
	sonido.voz("%s_ok_%d" % [{"bautista": "b", "rufina": "r"}.get(c.id, "n"), randi_range(1, 3)],
			c.id, c.global_position + Vector3(0, 1.6, 0))


# ------------------------------------------------------------------ entrada
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey:
		var tk := e as InputEventKey
		if tk.keycode == KEY_ALT:
			mostrar_todo = tk.pressed
			_marcas.visible = mostrar_todo
	if e is InputEventKey and e.pressed and not e.echo:
		var k := (e as InputEventKey).keycode
		match fase:
			"titulo":
				if k == KEY_ENTER or k == KEY_SPACE:
					_jugar()
				return
			"intro":
				if k == KEY_ESCAPE or k == KEY_ENTER or k == KEY_SPACE:
					_saltar = true
				return
			"briefing":
				if k == KEY_ENTER:
					_empezar()
				return
		if k == KEY_R and terminado and fase != "final":
			reiniciar()
			return
		if k == KEY_F9 and fase != "final":
			cargar_partida()
			return
		if not empezado or terminado:
			return
		if k == KEY_ESCAPE:
			if hud.plano_caja:
				hud.alternar_plano()
			elif not modo.is_empty():
				modo = ""
			elif hud.ayuda_visible:
				hud.ocultar_ayuda()
			elif hud.menu.visible:
				_cerrar_menu()
			else:
				_abrir_menu()
			get_viewport().set_input_as_handled()
			return
		if hud.menu.visible:
			return
		if k == KEY_M:
			hud.alternar_plano()
			return
		if hud.plano_caja:
			return
		var habs: Array = seleccionado.habilidades()
		var claves := {}
		for h in habs:
			claves[h[2]] = h[0]
		if guion.tecla(k):
			get_viewport().set_input_as_handled()
			return
		match k:
			KEY_1, KEY_2, KEY_3:
				if k - KEY_1 >= comandos.size():
					return
				var c: Comando = comandos[k - KEY_1]
				_elegir(c, Input.is_key_pressed(KEY_CTRL))
			KEY_HOME:
				ir_al_elegido()
			KEY_F3:
				camara.seguir = null if camara.seguir else seleccionado
				hud.aviso("La cámara sigue a %s." % seleccionado.nombre if camara.seguir else "Cámara libre.", 1.5)
			KEY_TAB:
				_siguiente_nivel()
			KEY_SPACE:
				alternar_pausa()
			KEY_C:
				_agachar_grupo()
			KEY_T:
				dar_sena()
			KEY_B:
				if guion.hay_campanas():
					pedir_campanas()
				else:
					usar_habilidad("bote")
			KEY_F1:
				hud.mostrar_ayuda()
			KEY_F5:
				guardar_partida()
			KEY_F:
				usar_habilidad(claves.get("F", ""))
			KEY_G:
				usar_habilidad(claves.get("G", ""))
			KEY_H:
				usar_habilidad(claves.get("H", ""))
			KEY_X:
				usar_habilidad(claves.get("X", ""))
			KEY_V:
				usar_habilidad(claves.get("V", ""))
			KEY_Z:
				usar_habilidad(claves.get("Z", ""))
			KEY_L:
				usar_habilidad(claves.get("L", ""))
			KEY_N:
				usar_habilidad(claves.get("N", ""))
			KEY_R:
				usar_habilidad("revisar")
			KEY_J:
				usar_habilidad("ginebra")
			KEY_K:
				usar_habilidad("tabaco")
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton:
		var b := e as InputEventMouseButton
		if b.pressed and fase == "intro":
			_saltar = true
			return
		if not empezado or terminado or hud.menu.visible or hud.plano_caja:
			return
		if b.button_index == MOUSE_BUTTON_LEFT:
			if b.pressed:
				_arrastre_desde = b.position
				_arrastrando = true
			elif _arrastrando:
				_arrastrando = false
				hud.caja_seleccion(Rect2())
				if camara.girando_con_ctrl:
					pass          # Ctrl y arrastrar giró la vista: no era un clic
				elif b.position.distance_to(_arrastre_desde) > 14.0 and modo.is_empty():
					_seleccion_por_caja(Rect2(_arrastre_desde, b.position - _arrastre_desde).abs())
				else:
					_clic(b.position)
		elif b.button_index == MOUSE_BUTTON_RIGHT and not b.pressed and not camara.arrastro:      # arrastrar con el derecho mueve el mapa
			if b.ctrl_pressed and modo.is_empty() and _comando_en(b.position):
				seleccionar(_comando_en(b.position), true)     # en Mac, Ctrl + clic puede llegar como clic derecho
				return
			if modo.is_empty():
				for c in grupo:
					c.cancelar_accion()
					_quitar_plan(c)
			modo = ""
	elif e is InputEventMouseMotion:
		var m := e as InputEventMouseMotion
		if _arrastrando and not m.ctrl_pressed and m.position.distance_to(_arrastre_desde) > 14.0 and modo.is_empty():
			hud.caja_seleccion(Rect2(_arrastre_desde, m.position - _arrastre_desde).abs())
		guardia_hover = _guardia_en(m.position)
		if guardia_hover:
			guardia_fijado = guardia_hover
			_t_fijado = 7.0


func _seleccion_por_caja(r: Rect2) -> void:
	var dentro: Array[Comando] = []
	for c in comandos:
		if c.capa() == Mision.Capa.SUBSUELO and not vista_sub:
			continue
		if r.has_point(camara.a_pantalla(c.global_position + Vector3(0, 0.9, 0))):
			dentro.append(c)
	if dentro.is_empty():
		return
	seleccionar(dentro[0])
	for i in range(1, dentro.size()):
		seleccionar(dentro[i], true)
	seleccionado = dentro[0]
	hud.refrescar_habilidades(seleccionado)


func _comando_en(pos: Vector2) -> Comando:
	for c in comandos:
		if esta_oculto(c):       # está en otro nivel: se elige por su cartel
			var piso := camara.a_pantalla(Vector3(c.global_position.x, Mision.ALTURA[nivel_vista], c.global_position.z))
			if (piso + Vector2(0, -47)).distance_to(pos) < 24.0:
				return c
			continue
		if camara.a_pantalla(c.global_position + Vector3(0, 0.9, 0)).distance_to(pos) < 38.0:
			return c
	return null


func _guardia_en(pos: Vector2) -> Guardia:
	var mejor: Guardia = null
	var dist := 40.0
	for g in guardias:
		if g.escondido_en.x >= 0 or vista_sub or esta_oculto(g):
			continue
		var alto := 0.4 if g.neutralizado() else 1.0
		var d := camara.a_pantalla(g.global_position + Vector3(0, alto, 0)).distance_to(pos)
		if d < dist:
			dist = d
			mejor = g
	return mejor


## Qué haría el comando elegido con un clic sobre ese soldado.
func accion_sobre(g: Guardia) -> String:
	if not guion.hay_sigilo():
		return ""
	if seleccionado == null or g == null:
		return ""
	if seleccionado.perfil == "pocero":
		if g.activo():
			return "golpear"
		return "soltar" if seleccionado.cargando else ("cargar" if g.cargado_por == null else "")
	if not g.activo() and g.estado == Guardia.Estado.INCONSCIENTE and g.cargado_por == null:
		return "atar"
	return ""


## Qué dibuja el cursor: lo mismo que haría el clic.
func _cursor_segun() -> String:
	if not empezado or terminado or hud.menu.visible or hud.plano_caja or get_viewport().gui_get_hovered_control() is BaseButton:
		return "normal"
	if camara.girando():
		return "girar"
	if camara.moviendo():
		return "mover"
	if get_viewport().gui_get_hovered_control() is MiniMapa:
		return "normal"
	if modo in ["golpear", "atar", "cargar", "revisar"]:
		return modo if guardia_hover else "no"
	if not modo.is_empty():
		return modo
	var de_mision := guion.cosa_en(get_viewport().get_mouse_position())
	if not de_mision.is_empty():
		return "agarrar"
	if guardia_hover:
		var a := accion_sobre(guardia_hover)
		return a if not a.is_empty() else "normal"
	var pos := get_viewport().get_mouse_position()
	if not hud.marcas.enlace_en(pos).is_empty() or not hud.marcas.escalera_en(pos).is_empty():
		return "subir"
	if seleccionado and not senuelo_en(pos).is_empty():
		return String(senuelo_en(pos).tipo)
	if seleccionado and seleccionado.bote == null:
		if not _cosa_en(pos).is_empty():
			return "agarrar"
		if _bote_en(pos):
			return "bote"
	if seleccionado and seleccionado.perfil == "aguatero":
		var i := _farol_en(pos)
		if i >= 0 and faroles[i].encendido:
			return "apagar"
	var c: Variant = celda_en(pos)
	if c == null or seleccionado == null:
		return "normal"
	var cel: Vector3i = c
	if cel.z == Mision.Capa.SUPERFICIE:
		if escondite_libre(Vector2i(cel.x, cel.y)):
			return "esconder"
		if mision.sup(cel.x, cel.y) == "T":
			return "subir"
	if seleccionado.bote and mision.es_agua(cel.x, cel.y):
		return "bote" if seleccionado.bote.remero() else "no"
	return "normal" if nav.transitable_para(seleccionado.perfil, cel) else "no"


func _clic(pos: Vector2) -> void:
	var planear := Input.is_key_pressed(KEY_SHIFT)
	var enlace: Dictionary = hud.marcas.enlace_en(pos) if modo.is_empty() else {}
	if not enlace.is_empty() and seleccionado:
		# clic en el cartel de una escalera: ir hasta el otro lado
		_ir_por_escalera(enlace, planear)
		return
	if modo.is_empty():
		var directa := guion.cosa_en(pos)
		if directa.has("orden") and (directa.directa as Callable).call():
			var err_d: String = (directa.orden as Callable).call()          # la cumple la gente del lugar: no hay que mandar a nadie
			if not err_d.is_empty():
				hud.aviso(err_d, 3.0)
			return
		var c := _comando_en(pos)
		if c and directa.is_empty():
			var mirando := nivel_vista
			var de_afuera := c.capa() != mirando
			seleccionar(c, planear or Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META))
			if de_afuera:
				poner_nivel(mirando)          # se lo eligió por su cartel: sigue mirando este nivel para decirle adónde ir
			return
	var g := _guardia_en(pos)
	if g and modo in ["", "golpear", "atar", "cargar", "revisar"]:
		var que := modo if not modo.is_empty() else accion_sobre(g)
		modo = ""
		if que in ["golpear", "atar", "cargar", "revisar"]:
			var err := _ordenar(seleccionado, que, g, planear)
			if not err.is_empty():
				hud.aviso(err)
			return
		if que == "soltar":
			seleccionado.soltar()
			return
	if modo in ["golpear", "atar", "cargar", "revisar"]:
		modo = ""
		hud.aviso("Ahí no hay ningún soldado.", 2.0)
		return
	if modo.is_empty() and seleccionado:
		var suelto := senuelo_en(pos)
		if not suelto.is_empty():
			var err_l := _ordenar(seleccionado, "levantar", suelto, planear)
			if err_l.is_empty():
				confirmar(seleccionado)
			else:
				hud.aviso(err_l)
			return
	if modo.is_empty() and seleccionado and seleccionado.bote == null:
		var u := _cosa_en(pos)
		if not u.is_empty():
			var err_u := _ordenar(seleccionado, "usar", u, planear)
			if err_u.is_empty():
				confirmar(seleccionado)
			else:
				hud.aviso(err_u, 3.5)
			return
		var bo := _bote_en(pos)
		if bo:
			var err_b := ""
			for x in grupo.duplicate():
				if x.bote != bo:
					err_b = _ordenar(x, "embarcar", bo, planear)
			if err_b.is_empty():
				confirmar(seleccionado)
			else:
				hud.aviso(err_b, 3.0)
			return
	if modo.is_empty() and seleccionado and seleccionado.perfil == "aguatero":
		var fi := _farol_en(pos)
		if fi >= 0 and faroles[fi].encendido:
			var err := _ordenar(seleccionado, "apagar", fi, planear)
			if not err.is_empty():
				hud.aviso(err)
			return
	if modo.is_empty() and seleccionado:
		var esc_m: Dictionary = hud.marcas.escalera_en(pos)
		if not esc_m.is_empty():
			_ir_por_escalera(esc_m, planear)
			return
	var celda: Variant = celda_en(pos)
	if celda == null:
		return
	var cel: Vector3i = celda
	match modo:
		"cavar":
			modo = ""
			var err := _ordenar(seleccionado, "cavar", Vector2i(cel.x, cel.y), planear)
			if not err.is_empty():
				hud.aviso(err)
			elif not _consejos.has("cavar") and not planear:
				sonido.voz("b_cavar", "bautista")
				_consejo("cavar", "Cada golpe de pala se oye (anillos). Si un soldado viene a ver, pará con clic derecho. Con campanas, el ruido se tapa.", 6.0)
		"piedra":
			modo = ""
			var err := _ordenar(seleccionado, "piedra", Mision.celda_a_mundo(cel), planear)
			if not err.is_empty():
				hud.aviso(err)
		"canon":
			modo = ""
			var err := _ordenar(seleccionado, "canon", [canon_cerca(seleccionado.global_position) if guion.hay_sigilo() else canones[0], Mision.celda_a_mundo(Vector3i(cel.x, cel.y, 0))], planear)
			if not err.is_empty():
				hud.aviso(err)
		"ginebra", "tabaco":
			var tipo := modo
			modo = ""
			var err := _ordenar(seleccionado, "senuelo", [tipo, Mision.celda_a_mundo(cel)], planear)
			if not err.is_empty():
				hud.aviso(err)
		_:
			# clic en un barril o una carreta: a esconderse ahí
			var esc := Vector2i(cel.x, cel.y)
			if cel.z == Mision.Capa.SUPERFICIE and escondite_libre(esc) and seleccionado.bote == null and seleccionado.capa() == Mision.Capa.SUPERFICIE and not planear:
				var err_e: String = seleccionado.ordenar_esconderse_en(esc)
				if err_e.is_empty():
					confirmar(seleccionado)
				else:
					hud.aviso(err_e)
				return
			var ahora := Time.get_ticks_msec() / 1000.0
			var doble := ahora - _ultimo_clic < 0.32
			_ultimo_clic = ahora
			if cel.z == Mision.Capa.SUPERFICIE and mision.sup(cel.x, cel.y) == "T" and seleccionado.perfil == "pocero" and grupo.size() == 1:
				cel.z = Mision.Capa.SUBSUELO          # clic en la trampilla: bajar
			var destinos := _destinos_grupo(cel)
			var alguno := false
			for i in grupo.size():
				var err := _ordenar(grupo[i], "ir", [destinos[mini(i, destinos.size() - 1)], doble], planear)
				alguno = alguno or err.is_empty()
			if alguno and not planear:
				confirmar(seleccionado)
				efectos.anillo(Mision.celda_a_mundo(cel) + Vector3(0, 0.02, 0), 0.45, Color(1.0, 0.85, 0.35))
			elif not alguno:
				hud.aviso(_por_que_no(seleccionado, cel), 3.0)


## Clic en una escalera o en su cartel: el grupo va hasta el otro lado, de a uno.
func _ir_por_escalera(enlace: Dictionary, planear: bool) -> void:
	var destinos := _destinos_grupo(enlace.hasta)
	var fueron := 0
	for i in grupo.size():
		if _ordenar(grupo[i], "ir", [destinos[mini(i, destinos.size() - 1)], false], planear).is_empty():
			fueron += 1
	if fueron > 0:
		if not planear:
			confirmar(seleccionado)
	else:
		hud.aviso(_por_que_no(seleccionado, enlace.hasta), 3.0)


## En vez de un «no puede» a secas, el motivo.
func _por_que_no(c: Comando, cel: Vector3i) -> String:
	if cel.z == Mision.Capa.AZOTEA and mision.az(cel.x, cel.y) == "R":
		if c.perfil == "pocero":
			return "%s tiene que subir primero a las azoteas de las casas; desde ahí tira la soga al cuartel." % c.nombre
		return "Primero Bautista tiene que tirar la soga desde las azoteas de las casas."
	if cel.z == Mision.Capa.SUBSUELO and c.perfil != "pocero":
		return "Al sótano y al túnel baja Bautista (1)."
	if c.bote:
		return "%s no sabe remar: hace falta Bautista a bordo." % c.nombre if c.bote.remero() == null else "Ahí el bote no llega: hay poca agua o piedras."
	if mision.es_agua(cel.x, cel.y):
		return "Al río se entra en bote: clic en uno, o B si están cerca."
	if c.carro:
		return "Con el carro no pasa: que lo deje primero (N)."
	return "%s no puede llegar ahí." % c.nombre


## Celdas distintas para cada integrante del grupo (no se amontonan en la misma).
func _destinos_grupo(cel: Vector3i) -> Array[Vector3i]:
	var r: Array[Vector3i] = [cel]
	for d in [Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(-1, 0, 0), Vector3i(0, -1, 0), Vector3i(1, 1, 0), Vector3i(-1, -1, 0)]:
		if r.size() >= grupo.size():
			break
		var n: Vector3i = cel + d
		if nav.transitable_para(grupo[mini(r.size(), grupo.size() - 1)].perfil, n):
			r.append(n)
	return r


## Celda bajo el cursor según la vista: subsuelo, o azotea si hay techo, o calle.
func celda_en(pos: Vector2) -> Variant:
	var r := camara.rayo(pos)
	var o: Vector3 = r[0]
	var d: Vector3 = r[1]
	if absf(d.y) < 0.001:
		return null
	if vista_sub:
		# la tierra sin cavar se toca arriba; en lo cavado, el piso del túnel
		var tierra: Variant = _plano(o, d, Subsuelo.Y_PISO + Subsuelo.ALTO_BLOQUE, Mision.Capa.SUBSUELO)
		if tierra != null and not mision.sub(tierra.x, tierra.y) in "o_":
			return tierra
		return _plano(o, d, Mision.ALTURA[Mision.Capa.SUBSUELO], Mision.Capa.SUBSUELO)
	if nivel_vista == Mision.Capa.SUPERFICIE:
		return _plano(o, d, 0.0, Mision.Capa.SUPERFICIE)
	var arriba: Variant = _plano(o, d, Mision.ALTURA[Mision.Capa.AZOTEA], Mision.Capa.AZOTEA)
	if arriba != null and mision.az(arriba.x, arriba.y) in "=R":
		return arriba
	return _plano(o, d, 0.0, Mision.Capa.SUPERFICIE)


func _plano(o: Vector3, d: Vector3, y: float, capa: int) -> Variant:
	var t := (y - o.y) / d.y
	var p := o + d * t
	var c := Vector3i(floori(p.x), floori(p.z), capa)
	return c if mision.dentro(c.x, c.y) else null


# ------------------------------------------------------------------ eventos del mundo
func emitir_ruido(pos: Vector3, radio: float, tipo: String, subterraneo: bool) -> void:
	var r := radio
	var color: Color = COLORES_RUIDO.get(tipo, Color.WHITE)
	if campanas > 0.0 and tipo in ["cavar", "plantar", "golpe"]:
		r *= TAPA_CAMPANAS
		color = color.lerp(Color(1, 0.95, 0.7), 0.5)
	if tipo in ["cavar", "plantar", "golpe", "silbido", "piedra"]:
		r *= dif("oido")
	if not tipo in ["perro", "mosquete", "campana", "explosion"]:
		r *= clima.tapa_ruido()
	if t_aturdidos > 0.0 and tipo in ["cavar", "plantar", "golpe", "silbido", "piedra"]:
		r *= 0.5
	efectos.anillo(pos, r, color)
	if bandada and tipo in ["disparo", "explosion", "mosquete"]:
		bandada.espantar(pos, r + 6.0)
	if subterraneo:
		_ruidos_sub.append([pos, 0.6])
	for g in guardias:
		if Vector2(g.global_position.x - pos.x, g.global_position.z - pos.z).length() <= r:
			g.oir(pos, tipo)


func _cambio_de_clima(fuerte: bool) -> void:
	if empezado and fase != "final":
		hud.aviso("¡Aguacero! Tapa los ruidos y no se ve tan lejos: aprovechen." if fuerte else "Afloja la lluvia: se vuelve a oír todo.", 3.5)


func ruidos_subterraneos_activos() -> Array:
	var r: Array = []
	for n in _ruidos_sub:
		r.append(n[0])
	return r


## Los señuelos (piedra, silbido) y los ruidos ajenos no cuentan contra el puntaje: solo lo que hacen los comandos sin querer.
func registrar_oido(_g: Guardia, tipo := "cavar") -> void:
	if not tipo in ["piedra", "silbido", "gallina", "perro", "grito"]:
		veces_oido += 1
	if tipo == "remo":
		stats.remos_oidos = int(stats.get("remos_oidos", 0)) + 1
	if _t_aviso_oido <= 0.0:
		hud.aviso("Un soldado oyó algo y viene a ver. ¡Quietos!", 2.5)
		_t_aviso_oido = 4.0
	if _t_voz_aviso <= 0.0:
		_t_voz_aviso = 14.0
		var b := comandos[0]
		if b.accion == "cavar":
			sonido.voz("n_aviso", "benito", null, true)
		elif b.capa() == Mision.Capa.SUBSUELO:
			sonido.voz("b_quieto", "bautista", null, true)


func lanzar_piedra(desde: Vector3, hasta: Vector3) -> void:
	efectos.piedra(desde, hasta, _piedra_cayo.bind(hasta))


## Un señuelo vuela en arco corto y cae casi sin ruido.
func lanzar_senuelo(tipo: String, desde: Vector3, hasta: Vector3) -> void:
	efectos.piedra(desde, hasta, _senuelo_cayo.bind(tipo, hasta), _objeto_del_piso(tipo))


func _senuelo_cayo(tipo: String, donde: Vector3) -> void:
	sonido.efecto("piedra", donde, -16.0, 0.2)
	poner_senuelo(tipo, donde)


## Botella cuadrada de ginebra holandesa (más ancha de hombros que de pie) o paquete de tabaco atado con hilo.
func _objeto_del_piso(tipo: String) -> Node3D:
	var nodo := Node3D.new()
	var acostado := Node3D.new()
	acostado.rotation_degrees = Vector3(0, 30, 0)
	nodo.add_child(acostado)
	var partes: Array = []
	if tipo == "ginebra":
		var vidrio := Color(0.10, 0.23, 0.13)
		acostado.position.y = 0.062
		acostado.rotation_degrees = Vector3(90, 30, 45)
		partes = [[0.082, 0.066, 0.22, 4, 0.0, vidrio, 0.35], [0.030, 0.080, 0.035, 4, 0.127, vidrio, 0.35], [0.024, 0.024, 0.06, 10, 0.17, vidrio, 0.35],
				[0.031, 0.031, 0.014, 10, 0.20, vidrio, 0.4], [0.019, 0.019, 0.03, 8, 0.215, Color(0.55, 0.40, 0.25), 0.2]]
	else:
		for b: Array in [[Vector3(0.19, 0.07, 0.13), Color(0.60, 0.46, 0.29)], [Vector3(0.194, 0.074, 0.012), Color(0.26, 0.18, 0.11)], [Vector3(0.012, 0.074, 0.134), Color(0.26, 0.18, 0.11)]]:
			var mi := MeshInstance3D.new()
			var caja := BoxMesh.new()
			caja.size = b[0]
			mi.mesh = caja
			mi.position.y = 0.035
			mi.material_override = Estilo.material_acuarela(b[1], false, false, 0.2)
			acostado.add_child(mi)
	for p: Array in partes:
		var mi := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = p[0]
		c.bottom_radius = p[1]
		c.height = p[2]
		c.radial_segments = p[3]
		c.rings = 1
		mi.mesh = c
		mi.position.y = p[4]
		mi.material_override = Estilo.material_acuarela(p[5], false, false, p[6])
		acostado.add_child(mi)
	return nodo


## El nombre de lo que hay en el piso aparece al apuntarlo (o con Alt).
func _carteles_del_piso() -> void:
	var bajo := senuelo_en(get_viewport().get_mouse_position()) if cursor_activo and not senuelos.is_empty() else {}
	for s: Dictionary in senuelos:
		if is_instance_valid(s.nodo):
			(s.nodo.get_node("Cartel") as Label3D).visible = mostrar_todo or (not bajo.is_empty() and s.nodo == bajo.nodo)


## Lo que dejaste en el piso y nadie levantó, bajo el cursor (o vacío).
func senuelo_en(pos: Vector2) -> Dictionary:
	var mejor := {}
	var dist := 30.0
	if nivel_vista != Mision.Capa.SUPERFICIE:
		return mejor
	for s: Dictionary in senuelos:
		var d := camara.a_pantalla(s.pos + Vector3(0, 0.15, 0)).distance_to(pos)
		if d < dist:
			dist = d
			mejor = s
	return mejor


func poner_senuelo(tipo: String, donde: Vector3) -> Dictionary:
	var nodo := _objeto_del_piso(tipo)
	nodo.position = Vector3(donde.x, donde.y + 0.02, donde.z)
	var l := Label3D.new()
	l.text = tipo
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.00083
	l.font_size = 24
	l.outline_size = 8
	l.modulate = Color(0.75, 0.9, 1.0, 0.85)
	l.outline_modulate = Color(0.05, 0.06, 0.1)
	l.position = Vector3(0, 0.55, 0)
	l.name = "Cartel"
	l.visible = false
	nodo.add_child(l)
	add_child(nodo)
	var s := {"tipo": tipo, "pos": nodo.position, "nodo": nodo, "reservado": null, "tomado": false}
	senuelos.append(s)
	stats.senuelos += 1
	return s


## Un soldado levanta el señuelo: desaparece del piso.
func tomar_senuelo(s: Dictionary) -> void:
	s.tomado = true
	if is_instance_valid(s.nodo):
		s.nodo.queue_free()
	senuelos.erase(s)


## Alguien leyó la orden de guardia del oficial (o Rufina se la oyó): quedan a la vista todas las rondas.
func leer_orden(como := "La orden de guardia del oficial: horarios y recorridos de cada soldado. Ahora ves todas las rondas.") -> void:
	if orden_leida:
		return
	orden_leida = true
	sonido.efecto("papel", null, -2.0)
	hud.aviso(como, 6.0)


## Luz (0 a 1) que recibe un punto del mundo.
func luz_en(p: Vector3) -> float:
	return luces.en(p) if luces else 1.0


## Farol encendido más cercano a un punto (o -1).
func _farol_cerca(p: Vector3, radio := 14.0) -> int:
	var mejor := -1
	for i in faroles.size():
		var f: Dictionary = faroles[i]
		var d := Vector2(p.x - f.celda.x - 0.5, p.z - f.celda.y - 0.5).length()
		if f.encendido and d < radio:
			radio = d
			mejor = i
	return mejor


## Farol bajo el cursor (o -1).
func _farol_en(pos: Vector2) -> int:
	if vista_sub:
		return -1
	for i in faroles.size():
		var c: Vector2i = faroles[i].celda
		for h in [3.05, 1.8]:
			if camara.a_pantalla(Vector3(c.x + 0.5, h, c.y + 0.5)).distance_to(pos) < 24.0:
				return i
	return -1


func apagar_farol(i: int, romper: bool) -> void:
	var f: Dictionary = faroles[i]
	if f.roto or (not f.encendido and not romper):
		return
	f.encendido = false
	f.roto = romper
	stats.faroles += 1
	var p := Vector3(f.celda.x + 0.5, 3.0, f.celda.y + 0.5)
	if romper:
		sonido.efecto("cebar", p, 4.0, 0.25)
		emitir_ruido(Vector3(p.x, 0, p.z), Comando.RUIDO_PIEDRA * 1.25, "piedra", false)
		hud.aviso("¡Vidrio roto! Ese farol no se enciende más, pero el ruido se oyó.", 3.0)
	else:
		sonido.efecto("agua", p, -6.0, 0.15)
		hud.aviso("Farol apagado: a oscuras ven la mitad. El sereno va a venir a encenderlo.", 3.5)
	efectos.polvo(p, false)
	_animar_farol(i, 0.0, 0.25)


func encender_farol(i: int) -> void:
	var f: Dictionary = faroles[i]
	if f.roto or f.encendido:
		return
	f.encendido = true
	_animar_farol(i, 1.0, 0.8)


func _animar_farol(i: int, nivel: float, dur: float) -> void:
	var f: Dictionary = faroles[i]
	var tw := create_tween()
	tw.tween_method(func(v: float): f.nivel = v, f.nivel, nivel, dur)
	(f.halo as Node3D).visible = nivel > 0.0
	(f.luz as Node3D).visible = true
	var m := (f.vidrio as MeshInstance3D).material_override as StandardMaterial3D
	m.albedo_color = Color(1.0, 0.78, 0.42) * 2.2 if nivel > 0.0 else Color(0.10, 0.12, 0.17)
	# la regla de juego cambia ya mismo; la luz, en un parpadeo
	var antes: float = f.nivel
	f.nivel = nivel
	luces.recalcular()
	f.nivel = antes


func _piedra_cayo(donde: Vector3) -> void:
	for i in faroles.size():
		var f: Dictionary = faroles[i]
		if not f.roto and Vector2(donde.x - f.celda.x - 0.5, donde.z - f.celda.y - 0.5).length() < 0.8:
			apagar_farol(i, true)
			return
	if mision.es_agua(floori(donde.x), floori(donde.z)):
		donde.y = Casco.AGUA
		for i in 3:
			efectos.salpicar(donde + Vector3(randf_range(-0.15, 0.15), 0, randf_range(-0.15, 0.15)), 2.4)
		sonido.efecto("chapuzon", donde, 2.0)
		emitir_ruido(Vector3(donde.x, 0, donde.z), Comando.RUIDO_PIEDRA * 2.0, "piedra", false)      # en el agua se oye de lejos
		return
	sonido.efecto("piedra", donde, 2.0)
	guion.piedra_cayo(donde)
	emitir_ruido(donde, Comando.RUIDO_PIEDRA, "piedra", false)


func celda_cavada(c: Vector2i) -> void:
	mision.cavar(c.x, c.y)
	nav.abrir_subsuelo(c.x, c.y)
	subsuelo.cavada(c)
	if campanas > 0.0:
		celdas_con_campanas += 1
	if mision.es_objetivo(c.x, c.y) and not llego_objetivo:
		llego_objetivo = true
		sonido.voz("b_objetivo", "bautista")
		hud.aviso("Bautista está debajo de la cuadra. Que se pare en la zona roja y coloque la pólvora (G).", 5.0)


func plantar_carga(pos: Vector3, por := "mina") -> void:
	carga_lista = true
	llego_objetivo = true
	via = por
	pos_carga = pos
	if por == "carro":          # el barril ya está en el carro
		sonido.voz("n_carro", "benito")
		hud.aviso("La pólvora quedó en la cuadra. Benito sale caminando, y los dos de vuelta a la casa.", 5.0)
		return
	var barril := MeshInstance3D.new()
	var cil := CylinderMesh.new()
	cil.top_radius = 0.3
	cil.bottom_radius = 0.3
	cil.height = 0.8
	barril.mesh = cil
	barril.material_override = Estilo.material_acuarela(Color(0.5, 0.35, 0.2), false)
	barril.position = pos + Vector3(0.3, 0.4, 0.3)
	(self as Node if por == "techo" else subsuelo as Node).add_child(barril)
	sonido.voz("b_polvora", "bautista")
	hud.aviso("La pólvora está colocada. Ahora, los dos de vuelta a la casa alquilada.", 5.0)


func _tocar_campanas() -> void:
	campanas = DUR_CAMPANAS
	t_campana = ENTRE_CAMPANAS
	sonido.efecto("campanas", null, 0.0, 0.0)
	if _primera_campana:
		_primera_campana = false
		sonido.voz("b_campanas", "bautista")
		hud.aviso("¡Campanas de San Ignacio! Mientras suenan, el ruido de la pala casi no se oye.", 5.0)


## Un soldado da la alarma. Solo se pierde si descubren la mina; si no, la ciudad se
## complica: tambores, refuerzos desde la Ranchería y soldados que buscan y disparan.
func alarma(g: Guardia, motivo: String) -> void:
	if terminado:
		return
	if motivo == "mina":
		perder("mina")
		return
	var donde: Vector3 = g.foco if g else Vector3(15, 0, 12)
	var nueva := not alarma_activa
	alarma_activa = true
	t_alarma = DUR_ALARMA
	if nueva:
		stats.alarmas += 1
		sonido.efecto("tambores", null, 2.0, 0.0)
		sonido.musica("alarma", 0.6, -2.0)
		camara.sacudir(0.25)
		var textos := {
			"visto": "¡ALARMA! Los vieron. Escóndanse o salgan de su vista: con la alarma, disparan.",
			"cuerpo": "¡ALARMA! Encontraron a un soldado tirado. Escondé los cuerpos la próxima vez.",
			"desperto": "¡ALARMA! Un soldado se despertó. A los desmayados hay que atarlos.",
			"sereno": "¡ALARMA! El sereno dio el grito.",
		}
		hud.aviso(textos.get(motivo, "¡ALARMA!"), 5.0)
		if refuerzos_llamados < dif("refuerzos"):
			_llamar_refuerzos(donde)
	if nueva:
		cuadrilla.empezar_busqueda()
	# cada soldado despierto: si ve a alguien, le apunta; si está cerca, va a buscar. No van en fila: cierran por los costados
	var orden := 1 if g else 0
	for gg in guardias:
		if gg == g or not gg.activo() or gg.estado == Guardia.Estado.ALARMA:
			continue
		var blanco: Comando = null
		for c in comandos:
			if gg.ve_a(c, true):
				blanco = c
				break
		if blanco:
			gg.entrar_en_alarma(blanco, blanco.global_position)
		elif gg.global_position.distance_to(donde) < 16.0 and gg.estado != Guardia.Estado.DISTRAIDO:
			gg.entrar_en_alarma(null, cuadrilla.entrada(gg, donde, orden))
			gg.foco = donde
			orden += 1


## Un soldado ve a un comando con la alarma dada: la alarma no se calma y el disfraz cae.
func avistado(c: Comando) -> void:
	if alarma_activa:
		t_alarma = DUR_ALARMA
	c.quemado = true


func _llamar_refuerzos(donde: Vector3) -> void:
	refuerzos_llamados += 1
	var r := guion.refuerzos()
	if r.is_empty():
		return
	var salidas: Array = r.salidas
	var rondas: Array = r.rondas
	for i in 2:
		var d := {"id": "r%d_%d" % [refuerzos_llamados, i], "capa": Mision.Capa.SUPERFICIE, "tipo": "patrulla",
				"puntos": rondas[i], "refuerzo": true}
		var g := _crear_guardia(d)
		g.global_position = Mision.celda_a_mundo(Vector3i(salidas[i].x, salidas[i].y, Mision.Capa.SUPERFICIE))
		g.entrar_en_alarma(null, donde)
	hud.aviso(r.aviso, 3.5)


func herir(c: Comando, _g: Guardia) -> void:
	if terminado or c.t_gracia > 0.0:
		return
	c.recibir_herida()
	hud.herido(c)
	camara.sacudir(0.35)
	if c.heridas <= 0:
		perder("capturado")


func _calmar_alarma() -> void:
	alarma_activa = false
	for c in comandos:
		c.quemado = false
	sonido.musica(guion.musica(), 3.0, -3.0)
	hud.aviso("La alarma se calmó. Pero quedaron más soldados en la calle.", 4.0)


func perder(motivo: String) -> void:
	if terminado:
		return
	terminado = true
	victoria = false
	fase = "fin"
	sonido.parar_musica(1.0)
	var texto := guion.texto_derrota(motivo)
	var voz := guion.voz_derrota(motivo)
	camara.sacudir(0.4)
	sonido.efecto("tambores", null, 2.0, 0.0)
	await _esperar_fijo(1.8)
	sonido.voz(voz, "narrador")
	hud.mostrar_fin(false, texto, {}, stats, guion.titulo_derrota(motivo))


var cursor_activo := true       # el video de demostración lo apaga (no hay mouse)
var _ultimo_elegido: Comando
var _t_tecla := 0
var _cajas_edificio := {}
var _alt_corte := 100.0
var _caja_actual := Rect2()


## Caja (en metros) del edificio techado que contiene la celda, con sus muros; vacía si es afuera.
func caja_edificio(c: Vector3i) -> Rect2:
	if c.z != Mision.Capa.SUPERFICIE or not mision.techada(c.x, c.y) or mision.sup(c.x, c.y) in "#W":
		return Rect2()
	var clave := Vector2i(c.x, c.y)
	if _cajas_edificio.has(clave):
		return _cajas_edificio[clave]
	var visto := {clave: true}
	var pila: Array[Vector2i] = [clave]
	var mn := clave
	var mx := clave
	while not pila.is_empty():
		var a: Vector2i = pila.pop_back()
		mn = Vector2i(mini(mn.x, a.x), mini(mn.y, a.y))
		mx = Vector2i(maxi(mx.x, a.x), maxi(mx.y, a.y))
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var b: Vector2i = a + d
			if visto.has(b) or not mision.dentro(b.x, b.y):
				continue
			if mision.techada(b.x, b.y) and not mision.sup(b.x, b.y) in "#WG" and mision.sup(b.x, b.y) != "D":
				visto[b] = true
				pila.append(b)
	# con cornisas, rejas y tejaditos: lo que sobresale de la fachada también se corta
	var r := Rect2(mn.x - 1.0, mn.y - 1.0, mx.x - mn.x + 3.0, mx.y - mn.y + 3.0).grow_side(SIDE_BOTTOM, 0.75)
	if r.position.y > 11.0:
		r = r.grow_side(SIDE_TOP, 0.75).grow_side(SIDE_BOTTOM, -0.75)
	for k in visto:
		_cajas_edificio[k] = r
	return r




## ¿Hay un muro o un techo entre la cámara y este personaje? Recorre el rayo sobre la grilla.
func _tapado(p: Vector3) -> bool:
	var d := camara.rayo(camara.a_pantalla(p + Vector3(0, 0.8, 0)))[1] as Vector3
	if d.y > -0.05:
		return false
	d = -d / absf(d.y)      # por cada metro que sube, cuánto se corre
	for alto in [0.25, 1.0, 1.7]:
		var h: float = alto
		while p.y + h < 4.7:
			var q: Vector3 = p + Vector3(0, alto, 0) + d * (h - alto)
			var y := p.y + h
			var cx := floori(q.x)
			var cz := floori(q.z)
			if mision.dentro(cx, cz):
				if y < _tapa_hasta(cx, cz) and p.y < 3.0 and mision.hay_muro(Vector2(q.x, q.z)):
					return true
				if y > 3.7 and y < 4.2 and nivel_vista != Mision.Capa.SUPERFICIE and mision.techada(cx, cz) and p.y < 3.0:
					return true
			h += 0.15
	return false


## Con un comando adentro, se le bajan los muros a ese edificio (el de enfrente conserva la fachada
## hasta que alguien entra). Lo que tapa un muro se ve como silueta: nada se abre con el mouse.
func _actualizar_cortes(delta: float) -> void:
	var caja := Rect2()
	if fase == "juego" and not terminado and nivel_vista == Mision.Capa.SUPERFICIE:
		for c in [seleccionado] + comandos:
			if c:
				var r := caja_edificio(c.celda())
				if r.size != Vector2.ZERO and _tapa_hasta(floori(r.get_center().x), floori(r.get_center().y)) > 4.0:
					caja = r
					break
	if caja.size != Vector2.ZERO:
		if caja != _caja_actual:
			_caja_actual = caja
			_alt_corte = 4.6
			RenderingServer.global_shader_parameter_set("corte_caja",
					Vector4(caja.position.x, caja.position.y, caja.end.x, caja.end.y))
		_alt_corte = move_toward(_alt_corte, ALTURA_CORTE, delta * 9.0)
	elif _alt_corte < 50.0:
		_alt_corte = move_toward(_alt_corte, 4.6, delta * 12.0)
		if _alt_corte >= 4.6:
			_alt_corte = 100.0
			_caja_actual = Rect2()
	RenderingServer.global_shader_parameter_set("corte_altura", _alt_corte)


## Calidad gráfica: 0 alta, 1 media, 2 baja. Arranca en alta; en automático (se elige en el menú) baja sola si la máquina no llega.
const CALIDADES := ["Alta", "Media", "Baja"]
static var calidad := 0
static var calidad_auto := false


func poner_calidad(n: int) -> void:
	calidad = clampi(n, 0, 2)
	n = calidad
	if rendimiento:
		rendimiento.aplicar()
	_env.glow_enabled = n < 2
	if Entorno.moderno():
		Entorno.calidad(_env, n)


## Las sombras de farol cuestan caro: solo las tienen los más cercanos a donde se está mirando.
func _sombras_de_farol() -> void:
	var foco := camara.punto_en_piso(get_viewport().get_visible_rect().size * 0.5)
	var orden: Array = []
	for f in faroles:
		var l: OmniLight3D = f.luz
		orden.append([Vector2(l.position.x - foco.x, l.position.z - foco.z).length(), l])
	orden.sort_custom(func(x, y): return x[0] < y[0])
	var cuantos := rendimiento.faroles_con_sombra()
	for i in orden.size():
		(orden[i][1] as OmniLight3D).shadow_enabled = i < cuantos and orden[i][0] < camara.tam * 1.3 + 5.0


func _process(delta: float) -> void:
	_alcance_de_sombra()
	_t += delta
	_sombras_de_farol()
	if seleccionado and guion.nivel_para(seleccionado) != _capa_elegido:
		_capa_elegido = guion.nivel_para(seleccionado)      # subió o bajó: la vista lo acompaña
		poner_nivel(_capa_elegido)
	_actualizar_edificios(delta)
	_actualizar_ocultos(delta)
	_mecer_barcos(_t)
	_mover_sogas()
	for i in _faroles.size():
		if fase == "final":
			break
		_faroles[i].light_energy = (LUZ_FAROL + sin(_t * 9.0 + i * 1.7) * 0.35 + sin(_t * 23.0 + i) * 0.2) * faroles[i].nivel * brillo_faroles
	for i in _antorchas.size():
		var a: Array = _antorchas[i]
		var f := sin(_t * 13.0 + i * 3.1) * 0.25 + sin(_t * 31.0 + i) * 0.15
		(a[0] as OmniLight3D).light_energy = 3.4 + f * 1.2
		(a[1] as Node3D).scale = Vector3(1.0, 1.0 + f * 0.5, 1.0)
	for i in _velas.size():
		_velas[i].light_energy = 1.5 + sin(_t * 11.0 + i * 2.3) * 0.14 + sin(_t * 29.0 + i * 0.7) * 0.1
	sonido.subsuelo = lerpf(sonido.subsuelo, 1.0 if vista_sub else 0.0, clampf(delta * 3.0, 0.0, 1.0))
	if fase == "titulo":
		camara.giro_objetivo += delta * 2.5
	_mat_tinta.set_shader_parameter("alto_vista", camara.tam)
	_t_fijado -= delta
	if _t_fijado <= 0.0:
		guardia_fijado = null
	_actualizar_cortes(delta)
	_dibujar_rutas()
	_carteles_del_piso()
	hud.cursor(_cursor_segun() if cursor_activo else "normal")
	if get_tree().paused or terminado or not empezado:
		return
	t_juego += delta
	t_aturdidos = maxf(0.0, t_aturdidos - delta)
	if guion.hay_sigilo():
		cuadrilla.procesar(delta)
	if alarma_activa:
		t_alarma -= delta
		if t_alarma <= 0.0:
			_calmar_alarma()
	for h in huellas.duplicate():
		h.edad += delta
		if h.edad > 30.0:
			huellas.erase(h)
	_t_aviso_oido -= delta
	_t_confirmar -= delta
	_t_voz_aviso -= delta
	if campanas > 0.0:
		campanas -= delta
	elif guion.hay_campanas():
		t_campana -= delta
		if t_campana <= 0.0:
			_tocar_campanas()
	for n in _ruidos_sub.duplicate():
		n[1] -= delta
		if n[1] <= 0.0:
			_ruidos_sub.erase(n)
	if guion.cumplida(delta):
		_ganar()


func desafios() -> Array:
	return guion.desafios()


func _puntaje() -> Dictionary:
	var estrellas := guion.estrellas()
	var mencion := ""
	if not guion.hay_sigilo():
		mencion = guion.mencion()
	elif stats.noqueados == 0:
		mencion = "Ni un chichón: nadie se enteró de nada"
	elif stats.cuerpos_descubiertos == 0 and stats.alarmas == 0:
		mencion = "Fantasmas del Buenos Aires ocupado"
	return {"estrellas": estrellas, "rango": guion.rangos()[estrellas], "mencion": mencion, "desafios": desafios(),
			"dificultad": DIFICULTADES[dificultad].nombre}


func _ganar() -> void:
	terminado = true
	victoria = true
	fase = "final"
	var punt := _puntaje()
	var texto := guion.texto_final()
	var deja := guion.consecuencias()
	deja["estrellas"] = maxi(punt.estrellas, int(Ajustes.resultado(cual).get("estrellas", 0)))
	Ajustes.guardar("campaña", cual, deja)
	if OS.get_environment("RECONQUISTA_SIN_INTRO") == "1":
		hud.mostrar_fin(true, texto, punt, stats)
		return
	poner_vista(false)
	camara.bloqueada = true
	hud.modo_cine(true)
	sonido.parar_musica(2.0)
	await guion.final()
	hud.modo_cine(false)
	hud.mostrar_fin(true, texto, punt, stats)


## La mina revienta debajo de la cuadra: tres golpes seguidos, el techo se abre y queda ardiendo.
func _volar_la_cuadra(centro: Vector3) -> void:
	sonido.efecto("explosion", null, 4.0, 0.0)
	efectos.explosion(centro)
	efectos.boquete(centro, 2.3)
	camara.sacudir(1.8)
	for c in comandos:
		c.get_node("Seleccion").visible = false
	for g in guardias:
		if not g.activo():
			continue
		var d := Vector2(g.global_position.x - centro.x, g.global_position.z - centro.z).length()
		if d < 6.5:
			g.noquear()
		else:
			g.correr_a(Vector3(centro.x + signf(g.global_position.x - centro.x) * 4.5, 0, 12.6))      # los que quedan en pie corren a la cuadra
	for d in [[0.38, Vector3(-3.1, 0, 0.3), 0.55], [0.36, Vector3(3.3, 0, -0.4), 0.45]]:
		await _esperar_fijo(d[0])
		sonido.efecto("explosion", null, 0.0, 0.15)
		efectos.explosion(centro + d[1], d[2])
		camara.sacudir(1.0)


## Cambia la noche por el alba del 12 de agosto.
func _amanecer() -> void:
	clima.escampar()
	var tw := create_tween().set_parallel()
	tw.tween_property(_env, "background_color", Color(0.45, 0.38, 0.42), 2.0)
	tw.tween_property(_env, "ambient_light_color", Color(0.60, 0.64, 0.76), 2.0)
	tw.tween_property(_env, "ambient_light_energy", 0.52, 2.0)
	tw.tween_property(_env, "fog_light_color", Color(0.75, 0.6, 0.55), 2.0)
	tw.tween_property(_luna, "light_color", Color(1.0, 0.80, 0.60), 2.0)
	tw.tween_property(_luna, "light_energy", 1.15, 2.0)
	tw.tween_property(_luna, "rotation_degrees", Vector3(-22, -100, 0), 2.0)
	for f in _faroles:
		tw.tween_property(f, "light_energy", 0.4, 2.0)


# ------------------------------------------------------------------ órdenes y la seña
## Ejecuta una orden, o la deja preparada si se planea (Shift): con T, todas a la vez.
func _ordenar(c: Comando, tipo: String, arg: Variant, planear := false) -> String:
	if planear:
		_quitar_plan(c)
		plan[c] = {"tipo": tipo, "arg": arg, "marca": _marca_plan(c, tipo, arg)}
		hud.aviso("Orden preparada para %s. Shift+orden para el otro; T da la seña y actúan juntos." % c.nombre, 3.5)
		if plan.size() == 1 and not _consejos.has("sena"):
			_consejos["sena"] = true
			sonido.voz("n_sena", "benito")
		return ""
	if c.bote and not tipo in ["ir", "piedra", "embarcar"]:
		return "Primero hay que bajar del bote (B)."
	if not c._salto.is_empty():
		return "Que termine de subir."
	if c.carro and not tipo in ["ir", "silbar", "agua", "carro"]:
		var e := c.soltar_carro()          # para lo demás hacen falta las manos
		if not e.is_empty():
			return e
	match tipo:
		"embarcar":
			return c.ordenar_embarcar(arg)
		"usar":
			return c.ordenar_usar(arg)
		"acechar":
			return c.acechar()
		"carro":
			return c.ordenar_carro()
		"mecha":
			return c.ordenar_mecha(arg)
		"polvora_carro":
			return c.ordenar_cargar_carro(arg)
		"canon":
			return c.ordenar_canon(arg[0], arg[1])
		"ir":
			return "" if c.ordenar_ir(arg[0], arg[1]) else "%s no puede llegar ahí." % c.nombre
		"cavar":
			return c.ordenar_cavar(arg)
		"piedra":
			return c.tirar_piedra(arg)
		"silbar":
			return c.silbar()
		"agua":
			return c.ofrecer_agua()
		"llamar":
			return c.llamar()
		"servir":
			return c.servir()
		"escuchar":
			return c.escuchar()
		"apagar":
			return c.ordenar_apagar(arg)
		"golpear":
			return c.ordenar_golpear(arg)
		"atar":
			return c.ordenar_atar(arg)
		"cargar":
			return c.ordenar_cargar(arg)
		"esconder":
			return c.alternar_escondite()
		"revisar":
			return c.ordenar_revisar(arg)
		"senuelo":
			return c.dejar_senuelo(arg[0], arg[1])
		"levantar":
			return c.ordenar_levantar(arg)
	return ""


func dar_sena() -> void:
	if plan.is_empty():
		hud.aviso("No hay órdenes preparadas. Mantené Shift al dar una orden para prepararla.", 3.0)
		return
	var errores: Array[String] = []
	for c in plan.keys():
		var p: Dictionary = plan[c]
		var err := _ordenar(c, p.tipo, p.arg)
		if not err.is_empty():
			errores.append(err)
		_quitar_plan(c)
	sonido.efecto("silbido", null, -10.0, 0.3)
	hud.aviso("¡Ahora!" if errores.is_empty() else errores[0], 2.0)


func _quitar_plan(c: Comando) -> void:
	if plan.has(c):
		var m: Node = plan[c].marca
		if is_instance_valid(m):
			m.queue_free()
		plan.erase(c)


func _marca_plan(c: Comando, tipo: String, arg: Variant) -> Node3D:
	var donde := c.global_position
	match tipo:
		"ir":
			donde = Mision.celda_a_mundo(arg[0])
		"cavar":
			donde = Mision.celda_a_mundo(Vector3i(arg.x, arg.y, Mision.Capa.SUBSUELO))
		"piedra":
			donde = arg
		"senuelo", "canon":
			donde = arg[1]
		"levantar":
			donde = arg.pos
		"usar":
			donde = (arg.nodo as Node3D).global_position
		"embarcar":
			if arg:
				donde = (arg as Bote).casco.global_position
		"mecha":
			if arg:
				donde = (arg as Node3D).position
		"apagar":
			if arg >= 0:
				donde = Vector3(faroles[arg].celda.x + 0.5, 0, faroles[arg].celda.y + 0.5)
		"golpear", "atar", "cargar", "revisar":
			donde = (arg as Guardia).global_position
	var l := Label3D.new()
	var textos := {"ir": "ir", "cavar": "cavar", "piedra": "piedra", "silbar": "silbar", "agua": "agua",
			"golpear": "golpear", "atar": "atar", "cargar": "cargar", "esconder": "esconderse", "revisar": "revisar", "apagar": "apagar",
			"acechar": "al acecho", "carro": "carro", "mecha": "mecha", "canon": "cañonazo", "levantar": "levantar"}
	l.text = "%d · %s" % [comandos.find(c) + 1, arg[0] if tipo == "senuelo" else textos.get(tipo, tipo)]
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.00104
	l.font_size = 32
	l.outline_size = 12
	l.modulate = Color(0.55, 0.85, 1.0)
	l.outline_modulate = Color(0.05, 0.08, 0.15)
	l.position = donde + Vector3(0, 1.9, 0)
	add_child(l)
	var anillo := _anillo_seleccion()
	anillo.visible = true
	(anillo.material_override as StandardMaterial3D).albedo_color = Color(0.55, 0.85, 1.0)
	anillo.position = Vector3(0, -1.85, 0)
	l.add_child(anillo)
	return l


## Una vez por misión: el sacristán, que está en el plan, toca las campanas.
func pedir_campanas() -> void:
	if campana_pedida:
		hud.aviso("El sacristán ya tocó una vez: no puede arriesgarse de nuevo.", 2.5)
		return
	if campanas > 0.0:
		hud.aviso("Ya están sonando.", 1.5)
		return
	campana_pedida = true
	var proxima := t_campana
	_tocar_campanas()
	t_campana = maxf(proxima, ENTRE_CAMPANAS * 0.6)
	hud.aviso("¡El sacristán toca a deshora! Mientras suenan, el ruido se tapa.", 4.0)


func _cuerpo_cerca(c: Comando, radio: float, solo_desmayados: bool) -> Guardia:
	for g in guardias:
		if g.activo() or g.cargado_por:
			continue
		if solo_desmayados and g.estado != Guardia.Estado.INCONSCIENTE:
			continue
		if g.global_position.distance_to(c.global_position) <= radio:
			return g
	return null


# ------------------------------------------------------------------ escondites y huellas
func escondite_libre(e: Vector2i) -> bool:
	return escondites.has(e) and escondites[e] == null and not carros.any(func(x): return x.polvora and x.celda == e)


func ocupar_escondite(e: Vector2i, quien: Node) -> void:
	escondites[e] = quien


func liberar_escondite(e: Vector2i) -> void:
	if escondites.has(e):
		escondites[e] = null


## Escondite libre pegado a la celda (en cruz o en diagonal).
func escondite_libre_junto_a(c: Vector3i) -> Variant:
	if c.z != Mision.Capa.SUPERFICIE:
		return null
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var e := Vector2i(c.x + dx, c.y + dy)
			if escondite_libre(e):
				return e
	return null


func escondite_libre_cerca(c: Vector3i, radio: int) -> Variant:
	var mejor: Variant = null
	var dist := INF
	for e in escondites:
		if not escondite_libre(e):
			continue
		var d := Vector2(e - Vector2i(c.x, c.y)).length()
		if d <= radio and d < dist and celda_junto_a(e, c) != null:
			dist = d
			mejor = e
	return mejor


## La celda transitable pegada al escondite más cercana a `desde`.
## Todos los que caminan por el pueblo.
func gente() -> Array:
	return comandos + guardias + ([sereno] if sereno else [])


## El punto de la celda donde entra una persona sin meterse adentro de nada.
func lugar_en(c: Vector3i) -> Vector3:
	return nav.acomodar("aguatero", Mision.celda_a_mundo(c))


func celda_junto_a(e: Vector2i, desde: Vector3i) -> Variant:
	var mejor: Variant = null
	var dist := INF
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n: Vector2i = e + d
		if not nav.transitable_para("aguatero", Vector3i(n.x, n.y, Mision.Capa.SUPERFICIE)):
			continue
		var dd := Vector2(n - Vector2i(desde.x, desde.y)).length()
		if dd < dist:
			dist = dd
			mejor = Vector3i(n.x, n.y, Mision.Capa.SUPERFICIE)
	return mejor


func dejar_huella(pos: Vector3, giro: float, honda: bool) -> void:
	_id_huella += 1
	efectos.huella(pos, giro, honda)
	huellas.append({"id": _id_huella, "pos": Vector3(pos.x, 0.0, pos.z), "edad": 0.0, "hondas": honda})
	if huellas.size() > 160:
		huellas.pop_front()
	if not _consejos.has("huellas"):
		_consejo("huellas", ("La arena mojada" if guion.de_dia() else "Con la garúa, el barro") + " guarda las huellas. Si un soldado las ve, las sigue.", 5.0)


# ------------------------------------------------------------------ marcas (Alt) y rutas
func _preparar_marcas() -> void:
	_marcas = Node3D.new()
	_marcas.visible = false
	add_child(_marcas)
	for e in escondites:
		_marca(Mision.celda_a_mundo(Vector3i(e.x, e.y, Mision.Capa.SUPERFICIE)) + Vector3(0, 1.3, 0), "escondite", Color(0.75, 0.95, 0.6))
	for t in mision.trampillas:
		_marca(Mision.celda_a_mundo(Vector3i(t.x, t.y, Mision.Capa.SUPERFICIE)) + Vector3(0, 0.9, 0), "trampilla al sótano", Color(1.0, 0.85, 0.5))
	for esc in mision.escaleras:
		var b: Vector2i = esc[0]
		_marca(Mision.celda_a_mundo(Vector3i(b.x, b.y, Mision.Capa.SUPERFICIE)) + Vector3(0, 2.2, 0), "escalera a la azotea", Color(1.0, 0.85, 0.5))
	for u: Dictionary in guion.cosas():
		_marca((u.nodo as Node3D).global_position + Vector3(0, u.get("alto", 0.2) + 0.5, 0), u.texto, Color(1.0, 0.85, 0.5))
	_marca(Vector3(mision.zona_inicio.get_center().x, 2.6, mision.zona_inicio.get_center().y), guion.rotulo_refugio(), Color(0.95, 0.95, 0.85))
	_ruta_mat = StandardMaterial3D.new()
	_ruta_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ruta_mat.vertex_color_use_as_albedo = true
	_ruta_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ruta_mat.no_depth_test = true
	_ruta_mi = MeshInstance3D.new()
	_ruta_mi.mesh = _ruta_malla
	_ruta_mi.material_override = _ruta_mat
	_ruta_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ruta_mi)


func _marca(p: Vector3, texto: String, color: Color) -> void:
	var l := Label3D.new()
	l.text = texto
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.00099
	l.font_size = 28
	l.outline_size = 10
	l.modulate = color
	l.outline_modulate = Color(0.06, 0.05, 0.04)
	l.position = p
	_marcas.add_child(l)


## Recorrido de patrulla de un soldado (se calcula una vez).
func camino_patrulla(g: Guardia) -> PackedVector3Array:
	if _caminos_patrulla.has(g):
		return _caminos_patrulla[g]
	var puntos := PackedVector3Array()
	if g.datos.tipo == "patrulla":
		var ps: Array = g.datos.puntos
		for i in ps.size():
			var a: Vector2i = ps[i].celda
			var b: Vector2i = ps[(i + 1) % ps.size()].celda
			puntos.append_array(nav.camino(g.perfil, Vector3i(a.x, a.y, g.capa_guardia), Vector3i(b.x, b.y, g.capa_guardia)))
	_caminos_patrulla[g] = puntos
	return puntos


## Líneas: camino del comando elegido, ruta del soldado bajo el mouse (o de todos con Alt).
func _dibujar_rutas() -> void:
	if _ruta_malla == null:
		return
	_ruta_malla.clear_surfaces()
	if not empezado or terminado:
		return
	var lineas: Array = []
	for c in grupo:
		if not c.camino_actual.is_empty():
			var pts := PackedVector3Array([c.global_position])
			pts.append_array(c.camino_actual)
			lineas.append([pts, Color(1.0, 0.85, 0.35, 0.8)])
	var a_mostrar: Array = []
	if mostrar_todo or orden_leida:
		a_mostrar = guardias.duplicate()
	else:
		a_mostrar = guardias.filter(func(g): return g.escuchado or g == guardia_hover)
	for g in a_mostrar:
		if not g.activo():
			continue
		var ruta := camino_patrulla(g)
		if ruta.size() > 1:
			var col := Color(0.7, 0.6, 1.0, 0.7) if g.oficial else Color(0.95, 0.45, 0.35, 0.7)
			lineas.append([ruta, col])
	if lineas.is_empty():
		return
	_ruta_malla.surface_begin(Mesh.PRIMITIVE_LINES)
	for l in lineas:
		var pts: PackedVector3Array = l[0]
		for i in pts.size() - 1:
			var a := pts[i] + Vector3(0, 0.12, 0)
			var b := pts[i + 1] + Vector3(0, 0.12, 0)
			# punteado: segmentos cortos
			var largo := a.distance_to(b)
			var n := maxi(1, int(largo / 0.35))
			for k in n:
				if k % 2 == 1:
					continue
				_ruta_malla.surface_set_color(l[1])
				_ruta_malla.surface_add_vertex(a.lerp(b, float(k) / n))
				_ruta_malla.surface_set_color(l[1])
				_ruta_malla.surface_add_vertex(a.lerp(b, minf(1.0, float(k + 1) / n)))
	_ruta_malla.surface_end()


# ------------------------------------------------------------------ la soga
func _preparar_sogas() -> void:
	for d: Array in mision.sogas:
		sogas.append({"a": Mision.celda_a_mundo(d[0]), "b": Mision.celda_a_mundo(d[1]), "tendida": false, "malla": null})


## A qué altura pasa la soga (k: 0 a 1 entre las dos puntas). Con alguien colgado hace más panza.
func alto_de_soga(k: float, con_peso := false) -> float:
	return Mision.ALTURA[Mision.Capa.AZOTEA] + 0.66 - sin(clampf(k, 0.0, 1.0) * PI) * (0.34 if con_peso else 0.16)


func puede_colgarse(c: Comando, i: int) -> bool:
	return sogas[i].tendida or c.perfil == "pocero"


## El gancho agarró: la soga queda tensa y desde ahora cruzan los dos.
func tender_soga(i: int) -> void:
	var s: Dictionary = sogas[i]
	if s.tendida:
		return
	s.tendida = true
	nav.unir_soga("aguatero", i)
	var malla := MeshInstance3D.new()
	malla.mesh = ImmediateMesh.new()
	malla.material_override = Estilo.material_acuarela(Color(0.50, 0.40, 0.27), false, false, 0.12)
	add_child(malla)
	s.malla = malla
	_dibujar_soga(s, -1.0)
	if empezado and fase == "juego":
		sonido.efecto("piedra", s.b, -7.0, 0.1)
		_consejo("soga", "La soga quedó tendida: cruzan los dos. Colgado se te ve si un soldado pasa justo abajo.", 5.0)


## Un tubo fino que sigue la curva y se quiebra donde cuelga alguien.
func _dibujar_soga(s: Dictionary, peso: float) -> void:
	var im := (s.malla as MeshInstance3D).mesh as ImmediateMesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var a: Vector3 = s.a + (s.a - s.b).normalized() * 0.05
	var b: Vector3 = s.b + (s.b - s.a).normalized() * 0.35
	var lado := (b - a).normalized().cross(Vector3.UP)
	const N := 18
	const R := 0.017
	var puntos: Array[Vector3] = []
	for i in N + 1:
		var k := float(i) / N
		var p := a.lerp(b, k)
		var suelta := alto_de_soga(k)
		if peso >= 0.0:
			var tope := alto_de_soga(peso, true)
			var lineal := lerpf(alto_de_soga(0.0), tope, k / maxf(peso, 0.01)) if k < peso else lerpf(tope, alto_de_soga(1.0), (k - peso) / maxf(1.0 - peso, 0.01))
			suelta = lineal
		p.y = suelta
		puntos.append(p)
	for i in N:
		for j in 6:
			var u := TAU * j / 6.0
			var w := TAU * (j + 1) / 6.0
			var n1 := lado * cos(u) + Vector3.UP * sin(u)
			var n2 := lado * cos(w) + Vector3.UP * sin(w)
			for v: Array in [[puntos[i], n1], [puntos[i + 1], n1], [puntos[i + 1], n2], [puntos[i], n1], [puntos[i + 1], n2], [puntos[i], n2]]:
				im.surface_set_normal(v[1])
				im.surface_add_vertex(v[0] + v[1] * R)
	im.surface_end()


func _mover_sogas() -> void:
	for i in sogas.size():
		if not sogas[i].tendida:
			continue
		var peso := -1.0
		for c in comandos:
			if c.colgado() and c._trepa.soga == i:
				var a: Vector3 = sogas[i].a
				peso = clampf(Vector2(c.global_position.x - a.x, c.global_position.z - a.z).length() / a.distance_to(sogas[i].b), 0.02, 0.98)
		if peso != sogas[i].get("peso", -1.0):
			sogas[i]["peso"] = peso
			_dibujar_soga(sogas[i], peso)


# ------------------------------------------------------------------ guardar y cargar
func guardar_partida() -> void:
	if terminado or fase != "juego":
		return
	var no_se_puede := guion.puede_guardar()
	if not no_se_puede.is_empty():
		hud.aviso(no_se_puede, 3.0)
		return
	stats.guardados += 1
	var cavadas: Array = []
	for y in mision.alto:
		for x in mision.ancho:
			if mision.sub(x, y) == "_":
				cavadas.append([x, y])
	var d := {
		"version": 1, "dificultad": dificultad, "t_juego": t_juego, "campanas": campanas, "t_campana": t_campana,
		"campana_pedida": campana_pedida, "veces_oido": veces_oido, "llego_objetivo": llego_objetivo,
		"carga_lista": carga_lista, "pos_carga": [pos_carga.x, pos_carga.y, pos_carga.z], "celdas_con_campanas": celdas_con_campanas, "stats": stats,
		"refuerzos": refuerzos_llamados, "cuadrilla": cuadrilla.guardado(), "alarma": alarma_activa, "t_alarma": t_alarma, "cavadas": cavadas,
		"comandos": comandos.map(func(c): return c.estado_guardado()),
		"guardias": guardias.map(func(g): return g.estado_guardado()),
		"cargando": comandos.map(func(c): return c.cargando.id if c.cargando else ""),
		"consejos": _consejos.keys(),
		"orden_leida": orden_leida, "mision": cual, "via": via, "sogas": sogas.map(func(x): return x.tendida), "guion": guion.guardado(),
		"faroles": faroles.map(func(f): return [f.encendido, f.roto]),
		"senuelos": senuelos.map(func(x): return [x.tipo, x.pos.x, x.pos.y, x.pos.z]),
		"carros": carros.map(func(x): return x.estado_guardado()),
		"botes": botes.map(func(x): return x.estado_guardado()),
		"polvorines": polvorines.map(func(x): return [x.gastada, x.t if x.encendida else 0.0]),
		"canones": canones.map(func(x): return [x.gastado, x.rotation.y]),
	}
	var f := FileAccess.open(RUTA_GUARDADO, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))
		f.close()
	sonido.efecto("papel", null, -2.0)
	hud.aviso("Partida guardada (F9 para volver a este momento).", 2.5)


func cargar_partida() -> void:
	if not FileAccess.file_exists(RUTA_GUARDADO):
		hud.aviso("No hay ninguna partida guardada (F5 guarda).", 2.5)
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(RUTA_GUARDADO))
	if typeof(d) != TYPE_DICTIONARY:
		hud.aviso("La partida guardada está dañada.", 2.5)
		return
	_pendiente = d
	cual = d.get("mision", "las_minas")
	dificultad = int(d.get("dificultad", dificultad))
	get_tree().paused = false
	get_tree().reload_current_scene()


func _aplicar_guardado(d: Dictionary) -> void:
	hud.ocultar_titulo()
	fase = "juego"
	t_juego = d.t_juego
	llego_objetivo = true
	campanas = 0.0
	for xy in d.cavadas:
		celda_cavada(Vector2i(int(xy[0]), int(xy[1])))
	llego_objetivo = d.llego_objetivo
	campanas = d.campanas
	t_campana = d.t_campana
	campana_pedida = d.campana_pedida
	veces_oido = int(d.veces_oido)
	celdas_con_campanas = int(d.celdas_con_campanas)
	for k in d.stats:
		stats[k] = int(d.stats[k])
	for k in d.get("consejos", []):
		_consejos[k] = true
	orden_leida = d.get("orden_leida", false)
	var sg: Array = d.get("sogas", [])
	for i in mini(sg.size(), sogas.size()):
		if sg[i]:
			tender_soga(i)
	guion.restaurar(d.get("guion", {}))
	for sv in d.get("senuelos", []):
		poner_senuelo(String(sv[0]), Vector3(sv[1], sv[2], sv[3]))
	var fs: Array = d.get("faroles", [])
	for i in mini(fs.size(), faroles.size()):
		if not fs[i][0]:
			faroles[i].encendido = false
			faroles[i].roto = fs[i][1]
			_animar_farol(i, 0.0, 0.01)
	_consejos["cavar"] = true
	var cs: Array = d.get("carros", [])
	for i in mini(cs.size(), carros.size()):
		carros[i].restaurar(cs[i])
	var ps: Array = d.get("polvorines", [])
	for i in mini(ps.size(), polvorines.size()):
		if ps[i][0]:
			polvorines[i].quitar()
		elif float(ps[i][1]) > 0.0:
			polvorines[i].encender()
			polvorines[i].t = ps[i][1]
	var ks: Array = d.get("canones", [])
	for i in mini(ks.size(), canones.size()):
		canones[i].gastado = ks[i][0]
		canones[i].rotation.y = ks[i][1]
		canones[i].ocupar()
	# refuerzos que ya habían salido
	var n_ref := int(d.refuerzos)
	for e in d.guardias:
		if String(e.id).begins_with("r") and String(e.id).contains("_"):
			var partes := String(e.id).substr(1).split("_")
			var i := int(partes[1])
			var rondas: Array = guion.refuerzos().rondas
			_crear_guardia({"id": e.id, "capa": Mision.Capa.SUPERFICIE, "tipo": "patrulla", "puntos": rondas[i], "refuerzo": true})
	refuerzos_llamados = n_ref
	for e in d.guardias:
		for g in guardias:
			if g.id == e.id:
				g.restaurar(e)
				if g.escondido_en.x >= 0:
					ocupar_escondite(g.escondido_en, g)
	for i in comandos.size():
		comandos[i].restaurar(d.comandos[i])
		var cid: String = d.cargando[i]
		if not cid.is_empty():
			for g in guardias:
				if g.id == cid:
					comandos[i].cargando = g
					g.cargado_por = comandos[i]
	for i in mini(cs.size(), carros.size()):
		var quien := _comando(String(cs[i].lleva))
		if quien:
			quien.carro = carros[i]
			carros[i].tomar(quien)
	var bs: Array = d.get("botes", [])
	for i in mini(bs.size(), botes.size()):
		botes[i].restaurar(bs[i])
	if d.carga_lista:
		var pc: Array = d.get("pos_carga", [12.5, -3.0, 9.5])
		plantar_carga(Vector3(pc[0], pc[1], pc[2]), d.get("via", "mina"))
		sonido.callar()
	alarma_activa = d.alarma
	t_alarma = d.t_alarma
	cuadrilla.restaurar(d.get("cuadrilla", {}))
	_consejos["inicio"] = true
	empezado = false
	_empezar()
	if alarma_activa:
		sonido.musica("alarma", 0.5, -2.0)
	sonido.callar()
	seleccionar(comandos[0])
	camara.centrar_en(comandos[0].global_position)
	hud.aviso("Partida cargada.", 2.0)
