class_name GuionRio
extends Guion
## La seña del río: robar el libro de señas de la escuadra inglesa y llevarlo en bote a la sumaca de don Martín.
## Se cruza por los juncos, a la deriva o con la playa engañada por una seña falsa. Lo que pasó en Las minas se nota acá.

const S := Mision.Capa.SUPERFICIE
const AGUA := -0.30
const PASO := 0.25                       # resolución del mapa de la orilla
const JUNCOS := 8.0                      # segundos escondidos entre los juncos para que cuente como ese camino

var libro: Node3D
var banderas: Node3D
var con_libro: Comando = null
var senado := false                      # ya izaron la seña falsa
var t_juncos := 0.0
var _orilla := PackedFloat32Array()


func nombre() -> String:
	return "La seña del río"


func bajada() -> String:
	return "Costa del Plata, agosto de 1806"


func de_dia() -> bool:
	return true


func hay_pisos() -> bool:
	return false


func hay_campanas() -> bool:
	return false


func limites() -> Rect2:
	return Rect2(-3, -3, 52, 36)


func centro_inicio() -> Vector3:
	return Vector3(10, 0, 22)


func planos_titulo() -> Array:
	return [[Vector3(22, 0, 17.5), 11.0, 258.0, -9.0], [Vector3(25, 0, 15.5), 9.5, 253.0, -8.0]]


func objetivos() -> Array:
	return [
		["Robar el libro de señas de la casilla", func(): return con_libro != null],
		["Subir los dos al bote", func(): return con_libro != null and bote() != null and bote().gente_a_bordo.size() == 2],
		["Llegar remando a la sumaca", func(): return juego.terminado and juego.victoria],
	]


func planos_intro() -> Array:
	return [
		["rio_1", Vector3(34, 0, 6), 24.0, 245.0, false, -16.0],
		["rio_2", Vector3(9, 0, 14), 13.0, 300.0, false, -34.0],
		["rio_3", Vector3(40, 0, 17), 17.0, 262.0, false, -18.0],
		["rio_4", Vector3(6, 0, 25), 11.0, 235.0, false, -36.0],
	]


func plano_briefing() -> Array:
	return [Vector3(14, 0, 18), 24.0, 250.0]


func resumen() -> String:
	return "[i]Con el libro de señas, la flotilla de Liniers puede hacerse pasar por inglesa y cruzar el río. Hay que robarlo y llevarlo en bote a la sumaca.[/i]"


func consignas() -> Array:
	return [
		["revisar", "[b]El libro[/b] está en la casilla de la playa. Benito pasa por aguatero mientras camine tranquilo; Bautista, no."],
		["bote", "[b]El bote.[/b] Bautista rema. Un clic en el agua va en silencio; doble clic va rápido, pero los remos se oyen."],
		["juncos", "[b]Los juncos y la deriva.[/b] Echados en el fondo (C), el bote parece vacío. Entre los juncos no se lo ve."],
		["piedra", "[b]Las lanchas.[/b] Una piedra al agua las lleva para otro lado. Un cañonazo desde la playa las hunde."],
		["bandera", "[b]La seña falsa.[/b] Con el libro en la mano se puede izar la llamada en el mástil: las lanchas vuelven a la nave por un rato."],
	]


func ambiente() -> String:
	return "ambiente_rio"


func voz_derrota(_motivo: String) -> String:
	return "capturado_rio"


func voces_inicio() -> Array:
	return [["rn_inicio", "benito"], ["rb_inicio", "bautista"]]


func rotulo_refugio() -> String:
	return "la barranca"


func lugar_refugio() -> String:
	return "al pie de la barranca"


func consejo_plano() -> String:
	return "De día los ven de lejos. Agachados detrás de una carreta o un barril no los ven, y las lanchas miran para los dos lados de la proa."


## Lo que dejó la noche de las minas.
func via_minas() -> String:
	return String(Ajustes.resultado("las_minas").get("via", ""))


