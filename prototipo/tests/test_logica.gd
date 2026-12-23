extends SceneTree
## Pruebas de la lógica sin gráficos:
##   godot --headless --path . --script res://tests/test_logica.gd

var fallas := 0


func comprobar(cond: bool, texto: String) -> void:
	if cond:
		print("  ok   ", texto)
	else:
		fallas += 1
		print("  FALLA ", texto)


func _initialize() -> void:
	print("== Misión")
	var m := Mision.cargar("res://misiones/las_minas.txt")
	comprobar(m.ancho == 36 and m.alto == 26, "mapa de 36x26 (%dx%d)" % [m.ancho, m.alto])
	comprobar(m.azotea.size() == m.alto and m.subsuelo.size() == m.alto, "las tres capas tienen el mismo alto")
	comprobar(m.comandos.size() == 3, "tres comandos")
	comprobar(m.guardias.size() == 7, "siete soldados (cinco, el oficial y el dragón)")
	comprobar(m.guardias.filter(func(g): return g.oficial).size() == 1, "un oficial")
	comprobar(m.escondites().size() >= 4, "hay escondites (barriles y carretas)")
	comprobar(m.objetivo.size() == 8, "ocho celdas objetivo bajo la cuadra")
	comprobar(m.trampillas == [Vector2i(10, 18)], "una trampilla en la casa alquilada")
	comprobar(m.en_inicio(Vector3i(12, 17, Mision.Capa.SUPERFICIE)), "la casa alquilada es zona de inicio")
	comprobar(m.en_inicio(Vector3i(11, 18, Mision.Capa.SUBSUELO)), "el sótano cuenta como la casa")

	print("== Navegación")
	var nav := Navegacion.new(m)
	var a_techo := nav.camino("aguatero", Vector3i(13, 18, 0), Vector3i(20, 17, 1))
	comprobar(not a_techo.is_empty(), "Benito llega a una azotea")
	var subio := false
	for p in a_techo:
		if p.y > 3.0:
			subio = true
	comprobar(subio, "el camino de Benito pasa por una escalera")
	var b_techo := nav.camino("pocero", Vector3i(11, 17, 0), Vector3i(20, 17, 1))
	comprobar(not b_techo.is_empty() and b_techo[-1].y > 3.0, "Bautista también sube por la escalera")
	comprobar(nav.camino("aguatero", Vector3i(13, 18, 0), Vector3i(20, 8, 1)).is_empty(), "al techo del cuartel Benito no llega sin la soga")
	comprobar(not nav.camino("pocero", Vector3i(11, 17, 0), Vector3i(20, 8, 1)).is_empty(), "Bautista sí: la lleva encima")
	var al_sotano := nav.camino("pocero", Vector3i(11, 17, 0), Vector3i(11, 18, -1))
	comprobar(not al_sotano.is_empty() and al_sotano[-1].y < -2.0, "Bautista baja al sótano por la trampilla")
	for g in m.guardias:
		var perfil := "guardia_azotea" if g.capa == Mision.Capa.AZOTEA else "guardia_superficie"
		if g.tipo == "patrulla":
			var ok := true
			for i in g.puntos.size():
				var p1: Vector2i = g.puntos[i].celda
				var p2: Vector2i = g.puntos[(i + 1) % g.puntos.size()].celda
				if nav.camino(perfil, Vector3i(p1.x, p1.y, g.capa), Vector3i(p2.x, p2.y, g.capa)).is_empty():
					ok = false
			comprobar(ok, "la patrulla %s recorre todos sus puntos" % g.id)
		else:
			comprobar(nav.transitable_para(perfil, Vector3i(g.centro.x, g.centro.y, g.capa)), "el puesto de %s es transitable" % g.id)

	print("== Cavar")
	var linea := Geometria.linea_4(Vector2i(11, 17), Vector2i(14, 9))
	var contigua := true
	for i in range(1, linea.size()):
		if absi(linea[i].x - linea[i - 1].x) + absi(linea[i].y - linea[i - 1].y) != 1:
			contigua = false
	comprobar(contigua and linea[-1] == Vector2i(14, 9), "la línea del túnel es continua y sin diagonales")
	comprobar(nav.camino("pocero", Vector3i(11, 17, -1), Vector3i(11, 9, -1)).is_empty() \
			or nav.camino("pocero", Vector3i(11, 17, -1), Vector3i(11, 9, -1))[-1].z > 16.0, "antes de cavar no hay túnel")
	for y in range(9, 17):
		m.cavar(11, y)
		nav.abrir_subsuelo(11, y)
	var tunel := nav.camino("pocero", Vector3i(11, 17, -1), Vector3i(11, 9, -1))
	comprobar(not tunel.is_empty() and is_equal_approx(tunel[-1].z, 9.5), "después de cavar se camina por el túnel")
	comprobar(m.tiempo_cavar(11, 10) == 0.0, "lo ya cavado no se vuelve a cavar")
	comprobar(m.tiempo_cavar(12, 10) > m.tiempo_cavar(12, 12), "los cimientos tardan más que la tierra")

	print("== Visión")
	comprobar(not Geometria.visible(m, 0, Vector2(10.5, 12.5), Vector2(10.5, 17.5), false), "los muros tapan la vista")
	comprobar(Geometria.visible(m, 0, Vector2(12.5, 12.5), Vector2(12.5, 17.5), false), "por la puerta abierta se ve adentro")
	comprobar(Geometria.visible(m, 0, Vector2(5.5, 12.5), Vector2(20.5, 12.5), false), "en la calle se ve de punta a punta")
	comprobar(not Geometria.visible(m, 0, Vector2(20.5, 13.5), Vector2(27.5, 13.5), true), "la carreta tapa a quien va agachado")

	print("")
	print("RESULTADO: %s (%d fallas)" % ["OK" if fallas == 0 else "FALLAS", fallas])
	quit(1 if fallas > 0 else 0)
