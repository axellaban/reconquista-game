extends SceneTree
## Los soldados se coordinan: se reparten la búsqueda, revisan escondites, piden compañía, extrañan a los que faltan y notan las puertas.
##   RECONQUISTA_SIN_INTRO=1 godot --headless --path . --fixed-fps 30 --script res://tests/test_cuadrilla.gd

var juego: Node
var fallas := 0
var avisos: Array = []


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
	await create_timer(0.5).timeout
	juego.empezado = true
	juego.clima.automatico = false
	juego.sereno.process_mode = Node.PROCESS_MODE_DISABLED


func _g(id: String) -> Guardia:
	for g in juego.guardias:
		if g.id == id:
			return g
	return null


func _solo(ids: Array) -> void:
	for g in juego.guardias:
		if not g.id in ids:
			g.global_position = Vector3(-30, 0, -30)
			g.process_mode = Node.PROCESS_MODE_DISABLED


func _hasta(cond: Callable, max_s: float) -> bool:
	var t := 0.0
	while t < max_s:
		if cond.call():
			return true
		await process_frame
		t += 1.0 / 30.0 * Engine.time_scale
	return cond.call()


func _correr() -> void:
	await _crear()
	var b: Comando = juego.comandos[0]
	var n: Comando = juego.comandos[1]
	var g1 := _g("g1")
	var g2 := _g("g2")
	var g3 := _g("g3")
	print("--- búsqueda repartida")
	_solo(["g1", "g2", "g3"])
	g1.global_position = Vector3(6.5, 0, 12.5)
	g2.global_position = Vector3(8.5, 0, 12.5)
	g1.foco = Vector3(14.5, 0, 12.5)
	juego.alarma(g1, "visto")
	var a := juego.cuadrilla.entrada(g2, Vector3(14.5, 0, 12.5), 1) as Vector3
	var c := juego.cuadrilla.entrada(g3, Vector3(14.5, 0, 12.5), 2) as Vector3
	comprobar(a.distance_to(Vector3(14.5, 0, 12.5)) > 1.4 and a.distance_to(c) > 1.4, "no van todos al mismo punto (%s y %s)" % [a, c])
	var puntos: Array = []
	for i in 6:
		var s: Dictionary = juego.cuadrilla.siguiente(g1 if i % 2 == 0 else g2, Vector3(14.5, 0, 12.5))
		juego.cuadrilla._pisados.append(s.p)
		puntos.append(s.p)
	var minimo := INF
	for i in puntos.size():
		for j in i:
			minimo = minf(minimo, puntos[i].distance_to(puntos[j]))
	comprobar(minimo > 1.4, "y no revisan dos veces el mismo lugar (mínimo %.1f m)" % minimo)

	print("--- revisan los escondites")
	await _crear()
	b = juego.comandos[0]
	n = juego.comandos[1]
	g1 = _g("g1")
	_solo(["g1"])
	n.global_position = Vector3(23.5, 0, 13.5)
	n.ordenar_esconderse_en(Vector2i(24, 13))
	await _hasta(func(): return n.escondido(), 8.0)
	g1.global_position = Vector3(18.5, 0, 12.5)
	g1.foco = Vector3(23.5, 0, 12.5)
	juego.alarma_activa = true
	juego.t_alarma = 40.0
	juego.cuadrilla.empezar_busqueda()
	g1._empezar_busqueda(g1.foco)
	await _hasta(func(): return not n.escondido(), 30.0)
	comprobar(not n.escondido(), "con la alarma dada, abren el escondite pegado a donde los vieron")
	juego.dificultad = 0
	comprobar(juego.cuadrilla.siguiente(g1, Vector3(23.5, 0, 12.5)).get("escondite") == null, "en fácil no los revisan")
	juego.dificultad = 1

	print("--- de a dos")
	await _crear()
	g1 = _g("g1")
	g2 = _g("g2")
	_solo(["g1", "g2"])
	g1.global_position = Vector3(8.5, 0, 12.5)
	g2.global_position = Vector3(14.5, 0, 12.5)
	g1.oir(Vector3(6.5, 0, 12.5), "piedra")
	comprobar(g2.estado == Guardia.Estado.RUTINA, "al primer ruido va uno solo")
	g1.estado = Guardia.Estado.RUTINA
	g1.oir(Vector3(5.5, 0, 12.5), "piedra")
	comprobar(g2.estado == Guardia.Estado.INVESTIGAR, "al segundo, llama a otro")

	print("--- alguien falta")
	await _crear()
	g1 = _g("g1")
	g3 = _g("g3")
	_solo(["g1", "g3"])
	g3.noquear()
	g3.atar()
	g3.escondido_en = Vector2i(30, 5)          # bien guardado: nadie ve el cuerpo
	g3.visible = false
	g3.global_position = Vector3(29.5, 0, 5.5)
	g3.t_ausente = 10.0
	g1.global_position = Vector3(11.5, 0, 12.5)
	g1.mirada = 0.0
	await _hasta(func(): return g3.extrañado, 20.0)
	comprobar(g3.extrañado, "la ronda ve el puesto vacío")
	comprobar(not juego.alarma_activa and juego.cuadrilla.recelo > 0.0, "desconfían, pero no es una alarma")
	comprobar(g1.estado == Guardia.Estado.INVESTIGAR, "y va a ver qué pasó")

	print("--- la puerta")
	await _crear()
	b = juego.comandos[0]
	g1 = _g("g1")
	_solo(["g1"])
	var puerta: Puerta = null
	for p in juego.get_children():
		if p is Puerta and p.celda.y == 7:
			puerta = p
			break
	g1.global_position = Vector3(puerta.celda.x + 0.5, 0, 3.5)
	g1.mirada = PI * 0.5
	g1.detener()
	b.global_position = Vector3(puerta.celda.x + 0.5, 0, 8.5)
	juego.cuadrilla.puerta(puerta, b)
	comprobar(g1.estado == Guardia.Estado.INVESTIGAR, "una puerta del cuartel que se abre sola se va a mirar")
	print("RESULTADO: %d fallas" % fallas)
	quit(1 if fallas else 0)
