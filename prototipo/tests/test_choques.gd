extends SceneTree
## Nadie atraviesa nada: mesas, sillas, cañones, aljibes, carros, árboles, postes, chimeneas y claraboyas.
## Se mide contra la huella real de las mallas (la escribe blender/construir_nivel.py).
## PRUEBA=caminos | patrullas corre una sola mitad.

var fallas := 0


func comprobar(ok: bool, que: String) -> void:
	print(("  ok   " if ok else "  FALLA ") + que)
	if not ok:
		fallas += 1


func _init() -> void:
	_correr.call_deferred()


func _adentro(nav: Navegacion, perfil: String, p: Vector3) -> bool:
	var c := Mision.mundo_a_celda(p)
	if c.z == Mision.Capa.SUBSUELO:
		return false
	# hasta 4 cm de roce es lo que mide el cuadradito de la huella
	for d: Vector2 in [Vector2(0.04, 0.04), Vector2(-0.04, 0.04), Vector2(0.04, -0.04), Vector2(-0.04, -0.04)]:
		if nav.libre(perfil, c.z, Vector2(p.x, p.z) + d):
			return false
	return true


func _correr() -> void:
	var juego: Node = (load("res://escenas/principal.tscn") as PackedScene).instantiate()
	root.add_child(juego)
	for i in 5:
		await process_frame
	var antes := Time.get_ticks_usec()
	Navegacion.new(juego.mision)
	print("     armar los caminos: %.0f ms" % ((Time.get_ticks_usec() - antes) / 1000.0))
	var nav: Navegacion = juego.nav
	var m: Mision = juego.mision
	comprobar(m.huella.size() == 2, "el nivel trae la huella de sus objetos")

	var cual := OS.get_environment("PRUEBA")
	if cual != "patrullas":
		_caminos(nav, m)
	if cual != "caminos":
		await _patrullas(juego, nav, m)
	print("FALLAS: %d" % fallas)
	quit(1 if fallas else 0)


func _caminos(nav: Navegacion, m: Mision) -> void:
	print("== Todo lo que era alcanzable lo sigue siendo, y sin rozar nada")
	var salida := Vector3i(m.comandos[0].x, m.comandos[0].y, m.comandos[0].capa)
	for perfil: String in ["pocero", "guardia_superficie", "guardia_azotea", "jinete"]:
		var g: AStar3D = nav.grafos[perfil]
		var de := salida
		if perfil == "guardia_azotea":
			de = nav.mas_cercana(perfil, Vector3i(18, 9, Mision.Capa.AZOTEA))
		elif perfil != "pocero":
			de = nav.mas_cercana(perfil, Vector3i(15, 12, Mision.Capa.SUPERFICIE))
		var caminos := 0
		var cortados: Array[Vector3i] = []
		var rozan: Array = []
		var antes := Time.get_ticks_usec()
		for id in g.get_point_ids():
			var p := g.get_point_position(id)
			var c := Mision.mundo_a_celda(p)
			if p.y < -0.5 or c == de or g.get_id_path(nav.id_de(de), id).is_empty():
				continue
			var r := nav.camino(perfil, de, c)
			caminos += 1
			if r.is_empty():
				cortados.append(c)
			var q := Mision.celda_a_mundo(de)
			for s in r:
				if absf(s.y - q.y) < 0.05 and s.y > -0.5 and not nav._por_soga(q, s):      # colgado de la soga va por el aire
					var n := maxi(1, ceili(q.distance_to(s) / 0.08))
					for k in range(1, n):
						var x := q.lerp(s, float(k) / n)
						# de los pies de una escalera sí se sale raspando
						if _adentro(nav, perfil, x) and not _en_escalera(m, x) and Vector2(x.x - q.x, x.z - q.z).length() > 0.75:
							rozan.append([c, x])
							break
				q = s
		print("     %s: %d caminos, %.2f ms cada uno" % [perfil, caminos, (Time.get_ticks_usec() - antes) / 1000.0 / maxi(1, caminos)])
		comprobar(caminos > 10 and cortados.is_empty(), "%s llega a todos lados (%d cortados: %s)" % [perfil, cortados.size(), str(cortados.slice(0, 12))])
		comprobar(rozan.is_empty(), "%s no atraviesa nada (%d: %s)" % [perfil, rozan.size(), str(rozan.slice(0, 6))])


