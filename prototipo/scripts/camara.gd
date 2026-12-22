class_name CamaraTactica
extends Node3D
## Cámara táctica con teleobjetivo: tiene perspectiva y paralaje, pero el mapa se lee como un plano.
##  · rueda: acerca o aleja hacia donde apunta el mouse (7 a 48 m)
##  · Q / E: gira de a 90° (las cuatro vistas de afuera)
##  · Ctrl o Alt + arrastrar con el botón del medio: giro libre de 360° e inclinación
##  · Alt + rueda: gira suave · Shift + rueda o RePág/AvPág: inclinación · Inicio: vista normal
##  · botón del medio: arrastrar el mapa · WASD/flechas: desplazar

const INCL_TUNEL := -58.0
const INCLINACION := -46.0       # la inclinación de siempre
const INCL_MIN := -80.0          # casi cenital
const INCL_MAX := -25.0          # rasante, de cine
const FOV := 27.0                # grados de alto: un tele de 90 mm
const TAM_MIN := 7.0
const TAM_MAX := 48.0
var inclinacion := INCLINACION
var inclinacion_objetivo := INCLINACION
var seguir: Node3D = null        # F3: la cámara acompaña al comando
var _girando := false
var objetivo := Vector3(18, 0, 13)
var tam := 26.0
var tam_objetivo := 26.0
var giro := 45.0
var giro_objetivo := 45.0
var limites := Rect2(0, 0, 36, 26)
var camara := Camera3D.new()
var _optica: CameraAttributesPractical
var bloqueada := false           # durante las cinemáticas el jugador no la mueve
var suavidad := 1.0              # <1: movimientos lentos de cine
var _arrastrando := false
var _sacudida := 0.0
var objetivo_libre := false      # en cine, el objetivo se desliza hacia _destino
var _destino := Vector3.ZERO
var _t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	camara.projection = Camera3D.PROJECTION_PERSPECTIVE
	camara.fov = FOV
	camara.near = 1.0
	camara.far = 420.0
	if Entorno.moderno():
		_optica = CameraAttributesPractical.new()
		camara.attributes = _optica
	add_child(camara)
	_aplicar()


func _aplicar() -> void:
	rotation_degrees = Vector3(inclinacion, giro, 0)
	position = objetivo
	var temblor := Vector3(sin(_t * 61.0), cos(_t * 53.0), 0.0) * _sacudida * 0.6
	var lejos := distancia()
	camara.position = Vector3(0, 0, lejos) + temblor
	RenderingServer.global_shader_parameter_set("foco_dist", lejos)
	if _optica:
		# de cerca, el fondo y lo que está adelante se desenfocan apenas; de lejos, todo nítido
		var k := smoothstep(20.0, 9.0, tam)
		_optica.dof_blur_far_enabled = k > 0.02
		_optica.dof_blur_near_enabled = k > 0.02
		_optica.dof_blur_far_distance = lejos + 5.0
		_optica.dof_blur_far_transition = 16.0
		_optica.dof_blur_near_distance = maxf(lejos - 4.5, 1.5)
		_optica.dof_blur_near_transition = 5.0
		_optica.dof_blur_amount = 0.04 * k


## A qué distancia del piso queda la cámara para que entren `tam` metros de alto.
func distancia() -> float:
	return tam * 0.5 / tan(deg_to_rad(FOV * 0.5))


func sacudir(fuerza: float) -> void:
	_sacudida = maxf(_sacudida, fuerza)


## Mueve la cámara de cine hacia un punto, tamaño y giro.
func plano(p: Vector3, tamano: float, giro_grados := 45.0, lento := 0.35, incl := INCLINACION) -> void:
	objetivo_libre = true
	inclinacion_objetivo = incl
	if lento <= 0.0:
		inclinacion = incl
	objetivo = Vector3(p.x, 0, p.z) if lento <= 0.0 else objetivo
	_destino = Vector3(p.x, 0, p.z)
	tam_objetivo = tamano
	giro_objetivo = giro_grados
	suavidad = lento if lento > 0.0 else 1.0


