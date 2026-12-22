extends SceneTree
## Partida de demostración para grabar el video de gameplay (1 a 3 minutos, sin cortes).
##   godot --path . --write-movie demo.avi --fixed-fps 30 --resolution 1280x720 --script res://tests/demo.gd
## Sin --write-movie sirve como prueba: DEMO_RAPIDO=1 la acelera.

var juego: Node
var paso := 0
var t := 0.0          # tiempo total
var tp := 0.0         # tiempo en el paso actual
var rapido := false
var _alarma_vista := false
var _pidio_farol := false
var _volvio := false


func _initialize() -> void:
	rapido = OS.get_environment("DEMO_RAPIDO") == "1"
	if rapido:
		Engine.time_scale = 6.0
	juego = load("res://escenas/principal.tscn").instantiate()
	root.add_child(juego)
	juego.cursor_activo = false


func _b() -> Comando:
	return juego.comandos[0]


func _n() -> Comando:
	return juego.comandos[1]


func _ir(p: int) -> void:
	paso = p
	tp = 0.0
	print("  [%.1f s] paso %d · juego %.1f s · oído %d" % [t, p, juego.t_juego, juego.veces_oido])


func _guardia_cerca(radio: float) -> bool:
	var p := _b().global_position
	for g in juego.guardias:
		if g.activo() and g.capa_guardia == Mision.Capa.SUPERFICIE and Vector2(g.global_position.x - p.x, g.global_position.z - p.z).length() < radio + (1.6 if g.a_caballo() else 0.0):
			return true
	return false


func _oficial() -> Guardia:
	for g in juego.guardias:
		if g.oficial:
			return g
	return null


## ¿Algún otro soldado (o el sereno) mira hacia la puerta de la casa?
func _otro_mira(o: Guardia) -> bool:
	var puerta := Vector3(12.5, 0, 14.5)
	var puntos := [puerta, Vector3(11.5, 0, 14.5), Vector3(10.5, 0, 14.5), Vector3(9.5, 0, 14.5)]
	for g in juego.guardias:
		if g == o or not g.activo() or g.capa_guardia != Mision.Capa.SUPERFICIE:
			continue
		for p in puntos:
			if g._ve_punto(p, true, Guardia.ALCANCE):
				return true
	if juego.sereno and juego.sereno.global_position.distance_to(puerta) < 5.5:
		return true
	return false


func _seguir(c: Comando, tam := 15.0, giro := 45.0) -> void:
	var p := c.global_position
	juego.camara.plano(Vector3(p.x, 0, p.z), tam, giro, 0.9, CamaraTactica.INCL_TUNEL if juego.vista_sub else CamaraTactica.INCLINACION)


