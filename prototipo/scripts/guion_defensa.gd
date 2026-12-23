class_name GuionDefensa
extends Guion
## La Defensa: 5 de julio de 1807. Primero se prepara la calle (zanjas, barricadas, calderos, vecinos en las azoteas,
## una mina) con el tiempo y los materiales que hay; después entran las columnas y se pelea con lo que se armó.

const S := Mision.Capa.SUPERFICIE
const T_PREPARAR := [240.0, 190.0, 150.0]          # según la dificultad
const PASAN := [12, 8, 5]                          # cuántos llegan a la plaza antes de perderla
const MATERIALES := [{"madera": 6, "leña": 3, "vecinos": 5, "pólvora": 1}, {"madera": 4, "leña": 3, "vecinos": 4, "pólvora": 1}, {"madera": 4, "leña": 2, "vecinos": 3, "pólvora": 1}]
const RUTAS := {
	"oeste": [Vector2(0.0, 13.0), Vector2(46.0, 13.0)],
	"norte": [Vector2(23.0, 0.0), Vector2(23.0, 13.0), Vector2(46.0, 13.0)],
}
## [cuándo entra, [[por dónde, cuántos], …]]: la que sigue entra cuando la anterior se quebró o pasó su tiempo
const OLEADAS := [
	{"espera": 5.0, "tope": 85.0, "columnas": [["oeste", 14]]},
	{"espera": 11.0, "tope": 90.0, "columnas": [["norte", 14]]},
	{"espera": 13.0, "tope": 999.0, "columnas": [["oeste", 16], ["norte", 11]]},
]
const PUNTERIA := [0.66, 0.49, 0.36]
const SUSTO := [0.62, 0.46, 0.34]
const T_AMANECER := 230.0
const PUERTA_RUFINA := Vector3(29.5, 0, 16.5)

var fase := "preparar"               # preparar, combate, ganada
var t_prep := 180.0
var t_combate := 0.0
var materiales := {}
var obras: Array[Obra] = []
var columnas: Array[Columna] = []
var oleada := -1
var t_oleada := 0.0                  # desde que entró la última
var t_proxima := 0.0                 # lo que falta para la que viene (cuando no queda nadie)
var pasaron := 0
var presos := 0
var rendidos := 0
var bajas := 0
var huyeron := 0
var vecinos_heridos := 0
var apurado := 0.0                   # segundos de preparación que se dejaron sin usar
var con_polvora := false
var vista: DefensaVista
var _tropa: Array[Fusilero] = []     # ya creados, esperando su turno
var _desfile: Array[Fusilero] = []
var _marcha: Columna
var _espera: Array[Vecino] = []
var _t_crear := 0.0
var _t_fin := 0.0
var _dicho := {}
var _alba := -1.0


func nombre() -> String:
	return "La Defensa"


func bajada() -> String:
	return "Buenos Aires, 5 de julio de 1807"


func manzanas_en_fila() -> bool:
	return true


func hay_campanas() -> bool:
	return false


func hay_sigilo() -> bool:
	return false


func hay_lluvia() -> bool:
	return false


func limites() -> Rect2:
	return Rect2(-6, -4, 60, 36)


func centro_inicio() -> Vector3:
	return Vector3(31, 0, 13)


func giro_inicio() -> float:
	return 82.0


## Se pelea mirando los techos, salvo con alguien adentro de una casa.
func nivel_para(c: Comando) -> int:
	var x := c.celda()
	return S if x.z == S and juego.mision.techada(x.x, x.y) else Mision.Capa.AZOTEA


func planos_titulo() -> Array:
	return [[Vector3(30, 0, 13), 10.0, 97.0, -11.0], [Vector3(27, 0, 13), 9.0, 95.0, -9.0]]


func objetivos() -> Array:
	return [
		["Preparar la calle antes de que amanezca", func(): return fase != "preparar"],
		["Frenar a las columnas inglesas", func(): return fase == "ganada"],
		["Que no lleguen %d a la plaza" % PASAN[juego.dificultad], func(): return fase == "ganada"],
	]


func planos_intro() -> Array:
	return [
		["def_1", Vector3(6, 0, 13), 15.0, 272.0, false, -14.0],
		["def_2", Vector3(23, 0, 11), 24.0, 40.0, false, -38.0],
		["def_3", Vector3(11, 0, -1.2), 14.0, 20.0, false, -24.0],
		["def_4", Vector3(35.5, 0, 13), 9.0, 86.0, false, -18.0],
	]