## Bajo tierra la cámara se acerca y mira más desde arriba: así se ve el fondo del túnel. Al volver, queda como estaba.
var _antes_de_bajar := []


func bajo_tierra(si: bool) -> void:
	if si and _antes_de_bajar.is_empty():
		_antes_de_bajar = [tam_objetivo, inclinacion_objetivo]
		tam_objetivo = minf(tam_objetivo, 12.0)
		inclinacion_objetivo = minf(inclinacion_objetivo, INCL_TUNEL)
	elif not si and not _antes_de_bajar.is_empty():
		tam_objetivo = _antes_de_bajar[0]
		inclinacion_objetivo = _antes_de_bajar[1]
		_antes_de_bajar = []


func centrar_en(p: Vector3) -> void:
	objetivo = Vector3(p.x, 0, p.z)


func _unhandled_input(e: InputEvent) -> void:
	if bloqueada:
		return
	if e is InputEventMouseButton:
		var b := e as InputEventMouseButton
		var rueda := 0
		if b.pressed and b.button_index == MOUSE_BUTTON_WHEEL_UP:
			rueda = -1
		elif b.pressed and b.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			rueda = 1
		if rueda != 0:
			if b.alt_pressed:
				giro_objetivo += rueda * 15.0
			elif b.shift_pressed:
				inclinacion_objetivo = clampf(inclinacion_objetivo - rueda * 4.0, INCL_MIN, INCL_MAX)
			else:
				_zoom_hacia(b.position, tam_objetivo * (1.12 if rueda > 0 else 1.0 / 1.12))
		elif b.button_index == MOUSE_BUTTON_MIDDLE:
			var girar := b.ctrl_pressed or b.alt_pressed
			_girando = b.pressed and girar
			_arrastrando = b.pressed and not girar
	elif e is InputEventMouseMotion and _girando:
		var m := e as InputEventMouseMotion
		giro_objetivo -= m.relative.x * 0.35
		giro = giro_objetivo
		inclinacion_objetivo = clampf(inclinacion_objetivo - m.relative.y * 0.25, INCL_MIN, INCL_MAX)
	elif e is InputEventMouseMotion and _arrastrando:
		var m := e as InputEventMouseMotion
		var escala := tam / get_viewport().get_visible_rect().size.y
		_desplazar(Vector2(-m.relative.x, -m.relative.y) * escala)
		seguir = null
	elif e is InputEventKey and e.pressed:
		var k := e as InputEventKey
		match k.keycode:
			KEY_Q:
				if not k.echo:
					giro_objetivo = _vista_siguiente(-1)
			KEY_E:
				if not k.echo:
					giro_objetivo = _vista_siguiente(1)
			KEY_PAGEUP:
				inclinacion_objetivo = clampf(inclinacion_objetivo + 4.0, INCL_MIN, INCL_MAX)
			KEY_PAGEDOWN:
				inclinacion_objetivo = clampf(inclinacion_objetivo - 4.0, INCL_MIN, INCL_MAX)
			KEY_HOME:
				giro_objetivo = _vista_siguiente(0)
				inclinacion_objetivo = INCLINACION
				tam_objetivo = 26.0


## La próxima de las cuatro vistas (45°, 135°, 225°, 315°) en el sentido pedido.
func _vista_siguiente(sentido: int) -> float:
	var k := (giro_objetivo - 45.0) / 90.0
	if sentido == 0:
		return roundf(k) * 90.0 + 45.0
	var cerca := absf(k - roundf(k)) < 0.05
	if sentido > 0:
		return (roundf(k) + 1.0 if cerca else ceilf(k)) * 90.0 + 45.0
	return (roundf(k) - 1.0 if cerca else floorf(k)) * 90.0 + 45.0


