extends SceneTree
## Prueba los sistemas de sigilo táctico en la escena real:
## noquear → atar → cargar → esconder, la seña, las huellas, el cuerpo descubierto
## (alarma sin derrota), las heridas, guardar y cargar, y la captura.
##   RECONQUISTA_SIN_INTRO=1 godot --headless --path . --script res://tests/test_sistemas.gd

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


func _soldados() -> Array:
	return juego.guardias.filter(func(g): return not g.oficial and g.capa_guardia == Mision.Capa.SUPERFICIE)


func _poner(u: Node3D, c: Vector3i) -> void:
	u.global_position = Mision.celda_a_mundo(c)
	if u is Unidad:
		u.detener()


## Una celda de calle libre pegada a `c`.
func _vecina(c: Vector3i) -> Vector3i:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1)]:
		if juego.mision.transitable(Mision.Capa.SUPERFICIE, c.x + d.x, c.y + d.y):
			return Vector3i(c.x + d.x, c.y + d.y, Mision.Capa.SUPERFICIE)
	return c


## Orienta al soldado hacia una celda de calle a ~3 m que pueda ver; devuelve ese punto.
func _punto_a_la_vista(g: Guardia) -> Variant:
	for i in 16:
		var ang := i * TAU / 16.0
		g.mirada = ang
		var p: Vector3 = g.global_position + Vector3(cos(ang), 0, sin(ang)) * 3.0
		var c := Mision.mundo_a_celda(Vector3(p.x, 0.0, p.z))
		if not juego.mision.transitable(Mision.Capa.SUPERFICIE, c.x, c.y):
			continue
		p = Mision.celda_a_mundo(Vector3i(c.x, c.y, Mision.Capa.SUPERFICIE))
		if g._ve_punto(p, true, 6.0):
			return p
	return null