## La presentación: una columna que ya viene marchando y los vecinos que la esperan arriba.
func entra_plano(clave: String) -> void:
	for f in _desfile:
		f.process_mode = Node.PROCESS_MODE_DISABLED
		f.visible = false
		f.columna = null
	if _desfile and juego.get_tree().process_frame.is_connected(_desfilar):
		juego.get_tree().process_frame.disconnect(_desfilar)
	_desfile.clear()
	for v in _espera:
		v.queue_free()
	_espera.clear()
	if clave == "def_1":
		_marcha = Columna.new(self, "desfile", PackedVector2Array(RUTAS["oeste"]))
		_marcha.s = 8.0
		for i in int(OLEADAS[0].columnas[0][1]):
			if _tropa.size() <= i:
				_tropa.append(_crear_uno())
			var f := _tropa[i]
			f.process_mode = Node.PROCESS_MODE_PAUSABLE
			f.visible = true
			_marcha.sumar(f)
			_desfile.append(f)
		_marcha.colocar()
		juego.get_tree().process_frame.connect(_desfilar)
		juego.sonido.efecto("tambores", null, -9.0, 0.0)
	elif clave == "def_3":
		for i in 5:
			var v := Vecino.new()
			juego.add_child(v)
			v.preparar(juego, "res://assets/personajes/%s.glb" % ("vecina" if i % 2 else "vecino"), 0.95 if i % 2 else 1.0)
			v.meta = Vector3(12.4 + i * 1.25, Mision.ALTURA[Mision.Capa.AZOTEA], 9.35 - 0.25 * (i % 2))
			v.global_position = v.meta - Vector3(0, 0, 0.02)
			_espera.append(v)


func _desfilar() -> void:
	if is_instance_valid(juego) and not _desfile.is_empty():
		_marcha.s += Columna.PASO * juego.get_process_delta_time()


func plano_briefing() -> Array:
	return [Vector3(24, 0, 13), 30.0, giro_inicio()]


func resumen() -> String:
	return "[i]Los ingleses volvieron. Esta madrugada entran en columnas, una por calle, hasta la plaza. Con los mosquetes descargados: creen que nadie los va a parar.[/i]"


func consignas() -> Array:
	return [
		["cavar", "[b]Preparen la calle.[/b] Clic en un lugar marcado y el elegido va a trabajar. De a dos rinde el doble. Bautista cava; Benito enciende calderos; a Rufina los vecinos no le dicen que no."],
		["barricada", "[b]Frenarlos es todo.[/b] En la zanja y contra la barricada quedan amontonados: ahí cada teja vale por dos."],
		["vecinos", "[b]Un clic y tiran juntos.[/b] Durante la batalla, los vecinos, los calderos y la mina obedecen con un clic, sin mandar a nadie."],
		["llamar", "[b]Los rezagados.[/b] Al que se cubre contra la pared, Rufina lo llama desde su puerta (F) y lo encierra. Van a ser unos cuantos."],
	]


func musica() -> String:
	return "alarma" if fase == "combate" else "noche"


func voz_derrota(_m: String) -> String:
	return "def_derrota"


func titulo_derrota(m: String) -> String:
	return "La plaza cayó" if m == "pasaron" else "¡Cayeron en la calle!"


func voces_inicio() -> Array:
	return [["dr_inicio", "rufina"], ["db_inicio", "bautista"], ["dn_inicio", "benito"]]


func rotulo_refugio() -> String:
	return "lo de Rufina"


func lugar_refugio() -> String:
	return "en lo de Rufina"


func en_casa(_c: Comando) -> bool:
	return false


func consejo_plano() -> String:
	return "Una columna frenada y mojada no llega lejos. Elijan una bocacalle y júntenle todo ahí, en vez de repartir."


# ------------------------------------------------------------------ el mundo
func armar_mundo() -> void:
	t_prep = T_PREPARAR[juego.dificultad]
	materiales = (MATERIALES[juego.dificultad] as Dictionary).duplicate()
	for d: Dictionary in juego.mision.obras:
		var o := Obra.new()
		obras.append(o)
		o.preparar(self, d)
	for k: Canon in juego.canones:
		k.tiros = 3
		k.recarga = 14.0
	juego._consejos["explosion"] = true
	_amanecer(0.0)


func cosas() -> Array:
	return obras.filter(func(o): return o.estado != Obra.PERDIDA).map(func(o): return o.cosa)


func cosa_en(pos: Vector2) -> Dictionary:
	if vista == null or juego.fase != "juego" or not juego.modo.is_empty():
		return {}
	return vista.cosa_en(pos)


func obra(id: String) -> Obra:
	for o in obras:
		if o.id == id:
			return o
	return null


