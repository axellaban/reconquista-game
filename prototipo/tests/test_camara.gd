extends SceneTree
## Moverse por el mapa: bordes, arrastrar, zoom, mapita y volver a los personajes.
##   RECONQUISTA_SIN_INTRO=1 godot --headless --path . --fixed-fps 30 --script res://tests/test_camara.gd

const JUEGO := preload("res://scripts/juego.gd")

var juego: Node
var fallas := 0


func comprobar(cond: bool, texto: String) -> void:
	if cond:
		print("  ok   ", texto)
	else:
		fallas += 1
		print("  FALLA ", texto)


func _initialize() -> void:
	Engine.time_scale = 4.0
	_correr()


func _crear() -> void:
	juego = load("res://escenas/principal.tscn").instantiate()
	root.add_child(juego)
	await _esperar(0.6)


func _esperar(s: float) -> void:
	await create_timer(s * Engine.time_scale / 4.0).timeout


func _hasta(cond: Callable, max_s: float) -> bool:
	var t := 0.0
	while t < max_s:
		if cond.call():
			return true
		await process_frame
		t += 1.0 / 60.0 * Engine.time_scale
	return cond.call()


## Quieto y sin percibir: para que el resto del pueblo no arruine la prueba.
func _congelar_todos() -> void:
	for g in juego.guardias:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	if juego.sereno:
		juego.sereno.process_mode = Node.PROCESS_MODE_DISABLED
	for n in juego.get_children():
		if n is Perro:
			n.process_mode = Node.PROCESS_MODE_DISABLED


func _mover(p: Vector2, rel := Vector2.ZERO) -> void:
	var m := InputEventMouseMotion.new()
	m.position = p
	m.relative = rel
	juego.camara._input(m)
	juego.camara._unhandled_input(m)


func _boton(cual: int, p: Vector2, aprieta: bool, factor := 1.0) -> void:
	var b := InputEventMouseButton.new()
	b.button_index = cual
	b.position = p
	b.pressed = aprieta
	b.factor = factor
	juego.camara._input(b)
	juego.camara._unhandled_input(b)
	juego._unhandled_input(b)