func dotacion(guardias: Array) -> Array:
	var r := guardias.duplicate()
	match via_minas():
		"techo":        # encontraron la soga: hay un centinela más
			for g: Dictionary in guardias:
				if g.id == "g3":
					var otro := g.duplicate()
					otro.merge({"id": "g9", "centro": Vector2i(8, 17), "angulo": 100.0, "barrido": 70.0}, true)
					r.append(otro)
		"mina":         # los oficiales andan buscando túneles en la ciudad
			r = r.filter(func(g): return not g.oficial)
	return r


## Al que vieron entrar con el carro lo buscan: de cerca lo reconocen.
func disfraz_sirve(g: Guardia, c: Comando) -> bool:
	return via_minas() != "carro" or g.global_position.distance_to(c.global_position) > 4.0


func bote() -> Bote:
	for b in juego.botes:
		if b.gente_a_bordo.size() > 0:
			return b
	return juego.botes[0] if not juego.botes.is_empty() else null


func armar_mundo() -> void:
	var m: Mision = juego.mision
	_mapa_de_orilla(m)
	var mat: ShaderMaterial = juego.poner_agua(Vector3(13.0 + 200.0, AGUA, 15.0), Vector2(400, 420))
	mat.set_shader_parameter("con_mapa", true)
	mat.set_shader_parameter("contacto", preload("res://assets/niveles/el_rio_agua.png"))
	for n: String in m.barcos:
		var d: Dictionary = m.barcos[n]
		juego.poner_barco(n, d.pos + Vector3(0, AGUA, 0), rad_to_deg(d.angulo))
	juego.poner_barco("fragata", Vector3(96, AGUA, -34), 200.0, false)
	juego.poner_barco("fragata", Vector3(128, AGUA, 22), 186.0, false)
	juego.poner_barco("bergantin", Vector3(88, AGUA, 52), 214.0, false)
	_armar_libro(Vector3(m.libro.x + 0.5, 0.80, m.libro.y + 0.5))
	_armar_banderas(Vector3(m.senal.x + 0.5, 0, m.senal.y + 0.5))


## Tapas de cuero con plomo adentro: si los abordan, lo tiran al agua y se hunde.
func _armar_libro(p: Vector3) -> void:
	libro = Node3D.new()
	libro.position = p
	libro.rotation.y = 0.4
	juego.add_child(libro)
	for d: Array in [[Vector3(0.30, 0.012, 0.22), 0.0, Color(0.30, 0.09, 0.07)], [Vector3(0.28, 0.045, 0.20), 0.028, Color(0.86, 0.80, 0.66)], [Vector3(0.30, 0.012, 0.22), 0.056, Color(0.36, 0.11, 0.08)]]:
		var c := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = d[0]
		c.mesh = b
		c.position.y = d[1]
		c.material_override = Estilo.material_acuarela(d[2], true)
		libro.add_child(c)


## La llamada: tres banderas en la misma driza. Esperan en el cajón hasta que alguien las iza.
func _armar_banderas(p: Vector3) -> void:
	banderas = Node3D.new()
	banderas.position = p + Vector3(0.08, 0, 1.25)
	banderas.visible = false
	juego.add_child(banderas)
	var telas := [[Color(0.75, 0.12, 0.10), Color(0.92, 0.89, 0.80)], [Color(0.90, 0.72, 0.16), Color(0.14, 0.22, 0.48)], [Color(0.92, 0.89, 0.80), Color(0.14, 0.22, 0.48)]]
	for i in 3:
		var t := MeshInstance3D.new()
		var q := PlaneMesh.new()
		q.size = Vector2(1.35, 0.85)
		q.orientation = PlaneMesh.FACE_Z
		q.subdivide_width = 14
		t.mesh = q
		t.position = Vector3(0.72, 5.9 - i * 1.0, 0)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/gallardete.gdshader")
		mat.set_shader_parameter("uno", telas[i][0])
		mat.set_shader_parameter("dos", telas[i][1])
		mat.set_shader_parameter("dibujo", i)
		t.material_override = mat
		banderas.add_child(t)