func al_empezar() -> void:
	if vista == null:
		vista = DefensaVista.new()
		vista.preparar(self)
	juego.camara.giro_objetivo = giro_inicio()
	juego.camara.tam_objetivo = 24.0
	juego.camara.inclinacion_objetivo = CamaraTactica.INCLINACION
	juego.poner_nivel(nivel_para(juego.seleccionado))
	juego.hud.aviso("Amanece en %s. Elijan dónde frenarlos y preparen la calle." % vista.reloj(t_prep), 6.0)


func habilidades(c: Comando) -> Array:
	return [{"pocero": ["plantar", "Cañón", "G"], "aguatero": ["piedra", "Piedra", "G"], "pulpera": ["llamar", "Llamar", "F"]}[c.perfil]]


func usar_habilidad(que: String, c: Comando) -> Variant:
	match que:
		"agacharse", "piedra":
			return null
		"plantar":
			var k: Canon = juego.canones[0]
			if k.gastado:
				return "No quedan más tiros."
			juego.modo = "canon"
			juego.hud.aviso("Clic en el blanco: Bautista va al cañón y tira metralla. Quedan %d tiros." % k.tiros, 4.0)
			return ""
		"llamar":
			return _llamar(c)
	return ""


func puede_guardar() -> String:
	return "" if fase == "preparar" else "Con los ingleses en la calle no hay tiempo de guardar."


## Enter: que vengan ya.
func tecla(k: int) -> bool:
	if k in [KEY_ENTER, KEY_KP_ENTER] and fase == "preparar":
		que_vengan()
		return true
	return false


# ------------------------------------------------------------------ preparativos
func obra_lista(o: Obra, c: Comando) -> void:
	var dice: Array = {"zanja": ["db_zanja", "pocero"], "caldero": ["dn_caldero", "aguatero"], "vecinos": ["dr_vecinos", "pulpera"], "mina": ["db_mina", "pocero"], "barricada": ["", ""]}[o.clase]
	if c.perfil == dice[1] and not _dicho.has(dice[0]):
		_dicho[dice[0]] = true
		juego.sonido.voz(dice[0], c.id, c.global_position + Vector3(0, 1.6, 0))
	juego.hud.aviso({
		"zanja": "La zanja está lista: ahí adentro van despacio y no se pueden cubrir.",
		"barricada": "Barricada en pie. Aguanta los culatazos un rato; se puede reparar.",
		"caldero": "Una vecina se queda con el caldero. Cuando pasen por abajo, un clic lo vuelca.",
		"vecinos": "Dos vecinos en la azotea, con tejas para tirar.",
		"mina": "La mina está enterrada en la bocacalle. Un clic la enciende.",
	}[o.clase], 3.5)


func que_vengan() -> void:
	if fase != "preparar":
		return
	apurado = maxf(0.0, t_prep)
	fase = "combate"
	t_prep = 0.0
	t_proxima = OLEADAS[0].espera
	juego.sonido.efecto("campanas", null, -2.0, 0.0)
	juego.sonido.efecto("tambores", null, -4.0, 0.0)
	juego.sonido.musica("alarma", 1.5, -3.0)
	juego.hud.aviso("¡Tocan a rebato! La primera columna entra por el oeste.", 5.0)
	if not juego.sonido.hablando():
		juego.sonido.voz("dn_vienen", "benito")


## Se arman de a uno, mientras se prepara la calle: así no hay un tirón cuando entra la columna.
func _crear_tropa(delta: float) -> void:
	_t_crear -= delta
	var total := 0
	for o: Dictionary in OLEADAS:
		for c: Array in o.columnas:
			total += int(c[1])
	if _t_crear > 0.0 or _tropa.size() >= total:
		return
	_t_crear = 0.5
	_tropa.append(_crear_uno())


func _es_oficial(i: int) -> bool:
	var n := 0
	for o: Dictionary in OLEADAS:
		for c: Array in o.columnas:
			if i == n:
				return true
			n += int(c[1])
	return false


func _crear_uno() -> Fusilero:
	var i := _tropa.size()
	var oficial := _es_oficial(i)
	var f := Fusilero.new()
	f.process_mode = Node.PROCESS_MODE_DISABLED
	f.visible = false
	juego.add_child(f)
	f.preparar(juego, "res://assets/personajes/oficial.glb" if oficial else ("res://assets/personajes/soldado_b.glb" if i % 2 else "res://assets/personajes/soldado.glb"), 1.04 if oficial else 1.0)
	f.configurar({"id": "f%d" % i, "capa": S, "tipo": "centinela", "centro": Vector2i(1, 13), "angulo": 0.0, "barrido": 0.0, "oficial": oficial})
	f.global_position = Vector3(-8, 0, 13)
	return f


