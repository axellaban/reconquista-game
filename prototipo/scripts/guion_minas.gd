class_name GuionMinas
extends Guion
## Las minas: hay que dejar la pólvora en la cuadra de los ingleses y volver sin que los agarren.
## Se puede por abajo (el túnel), por arriba (la soga y la claraboya) o por la puerta (el carro del aguatero).
## Cada camino tiene su riesgo, su final y algo que se arrastra a la misión siguiente.

const S := Mision.Capa.SUPERFICIE
const PULPERIA := Rect2i(27, 15, 8, 6)        # la casa de Rufina, en la esquina


func nombre() -> String:
	return "Las minas"


func bajada() -> String:
	return "Buenos Aires, julio de 1806"


func objetivos() -> Array:
	return [
		["Entrar a la cuadra: túnel, techo o portón", func(): return juego.llego_objetivo],
		["Dejar la pólvora", func(): return juego.carga_lista],
		["Volver todos a la casa", func(): return juego.terminado and juego.victoria],
	]


func planos_intro() -> Array:
	return [
		["intro_1", Vector3(16, 0, 5), 24.0, 30.0, false, -30.0],
		["intro_2", Vector3(9, 0, 13), 10.0, 82.0, false, -20.0],
		["intro_3", Vector3(12.5, 0, 17.5), 13.0, 125.0, false, -46.0],
		["intro_4", Vector3(12, 0, 15), 13.0, 140.0, true, -46.0],
		["intro_6", Vector3(31, 0, 16.5), 11.0, 70.0, false, -40.0],
		["intro_5", Vector3(16, 0, 12), 27.0, 45.0, false, -34.0],
	]


func resumen() -> String:
	return "[i]Tres vecinos y un barril de pólvora contra el regimiento 71º. Hay que dejarlo en la cuadra donde duermen y volver a la casa.[/i]"


func consignas() -> Array:
	return [
		["cavar", "[b]Por abajo.[/b] Bautista cava desde el sótano hasta la cuadra. Lento y secreto: si un soldado te oye justo encima, se terminó."],
		["subir", "[b]Por arriba.[/b] Desde las azoteas tira una soga al techo del cuartel y baja la pólvora por la claraboya. Un centinela vigila."],
		["carro", "[b]Por la puerta.[/b] La pólvora viaja en el carro del aguatero y Benito la entra por el portón, silbando bajito."],
		["llamar", "[b]Rufina[/b] atiende la pulpería: llama a un soldado, él la sigue, y con su caña se duerme donde nadie lo ve."],
		["campana", "[b]Las campanas[/b] tapan el ruido. [b]La sombra[/b] te esconde: a oscuras te ven la mitad de lejos."],
		["golpear", "[b]Sin muertes.[/b] Bautista noquea y carga; Benito ata. Un cuerpo a la vista da la alarma."],
	]


func armar_mundo() -> void:
	juego._bandera(Vector3(38.7, 5.9, -22.2))     # la del Fuerte, izada el 27 de junio
	juego.poner_rio()


func meta() -> Rect2:
	var m: Mision = juego.mision
	return Rect2(m.zona_inicio) if juego.carga_lista else Rect2(11, 8, 4, 2)


func titulo_derrota(motivo: String) -> String:
	return "¡Descubrieron la mina!" if motivo == "mina" else "¡Los atraparon!"


func titulo_plano() -> String:
	return "MANZANA DE LA RANCHERÍA"


func rotulos_plano() -> Array:
	return [["RANCHERÍA", 18.0, 5.0, 19, 0.9], ["cuartel del 71º", 18.0, 6.3, 14, 0.65], ["Calle de la Ranchería", 26.5, 13.3, 14, 0.6], ["pulpería", 30.4, 17.1, 14, 0.75]]


