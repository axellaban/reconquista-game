extends SceneTree
## La misión del río. Variable PRUEBA: bote, libro, lancha, juncos, guardar o partida (sin ella, todas).
##   RECONQUISTA_SIN_INTRO=1 godot --headless --path . --fixed-fps 30 --script res://tests/test_rio.gd

var juego: Node
var fallas := 0
var bau: Comando
var ben: Comando
var bote: Bote
var gr: GuionRio


func comprobar(cond: bool, texto: String) -> void:
	print("  ok   " if cond else "  FALLA ", texto)
	if not cond:
		fallas += 1


func _initialize() -> void:
	Engine.time_scale = 4.0
	_correr()


func _crear(quietos := true) -> void:
	if juego:
		juego.queue_free()
		await process_frame
	load("res://scripts/juego.gd").cual = "el_rio"
	juego = load("res://escenas/principal.tscn").instantiate()
	root.add_child(juego)
	await create_timer(0.6).timeout
	juego.empezado = true
	juego.fase = "juego"
	bau = juego.comandos[0]
	ben = juego.comandos[1]
	bote = juego.botes[0]
	gr = juego.guion
	for g in juego.guardias:
		if quietos:
			g.process_mode = Node.PROCESS_MODE_DISABLED


func _hasta(cond: Callable, max_s: float) -> bool:
	var t := 0.0
	while t < max_s:
		if cond.call():
			return true
		await process_frame
		t += 1.0 / 60.0 * Engine.time_scale
	return cond.call()


func _lanchas() -> Array:
	return juego.guardias.filter(func(g): return g is Lancha)


func _embarcar() -> void:
	bau.ordenar_embarcar(bote)
	ben.ordenar_embarcar(bote)
	await _hasta(func(): return bote.gente_a_bordo.size() == 2, 25.0)


func _correr() -> void:
	var p := OS.get_environment("PRUEBA")
	for n in ["bote", "libro", "lancha", "juncos", "guardar", "partida"]:
		if p.is_empty() or p == n:
			print("— ", n)
			await call("_" + n)
	print("RESULTADO: %d fallas" % fallas)
	quit(1 if fallas else 0)


func _bote() -> void:
	await _crear()
	comprobar(not juego.guion.hay_campanas() and juego.sereno == null and juego.botes.size() == 2, "el río: sin campanas ni sereno, dos botes")
	comprobar(not juego.nav.transitable_para("pocero", Vector3i(24, 15, 0)), "a pie no se entra al agua")
	comprobar(bau.ordenar_embarcar(bote).is_empty(), "Bautista puede ir al bote")
	comprobar(await _hasta(func(): return bau.bote == bote, 25.0), "Bautista sube")
	comprobar(bote.remero() == bau, "y se sienta a los remos")
	comprobar(ben.ordenar_embarcar(bote).is_empty(), "Benito puede ir al bote")
	comprobar(await _hasta(func(): return ben.bote == bote, 25.0), "Benito sube")
	await create_timer(0.3).timeout
	comprobar(bau.global_position.distance_to(bote.asiento(bau)) < 0.05 and bau.anim.current_animation == "Remar_Quieto", "sentado en su bancada")
	comprobar(ben.anim.current_animation == "Popa", "Benito a popa")
	var antes := bote.global_position
	comprobar(bau.ordenar_ir(Vector3i(24, 19, 0), false), "se puede remar hasta el medio")
	comprobar(await _hasta(func(): return bau.anim.current_animation == "Remar", 3.0), "rema")
	var v := 0.0
	var salto := 0.0
	var pos := bote.global_position
	while bote.moviendose() and v >= 0.0:
		await process_frame
		v = maxf(v, bote.casco.vel)
		salto = maxf(salto, bote.global_position.distance_to(pos))
		pos = bote.global_position
		if not juego.nav.libre("bote", 0, Vector2(pos.x, pos.z)) and antes.distance_to(pos) > 1.0:
			comprobar(false, "el bote pasa por donde no hay lugar: %s" % pos)
			break
	comprobar(bote.celda() == Vector3i(24, 19, 0), "llega (%s)" % bote.celda())
	comprobar(v > 1.0 and v < 1.6, "despacio va a %.2f m/s" % v)
	comprobar(salto < 1.0, "sin saltos (%.2f)" % salto)
	comprobar(juego.veces_oido == 0, "en silencio")
	comprobar(not String(juego._ordenar(bau, "golpear", juego.guardias[0], false)).is_empty(), "embarcado no se pelea")
	bau.alternar_agachado()
	comprobar(bote.echados and ben.agachado, "C: se echan los dos")
	comprobar(bau.ordenar_ir(Vector3i(17, 20, 0), true), "vuelve a la costa, rápido")
	comprobar(not bote.echados, "para remar se sientan")
	v = 0.0
	while bote.moviendose():
		await process_frame
		v = maxf(v, bote.casco.vel)
	comprobar(v > 2.0, "rápido va a %.2f m/s" % v)
	comprobar(ben.ordenar_ir(Vector3i(11, 22, 0), false), "Benito puede bajar a la playa")
	comprobar(await _hasta(func(): return ben.bote == null and ben._salto.is_empty(), 25.0), "arriman y baja")
	comprobar(await _hasta(func(): return ben.celda() == Vector3i(11, 22, 0), 20.0), "y sigue a pie (%s)" % ben.celda())
	comprobar(bau.bote == bote, "Bautista se queda en el bote")
	comprobar(bau.saltar_a_tierra(null, false).is_empty() and await _hasta(func(): return bau._salto.is_empty() and bau.bote == null, 5.0), "B: baja")
	comprobar(juego.mision.es_calle(bau.celda().x, bau.celda().y), "queda en la arena")