func _entra_oleada() -> void:
	oleada += 1
	t_oleada = 0.0
	var desde := 0
	for i in oleada:
		for c: Array in OLEADAS[i].columnas:
			desde += int(c[1])
	while _tropa.size() < desde + OLEADAS[oleada].columnas.reduce(func(a, c): return a + int(c[1]), 0):
		_tropa.append(_crear_uno())
	for c: Array in OLEADAS[oleada].columnas:
		var col := Columna.new(self, c[0], PackedVector2Array(RUTAS[c[0]]))
		col.s = -1.0
		for i in int(c[1]):
			var f: Fusilero = _tropa[desde + i]
			f.process_mode = Node.PROCESS_MODE_PAUSABLE
			f.visible = true
			juego.guardias.append(f)
			col.sumar(f)
		desde += int(c[1])
		col.colocar()
		columnas.append(col)
	juego.sonido.efecto("tambores", null, -1.0, 0.0)
	if oleada > 0:
		juego.hud.aviso(["", "¡Otra columna! Baja por la calle del norte.", "¡Las últimas dos! Una por el oeste y otra por el norte."][oleada], 4.5)
		juego.sonido.voz(["", "dn_norte", "dr_dos"][oleada], ["", "benito", "rufina"][oleada])
	else:
		juego.sonido.voz("di_adelante", "ingles")


# ------------------------------------------------------------------ la pelea
## Los que están a mano desde `p`, primero los que mejor blanco dan.
func a_tiro(p: Vector3, radio: float) -> Array:
	var r: Array = []
	for col in columnas:
		if col.rota:
			continue
		for f: Fusilero in col.hombres:
			if f.en_pie():
				var d := Vector2(f.global_position.x - p.x, f.global_position.z - p.z).length()
				if d <= radio:
					r.append([d - (3.0 if f.en_zanja else 0.0) - (1.5 if f.oficial else 0.0), f])
	r.sort_custom(func(a, b): return a[0] < b[0])
	return r.map(func(x): return x[1])


func golpe(f: Fusilero, prob: float, moral: float, de: Obra) -> void:
	if not is_instance_valid(f) or not f.en_pie() or f.columna == null or f.columna.rota:
		return
	var k: float = prob * PUNTERIA[juego.dificultad] 
	moral *= SUSTO[juego.dificultad]
	if f.en_zanja:
		k *= 1.8
	elif f.columna.quieta():
		k *= 1.4
	f.columna.fuego(de, moral)
	if not f.en_pie():
		return
	if randf() < k:
		bajas += 1
		juego.stats.noqueados += 1
		juego.efectos.polvo(f.global_position + Vector3(0, 1.4, 0), true)
		f.noquear()
	else:
		f.tambalear()


## Metralla del cañón, o la mina: a quiénes alcanza.
func estallo(pos: Vector3, radio: float) -> bool:
	con_polvora = true
	var tocadas := {}
	for col in columnas:
		for f: Fusilero in col.hombres:
			var d := Vector2(f.global_position.x - pos.x, f.global_position.z - pos.z).length()
			if f.en_pie() and d <= radio:
				tocadas[col] = true
				if randf() < lerpf(0.95, 0.35, d / radio):
					bajas += 1
					juego.stats.noqueados += 1
					f.noquear()
					f.volar(pos, 1.7)
				else:
					f.tambalear()
	for col: Columna in tocadas:
		col.fuego(null, 16.0)
	for o in obras:
		if o.clase == "barricada" and o.lista() and o.global_position.distance_to(pos) < radio + 0.8:
			o.castigar(0.45)
	return true


func reventar_mina(o: Obra, radio: float) -> void:
	juego.detonar(o.global_position, radio, 0.95)
	for i in 3:
		juego.efectos.polvo(o.global_position + Vector3(randf_range(-2, 2), 0.4, randf_range(-2, 2)))


func piedra_cayo(donde: Vector3) -> void:
	var b := a_tiro(donde, 1.5)
	if not b.is_empty():
		golpe(b[0], 0.7, 3.0, null)


func descarga(col: Columna) -> void:
	if not _dicho.has("descarga"):
		_dicho["descarga"] = true
		juego.hud.aviso("Cuando apuntan a una azotea, los vecinos se agachan unos segundos: aprovechen con los de la otra vereda.", 5.0)
	juego.sonido.efecto("cebar", col.frente(), 2.0)


