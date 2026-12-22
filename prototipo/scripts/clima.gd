class_name Clima
extends Node3D
## El tiempo de esa noche de invierno: garúa que cada tanto se vuelve aguacero, con viento,
## relámpagos y niebla baja. También juega: el aguacero tapa los ruidos y achica la vista.

signal cambio(fuerte: bool)

const GARUA_MIN := 55.0
const GARUA_MAX := 85.0
const AGUACERO := 28.0
## Con aguacero pleno los ruidos llegan a poco más de la mitad y se ve un poco menos lejos.
const TAPA_RUIDO := 0.6
const TAPA_VISTA := 0.88

var fuerza := 0.0            # 0 garúa · 1 aguacero
var automatico := true
var escampa := false
var _meta := 0.0
var _t := 0.0
var _t_rayo := 9.0
var _rayo := 0.0             # lo que queda del relámpago
var _luna: DirectionalLight3D
var _env: Environment
var _luna_base := 0.0
var _ambiente_base := 0.0
var _fondo_base := Color.BLACK
var _mat_lluvia: ShaderMaterial
var _mat_salpica: ShaderMaterial
var _sonido: Sonido
var _audio: AudioStreamPlayer
var _camara: Node3D


func preparar(juego: Node) -> void:
	_luna = juego._luna
	_env = juego._env
	_luna_base = _luna.light_energy
	_ambiente_base = _env.ambient_light_energy
	_fondo_base = _env.background_color
	_camara = juego.camara
	_sonido = juego.sonido
	_t = randf_range(GARUA_MIN, GARUA_MAX)
	_mapa(juego.mision)
	if Entorno.de_dia:
		# mañana despejada: ni lluvia ni niebla, solo la brisa del río
		escampa = true
		automatico = false
		RenderingServer.global_shader_parameter_set("lluvia", 0.0)
		RenderingServer.global_shader_parameter_set("viento", 1.4)
		set_process(false)
		return
	_mat_lluvia = _tarjetas(3200, preload("res://shaders/lluvia.gdshader"))
	_mat_salpica = _tarjetas(1100, preload("res://shaders/salpicadura.gdshader"))
	for i in (0 if Entorno.moderno() else 3):
		_niebla(0.18 + i * 0.32, i)
	_audio = AudioStreamPlayer.new()
	_audio.bus = "Ambiente"
	_audio.stream = _sonido.cargar("res://assets/audio/sfx/aguacero.ogg", true)
	_audio.volume_db = -60.0
	add_child(_audio)
	_audio.play()


## Dónde llueve y a qué altura está el techo donde no: lo usan salpicaduras, niebla y el mojado de los pisos.
func _mapa(m: Mision) -> void:
	var img := Image.create(m.ancho, m.alto, false, Image.FORMAT_RGB8)
	for y in m.alto:
		for x in m.ancho:
			var c := m.sup(x, y)
			var techado := c in "_kmualroT#WDG"
			img.set_pixel(x, y, Color(0.0 if techado else 1.0, (4.0 if techado else 0.0) / 8.0, 0.0))
	RenderingServer.global_shader_parameter_set("mapa_cielo", ImageTexture.create_from_image(img))


func _tarjetas(cantidad: int, sombreado: Shader) -> ShaderMaterial:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = cantidad
	for i in cantidad:
		mm.set_instance_transform(i, Transform3D())
		mm.set_instance_custom_data(i, Color(randf(), randf(), randf(), randf()))
	var mat := ShaderMaterial.new()
	mat.shader = sombreado
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.custom_aabb = AABB(Vector3(-200, -10, -200), Vector3(400, 30, 400))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mat


func _niebla(y: float, i: int) -> void:
	var mi := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(110, 90)
	mi.mesh = pl
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/niebla.gdshader")
	m.set_shader_parameter("capa", float(i) + 0.13)
	m.set_shader_parameter("densidad", 0.15 - i * 0.03)
	m.render_priority = i
	mi.material_override = m
	mi.position = Vector3(12, y, 13)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _process(delta: float) -> void:
	if automatico and not escampa:
		_t -= delta
		if _t <= 0.0:
			poner(_meta < 0.5)
	fuerza = move_toward(fuerza, _meta, delta * 0.22)
	var abajo: float = _sonido.subsuelo
	RenderingServer.global_shader_parameter_set("lluvia", 0.0 if escampa else 1.0 + fuerza * 0.7)
	RenderingServer.global_shader_parameter_set("viento", 1.0 + fuerza * 1.3)
	var foco := _foco()
	_mat_lluvia.set_shader_parameter("centro", foco)
	_mat_salpica.set_shader_parameter("centro", foco)
	_audio.volume_db = linear_to_db(maxf(fuerza * (1.0 - abajo * 0.8), 0.001)) - 5.0
	if fuerza > 0.5 and not escampa:
		_t_rayo -= delta
		if _t_rayo <= 0.0:
			relampago()
	if _rayo > 0.0 or fuerza > 0.0:
		_iluminar(delta)


func _foco() -> Vector3:
	var p: Vector3 = _camara.global_position
	return Vector3(p.x, 0.0, p.z)


## Empieza el aguacero o vuelve la garúa.
func poner(fuerte: bool) -> void:
	if Entorno.de_dia:
		return
	_meta = 1.0 if fuerte else 0.0
	_t = AGUACERO if fuerte else randf_range(GARUA_MIN, GARUA_MAX)
	_t_rayo = randf_range(4.0, 8.0)
	cambio.emit(fuerte)


## Termina la noche: escampa.
func escampar() -> void:
	escampa = true
	_meta = 0.0


func relampago() -> void:
	_rayo = 1.0
	_t_rayo = randf_range(9.0, 16.0)
	var lejos := randf_range(0.5, 2.2)
	get_tree().create_timer(lejos, false).timeout.connect(func():
		_sonido.efecto("trueno_1" if lejos < 1.2 else "trueno_2", null, -4.0 - lejos * 3.0, 0.1))


func _iluminar(delta: float) -> void:
	if escampa:
		return
	_rayo = maxf(0.0, _rayo - delta * 1.7)
	# dos fogonazos: el primero corto y el segundo que se apaga despacio
	var f := maxf(smoothstep(0.86, 1.0, _rayo), smoothstep(0.80, 0.70, _rayo) * smoothstep(0.0, 0.70, _rayo) * 0.75) if _rayo > 0.0 else 0.0
	_luna.light_energy = _luna_base * (1.0 - fuerza * 0.25) + f * 2.4
	_env.ambient_light_energy = _ambiente_base * (1.0 - fuerza * 0.08) + f * 0.55
	_env.background_color = _fondo_base.lerp(Color(0.35, 0.42, 0.56), f)
	_env.background_energy_multiplier = 1.0 + f * 5.0


func tapa_ruido() -> float:
	return lerpf(1.0, TAPA_RUIDO, fuerza)


func tapa_vista() -> float:
	return lerpf(1.0, TAPA_VISTA, fuerza)