func _process(delta: float) -> bool:
	t += delta
	tp += delta
	if t > 400.0:
		print("DEMO: se pasó de tiempo en el paso %d" % paso)
		quit(1)
		return true
	match paso:
		0:  # pantalla de título
			if tp > 3.5:
				juego._jugar()
				_ir(1)
		1:  # intro narrada: el primer plano y se salta (el video es de gameplay)
			if juego.fase == "intro" and tp > 9.0:
				juego._saltar = true
			if juego.fase == "briefing":
				_ir(2)
		2:  # se lee el briefing
			if tp > 5.0:
				juego._empezar()
				juego.seleccionar(_b())
				_b().ordenar_ir(Vector3i(12, 16, 0), false)
				_ir(21)
		21:  # emboscada: Bautista espera detrás de la puerta a que pase el oficial
			_seguir(_b(), 13.0, 225.0)
			var o := _oficial()
			var x := o.global_position.x
			if OS.has_environment("DEMO_DEBUG") and int(tp) != int(tp - delta):
				var quien := []
				for g in juego.guardias:
					if g != o and g.activo():
						for p in [Vector3(12.5, 0, 14.5), Vector3(11.5, 0, 14.5), Vector3(10.5, 0, 14.5), Vector3(9.5, 0, 14.5)]:
							if g._ve_punto(p, true, Guardia.ALCANCE):
								quien.append("%s>%.1f" % [g.id, p.x])
				print("    t%.0f of x=%.1f punto=%d b=%s otro=%s ven=%s g3mir=%.0f sereno=%.1f" % [tp, x, o.punto, _b().celda(), _otro_mira(o), quien, rad_to_deg(juego.guardias[2].mirada), juego.sereno.global_position.distance_to(Vector3(12.5, 0, 14.5))])
			if not _b().moviendose() and x < 12.6 and x > 10.0 and o.punto == 1 and not _otro_mira(o):
				var err: String = _b().ordenar_golpear(o)
				print("  golpear al oficial: ", "ok" if err.is_empty() else err)
				_ir(22)
		22:
			_seguir(_b(), 11.0, 225.0)
			var o := _oficial()
			if o.estado == Guardia.Estado.INCONSCIENTE and _b().accion == "" and tp > 0.8:
				_b().ordenar_cargar(o)
				_ir(23)
			elif _b().accion == "" and o.activo() and tp > 1.0:
				print("  el golpe no salió; se sigue sin emboscada")
				_b().ordenar_ir(Vector3i(11, 18, -1), false)
				_ir(25)
		23:
			_seguir(_b(), 11.0, 225.0)
			if _b().cargando:
				_b().ordenar_ir(Vector3i(12, 17, 0), false)
				_ir(24)
		24:  # adentro de la casa nadie lo ve; Benito lo ata
			_seguir(_b(), 11.0)
			if not _b().moviendose() and _b().cargando:
				_b().soltar()
				juego.seleccionar(_n())
				_n().ordenar_atar(_oficial())
			if _b().cargando == null and _oficial().estado == Guardia.Estado.ATADO and tp > 1.0:
				print("  oficial atado en la casa")
				_b().ordenar_ir(Vector3i(11, 18, -1), false)
				_n().ordenar_ir(Vector3i(16, 13, 0), false)
				_ir(3)
		25:
			_n().ordenar_ir(Vector3i(16, 13, 0), false)
			_ir(3)
		3:  # Benito sale disfrazado a la calle
			_seguir(_n(), 14.0)
			if not _n().moviendose() and tp > 2.0:
				_n().ordenar_ir(Vector3i(16, 12, 0), false)
				_ir(4)
		4:
			_seguir(_n(), 13.0)
			if not _n().moviendose():
				var err: String = _n().ofrecer_agua()
				print("  agua: ", "ok" if err.is_empty() else err)
				_ir(45)
		45:  # con el soldado entretenido, Benito va a apagar el farol de la esquina
			_seguir(_n(), 13.0)
			if tp > 2.6 and not _pidio_farol:
				_pidio_farol = true
				var err: String = _n().ordenar_apagar(2)
				print("  farol: ", "ok" if err.is_empty() else err)
			if _pidio_farol and _n().accion == "" and not _n().moviendose() or tp > 16.0:
				print("  farol apagado: ", not juego.faroles[2].encendido)
				_ir(46)
		46:  # se aleja; el sereno deja la ronda para ir a encenderlo
			_seguir(_n(), 15.0)
			if tp > 1.2 and not _n().moviendose() and not _volvio:
				_volvio = true
				_n().ordenar_ir(Vector3i(14, 13, 0), false)
			if tp > 5.0:
				_ir(5)
		5:  # Bautista empieza a cavar: con campanas si están cerca, si no igual
			if tp > 2.0 and juego.campanas <= 0.0 and not juego.campana_pedida:
				juego.pedir_campanas()
			if tp > 2.5 and (juego.campanas > 0.0 or tp > 30.0):
				juego.seleccionar(_b())
				juego.poner_vista(true)
				var err: String = _b().ordenar_cavar(Vector2i(12, 9))
				print("  cavar: ", "ok" if err.is_empty() else err)
				_ir(6)
		6:  # el túnel avanza; la cámara lo acompaña. Si un soldado pasa encima, se para.
			_seguir(_b(), 9.5)
			var cerca := _guardia_cerca(3.6)
			if _b().accion == "cavar" and cerca:
				_b().cancelar_accion()
				print("  [%.1f s] quieto: un soldado pasa por arriba" % t)
			elif _b().accion == "" and not cerca and _guardia_cerca(4.4) == false:
				if tp > 0.5:
					var err: String = _b().ordenar_cavar(Vector2i(12, 9))
					tp = 0.0
					if not err.is_empty():
						print("  túnel terminado en ", _b().celda())
						_b().ordenar_ir(Vector3i(12, 9, -1), false)
						_ir(7)
		7:
			_seguir(_b(), 8.5)
			if not _b().moviendose():
				var err: String = _b().ordenar_plantar()
				print("  plantar: ", "ok" if err.is_empty() else err)
				_ir(8)
		8:
			if _b().accion == "" and tp > 1.0:
				_b().ordenar_ir(Vector3i(11, 18, -1), true)
				_n().ordenar_ir(Vector3i(14, 17, 0), false)
				_ir(9)
		9:  # vuelven; corre el final
			if not juego.terminado:
				_seguir(_b(), 17.0)
			elif juego.hud.capa_fin.visible:
				_ir(10)
		10:
			if tp > 7.0:
				print("DEMO terminada: victoria=%s, %d estrellas, %.1f s totales" % [juego.victoria, juego._puntaje().get("estrellas", -1), t])
				quit(0 if juego.victoria else 1)
				return true
	if juego.alarma_activa and not _alarma_vista:
		_alarma_vista = true
		var txt := "  [%.1f s] ALARMA ·" % t
		for g in juego.guardias:
			txt += " %s:%d@%s" % [g.id, g.estado, g.celda()]
		print(txt, " · B ", _b().celda(), " N ", _n().celda(), " oficial ", _oficial().celda())
	if juego.terminado and not juego.victoria and paso < 10:
		print("DEMO: perdió en el paso %d · stats %s · heridas B%d N%d" % [paso, juego.stats, _b().heridas, _n().heridas])
		_ir(10)
	return false