func empiezan_a_cargar(col: Columna) -> void:
	if not _dicho.has("cargar"):
		_dicho["cargar"] = true
		juego.sonido.voz("di_cargar", "ingles", col.frente() + Vector3(0, 1.7, 0))


func cayo_el_oficial(col: Columna) -> void:
	juego.hud.aviso("¡Cayó el oficial! La columna pierde el ánimo mucho más rápido.", 3.5)
	if not _dicho.has("oficial"):
		_dicho["oficial"] = true
		juego.sonido.voz("di_oficial", "ingles", col.frente() + Vector3(0, 1.7, 0))


func riesgo_vecinos() -> float:
	return [0.08, 0.18, 0.28][juego.dificultad]


func fuerza_culatas() -> float:
	return [0.014, 0.019, 0.024][juego.dificultad]


func vecino_herido(o: Obra) -> void:
	vecinos_heridos += 1
	juego.hud.aviso("Hirieron a alguien en la azotea." if not o.gente.is_empty() else "Esa azotea se quedó sin gente.", 3.0)


func barricada_rota(_o: Obra) -> void:
	juego.hud.aviso("¡Rompieron la barricada!", 3.0)
	if not juego.sonido.hablando():
		juego.sonido.voz("db_barricada", "bautista")


func columna_rota(_col: Columna, quedan: int, lejos: bool) -> void:
	if lejos:
		huyeron += quedan
	else:
		rendidos += quedan
	juego.hud.aviso("¡Se vuelven! La columna se retira." if lejos else ("¡Se rinden! %d prisioneros en la calle." % quedan if quedan > 1 else "¡Se rinden!"), 4.5)
	juego.sonido.voz("di_rendicion" if not lejos else "di_atras", "ingles", _col.frente() + Vector3(0, 1.7, 0))
	for o in obras:
		for v in o.gente:
			v.festeja = true
	juego.get_tree().create_timer(6.0, false).timeout.connect(func():
		if fase == "combate":
			for o in obras:
				for v in o.gente:
					v.festeja = false)


func uno_paso(f: Fusilero) -> void:
	pasaron += 1
	f.columna.moral = minf(100.0, f.columna.moral + 2.0)
	var tope: int = PASAN[juego.dificultad]
	if pasaron == 1 or pasaron == tope - 2:
		juego.hud.aviso("¡Están pasando a la plaza! Van %d de %d." % [pasaron, tope], 3.5)
	if pasaron >= tope:
		juego.perder("pasaron")


# ------------------------------------------------------------------ Rufina
func _llamar(c: Comando) -> String:
	if fase == "preparar":
		return "Todavía no hay a quién llamar. A los vecinos se les pide haciendo clic en su casa."
	if not c.puede("llamar"):
		return "Que no se note: esperá un poco (%d s)." % ceili(c.enfriamiento["llamar"])
	if c.capa() != S or c.global_position.distance_to(PUERTA_RUFINA) > 5.5:
		return "Tiene que llamarlos desde su puerta: ahí adentro los encierra."
	var r: Array = []
	for col in columnas:
		if col.rota:
			continue
		for f: Fusilero in col.hombres:
			var d := f.global_position.distance_to(PUERTA_RUFINA)
			if f.oficial or d > 9.0:
				continue
			if f.rol == Fusilero.Rol.CUBIERTO:
				r.append([d, f])
	if r.is_empty():
		return "No hay nadie suelto cerca de la puerta. Se le acercan los que se cubren contra la pared."
	r.sort_custom(func(a, b): return a[0] < b[0])
	c.cancelar_accion()
	c.enfriamiento["llamar"] = 9.0
	c.accion = "llamar"
	c.mirar_hacia((r[0][1] as Node3D).global_position - c.global_position, 1.0, 100.0)
	juego.sonido.voz("dr_adentro_%d" % (1 + presos % 2), "rufina", c.global_position + Vector3(0, 1.6, 0))
	for i in mini(3, r.size()):
		var k := presos + i
		var f: Fusilero = r[i][1]
		var fin := Vector3(35.1 - (k % 4) * 0.66, 0, 20.1 - (k / 4) * 0.72)
		f.invitar([Vector3(29.5, 0, 15.5), Vector3(29.5, 0, 17.6), Vector3(31.6, 0, 18.0), fin] as Array[Vector3])
	return ""