## Punto del piso (y = 0) bajo una posición de pantalla.
func punto_en_piso(pos_pantalla: Vector2, altura := 0.0) -> Vector3:
	var o := camara.project_ray_origin(pos_pantalla)
	var d := camara.project_ray_normal(pos_pantalla)
	if absf(d.y) < 0.001:
		return o
	return o + d * ((altura - o.y) / d.y)


## Acerca la cámara dejando quieto lo que está bajo el mouse.
func _zoom_hacia(pos_pantalla: Vector2, nuevo: float) -> void:
	nuevo = clampf(nuevo, TAM_MIN, TAM_MAX)
	var p := punto_en_piso(pos_pantalla)
	var centro := punto_en_piso(get_viewport().get_visible_rect().size * 0.5)
	var f := nuevo / tam_objetivo
	var desplazo := (p - centro) * (1.0 - f)
	objetivo += Vector3(desplazo.x, 0, desplazo.z)
	objetivo.x = clampf(objetivo.x, limites.position.x, limites.end.x)
	objetivo.z = clampf(objetivo.z, limites.position.y, limites.end.y)
	tam_objetivo = nuevo


func _desplazar(pantalla: Vector2) -> void:
	var adelante := -global_transform.basis.z
	adelante.y = 0
	adelante = adelante.normalized()
	var derecha := global_transform.basis.x
	derecha.y = 0
	derecha = derecha.normalized()
	objetivo += derecha * pantalla.x + adelante * (-pantalla.y) / sin(deg_to_rad(-inclinacion))
	objetivo.x = clampf(objetivo.x, limites.position.x, limites.end.x)
	objetivo.z = clampf(objetivo.z, limites.position.y, limites.end.y)


func _process(delta: float) -> void:
	_t += delta
	_sacudida = maxf(0.0, _sacudida - delta * 1.6)
	if bloqueada:
		if objetivo_libre:
			objetivo = objetivo.lerp(_destino, clampf(delta * suavidad, 0.0, 1.0))
		tam = lerpf(tam, tam_objetivo, clampf(delta * suavidad * 1.5, 0.0, 1.0))
		giro = lerp_angle(deg_to_rad(giro), deg_to_rad(giro_objetivo), clampf(delta * suavidad, 0.0, 1.0)) * 180.0 / PI
		inclinacion = lerpf(inclinacion, inclinacion_objetivo, clampf(delta * suavidad, 0.0, 1.0))
		_aplicar()
		return
	objetivo_libre = false
	suavidad = 1.0
	var mover := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		mover.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		mover.y += 1
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		mover.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		mover.x += 1
	if mover != Vector2.ZERO and not Input.is_key_pressed(KEY_ALT):
		_desplazar(mover.normalized() * tam * 0.9 * delta)
		seguir = null
	elif Input.is_key_pressed(KEY_ALT):
		# Alt + flechas: girar e inclinar, como en Commandos 3
		giro_objetivo += mover.x * 90.0 * delta
		inclinacion_objetivo = clampf(inclinacion_objetivo + mover.y * 40.0 * delta, INCL_MIN, INCL_MAX)
	if seguir and is_instance_valid(seguir):
		var p := seguir.global_position
		objetivo = objetivo.lerp(Vector3(p.x, 0, p.z), clampf(delta * 5.0, 0.0, 1.0))
	tam = lerpf(tam, tam_objetivo, clampf(delta * 8.0, 0.0, 1.0))
	giro = lerpf(giro, giro_objetivo, clampf(delta * 7.0, 0.0, 1.0))
	inclinacion = lerpf(inclinacion, inclinacion_objetivo, clampf(delta * 7.0, 0.0, 1.0))
	_aplicar()


## Rayo desde la cámara por la posición del mouse.
func rayo(pos_pantalla: Vector2) -> Array:
	return [camara.project_ray_origin(pos_pantalla), camara.project_ray_normal(pos_pantalla)]


func a_pantalla(p: Vector3) -> Vector2:
	return camara.unproject_position(p)