func _correr() -> void:
	JUEGO.dificultad = 1
	var ruta := ProjectSettings.globalize_path(JUEGO.RUTA_GUARDADO)
	if FileAccess.file_exists(JUEGO.RUTA_GUARDADO):
		DirAccess.remove_absolute(ruta)
	await _crear()
	comprobar(juego.empezado, "la misión empezó")
	_congelar_todos()
	var b: Comando = juego.comandos[0]
	var n: Comando = juego.comandos[1]
	var soldados := _soldados()
	comprobar(soldados.size() >= 4, "hay al menos cuatro soldados de calle")
	comprobar(b.heridas == 2 and n.heridas == 2, "en Normal, cada uno aguanta dos heridas")

	print("== Movimiento y posturas")
	var g0: Guardia = soldados[0]
	var calle := Vector3i(3, 12, Mision.Capa.SUPERFICIE)
	_poner(b, calle)
	var crudo: PackedVector3Array = juego.nav.camino("pocero", calle, Vector3i(14, 13, Mision.Capa.SUPERFICIE))
	var liso := b.suavizar(crudo)
	comprobar(crudo.size() > 3 and liso.size() < crudo.size(), "el camino se suaviza (%d → %d puntos)" % [crudo.size(), liso.size()])
	comprobar(liso[liso.size() - 1].distance_to(crudo[crudo.size() - 1]) < 0.01, "el camino suavizado llega al mismo destino")
	b.ordenar_ir(Vector3i(14, 13, Mision.Capa.SUPERFICIE), true)
	await process_frame
	await process_frame
	comprobar(b.vel_real > 0.0 and b.vel_real < Unidad.VEL_CORRER * 0.6, "arranca acelerando (%.2f m/s)" % b.vel_real)
	await _esperar(1.2)
	comprobar(b.vel_real > Unidad.VEL_CORRER * 0.9, "llega a velocidad de carrera (%.2f m/s)" % b.vel_real)
	var pisa_c: float = b.anim.speed_scale / b.escala_anim * Unidad.REF_ANIM["Jog_Fwd"]
	comprobar(absf(pisa_c - b.vel_real) < 0.3, "corriendo, los pies pisan a la velocidad del cuerpo (%.2f vs %.2f m/s)" % [pisa_c, b.vel_real])
	comprobar(await _hasta(func(): return not b.moviendose(), 10.0), "llega a destino")
	comprobar(b.vel_real == 0.0, "y frena del todo")
	b.ordenar_ir(calle, false)
	await _esperar(1.0)
	var pisa: float = b.anim.speed_scale / b.escala_anim * Unidad.REF_ANIM["Walk"]
	comprobar(b.anim.current_animation == "Walk" and absf(pisa - b.vel_real) < 0.15,
			"caminando, los pies no patinan (pisa %.2f, avanza %.2f m/s)" % [pisa, b.vel_real])
	await _hasta(func(): return not b.moviendose(), 12.0)
	b.alternar_agachado()
	comprobar(b.agachado and not b.tendido, "C: agachado")
	b.alternar_agachado()
	comprobar(b.agachado and b.tendido and b.velocidad() == Unidad.VEL_TENDIDO, "C otra vez: cuerpo a tierra, lento")
	await _esperar(0.6)
	comprobar(_cadera(b) < 0.35, "el modelo se apoya en el piso (cadera a %.2f m)" % _cadera(b))
	var p_vista: Variant = _punto_a_la_vista(g0)
	if p_vista != null:
		var lejos: Vector3 = g0.global_position.lerp(p_vista, 1.6)
		var cl := Mision.mundo_a_celda(lejos)
		if juego.mision.transitable(Mision.Capa.SUPERFICIE, cl.x, cl.y) and g0._ve_punto(lejos, true, 8.0):
			b.global_position = lejos
			b.tendido = false
			b.agachado = false
			comprobar(g0.factor_vision(b) > 0.0, "de pie a %.1f m lo ven" % g0.global_position.distance_to(lejos))
			b.agachado = true
			b.tendido = true
			comprobar(g0.factor_vision(b) == 0.0, "cuerpo a tierra a esa distancia no lo ven")
	b.alternar_agachado()
	comprobar(not b.agachado and not b.tendido, "C una tercera vez: de pie")
	await _esperar(0.6)
	comprobar(_cadera(b) > 0.75, "y el modelo vuelve a su altura (cadera a %.2f m)" % _cadera(b))

	print("== Noquear, atar, cargar, esconder")
	var g: Guardia = soldados[0]
	_poner(b, _vecina(g.celda()))
	var err: String = b.ordenar_golpear(g)
	comprobar(err.is_empty(), "Bautista acepta la orden de golpear (%s)" % err)
	comprobar(await _hasta(func(): return g.estado == Guardia.Estado.INCONSCIENTE, 6.0), "el soldado queda inconsciente")
	comprobar(juego.stats.noqueados == 1, "se cuenta el noqueado")
	comprobar(n.ordenar_golpear(g) != "", "Benito no puede golpear")
	_poner(n, _vecina(g.celda()))
	err = n.ordenar_atar(g)
	comprobar(err.is_empty(), "Benito acepta la orden de atar (%s)" % err)
	comprobar(await _hasta(func(): return g.estado == Guardia.Estado.ATADO, 8.0), "el soldado queda atado")
	err = b.ordenar_cargar(g)
	comprobar(err.is_empty(), "Bautista acepta la orden de cargar (%s)" % err)
	comprobar(await _hasta(func(): return b.cargando == g, 6.0), "Bautista lo carga al hombro")
	comprobar(g.cargado_por == b and not g.cuerpo_a_la_vista(), "un cuerpo cargado no está tirado a la vista")
	var e: Vector2i = juego.escondites.keys()[0]
	var junto: Variant = juego.celda_junto_a(e, b.celda())
	comprobar(junto != null, "el escondite %s tiene una celda al lado" % e)
	_poner(b, junto)
	await _esperar(0.2)
	b.soltar()
	comprobar(g.escondido_en == e and not g.visible, "el cuerpo queda dentro del escondite")
	comprobar(juego.escondites[e] == g and not juego.escondite_libre(e), "el escondite queda ocupado")
	comprobar(b.cargando == null and juego.stats.cuerpos_escondidos == 1, "Bautista quedó libre y se contó el cuerpo")
	# Benito se esconde en otro
	err = n.alternar_escondite()
	comprobar(err.is_empty(), "Benito busca dónde esconderse (%s)" % err)
	comprobar(await _hasta(func(): return n.escondido(), 12.0), "Benito se esconde")
	comprobar(n.escondite != e, "no se mete en el escondite ocupado")
	var su_escondite: Vector2i = n.escondite
	n.alternar_escondite()
	comprobar(not n.escondido() and juego.escondite_libre(su_escondite), "Benito sale y el escondite queda libre")

	print("== La seña")
	var destino := _vecina(b.celda())
	juego._ordenar(b, "ir", [destino, false], true)
	juego._ordenar(n, "silbar", null, true)
	comprobar(juego.plan.size() == 2, "quedan dos órdenes preparadas")
	comprobar(not b.moviendose(), "preparar no mueve a nadie")
	var silbidos_antes: float = n.enfriamiento.get("silbar", 0.0)
	juego.dar_sena()
	comprobar(juego.plan.is_empty(), "la seña vacía el plan")
	comprobar(b.moviendose() or b.celda() == destino, "con la seña, Bautista camina")
	comprobar(n.enfriamiento.get("silbar", 0.0) > silbidos_antes, "con la seña, Benito silba")
	await _esperar(1.0)

	print("== Huellas")
	var obs: Guardia = soldados[1]
	obs.estado = Guardia.Estado.RUTINA
	var p: Variant = _punto_a_la_vista(obs)
	comprobar(p != null, "hay un punto de calle a la vista del soldado")
	if p != null:
		var huellas_antes: int = juego.huellas.size()
		juego.dejar_huella(p, 0.0, true)
		comprobar(juego.huellas.size() == huellas_antes + 1, "queda una huella en el barro")
		obs._huellas()
		comprobar(obs.estado == Guardia.Estado.INVESTIGAR, "el soldado sigue la huella")
	obs.estado = Guardia.Estado.RUTINA
	obs.detener()

	print("== Cuerpo a la vista: alarma, no derrota")
	var tirado: Guardia = soldados[2]
	var testigo: Guardia = soldados[3]
	tirado.noquear()
	testigo.estado = Guardia.Estado.RUTINA
	p = _punto_a_la_vista(testigo)
	comprobar(p != null, "hay lugar a la vista del testigo")
	if p != null:
		tirado.global_position = p
		comprobar(tirado.cuerpo_a_la_vista(), "el desmayado está tirado a la vista")
		testigo._cuerpos()
		comprobar(juego.alarma_activa, "el testigo da la alarma")
		comprobar(not juego.terminado, "la alarma no termina la misión")
		comprobar(juego.stats.cuerpos_descubiertos == 1 and juego.stats.alarmas == 1, "se cuentan el cuerpo y la alarma")
		comprobar(juego.refuerzos_llamados == 1, "salen refuerzos de la Ranchería")
		comprobar(juego.guardias.size() == 9, "hay dos soldados más")
	for gg in juego.guardias:
		gg.process_mode = Node.PROCESS_MODE_DISABLED

	print("== Heridas")
	juego.herir(b, testigo)
	comprobar(b.heridas == 1 and not juego.terminado, "una herida no termina la misión")
	comprobar(juego.stats.heridas == 1, "se cuenta la herida")

	print("== Guardar y cargar")
	var t_antes: float = juego.t_juego
	juego.guardar_partida()
	comprobar(FileAccess.file_exists(JUEGO.RUTA_GUARDADO), "se escribió la partida")
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(JUEGO.RUTA_GUARDADO))
	comprobar(typeof(d) == TYPE_DICTIONARY and d.guardias.size() == 9, "la partida tiene a los nueve soldados")
	var pos_b: Vector3 = b.global_position
	var id_atado: String = g.id
	juego.queue_free()
	await process_frame
	await process_frame
	JUEGO._pendiente = d
	await _crear()
	await _esperar(0.3)
	_congelar_todos()
	b = juego.comandos[0]
	n = juego.comandos[1]
	comprobar(juego.empezado and juego.fase == "juego", "la partida cargada está en juego")
	comprobar(absf(juego.t_juego - t_antes) < 2.0, "se recupera el reloj")
	comprobar(b.heridas == 1, "Bautista sigue herido")
	comprobar(b.global_position.distance_to(pos_b) < 0.6, "Bautista vuelve a su lugar")
	comprobar(juego.guardias.size() == 9, "vuelven los refuerzos")
	var g2: Guardia = null
	for gg in juego.guardias:
		if gg.id == id_atado:
			g2 = gg
	comprobar(g2 != null and g2.estado == Guardia.Estado.ATADO, "el soldado atado sigue atado")
	comprobar(g2 != null and g2.escondido_en == e and not g2.visible, "y sigue escondido")
	comprobar(juego.escondites[e] == g2, "el escondite sigue ocupado")
	comprobar(juego.alarma_activa and juego.stats.alarmas == 1, "la alarma y las estadísticas se recuperan")

	print("== Cámara y cortes (Commandos 2/3)")
	var cam = juego.camara
	cam.bloqueada = false
	cam.giro_objetivo = 45.0
	comprobar(is_equal_approx(cam._vista_siguiente(1), 135.0), "E: de 45° a la vista de 135°")
	cam.giro_objetivo = 100.0
	comprobar(is_equal_approx(cam._vista_siguiente(1), 135.0) and is_equal_approx(cam._vista_siguiente(-1), 45.0),
			"Q/E desde un giro libre van a la vista más cercana")
	var rueda_c := InputEventMouseButton.new()
	rueda_c.pressed = true
	rueda_c.button_index = MOUSE_BUTTON_WHEEL_UP
	rueda_c.position = Vector2(300, 200)
	var tam_c0: float = cam.tam_objetivo
	cam._unhandled_input(rueda_c)
	comprobar(cam.tam_objetivo < tam_c0, "la rueda acerca")
	var giro0: float = cam.giro_objetivo
	rueda_c.alt_pressed = true
	cam._unhandled_input(rueda_c)
	comprobar(absf(absf(cam.giro_objetivo - giro0) - 15.0) < 0.01, "Alt + rueda gira de a 15°")
	var medio_c := InputEventMouseButton.new()
	medio_c.pressed = true
	medio_c.button_index = MOUSE_BUTTON_MIDDLE
	medio_c.ctrl_pressed = true
	cam._unhandled_input(medio_c)
	var mov_c := InputEventMouseMotion.new()
	mov_c.relative = Vector2(120, 40)
	giro0 = cam.giro_objetivo
	var incl0: float = cam.inclinacion_objetivo
	cam._unhandled_input(mov_c)
	comprobar(absf(cam.giro_objetivo - giro0) > 30.0 and cam.inclinacion_objetivo != incl0, "Ctrl + botón del medio: giro libre e inclinación")
	medio_c.pressed = false
	cam._unhandled_input(medio_c)
	var tecla_c := InputEventKey.new()
	tecla_c.pressed = true
	tecla_c.keycode = KEY_PAGEDOWN
	for k in 40:
		cam._unhandled_input(tecla_c)
	comprobar(is_equal_approx(cam.inclinacion_objetivo, cam.INCL_MIN), "la inclinación tiene tope cenital")
	tecla_c.keycode = KEY_HOME
	cam._unhandled_input(tecla_c)
	comprobar(is_equal_approx(cam.inclinacion_objetivo, cam.INCLINACION) and fmod(absf(cam.giro_objetivo - 45.0), 90.0) < 0.01,
			"Inicio vuelve a la vista de siempre")
	var caja_p: Rect2 = juego.caja_edificio(Vector3i(29, 18, 0))
	comprobar(caja_p.size != Vector2.ZERO and caja_p.has_point(Vector2(29.5, 18.5)), "la pulpería es un edificio que se puede abrir")
	comprobar(juego.caja_edificio(Vector3i(18, 13, 0)).size == Vector2.ZERO, "la calle no")
	print("== Niveles")
	var b2: Comando = juego.comandos[0]
	juego.seleccionar(b2)
	cam.plano(Vector3(18, 0, 13), 26.0, 45.0, 0.0)
	await _esperar(1.2)
	var casas: Dictionary = juego._edificios[0]
	var cuartel: Dictionary = juego._edificios[1]
	if casas.caja.position.y < 10.0:
		var tmp := casas
		casas = cuartel
		cuartel = tmp
	comprobar(juego.nivel_vista == Mision.Capa.SUPERFICIE, "con el comando en la casa se mira la calle")
	comprobar(casas.muro < 2.0 and cuartel.muro > 4.5 and cuartel.techo < 3.5,
			"las casas del lado de la cámara se bajan; el cuartel conserva la fachada y pierde el techo")
	cam.plano(Vector3(18, 0, 13), 26.0, 225.0, 0.0)
	await _esperar(1.2)
	comprobar(cuartel.muro < 2.0 and casas.muro > 4.5, "al girar la cámara se invierte")
	cam.plano(Vector3(18, 0, 13), 26.0, 45.0, 0.0)
	var de_techo: Guardia = null
	for g_techo in juego.guardias:
		if g_techo.capa_guardia == Mision.Capa.AZOTEA:
			de_techo = g_techo
	comprobar(juego.esta_oculto(de_techo) and de_techo in juego.ocultos_por_nivel(), "el centinela del techo se ve como cartel, no en el aire")
	juego._siguiente_nivel()
	comprobar(juego.nivel_vista == Mision.Capa.SUBSUELO, "Tab baja un nivel")
	juego._siguiente_nivel()
	await _esperar(0.3)
	comprobar(juego.nivel_vista == Mision.Capa.AZOTEA and not juego.esta_oculto(de_techo), "y da la vuelta a las azoteas")
	var pos_techo: Vector2 = juego.camara.a_pantalla(Vector3(12.5, 4.02, 17.5))
	comprobar((juego.celda_en(pos_techo) as Vector3i).z == Mision.Capa.AZOTEA, "en azoteas el clic va al techo")
	juego.poner_nivel(Mision.Capa.SUPERFICIE)
	var pos_piso: Vector2 = juego.camara.a_pantalla(Vector3(12.5, 0.0, 17.5))
	comprobar(juego.celda_en(pos_piso) == Vector3i(12, 17, 0), "en la calle el clic va al piso de la casa")
	var subida: Dictionary = {}
	for enl in juego.hud.marcas.enlaces:
		if enl.hasta.z == Mision.Capa.AZOTEA and enl.desde.x == 16:
			subida = enl
	# a las azoteas trepa solo Benito: Bautista es el del túnel
	b2 = juego.comandos[1]
	juego.seleccionar(b2)
	b2.global_position = Mision.celda_a_mundo(Vector3i(12, 17, 0))
	var ok_s: bool = b2.ordenar_ir(subida.hasta, false)
	comprobar(ok_s, "el cartel de la escalera lleva a la azotea")
	await _hasta(func(): return b2.capa() == Mision.Capa.AZOTEA, 25.0)
	await _esperar(0.2)
	comprobar(b2.capa() == Mision.Capa.AZOTEA and juego.nivel_vista == Mision.Capa.AZOTEA, "al subir, la vista lo acompaña")
	await _hasta(func(): return not b2.trepando(), 8.0)
	b2.detener()
	b2.global_position = Mision.celda_a_mundo(Vector3i(11, 17, 0))
	await _esperar(0.3)
	comprobar(juego.nivel_vista == Mision.Capa.SUPERFICIE, "y al bajar también")

	print("== Al acecho")
	_congelar_todos()
	juego.alarma_activa = false
	b.cancelar_accion()
	if b.cargando:
		b.soltar()
	b.escondite = Vector2i(-1, -1)
	b.modelo.visible = true
	b.global_position = Mision.celda_a_mundo(Vector3i(20, 14, 0))
	var presa_a: Guardia = null
	for ga in _soldados():
		ga.global_position = Vector3(3.5 + juego.guardias.find(ga), 0, 1.5)
		ga.estado = Guardia.Estado.RUTINA
		ga.escondido_en = Vector2i(-1, -1)
		presa_a = ga
	comprobar(b.acechar().is_empty() and b.accion == "acechar" and b.agachado, "Bautista se pone al acecho")
	await _esperar(0.5)
	comprobar(b.accion == "acechar", "si no pasa nadie, espera")
	presa_a.global_position = Vector3(18.4, 0, 14.5)
	await _hasta(func(): return not presa_a.activo(), 6.0)
	comprobar(not presa_a.activo(), "al soldado que pasa a mano le da solo")
	await _hasta(func(): return b.accion == "acechar", 4.0)
	comprobar(b.accion == "acechar", "y sigue al acecho")
	b.cancelar_accion()
	presa_a.global_position = Vector3(3.5, 0, 1.5)
	var barril_a := Vector2i(2, 12)
	b.global_position = Mision.celda_a_mundo(Vector3i(3, 12, 0))
	b.ordenar_esconderse_en(barril_a)
	await _hasta(func(): return b.escondido(), 6.0)
	b.acechar()
	comprobar(b.escondido() and b.accion == "acechar", "también se acecha desde adentro de un escondite")
	b.cancelar_accion()

	print("== El carro del aguatero")
	var ben: Comando = juego.comandos[1]
	var carro_t: Carro = juego.carros[0]
	ben.cancelar_accion()
	ben.agachado = false
	ben.escondite = Vector2i(-1, -1)
	ben.modelo.visible = true
	ben.global_position = Mision.celda_a_mundo(Vector3i(4, 13, 0))
	comprobar(carro_t.celda == Vector2i(2, 12) and not juego.nav.transitable_para("pocero", Vector3i(2, 12, 0)), "el carro quieto ocupa su celda")
	comprobar(ben.ordenar_carro().is_empty(), "Benito va al carro")
	await _hasta(func(): return ben.carro != null, 8.0)
	comprobar(ben.carro == carro_t and juego.nav.transitable_para("pocero", Vector3i(2, 12, 0)), "agarra las varas y la celda queda libre")
	comprobar(ben.ordenar_ir(Vector3i(15, 12, 0), true) and not ben.corriendo, "con el carro no corre")
	await _hasta(func(): return not ben.moviendose(), 30.0)
	comprobar(b.escondido() and b.global_position.distance_to(Vector3(13.4, 0, 12.5)) < 1.6, "Bautista viaja escondido adentro (%.1f)" % b.global_position.x)
	comprobar(carro_t.position.distance_to(ben.global_position) < Carro.LARGO + 0.5, "el carro lo sigue a un largo de varas")
	var ofi: Guardia = null
	for go in juego.guardias:
		if go.oficial:
			ofi = go
	comprobar(juego.disfrazado(ben, ofi), "con el carro no desconfía ni el oficial")
	juego.guardar_partida()
	comprobar(ben.soltar_carro().is_empty() and ben.carro == null, "lo apoya")
	comprobar(not juego.disfrazado(ben, ofi) and juego.mision.sup(carro_t.celda.x, carro_t.celda.y) == "c" and juego.escondites[carro_t.celda] == b,
			"queda como escondite en el lugar nuevo, con Bautista adentro")
	b.salir_del_escondite()
	comprobar(not b.escondido() and absf(b.global_position.x - carro_t.position.x) < 2.0, "y sale al lado")
	var guardado_c: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ruta))
	comprobar(guardado_c.carros[0].lleva == "benito" and int(guardado_c.carros[0].celda[0]) > 10, "la partida guarda dónde está el carro y quién lo lleva")
	carro_t.restaurar(guardado_c.carros[0])
	comprobar(carro_t.celda == Vector2i(int(guardado_c.carros[0].celda[0]), int(guardado_c.carros[0].celda[1])), "y lo devuelve ahí")

	print("== Pólvora y cañón de la calle")
	b.global_position = Mision.celda_a_mundo(Vector3i(27, 12, 0))
	ben.global_position = Mision.celda_a_mundo(Vector3i(6, 14, 0))
	var pol: Polvora = juego.polvorines[0]
	b.t_gracia = 0.0
	var her_b: int = b.heridas
	comprobar(b.ordenar_plantar().is_empty(), "en la calle, la pólvora es la del regimiento")
	await _hasta(func(): return pol.encendida, 12.0)
	comprobar(pol.encendida, "prende la mecha")
	b.ordenar_ir(Vector3i(20, 14, 0), true)
	presa_a.estado = Guardia.Estado.RUTINA
	presa_a.global_position = pol.position + Vector3(2.0, 0, 1.0)
	var lejos_p: Guardia = _soldados().filter(func(x): return x != presa_a)[0]
	lejos_p.estado = Guardia.Estado.RUTINA
	lejos_p.global_position = Vector3(12.5, 0, 12.5)
	await _hasta(func(): return pol.gastada, 15.0)
	comprobar(pol.gastada and not presa_a.activo(), "estalla y deja tirado al que estaba al lado")
	comprobar(b.heridas == her_b, "Bautista se alejó a tiempo")
	comprobar(lejos_p.estado == Guardia.Estado.BUSCAR, "los demás van a ver")
	comprobar(juego.mision.sup(pol.celda.x, pol.celda.y) == "." and juego.nav.transitable_para("pocero", Vector3i(pol.celda.x, pol.celda.y, 0)), "la celda queda libre")
	var can: Canon = juego.canones[0]
	b.global_position = Mision.celda_a_mundo(Vector3i(31, 13, 0))
	b.detener()
	lejos_p.global_position = Vector3(12.5, 0, 12.5)
	comprobar(not b.ordenar_canon(can, can.position + Vector3(2, 0, 0)).is_empty(), "no dispara a lo que tiene encima")
	comprobar(b.ordenar_canon(can, lejos_p.global_position).is_empty(), "Bautista va al cañón")
	await _hasta(func(): return not lejos_p.activo(), 25.0)
	comprobar(can.gastado and not lejos_p.activo(), "gira, dispara y el blanco queda fuera de combate")
	comprobar(can.impacto(Vector3(31.5, 0, 2.5)).z > 9.5, "las paredes paran la bala")
	comprobar(not b.ordenar_canon(can, Vector3(12, 0, 12)).is_empty(), "había un solo tiro")

	print("== Captura")
	b.t_gracia = 0.0
	var antes_fin: bool = juego.terminado
	juego.herir(b, null)
	comprobar(not antes_fin and juego.terminado and not juego.victoria, "sin heridas que aguantar, los atrapan")
	await _esperar(1.0)
	DirAccess.remove_absolute(ruta)
	print("")
	print("RESULTADO: ", "OK (0 fallas)" if fallas == 0 else "FALLAS (%d fallas)" % fallas)
	quit(1 if fallas else 0)


func _cadera(c: Comando) -> float:
	var e: Skeleton3D = c.modelo.find_child("Skeleton3D", true, false)
	return e.get_bone_global_pose(e.find_bone("DEF-hips")).origin.y * c.modelo.scale.y