func uno_adentro(f: Fusilero) -> void:
	presos += 1
	bajas += 1
	juego.stats.atados += 1
	juego.sonido.efecto("soga", f.global_position, -2.0, 0.1)
	f.columna.moral -= 3.0
	f.columna.formar()
	f.columna._revisar()
	juego.hud.aviso("%s en la casa." % ["", "Uno", "Dos", "Tres", "Cuatro", "Cinco", "Seis", "Siete", "Ocho", "Nueve", "Diez", "Once", "¡Doce"][mini(presos, 12)] if presos <= 12 else "Ya no entran más.", 2.5)


# ------------------------------------------------------------------ marcha
func cumplida(delta: float) -> bool:
	_crear_tropa(delta)
	for c in juego.comandos:
		if c.perfil == "pocero":
			c.enfriamiento["plantar"] = juego.canones[0].espera if not juego.canones[0].gastado else 0.0
	if fase == "preparar":
		t_prep -= delta
		if t_prep <= 30.0 and not _dicho.has("treinta"):
			_dicho["treinta"] = true
			juego.hud.aviso("Medio minuto. Se oyen los tambores del lado del Retiro.", 4.0)
			juego.sonido.efecto("tambores", null, -14.0, 0.0)
		if t_prep <= 0.0:
			que_vengan()
		return false
	t_combate += delta
	_amanecer(clampf(t_combate / T_AMANECER, 0.0, 1.0))
	if fase == "ganada":
		_t_fin += delta
		return _t_fin > 5.0
	for col in columnas:
		col.procesar(delta)
	t_oleada += delta
	var peleando := columnas.any(func(c): return not c.rota)
	if oleada + 1 < OLEADAS.size():
		if not peleando:
			t_proxima -= delta
		if t_proxima <= 0.0 or (oleada >= 0 and t_oleada > float(OLEADAS[oleada].tope)):
			_entra_oleada()
			if oleada + 1 < OLEADAS.size():
				t_proxima = OLEADAS[oleada + 1].espera
	elif not peleando:
		fase = "ganada"
		juego.via = "firme" if pasaron == 0 else "justo"
		for o in obras:
			for v in o.gente:
				v.festeja = true
		juego.sonido.voz("dn_viva", "benito")
		juego.sonido.efecto("campanas", null, -4.0, 0.0)
	return false


## De la noche cerrada al sol bajo, a lo largo de la pelea.
func _amanecer(k: float) -> void:
	if absf(k - _alba) < 0.004:
		return
	_alba = k
	var j := juego
	var e: Environment = j._env
	var l: DirectionalLight3D = j._luna
	var a := smoothstep(0.0, 1.0, k)
	e.background_color = Color(0.045, 0.055, 0.080).lerp(Color(0.52, 0.42, 0.42), a)
	e.ambient_light_color = Color(0.50, 0.60, 0.80).lerp(Color(0.56, 0.66, 0.88), a)
	j.luz_ambiente = lerpf(0.42, 0.58, a)
	if not j.vista_sub:
		e.ambient_light_energy = j.luz_ambiente
	if Entorno.moderno():
		e.background_energy_multiplier = lerpf(1.0, 3.2, a)
		e.volumetric_fog_ambient_inject = lerpf(0.35, 0.6, a)
	e.fog_light_color = (Color(0.095, 0.12, 0.165) if Entorno.moderno() else Color(0.16, 0.19, 0.25)).lerp(Color(0.66, 0.58, 0.58), a)
	# la luna baja y se apaga; por la plaza asoma el sol
	if k < 0.35:
		l.light_energy = 0.80 * (1.0 - k / 0.35)
	else:
		var b := (k - 0.35) / 0.65
		l.light_color = Color(1.0, 0.64, 0.44).lerp(Color(1.0, 0.85, 0.70), b)
		l.light_energy = 1.35 * b
		l.rotation_degrees = Vector3(lerpf(-9.0, -24.0, b), 66.0, 0)
	j.penumbra_azotea = lerpf(0.42, 0.08, a)
	j.brillo_faroles = lerpf(1.0, 0.25, a)


func meta() -> Rect2:
	return Rect2(juego.mision.llegada)


# ------------------------------------------------------------------ la guía
func _primera(clase: String, estado: int) -> Obra:
	for o in obras:
		if o.clase == clase and o.estado == estado:
			return o
	return null