func dibujar_plano(p: Plano) -> void:
	var m: Mision = juego.mision
	var k := p._k
	var t := Time.get_ticks_msec() * 0.001
	for i in range(11, 42):
		var a := Vector2(clampf(i - 7, 4, 32), 0)
		a.y = i - a.x
		var b := Vector2(clampf(i - 11, 4, 32), 0)
		b.y = i - b.x
		if a.y >= 7 and b.y <= 11:
			p.draw_line(p._p(a.x, a.y), p._p(b.x, b.y), Color(Plano.ROJO, 0.10), 1.0)
	# el objetivo: la cuadra
	var ob := Rect2(p._p(11, 8), Vector2(4, 2) * k)
	p.draw_rect(ob, Color(Plano.ROJO, 0.28 + 0.10 * sin(t * 3.0)))
	p.draw_rect(ob, Plano.ROJO, false, 2.5)
	p._nota("1 · túnel hasta la cuadra", ob.get_center() + Vector2(-k * 6.2, -k * 4.3), ob.get_center())
	# por arriba (la soga y la claraboya) y por la puerta (el carro)
	for s: Array in m.sogas:
		var a := p._p(s[0].x + 0.5, s[0].y + 0.5)
		var b := p._p(s[1].x + 0.5, s[1].y + 0.5)
		p.draw_line(a, b, Ui.ACENTO, 2.5, true)
		for q: Vector2 in [a, b]:
			p.draw_circle(q, 4.0, Ui.ACENTO, true, -1.0, true)
	if m.claraboya.size != Vector2i.ZERO:
		var r := Rect2(p._p(m.claraboya.position.x, m.claraboya.position.y), Vector2(m.claraboya.size) * k)
		p.draw_rect(r, Color(Ui.ACENTO, 0.55))
		p.draw_rect(r, Ui.ACENTO, false, 2.0)
		p._nota("2 · soga y claraboya", r.get_center() + Vector2(k * 6.5, -k * 4.6), r.get_center())
	for g in m.portones():
		var q := p._p(g.x + 1.0, g.y + 0.5)
		p._nota("3 · en el carro, por el portón", q + Vector2(k * 6.4, k * 1.2), q)
		break
	# la casa alquilada y el túnel
	var z := m.zona_inicio
	var casa := Rect2(p._p(z.position.x, z.position.y), Vector2(z.size) * k)
	p.draw_rect(casa, Color(Plano.AZUL, 0.22))
	p.draw_rect(casa, Plano.AZUL, false, 2.5)
	p._nota("casa alquilada", casa.get_center() + Vector2(-k * 3.0, k * 6.3), casa.get_center())
	var y0 := 18.0
	while y0 > 10.2:
		p.draw_line(p._p(12, y0), p._p(12, y0 - 0.45), Plano.AZUL, 3.0)
		y0 -= 0.85
	p.draw_colored_polygon(PackedVector2Array([p._p(12, 9.7), p._p(11.6, 10.6), p._p(12.4, 10.6)]), Plano.AZUL)


func voces_inicio() -> Array:
	return [["b_inicio", "bautista"], ["n_inicio", "benito"], ["r_inicio", "rufina"]]


func en_casa(c: Comando) -> bool:
	var cc := c.celda()
	return juego.mision.en_inicio(cc) or (c.perfil == "pulpera" and cc.z == S and PULPERIA.has_point(Vector2i(cc.x, cc.y)))


# ------------------------------------------------------------------ la guía
func pasos_guia() -> Array:
	var j := juego
	var b: Comando = j.comandos[0]
	var n: Comando = j.comandos[1]
	var mac := Gestos.es_mac()
	var antes := {"foco": j.camara.objetivo, "tam": j.camara.tam, "giro": j.camara.giro, "dist": j.stats.distracciones}
	return [
		{"titulo": "Mirá la calle", "quien": "",
			"texto": ("Dos dedos en el trackpad mueven el mapa; el pellizco acerca." if mac else "Llevá el mouse al borde o arrastrá con el botón derecho. La rueda acerca.")
				+ "\nCon Ctrl apretado, mover el mouse gira la vista.",
			"listo": func(): return (antes.foco as Vector3).distance_to(j.camara.objetivo) > 3.0 or absf(antes.tam - j.camara.tam) > 2.5 or absf(angle_difference(deg_to_rad(antes.giro), deg_to_rad(j.camara.giro))) > 0.35},
		{"titulo": "Benito sale a la calle", "quien": "benito",
			"texto": "Elegí a Benito (tecla 2) y hacé clic en la marca. Es aguatero: si camina tranquilo, los soldados ni lo miran.",
			"marca": func(): return Vector3(14.5, 0, 13.6),
			"listo": func(): return n.capa() == S and n.global_position.z < 15.0},
		{"titulo": "Distraé a un soldado", "quien": "benito",
			"texto": "Acercate al centinela del portón y apretá H para convidarle agua. Mientras toma, no ve nada.",
			"marca": func(): return _centinela(),
			"listo": func(): return j.stats.distracciones > antes.dist},
		{"titulo": "Desaparecé", "quien": "benito",
			"texto": "Barriles y carretas son escondites. Clic en la carreta de heno y Benito se mete adentro.",
			"marca": func(): return Vector3(25.0, 0, 13.5),
			"listo": func(): return n.escondido() or b.escondido()},
		{"titulo": "Bautista baja al sótano", "quien": "bautista",
			"texto": "Elegí a Bautista (tecla 1) y hacé clic en el cartel «Al sótano». Abajo a la derecha elegís qué piso mirar.",
			"marca": func(): return Vector3(10.5, 0, 18.5),
			"listo": func(): return b.capa() == Mision.Capa.SUBSUELO},
		{"titulo": "A cavar", "quien": "bautista",
			"texto": "Apretá F y hacé clic en la tierra, hacia el cuartel. Los anillos muestran hasta dónde se oye la pala.",
			"marca": func(): return Vector3(12.5, Mision.ALTURA[-1], 12.5),
			"listo": func(): return b.accion == "cavar" or j.mision.sub(12, 15) == "_"},
		{"titulo": "Frená a tiempo", "quien": "bautista",
			"texto": "Clic derecho y Bautista deja de cavar. Hacelo cada vez que un soldado se acerque; con las campanas, seguí tranquilo.",
			"listo": func(): return b.accion != "cavar" and b.capa() == Mision.Capa.SUBSUELO},
		{"titulo": "Ahora elegís vos", "quien": "", "dura": 16.0,
			"texto": "El túnel es un camino. También podés cruzar por los techos con la soga, o meter la pólvora en el carro de Benito y entrar por la puerta. M abre el plano.",
			"listo": func(): return false},
	]


