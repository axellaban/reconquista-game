extends SceneTree
## Galería de capturas para el pitch: título, intro, briefing, juego, subsuelo y amanecer.
##   xvfb-run -s "-screen 0 1920x1080x24" godot --path . --audio-driver Dummy --script res://tests/galeria.gd
## Variable CAPTURAS_DIR: carpeta de salida.

var juego: Node
var cuadro := 0
var dir := ""
var plan: Array = []


func _initialize() -> void:
	dir = OS.get_environment("CAPTURAS_DIR") if OS.has_environment("CAPTURAS_DIR") else "user://galeria"
	DirAccess.make_dir_recursive_absolute(dir)
	juego = load("res://escenas/principal.tscn").instantiate()
	root.add_child(juego)
	juego.cursor_activo = false
	plan = [
		[90, "01_titulo", func(): pass],
		[91, "", func(): juego._jugar()],
		[260, "02_intro", func(): pass],
		[261, "", func(): juego._saltar = true],
		[300, "03_briefing", func(): pass],
		[301, "", func():
			juego._empezar()
			juego.camara.plano(Vector3(16, 0, 13), 30.0, 45.0, 0.0)],
		[380, "04_noche_general", func(): pass],
		[381, "", func(): juego.camara.plano(Vector3(14, 0, 9), 12.0, 45.0, 0.0)],
		[440, "05_rancheria", func(): pass],
		[441, "", func(): juego.camara.plano(Vector3(10, 0, 20), 12.0, 210.0, 0.0)],
		[500, "06_patios", func(): pass],
		[501, "", func():
			juego.hud.campana_lbl.visible = true
			juego._tocar_campanas()
			juego.seleccionar(juego.comandos[0])
			juego.comandos[0].ordenar_cavar(Vector2i(12, 11))
			juego.camara.plano(Vector3(12, 0, 15), 13.0, 45.0, 0.0)],
		[620, "07_subsuelo", func(): pass],
		[621, "", func():
			juego.poner_vista(false)
			juego._amanecer()
			juego.camara.plano(Vector3(13, 0, 9), 19.0, 55.0, 0.0)],
		[760, "", func():
			juego.efectos.explosion(Vector3(12.5, 4.02, 8.8))],
		[772, "08_explosion", func(): pass],
		[900, "09_amanecer", func(): pass],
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