func pasos_guia() -> Array:
	var j := juego
	var hay := func(clase: String) -> bool: return obras.any(func(o): return o.clase == clase and o.estado != Obra.LIBRE)
	return [
		{"titulo": "Una zanja en la calle", "quien": "bautista",
			"texto": "Elegí a Bautista (1) y hacé clic en una de las palas marcadas. Mandale a Benito a ayudar: de a dos se cava más rápido.",
			"marca": func(): return obra("z2").global_position,
			"listo": func(): return obras.any(func(o): return o.clase == "zanja" and o.avance > 0.02)},
		{"titulo": "Gente en las azoteas", "quien": "rufina",
			"texto": "Elegí a Rufina (3) y hacé clic en los vecinos de una casa cerca de la zanja. Ella golpea la puerta y ellos suben con tejas.",
			"marca": func(): return obra("v5").global_position,
			"listo": func(): return hay.call("vecinos")},
		{"titulo": "Una barricada", "quien": "benito",
			"texto": "Cuesta dos tablones. Pasando la zanja es donde más sirve: quedan parados justo debajo de los vecinos.",
			"marca": func(): return obra("b2").global_position,
			"listo": func(): return hay.call("barricada") or materiales["madera"] < 2},
		{"titulo": "Agua hirviendo", "quien": "benito",
			"texto": "Los calderos van en el borde de la azotea. Se sube por las escaleras de mano de los patios: el clic en el caldero ya lo lleva.",
			"marca": func(): return obra("c3").global_position,
			"listo": func(): return hay.call("caldero") or materiales["leña"] < 1},
		{"titulo": "Que vengan", "quien": "",
			"texto": "Seguí preparando mientras haya tiempo. Si ya está todo, Enter o el botón de arriba adelanta la batalla.",
			"listo": func(): return fase != "preparar"},
		{"titulo": "¡Ahora!", "quien": "",
			"texto": "Cuando la columna pase por abajo, el ícono se enciende: un clic y los vecinos tiran todos juntos. No los gastes con los de adelante si todavía no están frenados.",
			"listo": func(): return bajas > 0},
		{"titulo": "Aguantar", "quien": "", "dura": 12.0,
			"texto": "La barra sobre la columna es su ánimo: en cero, se rinde. Bajas, agua y metralla la bajan de golpe; con el oficial caído, se cae sola. Espacio pausa y se puede ordenar igual.",
			"listo": func(): return j.terminado},
	]


# ------------------------------------------------------------------ el final
func desafios() -> Array:
	return [
		["Nadie pasa", "Que ninguno llegue a la plaza", pasaron == 0],
		["Doce en la casa", "Rufina encierra a doce (%d)" % presos, presos >= 12],
		["Todos enteros", "Ni un vecino ni un comando herido", vecinos_heridos == 0 and juego.stats.heridas == 0],
		["Con lo que hay en casa", "Ganar sin pólvora: ni mina ni cañón", not con_polvora],
		["Madrugadores", "Llamar a la batalla con un minuto de sobra", apurado >= 60.0],
		["Agua va", "Volcar tres calderos sobre ellos", juego.stats.get("calderos", 0) >= 3],
	]


func estrellas() -> int:
	return 3 if pasaron == 0 and juego.stats.heridas == 0 else (2 if pasaron <= 3 else 1)


func rangos() -> Array:
	return ["", "Vecinos con agallas", "Dueños de la cuadra", "Invencibles del barrio"]


func mencion() -> String:
	if presos >= 12:
		return "Rufina entregó doce prisioneros y pidió quedarse con uno"
	return "Capitulación en la vereda: %d prisioneros" % rendidos if rendidos >= 20 else ""


func balance() -> Array:
	return [["Batalla", juego.hud._reloj(t_combate)], ["Dificultad", juego.DIFICULTADES[juego.dificultad].nombre],
		["Fuera de combate", str(bajas - presos)], ["Rendidos", str(rendidos)], ["En lo de Rufina", str(presos)], ["Se retiraron", str(huyeron)],
		["Llegaron a la plaza", str(pasaron)], ["Vecinos heridos", str(vecinos_heridos)]]


func titulo_victoria() -> String:
	return "Por acá no pasó nadie" if pasaron == 0 else "La calle es nuestra"


func texto_final() -> String:
	return ("[b]Lo que deja esta mañana.[/b] La columna que tenía que entrar a la plaza por esta calle está sentada en el cordón, sin mosquetes." if pasaron == 0 \
		else "[b]Lo que deja esta mañana.[/b] Unos pocos llegaron a la plaza. Los rodearon antes del mediodía.") + "\n\n" \
		+ "[b]Nota histórica.[/b] El 5 de julio de 1807 el general Whitelocke mandó a su ejército a la ciudad en columnas, por calles paralelas y con las armas descargadas. " \
		+ "Los vecinos y las milicias los esperaron con zanjas, cañones y fuego desde las azoteas. Dos días después, Whitelocke capituló; en Londres lo destituyeron. " \
		+ "A Martina Céspedes, pulpera de San Telmo, se le atribuye haber encerrado con sus hijas a doce soldados en su casa: entregó once, porque una de las hijas se casó con el otro. " \
		+ "El agua y el aceite hirviendo son parte de la tradición; esta calle y sus vecinos son del juego."


