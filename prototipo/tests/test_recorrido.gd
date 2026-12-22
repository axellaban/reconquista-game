extends SceneTree
## El recorrido entero entre misiones, con intro y final: ganar Las minas, "Siguiente", intro del río, plan, partida y final.
##   godot --headless --path . --fixed-fps 30 --script res://tests/test_recorrido.gd      (sin RECONQUISTA_SIN_INTRO)

var fallas := 0


func comprobar(cond: bool, texto: String) -> void:
	print("  ok   " if cond else "  FALLA ", texto)
	if not cond:
		fallas += 1


func _initialize() -> void:
	Engine.time_scale = 6.0
	_correr()


func _fase(f: String, max_cuadros := 6000) -> bool:
	for i in max_cuadros:
		if current_scene and current_scene.is_node_ready() and current_scene.get("fase") == f:
			return true
		await process_frame
	return false


func _correr() -> void:
	change_scene_to_file("res://escenas/principal.tscn")
	comprobar(await _fase("titulo"), "título de Las minas")
	var j: Node = current_scene
	comprobar(j.cual == "las_minas", "arranca en la primera misión")
	j.ir_a_mision("el_rio", true)
	while current_scene == null or current_scene == j:
		await process_frame
	comprobar(await _fase("intro"), "\"Siguiente\" va directo a la intro del río")
	comprobar(await _fase("briefing"), "la intro termina en el plan")
	j = current_scene
	comprobar(not j.terminado and j.stats.alarmas == 0, "nadie los descubre durante la intro")
	comprobar(j.cual == "el_rio" and paused, "el plan espera en pausa")
	paused = false
	j._empezar()
	comprobar(await _fase("juego"), "empieza la partida")
	for g in j.guardias:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	var bote: Bote = j.botes[0]
	for c in j.comandos:
		bote.subir(c)
	j.guion.con_libro = j.comandos[1]
	bote.global_position = Vector3(38.5, 0, 15.5)
	comprobar(await _fase("final"), "llegar a la sumaca con el libro gana")
	var hay_puntaje := false
	for i in 6000:
		hay_puntaje = j.hud.capa_fin.get_child_count() > 0
		if hay_puntaje:
			break
		await process_frame
	comprobar(hay_puntaje, "el final cinemático termina en el puntaje")
	comprobar(j.victoria, "victoria anotada")
	print("RECORRIDO: %d fallas" % fallas)
	quit(mini(fallas, 1))
