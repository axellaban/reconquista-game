extends SceneTree
## Luz y sombra: mapa de luz, visión según la luz, apagar y romper faroles, el sereno
## que los vuelve a encender, desafíos y guardado.
##   RECONQUISTA_SIN_INTRO=1 godot --headless --path . --fixed-fps 30 --script tests/test_luz.gd

var juego: Node
var fallas := 0
var paso := 0
var t := 0.0


func ok(cond: bool, que: String) -> void:
	print(("  ok   " if cond else "  FALLA ") + que)
	if not cond:
		fallas += 1


func _initialize() -> void:
	juego = load("res://escenas/principal.tscn").instantiate()
	root.add_child(juego)


func _n() -> Comando:
	return juego.comandos[1]


func _quieto(g: Guardia, pos: Vector3, mirada: float) -> void:
	g.global_position = pos
	g.mirada = mirada


func _process(delta: float) -> bool:
	t += delta
	if t > 120.0:
		ok(false, "se pasó de tiempo en el paso %d" % paso)
		quit(1)
		return true
	match paso:
		0:
			var f: Dictionary = juego.faroles[2]
			var p := Vector3(f.celda.x + 1.5, 0, f.celda.y + 0.5)
			var claro: float = juego.luz_en(p)
			ok(claro > Luces.CLARO, "junto al farol hay luz (%.2f)" % claro)
			ok(juego.luz_en(Vector3(12.5, -3, 18.5)) == 0.0, "bajo tierra no hay luz")
			ok(Luces.alcance(0.05) < 0.6 and Luces.alcance(0.8) == 1.0, "a oscuras ven la mitad de lejos")
			# un soldado a 7 m de un comando, con y sin farol
			var g: Guardia = juego.guardias[0]
			var b: Comando = juego.comandos[0]
			var antes := [g.global_position, b.global_position, g.mirada]
			b.global_position = p
			_quieto(g, p + Vector3(7, 0, 0), PI)
			var con: float = g.factor_vision(b)
			juego.apagar_farol(2, false)
			var oscuro: float = juego.luz_en(p)
			var sin_luz: float = g.factor_vision(b)
			ok(oscuro < Luces.OSCURO, "apagado queda a oscuras (%.2f)" % oscuro)
			ok(con > 0.0 and sin_luz == 0.0, "a 7 m lo ven con luz (%.2f) y a oscuras no (%.2f)" % [con, sin_luz])
			_quieto(g, p + Vector3(3, 0, 0), PI)
			ok(g.factor_vision(b) > 0.0, "de cerca lo ven igual")
			_quieto(g, antes[0], antes[2])
			b.global_position = antes[1]
			juego.encender_farol(2)
			ok(juego.luz_en(p) > Luces.CLARO, "encendido vuelve la luz")
			ok(juego.desafios().size() == 6, "hay seis desafíos")
			# Benito apaga el del medio
			juego.comandos[0].ordenar_apagar(2)
			ok(juego.comandos[0].accion == "", "Bautista no apaga faroles")
			_n().global_position = Vector3(10.5, 0, 12.5)
			ok(_n().ordenar_apagar(2) == "", "Benito va a apagarlo")
			paso = 1
			t = 0.0
		1:
			if not juego.faroles[2].encendido:
				ok(true, "lo apagó en %.1f s" % t)
				_n().ordenar_ir(Vector3i(12, 16, 0), false)
				paso = 2
				t = 0.0
			elif t > 15.0:
				ok(false, "no lo apagó: " + _n().accion)
				paso = 2
		2:
			# el sereno anda cerca y va a encenderlo
			juego.sereno.global_position = Vector3(14.5, 0, 12.5)
			juego.sereno.detener()
			paso = 3
			t = 0.0
		3:
			if juego.faroles[2].encendido:
				ok(true, "el sereno lo volvió a encender en %.1f s" % t)
				paso = 4
			elif t > 25.0:
				ok(false, "el sereno no lo encendió")
				paso = 4
		4:
			var c: Vector2i = juego.faroles[1].celda
			juego._piedra_cayo(Vector3(c.x + 0.4, 0, c.y + 0.6))
			ok(juego.faroles[1].roto and not juego.faroles[1].encendido, "un piedrazo lo rompe")
			juego.encender_farol(1)
			ok(not juego.faroles[1].encendido, "roto no se vuelve a encender")
			juego.fase = "juego"
			juego.guardar_partida()
			var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(juego.RUTA_GUARDADO))
			ok(d.faroles[1][1] == true and d.faroles[2][0] == true, "se guarda el estado de los faroles")
			DirAccess.remove_absolute(ProjectSettings.globalize_path(juego.RUTA_GUARDADO))
			ok(juego.stats.faroles >= 2, "cuenta los faroles apagados")
			print("\nRESULTADO: %s (%d fallas)" % ["OK" if fallas == 0 else "MAL", fallas])
			quit(1 if fallas else 0)
			return true
	return false
