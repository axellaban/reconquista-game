class_name CamaraTactica
extends Node3D
## Cámara táctica con teleobjetivo: tiene perspectiva y paralaje, pero el mapa se lee como un plano.
##  · mouse contra el borde de la pantalla, WASD o flechas: desplazar (Shift: más rápido)
##  · botón derecho y arrastrar: agarrar el mapa y llevarlo
##  · rueda: acerca o aleja hacia donde apunta el mouse (7 a 48 m) · también + y -
##  · trackpad, como en un mapa: dos dedos llevan la vista, el pellizco acerca, Ctrl u Opción + dos dedos gira
##  · botón del medio y arrastrar (o Alt/Ctrl + botón derecho): giro libre de 360° e inclinación
##  · Ctrl apretado y mover el mouse: giro libre de 360° e inclinación, sin tocar ningún botón
##  · Q / E: un toque gira 90°, apretada gira de corrido · Alt + rueda: gira suave · Shift + rueda o RePág/AvPág: inclinación · Inicio: vista normal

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
var arrastro := false            # el botón derecho movió el mapa: al soltarlo no cancela la orden
const BORDE := 18.0              # franja de la pantalla que empuja la vista
static var con_borde := true     # se puede apagar en el menú
var empujando := false
static var con_trackpad := false        # apareció un gesto: los dedos mueven, no hace falta el borde
static var dedos_acercan := false       # del menú: dos dedos acercan en vez de mover
static var rapidez := 1.0               # del menú: cuánto rinde cada gesto
static var escala_pan := 0.0            # puntos de pantalla por unidad de gesto (0: se calcula)
var hay_panel := Callable()             # con un panel abierto, los dedos son del panel
var _mano := 0.0                        # segundos que quedan de respuesta inmediata: la vista sigue a la mano
var _tecla_giro := 0
var _t_giro := 0.0
var girando_con_ctrl := false
var _recorrido_ctrl := 0.0       # los primeros píxeles no giran: Ctrl + clic sigue sumando al grupo
var _agarre := Vector3.ZERO      # el punto del piso que se agarró
var _boton_desde := Vector2.ZERO
var _mouse := Vector2.ZERO
var _mouse_adentro := false      # recién cuenta cuando el mouse se movió sobre la ventana
var _vel := Vector2.ZERO         # desplazamiento con arranque y freno suaves
var _ancla_pantalla := Vector2.ZERO
var _ancla := Vector3.INF        # lo que no se tiene que mover mientras el zoom avanza
var _yendo := false
var _ir := Vector3.ZERO
var _apuro := 6.0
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
	_soltar_todo()
	objetivo = Vector3(p.x, 0, p.z)


## Lleva la vista hasta ahí deslizándose. Cualquier movimiento del jugador la interrumpe.
func ir_a(p: Vector3, apuro := 6.0) -> void:
	if bloqueada:
		return
	_soltar_todo()
	seguir = null
	_ir = _acotar(Vector3(p.x, 0, p.z))
	_apuro = apuro
	_yendo = true


func girar(sentido: int) -> void:
	if not bloqueada:
		giro_objetivo = _vista_siguiente(sentido)


func acercar(factor: float) -> void:
	if not bloqueada:
		_ancla = Vector3.INF
		tam_objetivo = clampf(tam_objetivo * factor, TAM_MIN, TAM_MAX)


## ¿Está cómodo a la vista (no contra el borde)?
func se_ve(p: Vector3) -> bool:
	var v := get_viewport().get_visible_rect().size
	return Rect2(v * Vector2(0.08, 0.10), v * Vector2(0.84, 0.70)).has_point(a_pantalla(p))


func _soltar_todo() -> void:
	_yendo = false
	_ancla = Vector3.INF
	_vel = Vector2.ZERO


func _acotar(p: Vector3) -> Vector3:
	return Vector3(clampf(p.x, limites.position.x, limites.end.x), 0, clampf(p.z, limites.position.y, limites.end.y))


## Cuánto vale este evento de rueda: 1 = una muesca. En el navegador el panel táctil manda decenas de empujoncitos
## por gesto, y la muesca de un mouse común llega como 3.
static func paso_de_rueda(b: InputEventMouseButton) -> float:
	var f := b.factor / 3.0 if OS.has_feature("web") else b.factor
	return clampf(f, 0.02, 1.5) if f > 0.0 else 1.0


func _notification(que: int) -> void:
	if que == NOTIFICATION_WM_MOUSE_EXIT or que == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_mouse_adentro = false
		if que == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			_arrastrando = false
			_girando = false
			_tecla_giro = 0
			_soltar_ctrl()


