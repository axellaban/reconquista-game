extends SceneTree
## El mundo vivo: el dragón a caballo (ronda, susto, caída, vuelve a montar, guardado), gallinas, gatos, perro y palomas.
##   RECONQUISTA_SIN_INTRO=1 godot --headless --path . --fixed-fps 30 --script res://tests/test_vivo.gd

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


func _dragon() -> Dragon:
	for g in juego.guardias:
		if g is Dragon:
			return g
	return null


func _correr() -> void:
	await _crear()
	juego.empezado = true
	print("--- dragón: ronda")
	var d := _dragon()
	comprobar(d != null and d.montado, "hay un dragón y arranca montado")
	for g in juego.guardias:
		if g != d:
			g.process_mode = Node.PROCESS_MODE_DISABLED
	var inicio: Vector3 = d.global_position
	comprobar(await _hasta(func(): return d.global_position.distance_to(inicio) > 6.0, 60.0), "recorre la calle")
	var peor := 0.0
	for i in 40:
		await process_frame
		var cad: Vector3 = d.modelo.global_transform * d._cadera
		peor = maxf(peor, cad.distance_to(d.caballo.asiento().origin))
	comprobar(peor < 0.02, "el jinete va pegado a la silla (%.3f m)" % peor)
	comprobar(d.caballo._anim == "Paso", "el caballo va al paso")
	comprobar(juego.mision.sup(d.celda().x, d.celda().y) == ".", "no se sale de la calle")
	print("--- dragón: a pie no se lo alcanza; una piedra lo baja")
	var b: Comando = juego.comandos[0]
	comprobar("piedra" in b.ordenar_golpear(d), "el palazo avisa que hace falta una piedra")
	juego.emitir_ruido(d.global_position + Vector3(5, 0, 0), 9.0, "piedra", false)
	comprobar(d.montado and d.activo(), "una piedra lejos no espanta al caballo")
	juego.emitir_ruido(d.global_position + Vector3(0.8, 0, 0), 6.0, "piedra", false)
	comprobar(not d.activo(), "una piedra a los pies lo voltea")
	comprobar(await _hasta(func(): return not d.montado and d._t_caida < 0.0, 6.0), "cae al piso")
	comprobar(absf(d.modelo.position.y) < 0.01, "queda a ras del suelo")
	var donde: Vector3 = d.caballo.global_position
	comprobar(await _hasta(func(): return d.caballo.global_position.distance_to(donde) > 6.0, 12.0), "el caballo dispara calle abajo")
	print("--- guardado")
	var e: Dictionary = d.estado_guardado()
	comprobar(e.montado == false and e.has("caballo"), "se guarda desmontado y dónde quedó el caballo")
	d.restaurar(e)
	comprobar(not d.activo() and not d.montado, "se restaura igual")
	print("--- vuelve a montar")
	d.t_inconsciente = 0.1
	await _hasta(func(): return d.activo(), 5.0)
	juego.alarma_activa = false
	juego.t_alarma = 0.0
	d.estado = Guardia.Estado.RUTINA
	comprobar(await _hasta(func():
		if d.estado != Guardia.Estado.RUTINA and not juego.alarma_activa and d.visto == null:
			d.estado = Guardia.Estado.RUTINA
		return d.montado, 90.0), "busca al caballo y vuelve a montar")
	print("--- animales")
	var n := {}
	var gallina: Bicho = null
	for h in juego.get_children():
		if h is Bicho:
			n[h.especie] = n.get(h.especie, 0) + 1
			if h.especie == "gallina":
				gallina = h
	comprobar(n.get("gallina", 0) >= 4 and n.get("gato", 0) >= 1 and n.get("rata", 0) >= 1, "hay gallinas, gatos y ratas: %s" % n)
	var c: Comando = juego.comandos[1]
	c.global_position = gallina.position + Vector3(1.0, 0, 0)
	c.camino_actual = PackedVector3Array([gallina.position + Vector3(-0.4, 0, 0)])
	var antes: Vector3 = gallina.position
	comprobar(await _hasta(func(): return gallina._huye or gallina.position.distance_to(antes) > 0.6, 4.0), "la gallina escapa de quien se le viene encima")
	var malas := 0
	for h in juego.get_children():
		if h is Bicho and not h._libre(h.position):
			malas += 1
	comprobar(malas == 0, "ningún animal quedó adentro de una pared")
	juego.bandada.espantar(Vector3(12, 4, 11), 30.0)
	comprobar(juego.bandada._aves.any(func(a): return a.t >= 0.0), "las palomas levantan vuelo con un estallido")
	print("RESULTADO: ", "TODO OK" if fallas == 0 else "%d FALLAS" % fallas)
	quit(0 if fallas == 0 else 1)
