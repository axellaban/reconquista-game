extends SceneTree
## Los detalles que se notan: puertas que no se abren solas, trepar por las escaleras y volver a levantar lo que se tiró.
##   RECONQUISTA_SIN_INTRO=1 godot --headless --path . --fixed-fps 30 --script res://tests/test_detalles.gd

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


func _puerta(c: Vector2i) -> Puerta:
	for p in juego.get_children():
		if p is Puerta and p.celda == c:
			return p
	return null


func _correr() -> void:
	await _crear()
	juego.empezado = true
	_congelar_todos()
	var b: Comando = juego.comandos[0]
	var n: Comando = juego.comandos[1]
	print("--- puertas")
	var calle: Array = []
	for p in juego.get_children():
		if p is Puerta and p.celda.y == 15:
			calle.append(p)
	comprobar(calle.size() == 4, "cuatro puertas de casa dan a la calle")
	var g: Guardia = juego.guardias[0]
	g.process_mode = Node.PROCESS_MODE_INHERIT
	g.global_position = Vector3(1.5, 0, 14.5)
	g.datos = {"id": "x", "capa": 0, "tipo": "patrulla", "puntos": [{"celda": Vector2i(1, 14), "espera": 0.0}, {"celda": Vector2i(34, 14), "espera": 0.0}]}
	g._ir_a(Vector3(34.5, 0, 14.5))
	var abrio := false
	var llego := await _hasta(func():
		for p in calle:
			if p.abierta() or p._meta != 0.0:
				abrio = true
		return g.global_position.x > 30.0 or abrio, 60.0)
	comprobar(llego and not abrio, "un soldado que pasa pegado a las casas no abre ninguna puerta (llegó a x=%.0f)" % g.global_position.x)
	g.process_mode = Node.PROCESS_MODE_DISABLED
	g.global_position = Vector3(1.5, 0, 12.5)
	var pta: Puerta = null
	for p in calle:
		if absi(p.celda.x - b.celda().x) < 5 and (pta == null or absi(p.celda.x - b.celda().x) < absi(pta.celda.x - b.celda().x)):
			pta = p
	b.global_position = Vector3(pta.celda.x + 0.5, 0, 16.5)
	await _esperar(0.4)
	comprobar(not pta.abierta(), "parado al lado de la puerta, no se abre")
	b.ordenar_ir(Vector3i(pta.celda.x, 14, 0), false)
	comprobar(await _hasta(func(): return pta.abierta(), 6.0), "si la va a cruzar, la abre")
	comprobar(await _hasta(func(): return b.global_position.z < 14.6, 8.0), "y pasa")
	comprobar(await _hasta(func(): return not pta.abierta(), 8.0), "y se cierra detrás")

	print("--- escalera del sótano")
	Engine.time_scale = 1.0
	b.global_position = Mision.celda_a_mundo(Vector3i(11, 17, 0))
	b.ordenar_ir(Vector3i(11, 18, -1), false)
	comprobar(await _hasta(func(): return b.trepando(), 8.0), "baja por la escalera")
	var tapa: Trampilla = juego.trampas[Vector2i(10, 18)]
	comprobar(await _hasta(func(): return tapa.abierta(), 3.0), "se levanta la tapa")
	comprobar(b.celda() == Vector3i(10, 18, -1), "las órdenes nuevas ya salen desde abajo")
	await _hasta(func(): return b._trepa.get("fase", "") == "peldanos", 3.0)
	await _esperar(0.35)
	comprobar(b._anim_actual == "Trepar", "trepa con manos y pies (%s)" % b._anim_actual)
	var peor := 0.0
	var salto := 0.0
	var antes := b.global_position
	while b._trepa.get("fase", "") == "peldanos":
		await process_frame
		salto = maxf(salto, antes.distance_to(b.global_position))
		antes = b.global_position
		if b._anim_actual == "Trepar" and b._trepa.get("fase", "") == "peldanos":
			var f := fposmod(b._trepa.h / 0.68, 1.0) - b.anim.current_animation_position / b.anim.current_animation_length
			f = absf(f - roundf(f))
			peor = maxf(peor, f)
	comprobar(peor < 0.12, "las manos coinciden con los peldaños (desfase %.0f %%)" % (peor * 100.0))
	comprobar(salto < 0.12, "baja de a poco, sin saltos (%.3f m por cuadro)" % salto)
	comprobar(await _hasta(func(): return not b.trepando() and not b.moviendose(), 5.0), "llega al piso")
	comprobar(b.capa() == Mision.Capa.SUBSUELO and absf(b.global_position.y + 3.0) < 0.01, "queda parado en el sótano")
	comprobar(await _hasta(func(): return not tapa.abierta(), 4.0), "la tapa se cierra sola")
	b.ordenar_ir(Vector3i(11, 17, 0), true)
	await _hasta(func(): return b.trepando(), 5.0)
	await _esperar(0.3)
	b.ordenar_ir(Vector3i(12, 17, 0), false)          # cambia de idea a mitad de camino
	comprobar(b.trepando(), "una orden nueva no lo despega de la escalera")
	comprobar(await _hasta(func(): return b.global_position.distance_to(Mision.celda_a_mundo(Vector3i(12, 17, 0))) < 0.05, 12.0), "sube y sigue hasta donde le pidieron")

	print("--- escalera de la azotea")
	n.global_position = Mision.celda_a_mundo(Vector3i(16, 22, 0))
	n.ordenar_ir(Vector3i(17, 23, 1), false)
	comprobar(await _hasta(func(): return n.trepando(), 6.0), "Benito trepa")
	comprobar(await _hasta(func(): return not n.trepando() and n.capa() == Mision.Capa.AZOTEA, 9.0), "y llega a la azotea")
	comprobar(absf(n.global_position.y - 4.02) < 0.02, "parado en el techo")
	n.ordenar_ir(Vector3i(16, 22, 0), false)
	await _hasta(func(): return n.trepando(), 4.0)
	await _esperar(0.8)
	var guardado := n.estado_guardado()
	comprobar(absf(guardado.pos[1]) < 0.01, "guardar en plena escalera lo deja en un piso")
	comprobar(await _hasta(func(): return not n.trepando() and n.capa() == Mision.Capa.SUPERFICIE, 9.0), "y vuelve a bajar")

	print("--- volver a levantar la ginebra")
	n.global_position = Vector3(12.5, 0, 13.5)
	n.inventario = {"ginebra": 1}
	comprobar(n.dejar_senuelo("ginebra", Mision.celda_a_mundo(Vector3i(16, 13, 0))) == "", "Benito tira la ginebra")
	comprobar(n.tiene("ginebra") == 0, "sale del morral")
	comprobar(await _hasta(func(): return juego.senuelos.size() == 1, 4.0), "cae en la calle")
	juego.poner_nivel(0)
	juego.camara.centrar_en(Vector3(16.5, 0, 13.5))
	await _esperar(1.2)
	var s: Dictionary = juego.senuelos[0]
	juego.seleccionar(n)
	comprobar(juego.senuelo_en(juego.camara.a_pantalla(s.pos)) == s, "el cursor la encuentra")
	juego._clic(juego.camara.a_pantalla(s.pos + Vector3(0, 0.15, 0)))
	comprobar(n.accion == "ir_cosa", "con un clic va a buscarla")
	comprobar(await _hasta(func(): return n.tiene("ginebra") == 1, 10.0), "la vuelve a guardar")
	comprobar(juego.senuelos.is_empty(), "y ya no está en el piso")
	n.dejar_senuelo("ginebra", Mision.celda_a_mundo(Vector3i(20, 13, 0)))
	n.cancelar_accion()
	comprobar(await _hasta(func(): return juego.senuelos.size() == 1, 4.0), "si lo interrumpen al tirarla, no se pierde")
	n.ordenar_levantar(juego.senuelos[0])
	juego.tomar_senuelo(juego.senuelos[0])
	comprobar(await _hasta(func(): return n.accion == "", 10.0) and n.tiene("ginebra") == 0, "si un soldado se la lleva antes, no la duplica")
	var g2: Guardia = juego.guardias[0]
	g2._senuelo = {"tipo": "ginebra", "pos": g2.global_position, "tomado": true, "reservado": g2, "nodo": null}
	g2._consumiendo = true
	g2.bolsillo = []
	g2.noquear()
	comprobar("ginebra" in g2.vaciar_bolsillos(), "si lo bajan con la botella en la mano, se la podés sacar")

	print("--- los dos a la azotea")
	n.cancelar_accion()
	b.cancelar_accion()
	n.global_position = Mision.celda_a_mundo(Vector3i(14, 23, 0))
	b.global_position = Mision.celda_a_mundo(Vector3i(14, 22, 0))
	juego.grupo = [b, n] as Array[Comando]
	juego.seleccionado = b
	juego.poner_nivel(0)
	var esc := {}
	for e in juego.hud.marcas.enlaces:
		if e.desde == Vector3i(16, 23, 0):
			esc = e
	juego.camara.centrar_en(Vector3(16.5, 0, 23.5))
	await _esperar(0.3)
	var medio_esc: Vector2 = juego.camara.a_pantalla(Vector3(16.7, 2.2, 23.5))
	comprobar(juego.hud.marcas.escalera_en(medio_esc) == esc, "la escalera se puede tocar, no solo el cartel")
	juego._clic(medio_esc)
	comprobar(await _hasta(func(): return b.trepando() or n.trepando(), 8.0), "un clic y el grupo va a la escalera")
	var juntos := false
	var t0 := 0.0
	while t0 < 25.0 and not (b.capa() == 1 and n.capa() == 1 and not b.trepando() and not n.trepando()):
		juntos = juntos or (b.trepando() and n.trepando())
		await process_frame
		t0 += 1.0 / 60.0 * Engine.time_scale
	comprobar(b.capa() == 1 and n.capa() == 1, "Bautista y Benito llegan a la azotea")
	comprobar(not juntos, "suben de a uno")
	juego.poner_nivel(0)
	b.detener()
	n.detener()
	n.global_position = Mision.celda_a_mundo(Vector3i(13, 18, 0))
	juego.seleccionar(b)
	juego.poner_nivel(1)
	await _esperar(0.3)
	var ficha: Vector2 = juego.camara.a_pantalla(n.global_position + Vector3(0, 0.9, 0))
	if juego.esta_oculto(n):
		ficha = juego.camara.a_pantalla(Vector3(13.5, Mision.ALTURA[1], 18.5)) + Vector2(0, -47)
	juego._clic(ficha)
	comprobar(juego.seleccionado == n and juego.nivel_vista == 1, "elegir a Benito desde las azoteas no cierra los techos")
	comprobar("cuartel" in juego._por_que_no(b, Vector3i(20, 8, 1)), "si no se puede, dice por qué")
	comprobar(not juego.calidad_auto and juego.calidad == 0, "arranca en calidad alta y no la baja sola")
	print("\nRESULTADO: ", "TODO BIEN" if fallas == 0 else "FALLAS (%d)" % fallas)
	quit(1 if fallas > 0 else 0)