func _correr() -> void:
	await _crear()
	juego.empezado = true
	_congelar_todos()
	var cam: CamaraTactica = juego.camara
	cam.bloqueada = false
	cam.centrar_en(Vector3(18, 0, 13))
	await _esperar(0.5)
	var v: Vector2 = root.get_visible_rect().size
	var medio := v * 0.5
	print("--- bordes")
	var o := cam.objetivo
	await _esperar(0.5)
	comprobar(cam.objetivo.distance_to(o) < 0.01, "quieta mientras nadie toca nada")
	_mover(Vector2(v.x - 2, medio.y))
	await _esperar(0.7)
	var derecha := cam.global_transform.basis.x
	comprobar((cam.objetivo - o).dot(derecha) > 4.0, "el mouse en el borde derecho corre el mapa (%.1f m)" % (cam.objetivo - o).dot(derecha))
	comprobar(cam.moviendo(), "y el cursor lo muestra")
	cam.notification(Node.NOTIFICATION_WM_MOUSE_EXIT)
	await _esperar(0.4)
	o = cam.objetivo
	await _esperar(0.4)
	comprobar(cam.objetivo.distance_to(o) < 0.02, "si el mouse sale de la ventana, se detiene")
	CamaraTactica.con_borde = false
	_mover(Vector2(1, medio.y))
	await _esperar(0.5)
	comprobar(cam.objetivo.distance_to(o) < 0.02, "se puede apagar")
	CamaraTactica.con_borde = true
	_mover(medio)

	print("--- arrastrar con el botón derecho")
	cam.centrar_en(Vector3(16, 0, 12))
	await _esperar(0.3)
	juego.modo = "piedra"
	var desde := medio + Vector2(40, 30)
	var hasta := medio + Vector2(-160, 90)
	var agarrado := cam.punto_en_piso(desde)
	_boton(MOUSE_BUTTON_RIGHT, desde, true)
	for k in 10:
		_mover(desde.lerp(hasta, (k + 1) / 10.0))
		await process_frame
	comprobar(cam.punto_en_piso(hasta).distance_to(agarrado) < 0.05, "lo agarrado queda bajo el mouse (%.3f m)" % cam.punto_en_piso(hasta).distance_to(agarrado))
	_boton(MOUSE_BUTTON_RIGHT, hasta, false)
	comprobar(juego.modo == "piedra", "arrastrar no cancela la orden")
	_boton(MOUSE_BUTTON_RIGHT, medio, true)
	_boton(MOUSE_BUTTON_RIGHT, medio, false)
	comprobar(juego.modo == "", "un clic derecho simple sí la cancela")

	print("--- zoom")
	cam.tam_objetivo = 26.0
	await _esperar(1.5)
	var punta := medio + Vector2(200, -100)
	var fijo := cam.punto_en_piso(punta)
	for k in 5:
		_boton(MOUSE_BUTTON_WHEEL_UP, punta, true)
		await _esperar(0.05)
	var peor := 0.0
	for k in 40:
		await process_frame
		peor = maxf(peor, cam.punto_en_piso(punta).distance_to(fijo))
	comprobar(cam.tam < 16.0 and peor < 0.1, "acerca y lo apuntado no se corre (%.3f m)" % peor)
	var t0 := cam.tam_objetivo
	for k in 40:          # un gesto suave de dos dedos
		_boton(MOUSE_BUTTON_WHEEL_DOWN, punta, true, 0.04)
	comprobar(cam.tam_objetivo > t0 * 1.1 and cam.tam_objetivo < t0 * 1.35, "un gesto suave del panel táctil aleja poco (x%.2f)" % (cam.tam_objetivo / t0))

	print("--- Ctrl gira libre")
	var g0 := cam.giro_objetivo
	var mc := InputEventMouseMotion.new()
	mc.ctrl_pressed = true
	mc.position = medio
	mc.relative = Vector2(5, 0)
	cam._input(mc)
	comprobar(is_equal_approx(cam.giro_objetivo, g0), "un temblor con Ctrl no gira: el clic sigue sumando al grupo")
	mc.relative = Vector2(-25, 0)
	for k in 50:
		cam._input(mc)
	comprobar(absf(cam.giro_objetivo - g0) > 360.0, "da la vuelta entera (%d grados)" % int(absf(cam.giro_objetivo - g0)))
	comprobar(cam.girando() and absf(fposmod(cam.giro_objetivo, 90.0) - 45.0) > 0.5, "y queda en cualquier ángulo, no solo en cuatro")
	mc.relative = Vector2(0, 40)
	var i0 := cam.inclinacion_objetivo
	cam._input(mc)
	comprobar(cam.inclinacion_objetivo != i0, "de arriba abajo inclina")
	mc.ctrl_pressed = false
	g0 = cam.giro_objetivo
	cam._input(mc)
	comprobar(not cam.girando() and cam.giro_objetivo == g0, "al soltar Ctrl se queda ahí")

	print("--- trackpad")
	await _esperar(0.6)
	var dedos := Gestos.new()
	dedos.camara = cam
	juego.add_child(dedos)
	cam.centrar_en(Vector3(18, 0, 13))
	cam.tam = 20.0
	cam.tam_objetivo = 20.0
	await _esperar(0.3)
	var marca := cam.punto_en_piso(medio)
	dedos.recibir("mover", 0.1, 0.05, 0)
	var corrio := cam.a_pantalla(marca) - medio
	comprobar(corrio.distance_to(Vector2(-0.1, -0.05) * v.y) < 6.0, "dos dedos: el mapa va pegado a los dedos (%s)" % corrio)
	comprobar(is_equal_approx(cam.tam_objetivo, 20.0), "y no cambia el zoom")
	dedos.recibir("pellizco", 1.25, 0.0, 0)
	comprobar(is_equal_approx(cam.tam_objetivo, 16.0), "abrir los dedos acerca (%.1f m)" % cam.tam_objetivo)
	dedos.recibir("pellizco", 0.5, 0.0, 0)
	comprobar(is_equal_approx(cam.tam_objetivo, 32.0), "cerrarlos aleja (%.1f m)" % cam.tam_objetivo)
	g0 = cam.giro_objetivo
	dedos.recibir("mover", 0.1, 0.0, 2)
	comprobar(absf(cam.giro_objetivo - g0) > 10.0, "Opción + dos dedos gira")
	g0 = cam.giro_objetivo
	dedos.recibir("pellizco", 1.0, 20.0, 0)
	comprobar(is_equal_approx(cam.giro_objetivo, g0 + 20.0), "torcer los dedos gira igual que ellos")
	juego.hud.menu.visible = true
	var antes := cam.objetivo
	dedos.recibir("mover", 0.2, 0.2, 0)
	comprobar(cam.objetivo == antes, "con el menú abierto el mapa no se mueve")
	juego.hud.menu.visible = false
	CamaraTactica.con_trackpad = false
	print("--- Q y E")
	var te := InputEventKey.new()
	te.keycode = KEY_E
	te.pressed = true
	cam.giro_objetivo = 45.0
	cam._unhandled_input(te)
	te.pressed = false
	cam._unhandled_input(te)
	comprobar(is_equal_approx(cam.giro_objetivo, 135.0), "un toque gira 90 grados")
	te.pressed = true
	cam._unhandled_input(te)
	await _esperar(0.7)
	te.pressed = false
	cam._unhandled_input(te)
	comprobar(cam.giro_objetivo > 160.0 and cam.giro_objetivo < 220.0, "apretada gira de corrido y queda ahí (%.0f)" % cam.giro_objetivo)

	print("--- mapita")
	var mp: MiniMapa = juego.hud.mapita
	for g in [45.0, 135.0, 250.0]:
		cam.giro = g
		cam.giro_objetivo = g
		await _esperar(0.1)
		var p := Vector3(9, 0, 20)
		comprobar(mp.a_mundo(mp.a_radar(p)).distance_to(p) < 0.01, "ida y vuelta del radar a %d grados" % int(g))
	var centro: Vector3 = cam.punto_en_piso(medio)
	comprobar((mp.a_radar(cam.punto_en_piso(medio + Vector2(0, -200))) - mp.a_radar(centro)).normalized().y < -0.99, "arriba en la pantalla es arriba en el mapita")
	var clic := InputEventMouseButton.new()
	clic.button_index = MOUSE_BUTTON_LEFT
	clic.pressed = true
	clic.position = mp.a_radar(Vector3(28, 0, 18)) + Vector2(4, 4)
	mp._gui_input(clic)
	await _esperar(1.5)
	comprobar(cam.objetivo.distance_to(Vector3(28, 0, 18)) < 0.3, "un clic lleva la vista ahí")

	print("--- volver al personaje")
	var b: Comando = juego.comandos[0]
	b.global_position = Vector3(3.5, 0, 14.5)
	cam.centrar_en(Vector3(33, 0, 14))
	cam.tam_objetivo = 12.0
	await _esperar(1.0)
	juego._elegir(b)
	await _esperar(1.5)
	comprobar(cam.se_ve(b.global_position), "elegirlo cuando no se ve lo trae a la vista")
	o = cam.objetivo
	juego._t_tecla = 0
	juego._ultimo_elegido = null
	juego._elegir(b)
	await _esperar(0.5)
	comprobar(cam.objetivo.distance_to(o) < 0.4, "si ya se ve, la cámara no salta")

	print("\nRESULTADO: ", "TODO BIEN" if fallas == 0 else "FALLAS (%d)" % fallas)
	quit(1 if fallas > 0 else 0)
