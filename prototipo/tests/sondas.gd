extends SceneTree
## Varias sondas visuales en una sola corrida (compila los shaders una vez).
##   SONDAS=general,calle SALIDA=/tmp/s RECONQUISTA_SIN_INTRO=1 xvfb-run godot --path . --script res://tests/sondas.gd
var juego: Node
var lista: PackedStringArray
var salida := ""
var cuadro := 0
var i := -1
var espera := 0


func _initialize() -> void:
	lista = OS.get_environment("SONDAS").split(",")
	salida = OS.get_environment("SALIDA")
	if OS.get_environment("MISION"):
		load("res://scripts/juego.gd").cual = OS.get_environment("MISION")
	juego = load("res://escenas/principal.tscn").instantiate()
	root.add_child(juego)
	juego.cursor_activo = false


func _poner(u: Node3D, x: float, y: float, z: float, mirada := 0.0) -> void:
	u.global_position = Vector3(x, y, z)
	if u is Unidad:
		u.detener()
	if u is Guardia:
		u.mirada = deg_to_rad(mirada)
		u.modelo.rotation.y = atan2(cos(u.mirada), sin(u.mirada))


func _armar(e: String) -> void:
	var b: Comando = juego.comandos[0]
	var n: Comando = juego.comandos[1]
	var cam = juego.camara
	juego.cursor_activo = false
	juego.seleccionar(b)
	juego.poner_nivel(0)
	juego.hud.visible = OS.get_environment("SIN_HUD") != "1"
	b.agachado = false
	juego.clima.automatico = false
	juego.clima.fuerza = 0.0
	juego.clima._meta = 0.0
	for t in juego.trampas.values():
		t.process_mode = Node.PROCESS_MODE_INHERIT
	b.tendido = false
	b.detener()
	n.detener()
	for u: Comando in [b, n]:
		u.process_mode = Node.PROCESS_MODE_INHERIT
		u._trepa = {}
	if juego.cual == "las_minas":
		_poner(b, 11.5, 0, 17.5)
		_poner(n, 13.5, 0, 18.5)
	cam.limites = Rect2(-100, -100, 400, 400)
	if juego.hud.plano_caja:
		juego.hud.alternar_plano()
	juego.hud.capa_fin.visible = false
	juego.hud.capa_titulo.visible = false
	juego.hud.menu.visible = false
	juego.empezado = true
	juego.fase = "juego"
	if e.begins_with("escena_"):     # un plano de la presentación, tal como se ve
		for p: Array in juego.guion.planos_intro():
			if p[0] == e.trim_prefix("escena_"):
				juego.fase = "intro"
				juego.empezado = false
				RenderingServer.global_shader_parameter_set("cine", 1.0)
				cam.plano(p[1], p[2], p[3], 0.0, p[5])
				cam.tam = p[2]
				cam.giro = p[3]
				juego.guion.entra_plano(p[0])
				_larga = 30
		return
	if e.begins_with("plano:"):      # plano:x:z:tamaño:giro:inclinación, como en las cinemáticas
		var v := e.split(":")
		juego.fase = "intro"
		RenderingServer.global_shader_parameter_set("cine", 1.0)
		juego.empezado = false
		cam.plano(Vector3(float(v[1]), 0, float(v[2])), float(v[3]), float(v[4]), 0.0, float(v[5]))
		cam.tam = float(v[3])
		cam.giro = float(v[4])
		if v.size() > 6:                # …:clave para que el guion ponga la escena
			juego.guion.entra_plano(v[6])
			_larga = 30
		return
	if juego.cual == "la_defensa" and e.begins_with("def"):
		_defensa(e, cam)
		return
	if juego.cual == "el_rio" and e.begins_with("rio"):
		var bo: Bote = juego.botes[0]
		var la: Array = juego.guardias.filter(func(g): return g is Lancha)
		for g in juego.guardias:
			g.process_mode = Node.PROCESS_MODE_INHERIT
		match e:
			"rio_remar", "rio_popa", "rio_echados", "rio_juncos":
				for c: Comando in [b, n]:
					if c.bote == null:
						bo.subir(c)
				bo.echar(false)
				bo.global_position = Vector3(26.0, 0, 14.5) if e != "rio_juncos" else Vector3(19.0, 0, 21.5)
				bo.casco.rumbo = deg_to_rad(12)
				if e in ["rio_remar", "rio_popa"]:
					b.ordenar_ir(Vector3i(38, 13, 0), true)
				else:
					bo.echar(true)
				var g := {"rio_remar": 300.0, "rio_popa": 60.0, "rio_echados": 300.0, "rio_juncos": 60.0}[e] as float
				cam.plano(bo.global_position + (Vector3(3.5, 0, -0.6) if e in ["rio_remar", "rio_popa"] else Vector3.ZERO), 7.5 if e != "rio_juncos" else 10.0, g, 0.0)
			"rio_lancha":
				la[0].global_position = Vector3(28.5, 0, 9.5)
				la[0].casco.rumbo = 0.2
				la[0].ir_por(juego.nav.camino("bote", Vector3i(28, 9, 0), Vector3i(36, 9, 0)))
				cam.plano(Vector3(30.5, 0, 9.4), 8.5, 300.0, 0.0)
			"rio_estela":
				for c: Comando in [b, n]:
					if c.bote == null:
						bo.subir(c)
				for g in juego.guardias:
					if g is Lancha:
						g.global_position = Vector3(40, 0, 27)
					g.borracho = 99.0
				bo.global_position = Vector3(25.0, 0, 13.5)
				bo.casco.rumbo = 0.05
				bo.casco.vel = 2.5
				bo.casco.agitado = 1.0
				b.ordenar_ir(Vector3i(38, 13, 0), true)
				cam.plano(Vector3(27, 0, 13.0), 12.0, 300.0, 0.0)
			"rio_final":
				for k in 5:
					juego.poner_barco("sumaca", Vector3(62.0 + k * 21.0, -0.3, 112.0 + k * 3.0 + (9.0 if k % 2 else 0.0)), 172.0 + k * 3.0)
				juego.fase = "intro"
				RenderingServer.global_shader_parameter_set("cine", 1.0)
				cam.plano(Vector3(70, 0, 112), 22.0, 256.0, 0.0, -10.0)
				cam.tam = 22.0
				cam.giro = 256.0
			"rio_sena":
				juego.guion._tomar_libro(n)
				juego.guion._izar(n)
				juego.guion.banderas.position.y = 0.0
				cam.plano(Vector3(11, 0, 15), 13.0, 330.0, 0.0, -30.0)
			"rio_libro":
				_poner(n, 5.5, 0, 10.4)
				juego.guion.con_libro = null
				juego.guion.libro.visible = true
				n.ordenar_usar(juego.guion.cosas()[0])
				cam.plano(Vector3(6.4, 0, 10.4), 7.5, 235.0, 0.0)
			"rio_todo":
				cam.plano(Vector3(20, 0, 17), 27.0, 250.0, 0.0)
		cam.tam = cam.objetivo_tam if "objetivo_tam" in cam else cam.tam
		return
	match e:
		"apagado":
			juego.apagar_farol(2, false)
			juego.apagar_farol(1, true)
			juego.seleccionar(n)
			_poner(b, 8.5, 0, 14.4)
			_poner(n, 9.0, 0, 11.6)
			_poner(juego.guardias[0], 14.5, 0, 12.6, 185.0)
			cam.plano(Vector3(12, 0, 12.5), 15.0, 45.0, 0.0)
		"plano":
			juego.hud.alternar_plano()
		"titulo":
			juego.empezado = false
			juego._modo_titulo()
		"menu":
			juego.hud.mostrar_menu()
		"cine":
			juego.hud.modo_cine(true, true)
			juego.hud.subtitular("Bautista", "Tres varas más y estamos debajo de la cuadra. Si suenan las campanas, dale con la pala.", 99.0)
		"letras":
			juego.hud.aviso("Un soldado oyó la pala: quedate quieto hasta que se aleje.", 99.0)
			cam.plano(Vector3(16, 0, 13), 16.0, 45.0, 0.0)
		"briefing":
			juego.empezado = false
			juego.hud.mostrar_briefing()
		"fin":
			juego._ganar()
		"general":
			cam.plano(Vector3(18, 0, 13), 26.0, 45.0, 0.0)
		"aguacero", "rayo":
			juego.clima.fuerza = 1.0
			juego.clima._meta = 1.0
			juego.clima._t_rayo = 99.0
			if e == "rayo":
				juego.clima._rayo = 0.98
			cam.plano(Vector3(17, 0, 13), 15.0, 45.0, 0.0)
		"fila":
			# los personajes de cuerpo entero, sin muros adelante
			var fila: Array = [b, n, juego.guardias[0], juego.guardias[1]]
			juego.hud.visible = false
			for g in juego.guardias:
				if g.oficial:
					fila.append(g)
			fila.append(juego.sereno)
			for k in fila.size():
				_poner(fila[k], 10.6 + k * 1.05, 0, 11.6 - k * 0.0, 60.0)
				fila[k].modelo.rotation.y = 0.75
			cam.plano(Vector3(13.2, 0.9, 11.6), 4.3, 45.0, 0.0)
		"rufina_llama", "rufina_cana", "rufina_casa":
			var r: Comando = juego.comandos[2]
			var g: Guardia = juego.guardias[0]
			juego.seleccionar(r)
			if e == "rufina_llama":
				_poner(r, 14.5, 0, 13.4, 0.0)
				_poner(g, 11.2, 0, 13.4, 0.0)
				g.estado = Guardia.Estado.RUTINA
				r.llamar()
				cam.plano(Vector3(13.0, 0, 13.2), 6.5, 42.0, 0.0)
				await juego.get_tree().create_timer(1.0).timeout
			elif e == "rufina_cana":
				_poner(r, 9.6, 0, 13.4, 0.0)
				_poner(g, 8.2, 0, 13.4, 0.0)
				g.estado = Guardia.Estado.SIGUE
				g.anfitriona = r
				r.servir()
				cam.plano(Vector3(9.0, 0, 13.2), 5.0, 40.0, 0.0)
				await juego.get_tree().create_timer(1.1).timeout
			else:
				_poner(r, 31.5, 0, 18.5, 0.0)
				cam.plano(Vector3(30.5, 0, 17.8), 7.0, 50.0, 0.0)
		"rostros":
			juego.hud.visible = false
			var ros: Array = [b, n, juego.guardias[0], juego.guardias[1]]
			for k in ros.size():
				_poner(ros[k], 11.6 + k * 0.62, 0, 12.6 - k * 0.62, 0.0)
				ros[k].modelo.rotation.y = 0.75
			cam.plano(Vector3(12.0, 0, 9.6), 1.9, 45.0, 0.0, -20.0)
		"acciones", "tropa":
			# cada uno clavado en un momento de su animación
			var cosas: Array
			if e == "acciones":
				cosas = [[b, 8.6, 12.2, 40, "Palazo", 0.36], [juego.guardias[0], 9.5, 13.0, -45, "Listo", 0.2],
					[n, 11.6, 13.1, 150, "Atar", 0.8], [juego.guardias[1], 11.7, 12.4, 180, "Caida", 0.98],
					[juego.guardias[2], 13.6, 13.2, 90, "Atado", 0.6], [juego.guardias[3], 14.9, 12.2, 100, "Recargar", 0.45]]
			else:
				cosas = [[juego.guardias[0], 8.4, 12.6, 0, "Marcha", 0.0], [juego.guardias[1], 9.5, 13.3, 0, "Marcha", 0.0],
					[juego.guardias[2], 11.2, 12.5, 90, "Firme", 0.1], [juego.guardias[3], 12.8, 12.8, 20, "Apuntar", 0.0],
					[b, 14.6, 13.0, 90, "Cargar", 0.0], [juego.guardias[4], 14.6, 13.0, 90, "Colgado", 0.0]]
			for c in cosas:
				var u: Unidad = c[0]
				u.set_process(false)
				u.visible = true
				_poner(u, c[1], 0, c[2], c[3])
				u.modelo.rotation = Vector3(0, atan2(cos(deg_to_rad(c[3])), sin(deg_to_rad(c[3]))), 0)
				if c[4] == "Atado":
					(u as Guardia)._poner_soga(true)
				u.reproducir(c[4], 0.0)
				u.anim.seek(u.anim.current_animation_length * float(c[5]), true)
				u.anim.pause()
			cam.plano(Vector3(11.7, 0.6, 12.6), 5.4, 38.0, 0.0)
		"carro":
			_poner(n, 11.0, 0, 12.6)
			juego.carros[0].position = Vector3(8.5, 0, 12.5)
			n.carro = juego.carros[0]
			juego.carros[0].tomar(n)
			n.ordenar_ir(Vector3i(15, 12, 0), false)
			cam.plano(Vector3(12.0, 0.4, 12.5), 6.5, 45.0, 0.0)
		"polvora":
			_poner(b, 26.6, 0, 12.4)
			juego.polvorines[0].encender()
			cam.plano(Vector3(27.5, 0.4, 12.0), 7.5, 45.0, 0.0)
		"estallido":
			_poner(b, 20.0, 0, 13.4)
			cam.plano(Vector3(25.5, 0.6, 12.0), 11.0, 45.0, 0.0)
			juego.polvorines[0].encender()
			juego.polvorines[0].t = 1.05
		"soga":
			juego.tender_soga(0)
			_poner(b, 12.5, 3.4, 15.5)
			b._empezar_a_cruzar(0, Vector3i(12, 10, 1))
			b._trepa.fase = "cruzar"
			b._trepa.h = 2.0
			b.camino_actual.clear()
			juego.poner_nivel(1)
			cam.plano(Vector3(12.5, 2.0, 12.5), 8.0, 60.0, 0.0)
		"cuadra":
			_poner(b, 11.5, 0, 17.5)
			juego.carros[0].cargar_polvora()
			_poner(n, 18.5, 0, 9.2)
			juego.carros[0].position = Vector3(17.6, 0, 10.8)
			n.carro = juego.carros[0]
			juego.carros[0].tomar(n)
			n.ordenar_ir(Vector3i(14, 9, 0), false)
			cam.plano(Vector3(17.0, 0, 9.5), 10.0, 45.0, 0.0)
		"medidor":
			juego.rendimiento.alternar_medidor()
			juego.hud.alternar_plano()
		"apoyo":
			_poner(b, 9.75, 0, 16.6)
			b._t_quieto = 30.0
			_poner(n, 12.5, 0, 16.45)
			n._t_quieto = 30.0
			cam.plano(Vector3(11.0, 0.6, 16.8), 4.0, 45.0, 0.0)
		"guia":
			juego.guia.empezar(true)
			juego.guia.actual = 2
			juego.guia.vista.mostrar()
			_poner(n, 15.0, 0, 12.8)
			cam.plano(Vector3(16.0, 0, 13.5), 15.0, 45.0, 0.0)
		"canon":
			_poner(b, 32.4, 0, 12.2)
			_poner(juego.guardias[0], 14.5, 0, 12.6, 0.0)
			b.ordenar_canon(juego.canones[0], Vector3(14.5, 0, 12.6))
			cam.plano(Vector3(29.8, 0.4, 12.3), 7.5, 45.0, 0.0)
		"rodeo":          # entre la mesa y las sillas: el camino las esquiva
			_poner(b, 20.3, 0, 17.5)
			b.ordenar_ir(Vector3i(23, 18, 0), false)
			_poner(n, 20.4, 0, 16.6)
			n.ordenar_ir(Vector3i(23, 19, 0), false)
			cam.plano(Vector3(22.0, 0.4, 18.0), 6.5, 52.0, 0.0)
		"calle":
			_poner(b, 8.5, 0, 14.4)
			_poner(n, 10.0, 0, 13.6)
			cam.plano(Vector3(12, 0, 12.5), 11.0, 45.0, 0.0)
		"cerca":
			# primer plano de los personajes
			_poner(b, 13.0, 0, 13.2)
			_poner(n, 14.2, 0, 13.4)
			var gs: Array = juego.guardias
			_poner(gs[0], 15.4, 0, 13.2, 60.0)
			for g in gs:
				if g.oficial:
					_poner(g, 16.6, 0, 13.4, 60.0)
			if juego.sereno:
				_poner(juego.sereno, 17.8, 0, 13.4)
				juego.sereno.modelo.rotation.y = 0.6
			b.modelo.rotation.y = 0.6
			n.modelo.rotation.y = 0.6
			cam.plano(Vector3(15.4, 0, 12.6), 5.0, 25.0, 0.0, -30.0)
		"interior":
			cam.plano(Vector3(12.5, 0, 17.5), 12.0, 45.0, 0.0)
		"rancheria":
			_poner(b, 20.5, 0, 8.5)
			cam.plano(Vector3(20, 0, 8.5), 14.0, 45.0, 0.0)
		"techos":
			_poner(b, 14.5, Mision.ALTURA[Mision.Capa.AZOTEA], 17.5)
			cam.plano(Vector3(16, 0, 14), 20.0, 45.0, 0.0)
		"norte":
			cam.plano(Vector3(18, 0, 13), 22.0, 225.0, 0.0)
		"rio":
			cam.plano(Vector3(60, 0, 8), 34.0, 225.0, 0.0)
		"barco":
			cam.plano(Vector3(76, 0, 22), 30.0, 225.0, 0.0)
		"fuerte":
			cam.plano(Vector3(38, 0, -14), 24.0, 225.0, 0.0)
		"costa":
			cam.plano(Vector3(52, -2, 10), 13.0, 225.0, 0.0)
		"alameda":
			cam.plano(Vector3(42, 0, 8), 20.0, 45.0, 0.0)
		"patio":
			cam.plano(Vector3(12, 0, 22.5), 11.0, 225.0, 0.0)
		"porton":
			cam.plano(Vector3(18, 0, 11), 9.0, 45.0, 0.0)
		"pulperia":
			juego.cursor_activo = true
			cam.plano(Vector3(30, 0, 17.5), 13.0, 45.0, 0.0)
		"subsuelo":
			for y in range(9, 16):
				if juego.mision.sub(12, y) != "_":
					juego.celda_cavada(Vector2i(12, y))
			_poner(b, 12.5, Mision.ALTURA[Mision.Capa.SUBSUELO], 11.5)
			juego.poner_vista(true)
			cam.plano(Vector3(12.5, 0, 12), 8.5, 45.0, 0.0, -58.0)
		"sotano":
			_poner(b, 11.5, Mision.ALTURA[Mision.Capa.SUBSUELO], 18.5)
			juego.poner_vista(true)
			cam.plano(Vector3(11.8, 0, 16.5), 8.5, 45.0, 0.0, -58.0)
		"bajando", "asomando", "bajando_vista", "trepando", "borde", "levantar", "vereda":
			var quien := n if e in ["trepando", "borde"] else b
			juego.seleccionar(quien)
			var dur := 1.55
			if e == "vereda":
				# un soldado pasa pegado a la puerta sin entrar, y la puerta ni se mueve
				_poner(b, 5.5, 0, 17.5)
				_poner(juego.guardias[0], 3.2, 0, 14.5, 0.0)
				cam.plano(Vector3(4.5, 0, 14.5), 6.0, 45.0, 0.0, -40.0)
				return
			if quien == n:
				_poner(n, 16.5, 0, 22.5)
				n.ordenar_ir(Vector3i(17, 23, 1), false)
				dur = 3.0 if e == "trepando" else 4.7
				cam.plano(Vector3(17.6, 0, 22.8) if e == "trepando" else Vector3(19.0, 0, 22.6), 6.0, -70.0, 0.0, -36.0)
				if e == "borde":
					juego.poner_nivel(1)
			elif e == "levantar":
				juego.poner_senuelo("ginebra", Vector3(12.5, 0, 13.5))
				juego.poner_senuelo("tabaco", Vector3(13.5, 0, 13.0))
				_poner(b, 11.6, 0, 13.5)
				b.ordenar_levantar(juego.senuelos[-2])
				dur = 0.75
				cam.plano(Vector3(12.5, 0, 13.3), 3.4, 45.0, 0.0, -40.0)
			else:
				_poner(b, 9.5, 0, 17.5)
				b.ordenar_ir(Vector3i(11, 18, -1), false)
				dur = {"bajando": 2.05, "asomando": 1.35, "bajando_vista": 2.9}[e]
				cam.plano(Vector3(10.3, 0, 18.2), 4.2, 45.0, 0.0, -45.0)
			for k in int(dur / 0.02):
				quien._process(0.02)
				quien.anim.advance(0.02)
				for t in juego.trampas.values():
					t._process(0.02)
			quien.process_mode = Node.PROCESS_MODE_DISABLED
			for t in juego.trampas.values():
				t.process_mode = Node.PROCESS_MODE_DISABLED
			if e == "bajando_vista":
				juego.poner_vista(true)
				cam.plano(Vector3(11.0, 0, 17.6), 5.0, 45.0, 0.0, -56.0)
		"mapita":
			cam.tam_objetivo = 22.0
			cam.tam = 22.0
			cam.centrar_en(Vector3(15, 0, 14))
		"ayuda":
			juego.hud.mostrar_ayuda()
		"rasante":
			cam.plano(Vector3(14, 0, 12.5), 13.0, 100.0, 0.0, -26.0)
		"jinete", "caida", "gallinas", "perro":
			var dr: Dragon = null
			for g in juego.guardias:
				if g is Dragon:
					dr = g
			if e == "perro":
				cam.plano(Vector3(19.5, 0, 23.5), 5.5, 45.0, 0.0, -38.0)
			elif e == "gallinas":
				cam.plano(Vector3(4.5, 0, 23), 6.0, 45.0, 0.0, -38.0)
			else:
				cam.plano(dr.global_position, 6.5 if e == "jinete" else 8.0, 60.0, 0.0, -28.0)
				if e == "caida":
					dr.oir(dr.global_position, "piedra")
		"iglesia":
			cam.plano(Vector3(17, 0, -8), 26.0, 45.0, 0.0)


