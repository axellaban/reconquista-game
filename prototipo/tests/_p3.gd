extends SceneTree
var j; var n := 0; var t0 := 0; var i := -1; var acum := []; var que := "base"
func ver(f: Callable, si: bool) -> void:
	for h in j.get_children():
		if h is Node3D and f.call(h): h.visible = si
func _initialize() -> void:
	j = load("res://escenas/principal.tscn").instantiate()
	root.add_child(j)
func _process(_d: float) -> bool:
	n += 1
	var t := Time.get_ticks_msec()
	if n > 3: acum.append(t - t0)
	t0 = t
	if n == 1:
		j.camara.plano(Vector3(12, 0, 13), 18.0, 45.0, 0.0)
		j.calidad_auto = false
	if n >= 6:
		acum.sort()
		print("PERFIL ", que, " ", acum[1], " ms draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prim ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		n = 2; acum = []; i += 1
		match i:
			0: que = "-unidades"; ver(func(h): return h is Unidad, false)
			1: que = "-animales"; ver(func(h): return h is Animal or h is Bandada, false)
			2: que = "-puertas"; ver(func(h): return h is Puerta, false)
			3: que = "-barcos"; for b in j._barcos: b[0].visible = false
			4: que = "-luna"; j._luna.shadow_enabled = false
			5: que = "-camara"; for h in j.camara.camara.get_children(): h.set("visible", false)
			6: que = "-hud"; j.hud.visible = false
			7: return true
	return false