func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var m := e as InputEventMouseMotion
		_mouse = m.position
		_mouse_adentro = true
		if m.ctrl_pressed and not bloqueada and not _girando and not _arrastrando:
			_recorrido_ctrl += m.relative.length()
			girando_con_ctrl = girando_con_ctrl or _recorrido_ctrl > 14.0
			if girando_con_ctrl:
				_girar_con(m.relative)
		elif not m.ctrl_pressed:
			_soltar_ctrl()
	elif e is InputEventKey and (e as InputEventKey).keycode == KEY_CTRL and not e.pressed:
		_soltar_ctrl()
	elif e is InputEventGesture and not bloqueada and not (hay_panel.is_valid() and hay_panel.call()):
		_gesto(e)
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and not e.pressed:
		# se suelta aunque el mouse haya quedado sobre un botón de la interfaz
		if e.button_index == MOUSE_BUTTON_MIDDLE:
			_girando = false
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			_girando = false
			_arrastrando = false


## Trackpad, como en un mapa: lo que hay bajo los dedos va con los dedos.
func _gesto(e: InputEventGesture) -> void:
	con_trackpad = true
	_mano = 0.25
	if e is InputEventMagnifyGesture:
		var f := pow(clampf((e as InputEventMagnifyGesture).factor, 0.2, 5.0), rapidez)
		_zoom_hacia(e.position, tam_objetivo / f)
		return
	if not e is InputEventPanGesture:
		return
	var v := get_viewport().get_visible_rect().size
	var escala := escala_pan
	if escala <= 0.0:         # escritorio: macOS cuenta en puntos y la ventana en píxeles
		escala = v.y / maxf(DisplayServer.window_get_size().y / DisplayServer.screen_get_scale(), 1.0) / Gestos.PASO_PAN
	var px := (e as InputEventPanGesture).delta * escala * rapidez
	if e.ctrl_pressed or e.alt_pressed:
		_girar_con(-px)
	elif dedos_acercan:
		_zoom_hacia(e.position, tam_objetivo * exp(px.y * 0.006))
	else:
		seguir = null
		_soltar_todo()
		px = px.limit_length(v.y * 0.4)
		objetivo = _acotar(objetivo + punto_en_piso(v * 0.5 + px) - punto_en_piso(v * 0.5))
		_aplicar()


## Dos dedos que se tuercen (Safari): la vista gira con ellos.
func torcer(grados: float) -> void:
	if not bloqueada:
		_mano = 0.25
		giro_objetivo += grados


func _soltar_ctrl() -> void:
	girando_con_ctrl = false
	_recorrido_ctrl = 0.0


## Lo que se corre el mouse: de costado gira sin tope, de arriba abajo inclina.
func _girar_con(d: Vector2) -> void:
	_mano = 0.25
	giro_objetivo -= d.x * 0.35
	inclinacion_objetivo = clampf(inclinacion_objetivo - d.y * 0.25, INCL_MIN, INCL_MAX)


func girando() -> bool:
	return girando_con_ctrl or (_girando and arrastro)


## Está moviendo el mapa a mano: el cursor lo muestra.
func moviendo() -> bool:
	return (_arrastrando and arrastro) or empujando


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
			var paso := rueda * paso_de_rueda(b)
			if b.alt_pressed:
				giro_objetivo += paso * 15.0
			elif b.shift_pressed:
				inclinacion_objetivo = clampf(inclinacion_objetivo - paso * 4.0, INCL_MIN, INCL_MAX)
			else:
				_zoom_hacia(b.position, tam_objetivo * pow(1.12, paso))
		elif b.button_index == MOUSE_BUTTON_MIDDLE:
			_girando = b.pressed
		elif b.button_index == MOUSE_BUTTON_RIGHT and b.pressed:
			arrastro = false
			_boton_desde = b.position
			_girando = b.ctrl_pressed or b.alt_pressed
			_arrastrando = not _girando
			_agarre = punto_en_piso(b.position)
	elif e is InputEventMouseMotion and _girando:
		var m := e as InputEventMouseMotion
		arrastro = true
		_girar_con(m.relative)
	elif e is InputEventMouseMotion and _arrastrando:
		var m := e as InputEventMouseMotion
		if not arrastro and m.position.distance_to(_boton_desde) < 7.0:
			return
		arrastro = true
		seguir = null
		_soltar_todo()
		# el punto agarrado queda siempre debajo del mouse
		var d := _agarre - punto_en_piso(m.position)
		objetivo = _acotar(objetivo + d.limit_length(tam))
		_aplicar()
	elif e is InputEventKey and e.pressed:
		var k := e as InputEventKey
		match k.keycode:
			KEY_Q, KEY_E:
				if not k.echo:
					_tecla_giro = -1 if k.keycode == KEY_Q else 1
					_t_giro = 0.0
			KEY_PLUS, KEY_EQUAL, KEY_KP_ADD:
				acercar(1.0 / 1.12)
			KEY_MINUS, KEY_KP_SUBTRACT:
				acercar(1.12)
			KEY_PAGEUP:
				inclinacion_objetivo = clampf(inclinacion_objetivo + 4.0, INCL_MIN, INCL_MAX)
			KEY_PAGEDOWN:
				inclinacion_objetivo = clampf(inclinacion_objetivo - 4.0, INCL_MIN, INCL_MAX)
			KEY_HOME:
				giro_objetivo = _vista_siguiente(0)
				inclinacion_objetivo = INCLINACION
				tam_objetivo = 26.0
	elif e is InputEventKey and _tecla_giro != 0 and (e as InputEventKey).keycode in [KEY_Q, KEY_E]:
		_soltar_tecla_giro()