var _larga := 0


## La Defensa: cada escena arma lo que hace falta y deja correr unos segundos.
func _defensa(e: String, cam: CamaraTactica) -> void:
	var g: GuionDefensa = juego.guion
	var seg := 1.2
	juego.poner_nivel(1)
	if e != "def_prep" and e != "def_cava" and e != "def_inicio":
		for id: String in ["z2", "b2", "v5", "v6", "v3", "v4", "c3", "c4", "z3", "b3", "m1"]:
			if not g.obra(id).lista():
				g.obra(id).terminar()
		for q: Array in [[0, 44.5, 13.6], [2, 30.5, 17.6]]:
			_poner(juego.comandos[q[0]], q[1], 0, q[2])
		_poner(juego.comandos[1], 33.5, 3.3, 8.5)
		if g.fase == "preparar":
			g.que_vengan()
			g._entra_oleada()
		g.t_proxima = 999.0
	var col: Columna = null if g.columnas.is_empty() else g.columnas[0]
	match e:
		"def_inicio":
			g.al_empezar()
			seg = 1.5
			cam.plano(g.centro_inicio(), 24.0, g.giro_inicio(), 0.0)
		"def_prep":
			g.obra("z2").terminar()
			g.obra("v5").terminar()
			g.obra("c3").terminar()
			juego.comandos[0].ordenar_usar(g.obra("m1").cosa)
			juego.comandos[1].ordenar_usar(g.obra("b2").cosa)
			juego.comandos[2].ordenar_usar(g.obra("v6").cosa)
			seg = 11.0
			cam.plano(Vector3(31, 0, 13), 21.0, 82.0, 0.0)
		"def_cava":
			juego.comandos[0].ordenar_usar(g.obra("z3").cosa)
			juego.comandos[1].ordenar_usar(g.obra("b3").cosa)
			seg = 16.0
			cam.plano(Vector3(23, 0, 7), 11.0, 40.0, 0.0)
		"def_columna":
			col.s = 17.0
			col.colocar()
			seg = 1.6
			cam.plano(Vector3(18, 0, 13), 11.0, 75.0, 0.0, -26.0)
		"def_zanja", "def_salva", "def_agua":
			col.moral = 100.0
			col.s = 30.8
			if e == "def_zanja":
				col.colocar()
			for id: String in ["v5", "v6", "c3", "c4"]:
				g.obra(id).espera = 0.0
				if (e == "def_agua") == (id[0] == "c"):
					g.obra(id).orden()
			seg = 0.75 if e == "def_salva" else 1.2
			cam.plano(Vector3(31, 0, 13), 13.0 if e != "def_agua" else 10.0, 84.0, 0.0, -38.0)
		"def_barricada":
			col.moral = 100.0
			col.s = 33.9
			col.colocar()
			col._carga = 30.0
			seg = 3.0
			cam.plano(Vector3(34.5, 0, 13), 7.5, 105.0, 0.0, -26.0)
		"def_batalla":
			col.moral = 90.0
			col.s = 33.0
			col.colocar()
			for id: String in ["v5", "v6", "c3"]:
				g.obra(id).espera = 0.0
				g.obra(id).orden()
			g._amanecer(0.75)
			g.t_combate = 170.0
			seg = 1.0
			cam.plano(Vector3(31, 0, 13), 18.0, 82.0, 0.0)
		"def_descarga":
			col.fuego(g.obra("v5"), 1.0)
			col._carga = 0.0
			seg = 1.5
			cam.plano(Vector3(32, 1, 13), 9.0, 98.0, 0.0, -20.0)
		"def_rinde":
			col.moral = 0.0
			col._revisar()
			seg = 2.5
			cam.plano(Vector3(31, 0, 13), 11.0, 84.0, 0.0, -28.0)
		"def_casa":
			for k in 6:
				var f: Fusilero = g._crear_uno()
				g._tropa.append(f)
				f.visible = true
				f.process_mode = Node.PROCESS_MODE_PAUSABLE
				f.columna = col
				f.global_position = Vector3(35.1 - (k % 4) * 0.66, 0, 20.1 - (k / 4) * 0.72)
				f.poner_rol(Fusilero.Rol.PRESO)
			juego.poner_nivel(0)
			cam.plano(Vector3(32, 0, 18.4), 8.0, 40.0, 0.0)
	cam.tam = cam.tam_objetivo
	_larga = int(seg * 12.0)


func _process(_d: float) -> bool:
	cuadro += 1
	# solo se dibujan los últimos cuadros de cada escena: por software cada uno tarda segundos
	RenderingServer.render_loop_enabled = i >= 0 and espera <= 4
	if cuadro < 6:
		if cuadro == 3:
			for g in juego.guardias:
				g.process_mode = Node.PROCESS_MODE_DISABLED
			if juego.sereno:
				juego.sereno.process_mode = Node.PROCESS_MODE_DISABLED
		return false
	espera -= 1
	if espera > 0:
		return false
	if i >= 0:
		root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [salida, lista[i]])
		print("SONDA: ", lista[i], " fps~", snappedf(Performance.get_monitor(Performance.TIME_FPS), 0.1),
				" draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	i += 1
	if i >= lista.size():
		return true
	_armar(lista[i])
	espera = _larga if _larga > 0 else (int(OS.get_environment("CUADROS")) if OS.has_environment("CUADROS") else 14)
	_larga = 0
	return false
