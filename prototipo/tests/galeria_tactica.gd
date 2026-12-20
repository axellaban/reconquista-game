extends SceneTree
## Capturas de los sistemas tácticos: emboscada, cuerpo al hombro, atar, marcas (Alt),
## la seña, la alarma con tiradores y la pantalla final con estadísticas.
##   RECONQUISTA_SIN_INTRO=1 xvfb-run -s "-screen 0 1920x1080x24" godot --path . --audio-driver Dummy --script res://tests/galeria_tactica.gd
## Variable CAPTURAS_DIR: carpeta de salida.

var juego: Node
var cuadro := 0
var dir := ""
var plan: Array = []
var o: Guardia


func _initialize() -> void:
	dir = OS.get_environment("CAPTURAS_DIR") if OS.has_environment("CAPTURAS_DIR") else "user://galeria"
	DirAccess.make_dir_recursive_absolute(dir)
	juego = load("res://escenas/principal.tscn").instantiate()
	root.add_child(juego)
	juego.cursor_activo = false
	plan = [
		[40, "", _emboscada],
		[46, "", _golpear],
		[70, "10_emboscada", _hover],
		[71, "", _cargar],
		[110, "", _llevar],
		[150, "11_cuerpo_al_hombro", Callable()],
		[151, "", _atar],
		[200, "12_atar_y_marcas", Callable()],
		[201, "", _sena],
		[230, "13_la_sena", Callable()],
		[231, "", _alarma],
		[262, "14_alarma", Callable()],
		[263, "", _fin],
		[300, "15_fin_estadisticas", Callable()],
	]


func _b() -> Comando:
	return juego.comandos[0]


func _n() -> Comando:
	return juego.comandos[1]


func _poner(u: Node3D, c: Vector3i) -> void:
	u.global_position = Mision.celda_a_mundo(c)
	if u is Unidad:
		u.detener()


func _emboscada() -> void:
	for g in juego.guardias:
		if g.oficial:
			o = g
		g.process_mode = Node.PROCESS_MODE_DISABLED
	juego.sereno.process_mode = Node.PROCESS_MODE_DISABLED
	o.process_mode = Node.PROCESS_MODE_INHERIT
	o.estado = Guardia.Estado.DISTRAIDO
	o.t_estado = -100.0
	_poner(o, Vector3i(10, 14, 0))
	o.mirada = PI
	_poner(_b(), Vector3i(12, 14, 0))
	_poner(_n(), Vector3i(12, 16, 0))
	juego.seleccionar(_b())
	juego.camara.plano(Vector3(11, 0, 15), 8.0, 30.0, 0.0)


func _golpear() -> void:
	_b().ordenar_golpear(o)


func _hover() -> void:
	juego.guardia_hover = o
	Input.warp_mouse(Vector2(900, 470))


func _cargar() -> void:
	juego.guardia_hover = null
	_b().ordenar_cargar(o)


func _llevar() -> void:
	_b().ordenar_ir(Vector3i(15, 13, 0), false)
	juego.camara.plano(Vector3(12.5, 0, 14), 7.0, 60.0, 0.0)


func _atar() -> void:
	_b().soltar()
	_poner(_b(), Vector3i(17, 14, 0))
	_n().ordenar_atar(o)
	juego._marcas.visible = true
	juego.mostrar_todo = true
	juego.camara.plano(Vector3(15, 0, 14), 13.0, 45.0, 0.0)


func _sena() -> void:
	juego._marcas.visible = false
	juego.mostrar_todo = false
	juego.seleccionar(_b())
	juego.seleccionar(_n(), true)
	juego._ordenar(_b(), "ir", [Vector3i(21, 12, 0), false], true)
	juego._ordenar(_n(), "piedra", Vector3(24.5, 0, 12.5), true)
	juego.camara.plano(Vector3(18, 0, 13), 12.0, 45.0, 0.0)


func _alarma() -> void:
	juego.dar_sena()
	var tirador: Guardia = juego.guardias[0]
	tirador.process_mode = Node.PROCESS_MODE_INHERIT
	_poner(tirador, Vector3i(24, 13, 0))
	juego.alarma(tirador, "visto")
	tirador.entrar_en_alarma(_n(), _n().global_position)
	juego.camara.plano(Vector3(19, 0, 13), 12.0, 45.0, 0.0)


func _fin() -> void:
	juego.stats.noqueados = 1
	juego.stats.atados = 1
	juego.perder("capturado")


func _process(_delta: float) -> bool:
	cuadro += 1
	for p in plan:
		if p[0] == cuadro:
			if p[2].is_valid():
				p[2].call()
			if p[1] != "":
				var img := root.get_viewport().get_texture().get_image()
				var ruta: String = dir.path_join(p[1] + ".png")
				img.save_png(ruta)
				print("captura: ", ruta)
	if cuadro > plan[-1][0] + 2:
		quit()
	return false
