extends SceneTree
## Juega la misión sola, con un guion de órdenes, para comprobar que se puede ganar
## y que los guardias reaccionan al ruido.
##   RECONQUISTA_SIN_INTRO=1 godot --headless --path . --script res://tests/test_mision.gd
## Variable PRUEBA: "victoria" (guardias quietos) o "ruido" (guardias activos).

var juego: Node
var paso := 0
var espera := 0.0
var t := 0.0
var prueba := "victoria"


func _initialize() -> void:
	prueba = OS.get_environment("PRUEBA") if OS.has_environment("PRUEBA") else "victoria"
	Engine.time_scale = 6.0
	juego = load("res://escenas/principal.tscn").instantiate()
	root.add_child(juego)


func _b() -> Comando:
	return juego.comandos[0]


func _n() -> Comando:
	return juego.comandos[1]


func _process(delta: float) -> bool:
	t += delta
	if t > 400.0:
		print("FALLA: se acabó el tiempo en el paso %d" % paso)
		quit(1)
		return true
	if espera > 0.0:
		espera -= delta
		return false
	if prueba == "victoria":
		return _victoria()
	return _ruido()


func _victoria() -> bool:
	match paso:
		0:
			for g in juego.guardias:
				g.process_mode = Node.PROCESS_MODE_DISABLED
			_b().ordenar_ir(Vector3i(11, 18, -1), false)
			paso = 1
		1:
			if not _b().moviendose():
				print("  Bautista en el sótano: ", _b().celda())
				var err: String = _b().ordenar_cavar(Vector2i(12, 9))
				print("  orden de cavar: ", "ok" if err.is_empty() else err)
				paso = 2
		2:
			if _b().accion == "":
				print("  túnel terminado; Bautista en ", _b().celda(), " objetivo alcanzado=", juego.llego_objetivo)
				_b().ordenar_ir(Vector3i(12, 9, -1), false)
				paso = 3
		3:
			if not _b().moviendose():
				var err: String = _b().ordenar_plantar()
				print("  plantar: ", "ok" if err.is_empty() else err)
				paso = 4
		4:
			if _b().accion == "":
				print("  carga lista=", juego.carga_lista)
				_b().ordenar_ir(Vector3i(11, 18, -1), true)
				_n().ordenar_ir(Vector3i(14, 17, 0), false)
				paso = 5
		5:
			if juego.terminado:
				print("  terminado; victoria=", juego.victoria, " tiempo de juego=", snappedf(juego.t_juego, 0.1))
				print("RESULTADO: ", "OK" if juego.victoria else "FALLA")
				quit(0 if juego.victoria else 1)
				return true
	return false


func _ruido() -> bool:
	match paso:
		0:
			_b().ordenar_ir(Vector3i(11, 18, -1), false)
			paso = 1
		1:
			if not _b().moviendose():
				_b().ordenar_cavar(Vector2i(11, 9))
				paso = 2
		2:
			if juego.veces_oido > 0 and paso == 2:
				print("  un guardia oyó la excavación a los %.1f s" % juego.t_juego)
				paso = 3
		3:
			if juego.terminado:
				print("  terminó con alarma=", not juego.victoria, " (siguió cavando con un guardia encima)")
				print("RESULTADO: OK")
				quit(0)
				return true
			if juego.t_juego > 150.0:
				print("  sin alarma tras 150 s; veces oído=", juego.veces_oido)
				print("RESULTADO: OK (oyeron, sin alarma)")
				quit(0)
				return true
	return false
