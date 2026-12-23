extends SceneTree
## Juega La Defensa solo, con una estrategia dada, para medir el equilibrio. Uso: PLAN=bueno|nada|regular|disperso DIF=0..2 SEMILLA=n

var j: Node
var g: GuionDefensa
var t := 0.0
var ordenes: Array = []        # [id de comando, id de obra]
var plan := "bueno"
var _t_bat := 0.0
var _limite := 0.0
const PLANES := {
	"bueno": [["bautista", "z2"], ["benito", "z2"], ["rufina", "v5"], ["rufina", "v6"], ["benito", "b2"], ["rufina", "b2"], ["bautista", "m1"], ["rufina", "v3"], ["benito", "c3"], ["rufina", "v4"], ["benito", "c4"], ["bautista", "z3"], ["rufina", "z3"], ["benito", "b3"], ["rufina", "b3"], ["benito", "c1"]],
	"regular": [["bautista", "z2"], ["rufina", "v5"], ["benito", "b2"], ["rufina", "v6"], ["benito", "c3"], ["rufina", "v3"]],
	"disperso": [["bautista", "z1"], ["benito", "b3"], ["rufina", "v1"], ["rufina", "v3"], ["rufina", "v5"], ["benito", "c1"], ["benito", "c4"], ["bautista", "m1"], ["rufina", "v2"]],
	"nada": [],
}


func _initialize() -> void:
	OS.set_environment("RECONQUISTA_SIN_INTRO", "1")
	plan = OS.get_environment("PLAN") if OS.has_environment("PLAN") else "bueno"
	seed(int(OS.get_environment("SEMILLA")))
	Engine.time_scale = 4.0
	var s: GDScript = load("res://scripts/juego.gd")
	s.cual = "la_defensa"
	s.dificultad = int(OS.get_environment("DIF")) if OS.has_environment("DIF") else 1
	change_scene_to_file("res://escenas/principal.tscn" if ResourceLoader.exists("res://escenas/principal.tscn") else ProjectSettings.get_setting("application/run/main_scene"))


func _process(delta: float) -> bool:
	if j == null:
		if current_scene and current_scene.get("empezado"):
			j = current_scene
			g = j.guion
			j.guia.activa = false
			ordenes = (PLANES[plan] as Array).duplicate()
		return false
	t += delta
	if j.terminado:
		print("PLAN %s dif %d · %s · t %.0f · pasaron %d · bajas %d · rendidos %d · huyeron %d · presos %d · vecinos heridos %d · heridas %d · estrellas %d" % [plan, j.dificultad, "GANA" if j.victoria else "PIERDE",
				g.t_combate, g.pasaron, g.bajas, g.rendidos, g.huyeron, g.presos, g.vecinos_heridos, j.stats.heridas, g.estrellas()])
		quit(0)
		return true
	if g.fase == "preparar":
		_preparar()
	else:
		_pelear(delta)
	if t > 900.0:
		print("SE COLGO oleada ", g.oleada, " ", g.columnas.map(func(c): return [c.nombre, c.s, c.moral, c.rota, c.en_pie().size()]))
		quit(1)
		return true
	return false


func _preparar() -> void:
	var quedan := false
	for c: Comando in j.comandos:
		if c.accion in ["usar", "ir_cosa"]:
			quedan = true
			continue
		for o: Array in ordenes.duplicate():
			if o[0] == c.id:
				ordenes.erase(o)
				var ob: Obra = g.obra(o[1])
				if ob.lista():
					continue
				var e: String = c.ordenar_usar(ob.cosa)
				if e.is_empty():
					quedan = true
					break
				print("  no pudo ", o, ": ", e)
	if not quedan and ordenes.is_empty():
		print("  listo con %.0f s de sobra; obras: %s; material %s" % [g.t_prep, g.obras.filter(func(o): return o.lista()).map(func(o): return o.id), g.materiales])
		g.que_vengan()
		for c: Comando in j.comandos:          # cada uno a su puesto
			if plan != "nada":
				c.ordenar_ir({"pocero": Vector3i(44, 13, 0), "aguatero": Vector3i(33, 8, 1), "pulpera": Vector3i(30, 17, 0)}[c.perfil], true)


func _pelear(delta: float) -> void:
	_t_bat -= delta
	if _t_bat > 0.0:
		return
	_t_bat = 0.7            # reflejos de persona
	var b: Comando = j.comandos.filter(func(c): return c.perfil == "pocero")[0]
	for o in g.obras:
		if o.directa() and o.espera <= 0.0:
			var donde: Vector3 = o.global_position + (o.frente * 2.3 if o.clase == "caldero" else Vector3.ZERO)
			var cerca: Array = g.a_tiro(donde, {"vecinos": 7.5, "caldero": 3.0, "mina": 2.6}[o.clase])
			if cerca.size() >= {"vecinos": 3, "caldero": 3, "mina": 5}[o.clase]:
				o.orden()
				return
	var k: Canon = j.canones[0]
	if b.accion.is_empty() and not k.gastado and k.espera <= 0.0:
		for col in g.columnas:
			if not col.rota and col.frente().x > 22.0 and col.frente().z > 11.0 and col.frente().distance_to(k.position) < 22.0:
				b.ordenar_canon(k, col.frente() - Vector3(1.2, 0, 0))
				return
	for c: Comando in j.comandos:
		if c.perfil == "aguatero" and c.capa() == Mision.Capa.AZOTEA and c.puede("piedra") and c.accion.is_empty():
			var cerca: Array = g.a_tiro(c.global_position, 7.0)
			if not cerca.is_empty():
				j._ordenar(c, "piedra", (cerca[0] as Node3D).global_position, false)
		if c.perfil == "pulpera" and c.puede("llamar"):
			g._llamar(c)