func _libro() -> void:
	await _crear()
	var u: Dictionary = gr.cosas()[0]
	comprobar(ben.ordenar_usar(u).is_empty(), "Benito va por el libro")
	comprobar(await _hasta(func(): return gr.con_libro == ben, 40.0), "lo agarra")
	comprobar(not gr.libro.visible, "ya no está en la mesa")
	u = gr.cosas()[0]
	comprobar(not bau.ordenar_usar(u).is_empty(), "sin el libro no se iza nada")
	comprobar(ben.ordenar_usar(u).is_empty(), "con el libro sí")
	for l: Lancha in _lanchas():
		l.process_mode = Node.PROCESS_MODE_INHERIT
	comprobar(await _hasta(func(): return gr.senado, 30.0), "iza la seña")
	comprobar(_lanchas().all(func(l): return l.t_llamada > 0.0), "las lanchas la creen")
	comprobar(await _hasta(func(): return _lanchas().all(func(l): return l.global_position.z < 10.0), 60.0), "y vuelven a la nave")
	comprobar(gr.cosas().is_empty(), "una sola vez")


func _lancha() -> void:
	await _crear()
	var l: Lancha = _lanchas()[0]
	l.process_mode = Node.PROCESS_MODE_INHERIT
	var rec := 0.0
	var pos := l.global_position
	for i in 900:
		await process_frame
		rec += l.global_position.distance_to(pos)
		pos = l.global_position
	comprobar(rec > 15.0, "la lancha hace su ronda (%.0f m)" % rec)
	comprobar(not bau.ordenar_golpear(l).is_empty(), "no se la golpea")
	# una piedra al agua la atrae
	var p := l.global_position + Vector3(4, 0, 4)
	juego.emitir_ruido(p, 12.0, "piedra", false)
	comprobar(l.estado == Guardia.Estado.INVESTIGAR, "va a ver la piedra")
	# embarcados: de lejos no, de cerca sí, y echados mucho menos
	await _embarcar()
	comprobar(bote.gente_a_bordo.size() == 2, "a bordo los dos")
	l.process_mode = Node.PROCESS_MODE_DISABLED
	bote.global_position = Vector3(30.5, 0, 11.5)
	l.global_position = Vector3(24.5, 0, 11.5)
	l.mirada = 0.0
	l.borracho = 0.0
	await process_frame
	await process_frame
	comprobar(l.ve_a(bau), "a 6 m, sentado, lo ve")
	bote.echar(true)
	comprobar(not l.ve_a(bau), "echado parece un bote vacío")
	bote.echar(false)
	bote.global_position = Vector3(27.5, 0, 23.5)
	l.global_position = Vector3(22.5, 0, 20.5)
	l.mirada = atan2(3.0, 5.0)
	await process_frame
	await process_frame
	comprobar(bote.en_juncal() and not l.ve_a(bau), "entre los juncos no lo ve")
	# el cañón la hunde
	l.process_mode = Node.PROCESS_MODE_INHERIT
	juego.detonar(l.global_position + Vector3(0.6, 0, 0), 2.6, 1.0)
	await _hasta(func(): return l.casco.hundido > 1.0, 12.0)
	comprobar(l.hundida and not l.activo() and l.casco.hundido > 1.0, "el cañonazo la hunde")