# ------------------------------------------------------------------ el libro y el mástil
func cosas() -> Array:
	var r: Array = []
	var m: Mision = juego.mision
	if con_libro == null:
		r.append({"nodo": libro, "celda": m.libro, "alto": 0.1, "texto": "libro de señas", "anim": "Alcanzar", "dura": 0.9, "haciendo": "va por el libro",
				"puede": func(_c): return "", "hacer": _tomar_libro})
	elif not senado:
		r.append({"nodo": banderas, "celda": m.senal, "alto": 1.2, "texto": "izar la seña", "anim": "Interact", "dura": 3.0, "haciendo": "va a izar la seña",
				"puede": func(c): return "" if c == con_libro else "Sin el libro no se sabe qué banderas izar: tiene que ir %s." % con_libro.nombre, "hacer": _izar})
	return r


func _tomar_libro(c: Comando) -> void:
	con_libro = c
	libro.visible = false
	juego.sonido.efecto("papel", c.global_position, 0.0)
	juego.sonido.voz("rn_libro" if c.perfil == "aguatero" else "rb_libro", "benito" if c.perfil == "aguatero" else "bautista")
	juego.hud.aviso("%s tiene el libro. Ahora, al bote; o antes, una seña falsa en el mástil." % c.nombre, 5.0)


func _izar(c: Comando) -> void:
	senado = true
	banderas.visible = true
	banderas.position.y = -4.6
	var tw := banderas.create_tween()
	tw.tween_property(banderas, "position:y", 0.0, 2.4).set_trans(Tween.TRANS_SINE)
	juego.sonido.efecto("soga", c.global_position, 2.0)
	juego.sonido.voz("rn_sena" if c.perfil == "aguatero" else "rb_sena", "benito" if c.perfil == "aguatero" else "bautista")
	juego.hud.aviso("Las lanchas leen la llamada y vuelven a la nave. Dura poco más de un minuto.", 5.0)
	var lejos := [Vector2i(33, 7), Vector2i(38, 7)]
	for g in juego.guardias:
		if g is Lancha:
			(g as Lancha).llamar(lejos.pop_front() if not lejos.is_empty() else Vector2i(30, 7))


# ------------------------------------------------------------------ la guía
func pasos_guia() -> Array:
	var j := juego
	return [
		{"titulo": "El libro de señas", "quien": "benito",
			"texto": "Elegí a Benito (tecla 2) y hacé clic en el libro. Pasa por aguatero: que camine, sin correr, y lejos del oficial.",
			"marca": func(): return libro.global_position,
			"listo": func(): return con_libro != null},
		{"titulo": "Al bote", "quien": "bautista",
			"texto": "Hacé clic en el bote escondido entre los juncos (que no los vea la ronda), o apretá B cuando estén cerca. Tienen que subir los dos.",
			"marca": func(): return bote().casco.global_position,
			"listo": func(): return bote().gente_a_bordo.size() == 2},
		{"titulo": "A remar", "quien": "bautista",
			"texto": "Clic en el agua: Bautista rema en silencio. Doble clic: más rápido, pero los remos se oyen.",
			"marca": func(): return Vector3(22.5, 0, 24.5),
			"listo": func(): return bote().casco.vel > 0.8},
		{"titulo": "A la deriva", "quien": "bautista",
			"texto": "Con C se echan en el fondo del bote. Entre los juncos no los ve nadie; en agua abierta parece un bote suelto.",
			"listo": func(): return bote().echados},
		{"titulo": "Sacate de encima una lancha", "quien": "benito",
			"texto": "Elegí a Benito y apretá G para tirar una piedra lejos. La lancha va a ver qué cayó al agua.",
			"listo": func(): return j.guardias.any(func(g): return g is Lancha and g.estado == Guardia.Estado.INVESTIGAR)},
		{"titulo": "Hasta la sumaca", "quien": "", "dura": 14.0,
			"texto": "Es el barco del este, con las velas bajas. Cruzá cuando las lanchas miren para otro lado. M abre el plano.",
			"marca": func(): return Vector3(38.5, 0, 16),
			"listo": func(): return false},
	]