func _patrullas(juego: Node, nav: Navegacion, m: Mision) -> void:
	print("== Un minuto y medio de patrullas: nadie queda adentro de nada")
	juego.cerrar_intro() if juego.has_method("cerrar_intro") else null
	var malos := {}
	var pasos := {}
	var ultimo := {}
	for f in 2700:
		await process_frame
		if f % 3:
			continue
		var gente: Array = juego.gente()
		for u: Unidad in gente:
			if u is Comando and u.escondido() or u is Guardia and not u.activo():
				continue
			pasos[u] = pasos.get(u, 0.0) + u.global_position.distance_to(ultimo.get(u, u.global_position))
			ultimo[u] = u.global_position
			if _adentro(nav, u.perfil_nav(), u.global_position) and not _en_escalera(m, u.global_position):
				var k := "%s en %s" % [u.name if not u is Guardia else u.datos.id, str(Mision.mundo_a_celda(u.global_position))]
				malos[k] = malos.get(k, 0) + 1
	var total := 0.0
	for u in pasos:
		total += pasos[u]
		print("     %s %.0f m, termina en %s" % [u.datos.id if u is Guardia else u.name, pasos[u], str(Mision.mundo_a_celda(u.global_position))])
	comprobar(total > 200.0, "caminaron de verdad (%.0f m entre todos)" % total)
	comprobar(malos.is_empty(), "nadie adentro de nada: %s" % str(malos))

	print("== Tampoco se atraviesan entre ellos")
	for x in juego.gente():
		if not x is Comando:
			x.process_mode = Node.PROCESS_MODE_DISABLED
			x.global_position = Vector3(1.5, 0, 0.5)
	var b: Comando = juego.comandos[0]
	var n: Comando = juego.comandos[1]
	for c: Comando in [b, n]:
		c.cancelar_accion()
		c.agachado = false
	b.global_position = Mision.celda_a_mundo(Vector3i(8, 12, 0))
	n.global_position = Mision.celda_a_mundo(Vector3i(16, 12, 0))
	b.ordenar_ir(Vector3i(16, 12, 0), false)
	n.ordenar_ir(Vector3i(8, 12, 0), false)
	var cerca := INF
	for i in 400:
		await process_frame
		cerca = minf(cerca, b.global_position.distance_to(n.global_position))
	comprobar(cerca > 0.3 and cerca < 1.0, "de frente, se abren al cruzarse (mínimo %.2f m)" % cerca)
	comprobar(b.global_position.x > 16.0 and n.global_position.x < 9.0, "y los dos llegan")
	b.ordenar_ir(Vector3i(8, 12, 0), false)
	for i in 400:
		await process_frame
	var parado := not b.moviendose()
	comprobar(parado and b.global_position.distance_to(n.global_position) > 0.4,
			"si el lugar está ocupado, se queda al lado (%.2f m)" % b.global_position.distance_to(n.global_position))

	print("== Al cañón se llega rodeándolo")
	var k: Canon = juego.canones[0]
	b.cancelar_accion()
	b.global_position = nav.acomodar("pocero", Vector3(30.5, 0, 12.7))
	b.ordenar_canon(k, Vector3(14.5, 0, 12.6))
	var peor := 0
	var i := 0
	while i < 700 and not k.gastado:
		await process_frame
		i += 1
		if b.progreso == 0.0 and _adentro(nav, "pocero", b.global_position):
			peor += 1
	comprobar(k.gastado and peor == 0, "Bautista rodea la cureña y dispara (%.1f s, %d cuadros adentro)" % [i / 30.0, peor])
	comprobar(k.global_basis.x.dot(Vector3(-1, 0, 0)) > 0.95 and (k._modelo.global_basis.z.normalized()).dot(Vector3(-1, 0, 0)) > 0.95, "y el caño apunta adonde dispara")


func _en_escalera(m: Mision, p: Vector3) -> bool:
	for s: Array in m.subidas:
		for c: Vector3i in s:
			var q := Mision.celda_a_mundo(c)
			if absf(q.y - p.y) < 0.1 and Vector2(q.x - p.x, q.z - p.z).length() < 0.9:
				return true
	return false