func _centinela() -> Vector3:
	for g in juego.guardias:
		if g.id == "g3":
			return g.global_position
	return Vector3(17.5, 0, 11.5)


# ------------------------------------------------------------------ marcha
func cumplida(_delta: float) -> bool:
	_rutas()
	if not juego.carga_lista:
		return false
	for c in juego.comandos:
		if not en_casa(c):
			return false
	return true


## Llegar a la cuadra por arriba o por la puerta también cuenta como llegar.
func _rutas() -> void:
	if juego.llego_objetivo or juego.carga_lista:
		return
	var m: Mision = juego.mision
	for c: Comando in juego.comandos:
		var cc := c.celda()
		if cc.z == Mision.Capa.AZOTEA and c.perfil == "pocero" and m.claraboya.grow(1).has_point(Vector2i(cc.x, cc.y)):
			juego.llego_objetivo = true
			juego.hud.aviso("La claraboya de la cuadra. Bautista puede bajar la pólvora por acá (G).", 5.0)
		elif c.carro and c.carro.polvora and m.en_cuadra(Vector2i(floori(c.carro.position.x), floori(c.carro.position.z))):
			juego.llego_objetivo = true
			juego.hud.aviso("Benito está adentro con la pólvora. Que suelte el carro (N) y salga caminando, sin correr.", 5.0)


func refuerzos() -> Dictionary:
	return {
		"salidas": [Vector2i(17, 9), Vector2i(18, 9)],
		"rondas": [
			[{"celda": Vector2i(3, 12), "espera": 3.0}, {"celda": Vector2i(32, 12), "espera": 3.0}],
			[{"celda": Vector2i(32, 13), "espera": 3.0}, {"celda": Vector2i(3, 13), "espera": 3.0}],
		],
		"aviso": "Salen dos soldados más del portón de la Ranchería.",
	}


func desafios() -> Array:
	var s: Dictionary = juego.stats
	var hechas: Dictionary = Ajustes.leer("campaña", "vias_minas", {})
	var vias := hechas.size() + (1 if juego.carga_lista and not hechas.has(juego.via) else 0)
	return [
		["Sombra", "Sin una sola alarma", s.alarmas == 0],
		["Guante de seda", "Sin noquear a nadie", s.noqueados == 0],
		["Oído de campanario", "Cavar sin que te oigan", juego.veces_oido == 0],
		["Boca de lobo", "Apagar dos faroles", s.faroles >= 2],
		["Antes de maitines", "Terminar en menos de 4 minutos", juego.t_juego < 240.0],
		["Baqueano", "Ganar por los tres caminos (%d de 3)" % mini(vias, 3), vias >= 3],
	]


func rangos() -> Array:
	return ["", "Vecino con agallas", {"mina": "Pocero de ley", "techo": "Gato de azotea", "carro": "Aguatero de confianza"}.get(juego.via, "Pocero de ley"),
			{"mina": "Topo de Álzaga", "techo": "Sombra de los techos", "carro": "El que entró por la puerta"}.get(juego.via, "Topo de Álzaga")]