# ------------------------------------------------------------------ marcha
func cumplida(delta: float) -> bool:
	var b := bote()
	if b == null:
		return false
	if con_libro and b.gente_a_bordo.size() == 2:
		if b.en_juncal():
			t_juncos += delta
		var c := b.celda()
		if juego.mision.llegada.has_point(Vector2i(c.x, c.y)):
			juego.via = "seña" if senado else ("juncos" if t_juncos >= JUNCOS else "abierto")
			return true
	return false


func meta() -> Rect2:
	var m: Mision = juego.mision
	if con_libro == null:
		return Rect2(m.libro.x - 1, m.libro.y - 1, 3, 3)
	var b := bote()
	if b and b.gente_a_bordo.size() < 2:
		var c := b.celda()
		return Rect2(c.x - 1.5, c.y - 1.5, 4, 4)
	return Rect2(m.llegada)


func refuerzos() -> Dictionary:
	return {
		"salidas": [Vector2i(6, 3), Vector2i(8, 3)],
		"rondas": [
			[{"celda": Vector2i(3, 13), "espera": 2.0}, {"celda": Vector2i(12, 20), "espera": 3.0}],
			[{"celda": Vector2i(13, 21), "espera": 2.0}, {"celda": Vector2i(4, 25), "espera": 3.0}],
		],
		"aviso": "Bajan dos soldados más por el norte de la playa.",
	}


func desafios() -> Array:
	var s: Dictionary = juego.stats
	var hechas: Dictionary = Ajustes.leer("campaña", "vias_rio", {})
	var vias := hechas.size() + (1 if juego.terminado and juego.victoria and not hechas.has(juego.via) else 0)
	return [
		["Aguas mansas", "Sin una sola alarma", s.alarmas == 0],
		["Guante de seda", "Sin noquear a nadie", s.noqueados == 0],
		["Remo callado", "Que nadie oiga los remos", s.get("remos_oidos", 0) == 0],
		["Hombre al agua", "Hundir una lancha con el cañón", juego.guardias.any(func(g): return g is Lancha and g.hundida)],
		["Con la corriente", "Terminar en menos de 4 minutos", juego.t_juego < 240.0],
		["Baqueano del río", "Llegar por los tres caminos (%d de 3)" % mini(vias, 3), vias >= 3],
	]


func rangos() -> Array:
	return ["", "Botero con suerte", {"seña": "Señalero trucho", "juncos": "Sombra del juncal"}.get(juego.via, "Remero de coraje"),
			{"seña": "Almirante por un minuto", "juncos": "Fantasma del juncal"}.get(juego.via, "Dueño del río")]


func titulo_victoria() -> String:
	return {"seña": "Les hablaste en su idioma", "juncos": "Ni los juncos se movieron"}.get(juego.via, "Por el medio del río")


const DESPUES := {
	"seña": "[b]Lo que deja esta mañana.[/b] Los ingleses saben que alguien usó sus banderas y van a cambiar el código. Hay que cruzar ya.",
	"juncos": "[b]Lo que deja esta mañana.[/b] Nadie los vio. Recién a la tarde van a buscar el libro, y van a pensar que se cayó al río.",
	"abierto": "[b]Lo que deja esta mañana.[/b] Medio puerto vio un bote cruzando a pleno sol. Mañana habrá más lanchas en el agua.",
}


func texto_final() -> String:
	return DESPUES.get(juego.via, "") + "\n\n" \
		+ "[b]Nota histórica.[/b] Santiago de Liniers salió de Colonia el 3 de agosto de 1806 con una flotilla de zumacas y lanchas, " \
		+ "cruzó el río entre la niebla y la sudestada sin que la escuadra inglesa lo interceptara, y desembarcó en Las Conchas el 4. " \
		+ "Ocho días después, Buenos Aires era libre. Los libros de señas de la época llevaban tapas con plomo para hundirlos antes que perderlos. " \
		+ "Que alguien haya robado uno es cosa del juego."


