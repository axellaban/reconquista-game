extends SceneTree
## Sonda visual: arma una situación y saca una captura para revisar gráficos.
##   SONDA=tendido RECONQUISTA_SIN_INTRO=1 xvfb-run godot --path . --script res://tests/sonda_juego.gd
var juego: Node
var cuadro := 0
var escena := ""
var salida := ""


func _initialize() -> void:
	escena = OS.get_environment("SONDA")
	salida = OS.get_environment("SONDA_SALIDA") if OS.has_environment("SONDA_SALIDA") else "/tmp/sonda.png"
	juego = load("res://escenas/principal.tscn").instantiate()
	root.add_child(juego)
	juego.cursor_activo = false


func _congelar() -> void:
	for g in juego.guardias:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	if juego.sereno:
		juego.sereno.process_mode = Node.PROCESS_MODE_DISABLED


func _poner(u: Node3D, c: Vector3i) -> void:
	u.global_position = Mision.celda_a_mundo(c)
	if u is Unidad:
		u.detener()


func _preparar() -> void:
	_congelar()
	var b: Comando = juego.comandos[0]
	var n: Comando = juego.comandos[1]
	var cam = juego.camara
	match escena:
		"tendido":
			_poner(b, Vector3i(6, 13, 0))
			b.agachado = true
			b.tendido = true
			b.ordenar_ir(Vector3i(9, 12, 0), false)
			b.agachado = true
			b.tendido = true
			_poner(n, Vector3i(5, 12, 0))
			n.agachado = true
			cam.plano(Vector3(6.5, 0, 12.5), 7.0, 45.0, 0.0)
		"general":
			cam.plano(Vector3(18, 0, 13), 26.0, 45.0, 0.0)
		"interior":
			_poner(b, Vector3i(12, 17, 0))
			cam.plano(Vector3(12.5, 0, 17.5), 12.0, 45.0, 0.0)
		"rancheria":
			_poner(b, Vector3i(20, 8, 0))
			cam.plano(Vector3(20, 0, 8.5), 14.0, 45.0, 0.0)
		"techos":
			cam.plano(Vector3(20, 0, 6), 22.0, 225.0, 0.0)
		"rio":
			cam.limites = Rect2(-100, -100, 400, 400)
			cam.plano(Vector3(60, 0, 8), 34.0, 225.0, 0.0)
		"rio2":
			cam.limites = Rect2(-100, -100, 400, 400)
			cam.plano(Vector3(46, 0, -14), 30.0, 135.0, 0.0)
		"barco":
			cam.limites = Rect2(-100, -100, 400, 400)
			cam.plano(Vector3(76, 0, 22), 30.0, 225.0, 0.0)
		"pulperia":
			cam.plano(Vector3(30, 0, 17), 11.0, 45.0, 0.0)
		"cursor":
			# el mouse sobre la pulpería: se le bajan los muros sin que haya nadie adentro
			juego.cursor_activo = true
			cam.plano(Vector3(30, 0, 17.5), 13.0, 45.0, 0.0)
		"giro":
			# cámara libre: girada fuera de los 45° y más rasante
			juego.cursor_activo = true
			cam.plano(Vector3(13, 0, 17.5), 15.0, 110.0, 0.0, -34.0)
		"lente":
			# cámara alejada, el mouse sobre los techos del cuartel: la lente tiene que verse grande
			juego.cursor_activo = true
			cam.plano(Vector3(18, 0, 9), 26.0, 45.0, 0.0)
		"morral":
			# Benito elegido, el tabaco en el piso y un soldado yendo a buscarlo
			juego.seleccionar(n, false)
			juego.poner_senuelo("tabaco", Vector3(14.5, 0, 12.5))
			juego.poner_senuelo("ginebra", Vector3(9.5, 0, 13.5))
			cam.plano(Vector3(12, 0, 12.5), 12.0, 45.0, 0.0)
		"porton":
			cam.plano(Vector3(18, 0, 11), 10.0, 45.0, 0.0)
		"noche":
			cam.plano(Vector3(14, 0, 13), 12.0, 45.0, 0.0)


func _process(_d: float) -> bool:
	cuadro += 1
	if cuadro == 30:
		juego._saltar = true
	if cuadro == 45:
		_preparar()
	if cuadro == 60 and escena in ["cursor", "giro", "lente"]:
		var vp := root.get_viewport().get_visible_rect().size
		juego.mouse_prueba = vp * Vector2(0.5, 0.45)
	if cuadro == 47 and escena in ["rio", "rio2", "general", "barco"]:
		juego.camara.limites = Rect2(-100, -100, 400, 400)
	if cuadro == 110:
		root.get_viewport().get_texture().get_image().save_png(salida)
		print("SONDA: ", salida)
		return true
	return false
