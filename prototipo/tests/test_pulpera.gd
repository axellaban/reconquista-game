extends SceneTree
## Rufina: disfraz, llamar a un soldado, la caña que duerme, atarlo, escuchar las rondas, su casa como refugio y el guardado.
##   RECONQUISTA_SIN_INTRO=1 godot --headless --path . --fixed-fps 30 --script res://tests/test_pulpera.gd

var juego: Node
var fallas := 0


func comprobar(cond: bool, texto: String) -> void:
	print("  ok   " if cond else "  FALLA ", texto)
	fallas += 0 if cond else 1


func _initialize() -> void:
	_correr()


func _crear() -> void:
	juego = load("res://escenas/principal.tscn").instantiate()
	root.add_child(juego)
	await _pasar(0.6)


func _pasar(s: float) -> void:
	for i in int(s * 30.0):
		await process_frame


func _hasta(cond: Callable, s: float) -> bool:
	for i in int(s * 30.0):
		if cond.call():
			return true
		await process_frame
	return cond.call()


func _poner(u: Unidad, x: int, y: int) -> void:
	u.detener()
	u.global_position = Mision.celda_a_mundo(Vector3i(x, y, Mision.Capa.SUPERFICIE))


func _correr() -> void:
	await _crear()
	var r: Comando = juego.comandos[2]
	comprobar(r.id == "rufina" and r.perfil == "pulpera", "Rufina es la tercera")
	comprobar(juego.guion.en_casa(r) and juego.disfrazado_para_soldados(r), "empieza en su pulpería y ahí pasa por lo que es")
	var g: Guardia
	var oficial: Guardia
	for x: Guardia in juego.guardias:
		if x.oficial:
			oficial = x
		elif x.id == "g1":
			g = x
	for x: Guardia in juego.guardias:
		if x != g and x != oficial:
			x.process_mode = Node.PROCESS_MODE_DISABLED
			x.global_position.x += 200.0 if x.capa_guardia == Mision.Capa.SUPERFICIE else 0.0
	for n in juego.get_children():
		if n is Perro:
			n.process_mode = Node.PROCESS_MODE_DISABLED
	if juego.sereno:
		juego.sereno.process_mode = Node.PROCESS_MODE_DISABLED

	print("— el disfraz")
	oficial.process_mode = Node.PROCESS_MODE_DISABLED
	_poner(r, 20, 13)
	_poner(g, 17, 13)
	g.mirada = 0.0
	comprobar(juego.disfrazado(r, g) and juego.disfrazado(r, oficial), "en la calle no engaña solo al soldado: al oficial también")
	r.agachado = true
	comprobar(not juego.disfrazado(r, g), "agachada, ya no")
	r.agachado = false
	r.tragos = 0
	comprobar(not r.servir().is_empty(), "sin caña no sirve")
	r.tragos = 2
	comprobar(not r.servir().is_empty(), "al que está de servicio no le puede servir")

	print("— llamar y que la siga")
	_poner(g, 17, 13)
	comprobar(r.llamar().is_empty() and g.estado == Guardia.Estado.SIGUE, "lo llama y él va")
	comprobar(not r.llamar().is_empty(), "no se puede llamar a otro enseguida")
	await _pasar(2.0)
	comprobar(r.ordenar_ir(Vector3i(9, 14, 0), false), "Rufina camina")
	await _hasta(func(): return not r.moviendose(), 14.0)
	await _pasar(1.5)
	comprobar(g.estado == Guardia.Estado.SIGUE and g.global_position.distance_to(r.global_position) < 2.4, "llegaron juntos (%.1f m)" % g.global_position.distance_to(r.global_position))
	comprobar(g.alerta < 0.05, "sin sospechas")

	print("— la caña")
	comprobar(r.servir().is_empty() and r.tragos == 1, "le sirve")
	comprobar(g.estado == Guardia.Estado.DISTRAIDO, "toma")
	await _hasta(func(): return g.neutralizado(), 6.0)
	comprobar(g.estado == Guardia.Estado.INCONSCIENTE and g.dormido, "se duerme")
	comprobar(g.t_inconsciente > 80.0, "y duerme largo (%d s)" % int(g.t_inconsciente))
	comprobar(not juego.alarma_activa and juego.stats.dormidos == 1, "sin alarma")
	comprobar(not r.ordenar_cargar(g).is_empty() and not r.ordenar_golpear(g).is_empty(), "no carga ni pega")
	comprobar(r.ordenar_atar(g).is_empty(), "lo va a atar")
	await _hasta(func(): return g.estado == Guardia.Estado.ATADO, 9.0)
	comprobar(g.estado == Guardia.Estado.ATADO, "queda atado")

	print("— escuchar al oficial")
	_poner(oficial, 20, 14)
	_poner(r, 18, 13)
	comprobar(not r.llamar().is_empty(), "el oficial no la sigue")
	comprobar(r.escuchar().is_empty(), "se queda escuchando")
	await _hasta(func(): return juego.orden_leida, 8.0)
	comprobar(juego.orden_leida, "quedan a la vista todas las rondas")

	print("— un soldado se desentiende si ella corre")
	for x: Guardia in juego.guardias:
		if x.id == "g2":
			g = x
	g.process_mode = Node.PROCESS_MODE_INHERIT
	_poner(g, 15, 13)
	_poner(r, 18, 13)
	r.enfriamiento.clear()
	comprobar(r.llamar().is_empty(), "llama a otro")
	await _pasar(2.2)
	r.ordenar_ir(Vector3i(26, 13, 0), true)
	await _pasar(0.6)
	comprobar(g.estado != Guardia.Estado.SIGUE, "corrió: algo raro pasa")
	g.process_mode = Node.PROCESS_MODE_DISABLED

	print("— la soga, no; la escalera, sí")
	var techo := Vector3i(-1, -1, -1)
	for s: Array in juego.mision.subidas:
		if s[0].z == Mision.Capa.AZOTEA or s[1].z == Mision.Capa.AZOTEA:
			techo = s[0] if s[0].z == Mision.Capa.AZOTEA else s[1]
	comprobar(not juego.nav.camino("pulpera", Vector3i(18, 13, 0), techo).is_empty(), "sube a las azoteas")
	comprobar(juego.nav.camino("pulpera", Vector3i(18, 13, 0), Vector3i(10, 18, -1)).is_empty(), "al túnel no baja")

	print("— el porrón y el guardado")
	_poner(r, 31, 18)
	r.cancelar_accion()
	await _pasar(0.5)
	comprobar(r.tragos == Comando.TRAGOS, "en la pulpería se llena")
	r.tragos = 1
	_poner(r, 20, 13)
	juego.guardar_partida()
	var e: Dictionary = r.estado_guardado()
	r.tragos = 0
	r.restaurar(e)
	comprobar(r.tragos == 1 and r.global_position.distance_to(Vector3(20.5, 0, 13.5)) < 0.6, "se guarda y se recupera")
	print("RESULTADO: %d fallas" % fallas)
	quit(1 if fallas else 0)
