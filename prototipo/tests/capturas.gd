extends SceneTree
## Saca capturas del juego renderizado (necesita pantalla; en servidores, con xvfb-run).
##   xvfb-run -s "-screen 0 1600x900x24" godot --path . --script res://tests/capturas.gd
## Variable CAPTURAS_DIR: carpeta de salida (por defecto user://capturas).

var juego: Node
var cuadro := 0
var dir := ""
var plan: Array = []


func _initialize() -> void:
	dir = OS.get_environment("CAPTURAS_DIR") if OS.has_environment("CAPTURAS_DIR") else "user://capturas"
	DirAccess.make_dir_recursive_absolute(dir)
	var intro := OS.get_environment("CAPTURAS_INTRO") == "1"
	if not intro:
		OS.set_environment("RECONQUISTA_SIN_INTRO", "1")
	juego = load("res://escenas/principal.tscn").instantiate()
	root.add_child(juego)
	juego.cursor_activo = false
	if intro:
		plan = [[40, "intro", func(): pass]]
		return
	plan = [
		[30, "", func():
			juego.camara.tam_objetivo = 30.0
			juego.camara.centrar_en(Vector3(17, 0, 13))],
		[70, "01_superficie", func(): pass],
		[71, "", func():
			juego.camara.tam_objetivo = 13.0
			juego.camara.centrar_en(Vector3(16, 0, 11))],
		[110, "02_calle_cerca", func(): pass],
		[111, "", func():
			for g in juego.guardias:
				g.process_mode = Node.PROCESS_MODE_DISABLED
			Engine.time_scale = 3.0
			juego.comandos[0].ordenar_ir(Vector3i(11, 18, -1), false)],
		[200, "", func():
			juego.seleccionar(juego.comandos[0])
			juego.comandos[0].ordenar_cavar(Vector2i(12, 11))],
		[560, "", func():
			Engine.time_scale = 1.0
			juego.camara.tam_objetivo = 20.0
			juego.camara.centrar_en(Vector3(12, 0, 13))],
		[610, "03_subsuelo", func(): pass],
		[611, "", func():
			juego.seleccionar(juego.comandos[1])
			juego.camara.tam_objetivo = 16.0
			juego.camara.centrar_en(Vector3(14, 0, 17))],
		[660, "04_casa_corte", func(): pass],
	]


func _process(_delta: float) -> bool:
	cuadro += 1
	for p in plan:
		if p[0] == cuadro:
			p[2].call()
			if p[1] != "":
				var img := root.get_viewport().get_texture().get_image()
				var ruta: String = dir.path_join(p[1] + ".png")
				img.save_png(ruta)
				print("captura: ", ruta)
	if cuadro > plan[-1][0] + 2:
		quit()
		return true
	return false
