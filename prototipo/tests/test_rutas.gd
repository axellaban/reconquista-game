extends SceneTree
## Variable PRUEBA: techo, carro o guia (sin ella, las tres).
## Los otros dos caminos: por los techos con la soga y por la puerta con el carro. Y la guía del principio.
##   RECONQUISTA_SIN_INTRO=1 godot --headless --path . --fixed-fps 30 --script res://tests/test_rutas.gd

var juego: Node
var fallas := 0
const AZ := Mision.Capa.AZOTEA


func comprobar(cond: bool, texto: String) -> void:
	print("  ok   " if cond else "  FALLA ", texto)
	if not cond:
		fallas += 1


func _initialize() -> void:
	Engine.time_scale = 4.0
	_correr()


func _crear() -> void:
	if juego:
		juego.queue_free()
		await process_frame
	juego = load("res://escenas/principal.tscn").instantiate()
	root.add_child(juego)
	await create_timer(0.6).timeout
	juego.empezado = true
	juego.fase = "juego"
	for g in juego.guardias:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	juego.sereno.process_mode = Node.PROCESS_MODE_DISABLED


func _hasta(cond: Callable, max_s: float) -> bool:
	var t := 0.0
	while t < max_s:
		if cond.call():
			return true
		await process_frame
		t += 1.0 / 60.0 * Engine.time_scale
	return cond.call()


func _guardada() -> Dictionary:
	juego.guardar_partida()
	return JSON.parse_string(FileAccess.get_file_as_string(juego.RUTA_GUARDADO))


func _en(c: Comando, x: int, y: int, capa: int) -> bool:
	return c.celda() == Vector3i(x, y, capa) and not c.trepando()


func _correr() -> void:
	match OS.get_environment("PRUEBA"):
		"techo": await _techo()
		"carro": await _carro()
		"guia": await _guia()
		_:
			await _techo()
			await _carro()
			await _guia()
	print("RESULTADO: %d fallas" % fallas)
	quit(1 if fallas else 0)


func _techo() -> void:
	await _crear()
	var b: Comando = juego.comandos[0]
	var n: Comando = juego.comandos[1]
	print("--- la soga de techo a techo")
	var la := Vector3i(12, 15, AZ)
	var alla := Vector3i(12, 10, AZ)
	b.global_position = Mision.celda_a_mundo(Vector3i(13, 16, AZ))
	n.global_position = Mision.celda_a_mundo(Vector3i(11, 16, AZ))
	comprobar(juego.nav.camino("aguatero", n.celda(), alla).is_empty(), "sin soga, Benito no tiene por dónde cruzar")
	comprobar(not juego.nav.camino("pocero", b.celda(), alla).is_empty(), "Bautista sí: la tira él")
	comprobar(b.ordenar_plantar() != "", "lejos de la claraboya no se puede bajar la pólvora")
	comprobar(b.ordenar_ir(Vector3i(18, 9, AZ), false), "va hacia la claraboya")
	await _hasta(func(): return b.colgado(), 20.0)
	comprobar(b.colgado() and juego.sogas[0].tendida, "tira el gancho y se cuelga")
	await _hasta(func(): return b._trepa.get("fase", "") == "cruzar" and b.global_position.z < 13.4, 20.0)
	comprobar(b.global_position.y < Mision.ALTURA[AZ] - 0.9 and b.global_position.y > 1.6, "va colgado de la soga, con los pies en el aire (%.2f)" % b.global_position.y)
	var g: Guardia = juego.guardias[0]
	g.global_position = Vector3(b.global_position.x + 6.5, 0, b.global_position.z)
	g.mirada = PI
	var lejos := g.factor_vision(b)
	comprobar(lejos == 0.0, "de lejos no lo ven: nadie mira para arriba")
	g.global_position.x = b.global_position.x + 1.5
	comprobar(g.factor_vision(b) > 0.0, "pero casi debajo, sí")
	g.global_position = Vector3(2, 0, 13.5)
	await _hasta(func(): return _en(b, 18, 9, AZ), 40.0)
	comprobar(_en(b, 18, 9, AZ), "llega al techo del cuartel (%s)" % b.celda())
	comprobar(juego.llego_objetivo, "y cuenta como haber entrado")
	comprobar(not juego.nav.camino("aguatero", n.celda(), alla).is_empty(), "con la soga puesta, Benito también puede")
	comprobar(b.ordenar_plantar() == "", "baja la pólvora por la claraboya")
	await _hasta(func(): return juego.carga_lista, 10.0)
	comprobar(juego.carga_lista and juego.via == "techo", "la carga quedó puesta por el techo")
	var d: Dictionary = JSON.parse_string(JSON.stringify(_guardada()))
	comprobar(d.via == "techo" and d.sogas[0], "se guarda por dónde entró y la soga tendida")
	comprobar(b.ordenar_ir(Vector3i(14, 17, 0), true), "vuelve a la casa")
	n.ordenar_ir(Vector3i(13, 18, 0), true)
	await _hasta(func(): return juego.terminado, 90.0)
	comprobar(juego.victoria, "se gana por los techos (%s)" % b.celda())
	comprobar("claraboya" in juego.guion.titulo_victoria(), "con su propio final")