func titulo_victoria() -> String:
	return {"mina": "La mina está lista", "techo": "Bajó por la claraboya", "carro": "Entró por la puerta"}.get(juego.via, "La mina está lista")


const DESPUES := {
	"mina": "[b]Lo que deja esta noche.[/b] Nadie sabe cómo fue. Los ingleses buscan bajo tierra y el río queda descuidado.",
	"techo": "[b]Lo que deja esta noche.[/b] Encontraron la soga colgando. Desde mañana hay centinelas nuevos en los puestos altos, también en el Fuerte.",
	"carro": "[b]Lo que deja esta noche.[/b] El carro quedó adentro y todos vieron quién lo llevaba. A Benito lo buscan: el disfraz de aguatero ya no sirve como antes.",
}


func texto_final() -> String:
	var j := juego
	var t := ""
	if j.via == "mina":
		t = "[i]Te oyeron %d %s · Cavaste %d metros al son de las campanas.[/i]\n\n" % [j.veces_oido, "vez" if j.veces_oido == 1 else "veces", j.celdas_con_campanas]
	t += DESPUES.get(j.via, "") + "\n\n"
	t += "[b]Nota histórica.[/b] El plan de las minas existió: Felipe Sentenach y Gerardo Esteve y Llach, con fondos de Martín de Álzaga, "
	t += "cavaron túneles desde casas alquiladas hacia el Fuerte y la Ranchería. Nunca llegaron a encenderse: "
	t += "el 12 de agosto de 1806 la ciudad se recuperó peleando en la calle. Esta noche, el juego imagina qué habría pasado."
	return t


func texto_derrota(motivo: String) -> String:
	if motivo == "mina":
		return "Un soldado se paró justo encima del túnel mientras Bautista cavaba y oyó los golpes bajo sus pies. " \
			+ "La conspiración de las minas quedó al descubierto.\n\n[i]Cuando un soldado viene a ver, Bautista tiene que dejar de cavar (clic derecho) hasta que se vaya. Mejor cavar con campanas.[/i]"
	return "Los casacas rojas los rodearon. La casa alquilada queda expuesta, y con ella, el plan de las minas.\n\n" \
		+ "[i]Con la alarma, salí de la línea de tiro: los muros cortan la vista, y un barril o una carreta te esconden. " \
		+ "Agachados, solo los ven de cerca. Cuidado con los cuerpos tirados: atalos y escondelos.[/i]"


## Dónde revienta: debajo de la cuadra, en la claraboya o donde quedó el carro.
func centro_explosion() -> Vector3:
	var azotea: float = Mision.ALTURA[Mision.Capa.AZOTEA]
	match juego.via:
		"techo":
			return Vector3(19.0, azotea, 8.7)
		"carro":
			return Vector3(clampf(juego.pos_carga.x, 8.0, 28.0), azotea, 8.6)
	return Vector3(12.4, azotea, 8.6)


func final() -> void:
	var j := juego
	var son: Sonido = j.sonido
	var c := centro_explosion()
	j.camara.plano(Vector3(12.5, 0, 13), 18.0, 45.0, 0.3)
	var d := son.voz({"mina": "final_1", "techo": "final_1_techo", "carro": "final_1_carro"}.get(j.via, "final_1"), "narrador")
	await j._esperar_fijo(d + 0.6)
	j.hud.fundir(true, 1.2)
	await j._esperar_fijo(1.4)
	j._amanecer()
	j.camara.plano(Vector3(c.x + 0.6, 0, 10), 23.0, 66.0, 0.0)
	j.hud.fundir(false, 1.8)
	j.camara.plano(Vector3(c.x - 1.8, 0, 7.6), 18.0, 55.0, 0.2)
	d = son.voz("final_2", "narrador")
	await j._esperar_fijo(d * 0.55)
	son.efecto("campanas", null, 0.0, 0.0)
	await j._esperar_fijo(d * 0.45 + 1.4)
	j._volar_la_cuadra(c)
	await j._esperar_fijo(0.6)
	son.musica("victoria", 0.5, 0.0)
	await j._esperar_fijo(5.5)


func consecuencias() -> Dictionary:
	var hechas: Dictionary = Ajustes.leer("campaña", "vias_minas", {}).duplicate()
	hechas[juego.via] = true
	Ajustes.guardar("campaña", "vias_minas", hechas)
	return {"via": juego.via, "alarmas": juego.stats.alarmas}