func texto_derrota(_motivo: String) -> String:
	return "Los agarraron en la playa, con el río a la vista. Sin el libro, la flotilla de Liniers tiene que cruzar a ciegas.\n\n" \
		+ "[i]De día no hay sombra que los tape: usá las carretas, los barriles y los juncos. Con una lancha encima, echate en el fondo del bote (C) o mandala lejos con una piedra (Benito, G).[/i]"


func final() -> void:
	var j := juego
	var son: Sonido = j.sonido
	var b := bote()
	var p := b.casco.global_position
	b.detener()
	j.camara.plano(Vector3(p.x + 2.0, 0, p.z), 13.0, 262.0, 0.3, -16.0)
	var d := son.voz({"seña": "rio_final_sena", "juncos": "rio_final_juncos"}.get(j.via, "rio_final_abierto"), "narrador")
	await j._esperar_fijo(d + 0.8)
	j.hud.fundir(true, 1.2)
	await j._esperar_fijo(1.4)
	# tres días después: la flotilla cruza el río
	for g in j.guardias:
		if g is Lancha:
			g.casco.visible = false
	for k in 5:
		var q := Vector3(62.0 + k * 21.0, AGUA, 112.0 + k * 3.0 + (9.0 if k % 2 else 0.0))
		j.poner_barco("sumaca", q, 172.0 + k * 3.0)
	son.musica("victoria", 1.0, 0.0)
	j.camara.limites = Rect2(-60, -60, 260, 260)
	j.camara.plano(Vector3(66, 0, 112), 26.0, 262.0, 0.0, -11.0)
	j.hud.fundir(false, 1.8)
	j.camara.plano(Vector3(72, 0, 112), 21.0, 254.0, 0.12, -9.0)
	d = son.voz("rio_final_2", "narrador")
	await j._esperar_fijo(d + 3.5)


func consecuencias() -> Dictionary:
	var hechas: Dictionary = Ajustes.leer("campaña", "vias_rio", {}).duplicate()
	hechas[juego.via] = true
	Ajustes.guardar("campaña", "vias_rio", hechas)
	return {"via": juego.via, "alarmas": juego.stats.alarmas}


func guardado() -> Dictionary:
	return {"libro": con_libro.id if con_libro else "", "senado": senado, "t_juncos": t_juncos}


func restaurar(d: Dictionary) -> void:
	con_libro = juego._comando(String(d.get("libro", ""))) if d.get("libro", "") != "" else null
	senado = d.get("senado", false)
	t_juncos = d.get("t_juncos", 0.0)
	libro.visible = con_libro == null
	banderas.visible = senado
	banderas.position.y = 0.0


# ------------------------------------------------------------------ el plano
func titulo_plano() -> String:
	return "LA PLAYA Y EL FONDEADERO"


func rotulos_plano() -> Array:
	return [["casilla", 7.0, 7.4, 14, 0.75], ["muelle", 17.0, 12.6, 13, 0.6], ["BERGANTÍN", 35.0, 2.9, 17, 0.9], ["SUMACA", 43.2, 7.4, 15, 0.9], ["juncal", 18.0, 26.6, 14, 0.6], ["juncal", 34.0, 26.4, 14, 0.6]]


