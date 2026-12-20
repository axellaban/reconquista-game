extends SceneTree
## El morral: inventario de cada comando, revisar los bolsillos de los soldados
## (tabaco, ginebra y la orden de guardia del oficial) y los señuelos.
##   RECONQUISTA_SIN_INTRO=1 godot --headless --path . --fixed-fps 30 --script res://tests/test_morral.gd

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
	await _crear()
	_congelar_todos()
	var b: Comando = juego.comandos[0]
	var n: Comando = juego.comandos[1]
	var soldados := _soldados()

	print("== Morral inicial")
	comprobar(b.tiene("tabaco") == 1 and n.tiene("ginebra") == 1, "Bautista trae tabaco y Benito ginebra")
	comprobar(n.dejar_senuelo("tabaco", n.global_position) != "", "no se puede dejar lo que no se tiene")

	print("== Revisar bolsillos")
	var g1: Guardia = soldados[0]
	g1.noquear()
	_poner(b, _vecina(g1.celda()))
	var antes := {}
	for o in ["tabaco", "ginebra", "orden"]:
		antes[o] = b.tiene(o)
	var botin: Array = g1.bolsillo.duplicate()
	comprobar(b.ordenar_revisar(g1) == "", "Bautista va a revisar al desmayado")
	comprobar(await _hasta(func(): return g1.revisado and b.accion == "", 10.0), "le revisa los bolsillos")
	var bien := true
	for o in botin:
		bien = bien and b.tiene(o) == antes[o] + botin.count(o)
	comprobar(bien and g1.bolsillo.is_empty(), "se queda con lo que tenía (%s)" % ", ".join(botin))
	comprobar(b.ordenar_revisar(g1) != "", "a un soldado no se lo revisa dos veces")
	comprobar(juego.stats.revisados == 1, "se cuenta en las estadísticas")
	var activo: Guardia = soldados[2]
	comprobar(b.ordenar_revisar(activo) != "", "a un soldado despierto no se lo revisa")
	g1.atar()
	_guardar_cuerpo(g1)

	print("== La orden de guardia del oficial")
	var oficial: Guardia = null
	for g in juego.guardias:
		if g.oficial:
			oficial = g
	comprobar(oficial != null and "orden" in oficial.bolsillo, "el oficial lleva la orden de guardia")
	if oficial:
		oficial.noquear()
		_poner(b, _vecina(oficial.celda()))
		b.ordenar_revisar(oficial)
		comprobar(await _hasta(func(): return oficial.revisado and b.accion == "", 10.0), "Bautista revisa al oficial")
		comprobar(b.tiene("orden") == 1 and juego.orden_leida, "lee la orden: quedan a la vista todas las rondas")
		oficial.atar()
		_guardar_cuerpo(oficial)
	_poner(b, Vector3i(int(juego.mision.zona_inicio.get_center().x), int(juego.mision.zona_inicio.get_center().y), 0))

	print("== Señuelo: tabaco")
	var g2: Guardia = soldados[1]
	var p: Variant = _punto_a_la_vista(g2)
	comprobar(p != null, "hay un punto que el soldado ve")
	if p == null:
		_fin()
		return
	var p_v: Vector3 = p
	var junto := Mision.mundo_a_celda(p_v)
	_poner(n, _vecina(Vector3i(junto.x, junto.y, 0)))
	n.sumar("tabaco")
	comprobar(n.dejar_senuelo("tabaco", p_v + Vector3(30, 0, 0)) != "", "muy lejos no se puede tirar")
	comprobar(n.dejar_senuelo("tabaco", p_v) == "", "Benito deja el tabaco a la vista del soldado")
	comprobar(await _hasta(func(): return juego.senuelos.size() == 1, 4.0), "el paquete queda en el piso")
	comprobar(n.tiene("tabaco") == 0, "y sale del morral")
	_poner(n, Vector3i(int(juego.mision.zona_inicio.get_center().x) + 1, int(juego.mision.zona_inicio.get_center().y), 0))
	g2.estado = Guardia.Estado.RUTINA
	g2.process_mode = Node.PROCESS_MODE_INHERIT
	comprobar(await _hasta(func(): return g2.estado == Guardia.Estado.SENUELO, 4.0), "el soldado lo ve y va a buscarlo")
	comprobar(await _hasta(func(): return g2._consumiendo, 20.0), "llega y lo levanta")
	comprobar(juego.senuelos.is_empty(), "el paquete desaparece del piso")
	comprobar(g2.texto_estado().begins_with("Fumando"), "se pone a fumar")
	var frente: Vector3 = g2.global_position + g2.dir_mirada() * 1.8
	var cf := Mision.mundo_a_celda(frente)
	if juego.mision.transitable(Mision.Capa.SUPERFICIE, cf.x, cf.y):
		b.global_position = Mision.celda_a_mundo(Vector3i(cf.x, cf.y, 0))
		await _esperar(1.5)
		comprobar(g2.alerta == 0.0 and not juego.alarma_activa, "mientras fuma no ve ni a quien tiene enfrente")
		_poner(b, Vector3i(int(juego.mision.zona_inicio.get_center().x), int(juego.mision.zona_inicio.get_center().y), 0))
	comprobar(await _hasta(func(): return g2.estado != Guardia.Estado.SENUELO, 20.0), "termina el cigarro y vuelve a su ronda")

	print("== Señuelo: ginebra")
	g2.process_mode = Node.PROCESS_MODE_DISABLED
	g2.estado = Guardia.Estado.RUTINA
	g2.detener()
	p = _punto_a_la_vista(g2)
	if p == null:
		_fin()
		return
	p_v = p
	juego.poner_senuelo("ginebra", p_v)
	g2.process_mode = Node.PROCESS_MODE_INHERIT
	comprobar(await _hasta(func(): return g2.borracho > 0.0, 25.0), "se toma la ginebra y queda borracho")
	comprobar(g2.velocidad() < g2.velocidad_base, "borracho camina más lento")
	g2.process_mode = Node.PROCESS_MODE_DISABLED
	g2.detener()
	var pv2: Variant = _punto_a_la_vista(g2)
	if pv2 != null:
		var lejos: Vector3 = g2.global_position.lerp(pv2, 2.0)
		var cl := Mision.mundo_a_celda(lejos)
		if juego.mision.transitable(Mision.Capa.SUPERFICIE, cl.x, cl.y) and g2._ve_punto(lejos, false, 8.0):
			b.global_position = lejos
			b.agachado = false
			comprobar(g2.factor_vision(b) == 0.0, "borracho no ve a %.1f m" % g2.global_position.distance_to(lejos))
			var resto: float = g2.borracho
			g2.borracho = 0.0
			comprobar(g2.factor_vision(b) > 0.0, "sobrio, a esa distancia sí lo vería")
			g2.borracho = resto

	print("== Guardar y cargar el morral")
	var e: Dictionary = b.estado_guardado()
	var tabaco: int = b.tiene("tabaco")
	b.sumar("tabaco", 5)
	b.restaurar(e)
	comprobar(b.tiene("tabaco") == tabaco and b.tiene("orden") == 1, "el morral se guarda y se recupera")
	_fin()


## Mete el cuerpo en un escondite libre: que ningún soldado lo encuentre y arruine la prueba.
func _guardar_cuerpo(g: Guardia) -> void:
	for e in juego.escondites:
		if juego.escondite_libre(e):
			g.escondido_en = e
			g.visible = false
			juego.ocupar_escondite(e, g)
			return


func _fin() -> void:
	print("")
	print("RESULTADO: ", "OK (0 fallas)" if fallas == 0 else "FALLAS (%d fallas)" % fallas)
	quit(1 if fallas else 0)