func texto_derrota(m: String) -> String:
	return ("La columna llegó a la plaza y detrás de ella vinieron las demás." if m == "pasaron" else "Sin quien mande en la calle, los vecinos bajaron de las azoteas.") + "\n\n" \
		+ "[i]Junten todo en un mismo lugar: una zanja, la barricada unos pasos más allá, y vecinos y calderos a los dos lados. Lo que está solo, solo los demora.[/i]"


func final() -> void:
	var j := juego
	var son: Sonido = j.sonido
	j.poner_nivel(Mision.Capa.AZOTEA)
	son.musica("victoria", 1.0, 0.0)
	j.camara.plano(Vector3(33, 0, 13), 15.0, 74.0, 0.0, -20.0)
	j.camara.plano(Vector3(27, 0, 12.5), 19.0, 84.0, 0.10, -15.0)
	var d := son.voz("def_final_1" if pasaron == 0 else "def_final_1b", "narrador")
	await j._esperar_fijo(d + 0.9)
	j.camara.plano(Vector3(33, 0, -1.2), 14.0, 20.0, 0.0, -24.0)
	j.camara.plano(Vector3(34, 0, -1.2), 12.5, 26.0, 0.10, -22.0)
	d = son.voz("def_final_2", "narrador")
	await j._esperar_fijo(d + 0.8)
	j.camara.plano(Vector3(23, 0, 12), 40.0, 66.0, 0.0, -26.0)
	j.camara.plano(Vector3(23, 0, 12), 46.0, 60.0, 0.10, -28.0)
	d = son.voz("def_final_3", "narrador")
	await j._esperar_fijo(d + 2.8)


func consecuencias() -> Dictionary:
	return {"via": juego.via, "pasaron": pasaron, "presos": presos}


func guardado() -> Dictionary:
	return {"t_prep": t_prep, "materiales": materiales, "obras": obras.map(func(o): return o.guardado())}


func restaurar(d: Dictionary) -> void:
	if d.is_empty():
		return
	t_prep = d.t_prep
	for g: Dictionary in d.obras:
		obra(g.id).restaurar(g)
	for k: String in d.materiales:
		materiales[k] = int(d.materiales[k])


# ------------------------------------------------------------------ el plano
func titulo_plano() -> String:
	return "LA CALLE A LA PLAZA"


func rotulos_plano() -> Array:
	return [["pulpería de Rufina", 31.0, 19.4, 13, 0.75], ["a la plaza", 41.8, 8.2, 13, 0.9]]


func dibujar_plano(p: Plano) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for r: String in RUTAS:
		var q: Array = RUTAS[r].map(func(v): return p._p(v.x, v.y))
		for i in range(1, q.size()):
			p.draw_line(q[i - 1], q[i], Color(Ui.PELIGRO, 0.22), p._k * 1.7)
			p.draw_dashed_line(q[i - 1], q[i], Color(Ui.PELIGRO, 0.9), 2.0, 9.0)
		var va := fmod(t * 0.12, 1.0)
		var c: Vector2 = (q[0] as Vector2).lerp(q[1], va)
		var f: Vector2 = ((q[1] as Vector2) - q[0]).normalized() * p._k
		p.draw_colored_polygon(PackedVector2Array([c + f * 1.3, c - f * 0.4 + f.orthogonal() * 0.8, c - f * 0.4 - f.orthogonal() * 0.8]), Ui.PELIGRO)
	var ob := Rect2(p._p(juego.mision.llegada.position.x, juego.mision.llegada.position.y), Vector2(juego.mision.llegada.size) * p._k)
	p.draw_rect(ob, Color(Ui.PROPIO, 0.20 + 0.08 * sin(t * 3.0)))
	p.draw_rect(ob, Ui.PROPIO, false, 2.0)
	for o in obras:
		if o.estado == Obra.PERDIDA:
			continue
		var c := p._p(o.global_position.x, o.global_position.z)
		var tono := Ui.CALMA if o.lista() else Ui.ACENTO
		p.draw_circle(c, 11.0, Color(Ui.FONDO, 0.92), true, -1.0, true)
		p.draw_arc(c, 11.0, 0, TAU, 28, tono, 1.6, true)
		p.draw_texture_rect(BotonIcono.icono_de(Obra.DATOS[o.clase].icono), Rect2(c - Vector2(7, 7), Vector2(14, 14)), false, tono)