func dibujar_plano(p: Plano) -> void:
	var m: Mision = juego.mision
	var t := Time.get_ticks_msec() * 0.001
	var ob := Rect2(p._p(m.llegada.position.x, m.llegada.position.y), Vector2(m.llegada.size) * p._k)
	p.draw_rect(ob, Color(Ui.PROPIO, 0.20 + 0.08 * sin(t * 3.0)))
	p.draw_rect(ob, Ui.PROPIO, false, 2.0)
	var l := p._p(m.libro.x + 0.5, m.libro.y + 0.5)
	p.draw_circle(l, p._k * 0.5, Ui.ACENTO, true, -1.0, true)
	p._nota("1 · el libro de señas", l + Vector2(p._k * 1.5, -p._k * 6.4), l)
	var b := bote()
	if b:
		var c := p._p(b.global_position.x, b.global_position.z)
		var f := Vector2(cos(b.casco.rumbo), -sin(b.casco.rumbo)) * p._k
		p.draw_colored_polygon(PackedVector2Array([c + f * 2.6, c + f.orthogonal() * 0.8, c - f * 2.0, c - f.orthogonal() * 0.8]), Color(Ui.PROPIO, 0.8))
		if not p.vivo:
			p._nota("2 · el bote", c + Vector2(-p._k * 5.0, p._k * 1.6), c)
	p._nota("3 · la sumaca", ob.get_center() + Vector2(-p._k * 4.0, p._k * 6.2), ob.get_center())
	if not senado:
		var s := p._p(m.senal.x + 0.5, m.senal.y + 0.5)
		p.draw_circle(s, p._k * 0.4, Ui.ACENTO, true, -1.0, true)
		p._nota("mástil: seña falsa", s + Vector2(-p._k * 3.2, p._k * 3.4), s)


func a_la_orilla(p: Vector3) -> float:
	var m: Mision = juego.mision
	var w := int(m.ancho / PASO)
	var h := int(m.alto / PASO)
	if _orilla.is_empty() or p.x >= m.ancho:
		return 8.0
	return _orilla[clampi(int(p.z / PASO), 0, h - 1) * w + clampi(int(p.x / PASO), 0, w - 1)]





## A cuánto está la orilla de cada punto (positivo en el agua, negativo en la playa, hasta 8 m): espuma, playo y arena mojada.
func _mapa_de_orilla(m: Mision) -> void:
	const N := 4
	var w := m.ancho * N
	var h := m.alto * N
	var agua := PackedByteArray()
	agua.resize(w * h)
	for y in h:
		for x in w:
			agua[y * w + x] = 1 if m.sup(x / N, y / N) in "~jqX" and x > 12 * N else 0
	var d := _distancias(agua, w, h, 1.0 / N, 1)
	var e := _distancias(agua, w, h, 1.0 / N, 0)
	var img := Image.create(w, h, false, Image.FORMAT_L8)
	_orilla.resize(w * h)
	for y in h:
		for x in w:
			_orilla[y * w + x] = d[y * w + x] - e[y * w + x]
			var v := (_orilla[y * w + x] + 8.0) / 16.0
			img.set_pixel(x, y, Color(v, v, v))
	RenderingServer.global_shader_parameter_set("mapa_orilla", ImageTexture.create_from_image(img))


## Para cada punto de la clase `de`, a cuánto está el más cercano de la otra (dos pasadas).
static func _distancias(clase: PackedByteArray, w: int, h: int, paso: float, de: int) -> PackedFloat32Array:
	var d := PackedFloat32Array()
	d.resize(w * h)
	for k in w * h:
		d[k] = 8.0 if clase[k] == de else 0.0
	for y in h:
		for x in w:
			var v := d[y * w + x]
			if x > 0: v = minf(v, d[y * w + x - 1] + paso)
			if y > 0: v = minf(v, d[(y - 1) * w + x] + paso)
			if x > 0 and y > 0: v = minf(v, d[(y - 1) * w + x - 1] + paso * 1.41)
			if x < w - 1 and y > 0: v = minf(v, d[(y - 1) * w + x + 1] + paso * 1.41)
			d[y * w + x] = v
	for y in range(h - 1, -1, -1):
		for x in range(w - 1, -1, -1):
			var v := d[y * w + x]
			if x < w - 1: v = minf(v, d[y * w + x + 1] + paso)
			if y < h - 1: v = minf(v, d[(y + 1) * w + x] + paso)
			if x < w - 1 and y < h - 1: v = minf(v, d[(y + 1) * w + x + 1] + paso * 1.41)
			if x > 0 and y < h - 1: v = minf(v, d[(y + 1) * w + x - 1] + paso * 1.41)
			d[y * w + x] = v
	return d