func _carro() -> void:
	print("--- la pólvora en el carro")
	await _crear()
	var b: Comando = juego.comandos[0]
	var n: Comando = juego.comandos[1]
	var c: Carro = juego.carros[0]
	comprobar(not juego.nav.camino("carro", Vector3i(4, 12, 0), Vector3i(12, 9, 0)).is_empty(), "el carro pasa por el portón")
	b.global_position = Vector3(4.5, 0, 12.5)
	n.global_position = Vector3(5.5, 0, 13.5)
	comprobar(b.ordenar_cargar_carro(c) == "", "Bautista va a esconder el barril")
	await _hasta(func(): return c.polvora, 15.0)
	comprobar(c.polvora and not juego.escondite_libre(c.celda), "la pólvora va en el carro y ya no entra nadie")
	n.ordenar_carro()
	await _hasta(func(): return n.carro != null, 15.0)
	comprobar(n.ordenar_ir(Vector3i(12, 9, 0), false), "Benito lleva el carro al cuartel")
	var siempre := [true]
	var ok := await _hasta(func():
		var cc := n.celda()
		if juego.mision.cuartel.has_point(Vector2i(cc.x, cc.y)) and not juego.disfrazado_para_soldados(n):
			siempre[0] = false
		return cc == Vector3i(12, 9, 0) and not n.moviendose(), 60.0)
	comprobar(ok, "entra (%s)" % n.celda())
	comprobar(siempre[0], "y adentro sigue siendo el que trae el agua")
	comprobar(juego.llego_objetivo, "cuenta como haber entrado")
	comprobar("salida" in n.soltar_carro() and n.carro != null, "entre las literas taparía la salida, y avisa")
	n.ordenar_ir(Vector3i(20, 8, 0), false)
	await _hasta(func(): return not n.moviendose(), 20.0)
	comprobar(n.soltar_carro() == "", "suelta el carro en la cuadra (%s)" % c.celda)
	comprobar(juego.carga_lista and juego.via == "carro", "la carga quedó puesta por la puerta")
	comprobar(juego.disfrazado_para_soldados(n), "sin el carro todavía puede salir caminando")
	b.ordenar_ir(Vector3i(14, 17, 0), true)
	n.ordenar_ir(Vector3i(13, 18, 0), false)
	await _hasta(func(): return juego.terminado, 90.0)
	comprobar(juego.victoria, "se gana por la puerta (%s)" % n.celda())
	comprobar((Ajustes.leer("campaña", "vias_minas", {}) as Dictionary).has("carro"), "y queda anotado el camino")


func _guia() -> void:
	print("--- la guía")
	await _crear()
	var b: Comando = juego.comandos[0]
	var n: Comando = juego.comandos[1]
	var gu: Guia = juego.guia
	gu.empezar(true)
	comprobar(gu.activa and gu.paso().titulo == "Mirá la calle", "arranca por la cámara")
	juego.camara.tam_objetivo = 15.0
	await _hasta(func(): return gu.actual == 1, 10.0)
	comprobar(gu.actual == 1 and gu.marca() != null, "sigue con Benito y le marca el lugar")
	n.ordenar_ir(Vector3i(14, 13, 0), false)
	await _hasta(func(): return gu.actual == 2, 30.0)
	comprobar(gu.actual == 2, "al salir a la calle, pide distraer")
	juego.stats.distracciones += 1
	await _hasta(func(): return gu.actual == 3, 10.0)
	n.global_position = Vector3(23.5, 0, 13.5)
	n.ordenar_esconderse_en(Vector2i(24, 13))
	await _hasta(func(): return gu.actual == 4, 15.0)
	comprobar(gu.actual == 4, "al esconderse, manda a Bautista al sótano")
	b.ordenar_ir(Vector3i(12, 17, Mision.Capa.SUBSUELO), false)
	await _hasta(func(): return gu.actual == 5, 30.0)
	comprobar(b.ordenar_cavar(Vector2i(12, 9)) == "", "ordena cavar")
	await _hasta(func(): return gu.actual == 6, 40.0)
	comprobar(gu.actual == 6, "cavando, enseña a frenar (%d)" % gu.actual)
	b.cancelar_accion()
	b.detener()
	await _hasta(func(): return gu.actual == 7, 10.0)
	comprobar(gu.actual == 7, "y al final cuenta los tres caminos")
	gu.saltar()
	comprobar(not gu.activa and Ajustes.leer("guia", "las_minas", false), "se puede saltar y queda anotado")
