class_name Sereno
extends Unidad
## El sereno: vecino que recorre la calle con su farol y canta la hora y el tiempo.
## No es soldado, pero si ve a alguien sospechoso cerca de su farol grita y los
## guardias acuden. A Benito, que pasa por aguatero, no le presta atención.

const RADIO_FAROL := 3.4
const CADA_HORA := 52.0

var puntos: Array[Vector3i] = []
var punto := 0
var farol: OmniLight3D
var dialogo: Label3D
var _t_hora := 14.0
var _hora := 0
var _t_grito := 0.0
var _t_quieto := 0.0
var _foco := Vector3.ZERO
var _t := 0.0
## Un farol apagado es su trabajo: va, lo enciende y sigue la ronda.
const T_ENCENDER := 2.6
const NOTA_FAROL := 12.0
var farol_a_encender := -1
var _t_encender := 0.0
var _t_nota := 0.0
var _rotos_vistos := {}


func configurar(recorrido: Array[Vector3i]) -> void:
	puntos = recorrido
	velocidad_base = 1.05
	global_position = Mision.celda_a_mundo(puntos[0])
	farol = OmniLight3D.new()
	farol.light_color = Color(1.0, 0.78, 0.52)
	farol.light_energy = 1.7
	farol.omni_range = RADIO_FAROL + 1.2
	farol.position = Vector3(-0.42, 1.05, 0.62)      # el que lleva en la mano, un poco adelantado
	modelo.add_child(farol)
	dialogo = Label3D.new()
	dialogo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	dialogo.no_depth_test = true
	dialogo.fixed_size = true
	dialogo.pixel_size = 0.00062
	dialogo.font_size = 28
	dialogo.outline_size = 10
	dialogo.outline_modulate = Color(0.12, 0.08, 0.06)
	dialogo.position = Vector3(0, 2.7, 0)
	dialogo.visible = false
	add_child(dialogo)


func _process(delta: float) -> void:
	_t += delta
	farol.light_energy = 1.7 + sin(_t * 13.0) * 0.08 + sin(_t * 5.3) * 0.1
	if juego.terminado or not juego.empezado:
		if moviendose() or punto == 0:
			_caminar(delta)
		return
	_t_hora -= delta
	_t_grito -= delta
	_t_quieto -= delta
	if _t_hora <= 0.0:
		_t_hora = CADA_HORA
		_hora = _hora % 3 + 1
		_t_quieto = 4.5
		juego.sonido.voz("s_hora_%d" % _hora, "sereno", global_position + Vector3(0, 1.6, 0))
		_decir(Sonido.TEXTOS["s_hora_%d" % _hora], 4.0)
	if _t_grito <= 0.0:
		for c in juego.comandos:
			if _sospechoso(c):
				_gritar(c)
				break
	if _t_quieto > 0.0:
		if _foco != Vector3.ZERO:
			mirar_hacia(_foco - global_position, delta, 6.0)
		animar("Firme_Loop")
		return
	if _atender_faroles(delta):
		return
	_caminar(delta)


## Devuelve true mientras se ocupa de un farol (y deja su recorrido libre: también sirve de distracción).
func _atender_faroles(delta: float) -> bool:
	if farol_a_encender < 0:
		_t_nota -= delta
		if _t_nota > 0.0:
			return false
		_t_nota = 0.5
		var mejor := NOTA_FAROL
		for i in juego.faroles.size():
			var f: Dictionary = juego.faroles[i]
			if f.encendido:
				continue
			var d := Vector2(global_position.x - f.celda.x - 0.5, global_position.z - f.celda.y - 0.5).length()
			if f.roto:
				if d < 5.0 and not _rotos_vistos.has(i):
					_rotos_vistos[i] = true
					_t_quieto = 2.5
					_foco = Vector3(f.celda.x + 0.5, 0, f.celda.y + 0.5)
					_decir("¡Me rompieron el farol! ¡Mal nacidos!", 3.0)
				continue
			if d < mejor:
				mejor = d
				farol_a_encender = i
		if farol_a_encender < 0:
			return false
		_decir("¿Otra vez apagado? Ya voy, ya voy…", 3.0)
		_t_encender = 0.0
		var c: Vector2i = juego.faroles[farol_a_encender].celda
		var junto: Variant = juego.celda_junto_a(c, celda())
		if junto == null:
			farol_a_encender = -1
			return false
		detener()
		ir_por(juego.nav.camino("guardia_superficie", celda(), junto))
	var f: Dictionary = juego.faroles[farol_a_encender]
	if f.encendido or f.roto:
		farol_a_encender = -1
		return false
	if mover(delta):
		animar("Marcha_Loop", ritmo("Marcha"))
		return true
	mirar_hacia(Vector3(f.celda.x + 0.5, 0, f.celda.y + 0.5) - global_position, delta, 6.0)
	animar("Alumbrar_Loop")
	_t_encender += delta
	if _t_encender >= T_ENCENDER:
		juego.encender_farol(farol_a_encender)
		farol_a_encender = -1
	return true


func _caminar(delta: float) -> void:
	if not moviendose():
		punto = (punto + 1) % puntos.size()
		ir_por(juego.nav.camino("guardia_superficie", celda(), puntos[punto]))
	var movio := mover(delta)
	animar("Marcha_Loop" if movio else "Firme_Loop", ritmo("Marcha") if movio else 1.0)


func _sospechoso(c: Comando) -> bool:
	var cc := c.celda()
	if cc.z == Mision.Capa.SUBSUELO or juego.disfrazado(c):
		return false
	var a := Vector2(global_position.x, global_position.z)
	var b := Vector2(c.global_position.x, c.global_position.z)
	if a.distance_to(b) > RADIO_FAROL:
		return false
	if cc.z == Mision.Capa.AZOTEA:
		return a.distance_to(b) < 2.2   # alcanza a ver a alguien asomado en el pretil
	return Geometria.visible(juego.mision, Mision.Capa.SUPERFICIE, a, b, false)


func _gritar(c: Comando) -> void:
	_t_grito = 18.0
	_t_quieto = 3.5
	_foco = c.global_position
	juego.sonido.voz("s_quien", "sereno", global_position + Vector3(0, 1.6, 0))
	_decir("¿Quién anda ahí? ¡Guardia!", 3.0)
	juego.emitir_ruido(global_position, 11.0, "grito", false)


func _decir(texto: String, dur: float) -> void:
	dialogo.text = texto
	dialogo.visible = true
	get_tree().create_timer(dur).timeout.connect(func(): dialogo.visible = false)


func perfil_nav() -> String:
	return "guardia_superficie"