## Un toque corto salta a la vista siguiente; apretada, giró de corrido y queda donde está.
func _soltar_tecla_giro() -> void:
	if _t_giro < 0.22:
		giro_objetivo = _vista_siguiente(_tecla_giro)
	_tecla_giro = 0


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
	if seguir == null:
		_yendo = false
		if _ancla == Vector3.INF or pos_pantalla.distance_to(_ancla_pantalla) > 2.0:
			_ancla_pantalla = pos_pantalla
			_ancla = punto_en_piso(pos_pantalla)
	tam_objetivo = nuevo


func _desplazar(pantalla: Vector2) -> void:
	var adelante := -global_transform.basis.z
	adelante.y = 0
	adelante = adelante.normalized()
	var derecha := global_transform.basis.x
	derecha.y = 0
	derecha = derecha.normalized()
	objetivo = _acotar(objetivo + derecha * pantalla.x + adelante * (-pantalla.y) / sin(deg_to_rad(-inclinacion)))


## Empuje del mouse contra los bordes: más fuerte cuanto más afuera.
func _empuje() -> Vector2:
	if not con_borde or con_trackpad or not _mouse_adentro or _arrastrando or _girando or girando_con_ctrl or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return Vector2.ZERO
	var v := get_viewport().get_visible_rect().size
	var q := Vector2(smoothstep(v.x - BORDE, v.x - 3.0, _mouse.x) - smoothstep(BORDE, 3.0, _mouse.x),
			smoothstep(v.y - BORDE, v.y - 3.0, _mouse.y) - smoothstep(BORDE, 3.0, _mouse.y))
	return q.limit_length(1.0)


func _process(delta: float) -> void:
	_t += delta
	_sacudida = maxf(0.0, _sacudida - delta * 1.6)
	if bloqueada:
		_soltar_todo()
		empujando = false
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
	var alt := Input.is_key_pressed(KEY_ALT)
	var quiere := Vector2.ZERO if alt else mover.normalized() * (1.8 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
	var borde := _empuje()
	empujando = borde != Vector2.ZERO
	if quiere == Vector2.ZERO:
		quiere = borde * 0.6          # más despacio que con el teclado: es fácil pasarse
	_vel = _vel.lerp(quiere, 1.0 - exp(-delta * (11.0 if quiere != Vector2.ZERO else 16.0)))
	if _vel.length() > 0.01:
		if quiere != Vector2.ZERO:
			seguir = null
			_yendo = false
			_ancla = Vector3.INF
		_desplazar(_vel * tam * 0.85 * delta)
	if alt:
		# Alt + flechas: girar e inclinar, como en Commandos 3
		giro_objetivo += mover.x * 90.0 * delta
		inclinacion_objetivo = clampf(inclinacion_objetivo + mover.y * 40.0 * delta, INCL_MIN, INCL_MAX)
	if seguir and is_instance_valid(seguir):
		var p := seguir.global_position
		objetivo = objetivo.lerp(Vector3(p.x, 0, p.z), clampf(delta * 5.0, 0.0, 1.0))
	if _yendo:
		objetivo = objetivo.lerp(_ir, 1.0 - exp(-delta * _apuro))
		_yendo = objetivo.distance_to(_ir) > 0.02
	if _tecla_giro != 0:
		_t_giro += delta
		if _t_giro >= 0.22:
			giro_objetivo += _tecla_giro * 110.0 * delta
	# con la mano encima la vista responde en el acto; con teclas y botones se desliza
	_mano = maxf(0.0, _mano - delta)
	var k_giro := 1.0 - exp(-delta * (28.0 if _mano > 0.0 else 7.0))
	tam = lerpf(tam, tam_objetivo, 1.0 - exp(-delta * (24.0 if _mano > 0.0 else 8.0)))
	giro = lerpf(giro, giro_objetivo, k_giro)
	inclinacion = lerpf(inclinacion, inclinacion_objetivo, k_giro)
	_aplicar()
	if _ancla != Vector3.INF:
		var corrida := _ancla - punto_en_piso(_ancla_pantalla)
		objetivo = _acotar(objetivo + corrida.limit_length(tam))
		_aplicar()
		if absf(tam - tam_objetivo) < 0.02:
			_ancla = Vector3.INF


## Rayo desde la cámara por la posición del mouse.
func rayo(pos_pantalla: Vector2) -> Array:
	return [camara.project_ray_origin(pos_pantalla), camara.project_ray_normal(pos_pantalla)]


func a_pantalla(p: Vector3) -> Vector2:
	return camara.unproject_position(p)