func _juncos() -> void:
	await _crear()
	ben.ordenar_usar(gr.cosas()[0])
	await _hasta(func(): return gr.con_libro == ben, 40.0)
	await _embarcar()
	bau.ordenar_ir(Vector3i(27, 23, 0), false)
	await _hasta(func(): return not bote.moviendose(), 40.0)
	bote.echar(true)
	await _hasta(func(): return gr.t_juncos > 9.0, 20.0)
	comprobar(bau.ordenar_ir(Vector3i(38, 16, 0), true), "a la sumaca")
	comprobar(await _hasta(func(): return juego.terminado, 60.0) and juego.victoria, "gana")
	comprobar(juego.via == "juncos", "por los juncos (%s)" % juego.via)
	comprobar(juego._puntaje().estrellas == 3, "tres estrellas")


func _guardar() -> void:
	await _crear()
	ben.ordenar_usar(gr.cosas()[0])
	await _hasta(func(): return gr.con_libro == ben, 40.0)
	await _embarcar()
	bau.ordenar_ir(Vector3i(24, 19, 0), false)
	await create_timer(3.0).timeout
	_lanchas()[0].noquear()
	juego.guardar_partida()
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(juego.RUTA_GUARDADO))
	var pos := bote.global_position
	await _crear()
	juego._aplicar_guardado(d)
	await create_timer(0.3).timeout
	comprobar(bote.global_position.distance_to(pos) < 0.6, "el bote vuelve a su lugar")
	comprobar(bote.gente_a_bordo.size() == 2 and bau.bote == bote and ben.bote == bote, "con los dos a bordo")
	comprobar(gr.con_libro == ben and not gr.libro.visible, "y el libro")
	comprobar(_lanchas()[0].hundida and not _lanchas()[1].hundida, "la hundida sigue hundida")
	comprobar(bau.ordenar_ir(Vector3i(24, 19, 0), false), "y se puede seguir remando")


## Entera, con todos los ingleses en su ronda: que se pueda ganar sin alarmas jugando con cuidado.
func _partida() -> void:
	await _crear(false)
	var oficial: Guardia = juego.guardias.filter(func(g): return g.oficial)[0]
	var lejos := func(g: Guardia, p: Vector3, m: float) -> bool: return g.global_position.distance_to(p) > m
	var ronda: Guardia = juego.guardias.filter(func(g): return g.id == "g4")[0]
	# Bautista espera agachado detrás de la carreta; Benito, de aguatero, cerca de la casilla
	bau.alternar_agachado()
	bau.ordenar_ir(Vector3i(7, 28, 0), false)
	ben.ordenar_ir(Vector3i(2, 19, 0), false)
	await _hasta(func(): return not ben.moviendose(), 30.0)
	var mesa := Vector3(5.5, 0, 9.5)
	for intento in 3:
		await _hasta(func(): return lejos.call(oficial, mesa, 6.0) and oficial.global_position.z < 9.0, 60.0)
		ben.ordenar_usar(gr.cosas()[0])
		if await _hasta(func(): return gr.con_libro == ben, 14.0):
			break
	comprobar(gr.con_libro == ben, "Benito saca el libro con el oficial afuera (a los %.0f s)" % juego.t_juego)
	ben.ordenar_ir(Vector3i(7, 27, 0), false)
	await _hasta(func(): return not ben.moviendose(), 30.0)
	# cuando la ronda se da vuelta hacia la barranca, los dos al bote
	await _hasta(func(): return ronda.global_position.x > 12.0 and ronda.global_position.z > 23.0, 60.0)
	await _hasta(func(): return ronda.global_position.x < 10.0, 60.0)
	bau.ordenar_embarcar(bote)
	ben.ordenar_embarcar(bote)
	comprobar(await _hasta(func(): return bote.gente_a_bordo.size() == 2, 50.0), "los dos en el bote (a los %.0f s)" % juego.t_juego)
	comprobar(juego.stats.alarmas == 0, "sin alarmas en la playa")
	# de juncal en juncal, cuando las lanchas están lejos
	for paso: Array in [[Vector3i(26, 23, 0), 7.0], [Vector3i(33, 22, 0), 7.0], [Vector3i(37, 16, 0), 8.0]]:
		var meta := Vector3(paso[0].x + 0.5, 0, paso[0].y + 0.5)
		await _hasta(func(): return _lanchas().all(func(l): return lejos.call(l, meta, paso[1]) and lejos.call(l, bote.global_position, 5.0)), 70.0)
		bau.ordenar_ir(paso[0], false)
		await _hasta(func(): return juego.terminado or not bote.moviendose(), 40.0)
		if juego.terminado:
			break
		bote.echar(true)
	comprobar(juego.victoria, "llegan a la sumaca (a los %.0f s, %s)" % [juego.t_juego, juego.via])
	print("     alarmas %d · oídos %d · heridas %d · estrellas %d" % [juego.stats.alarmas, juego.veces_oido, juego.stats.heridas, juego._puntaje().estrellas])
