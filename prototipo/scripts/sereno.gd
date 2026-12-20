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


func configurar(recorrido: Array[Vector3i]) -> void:
	puntos = recorrido
	velocidad_base = 1.05
	global_position = Mision.celda_a_mundo(puntos[0])
	farol = OmniLight3D.new()
	farol.light_color = Color(1.0, 0.74, 0.42)
	farol.light_energy = 1.7
	farol.omni_range = RADIO_FAROL + 1.2
	farol.position = Vector3(0.35, 1.3, 0.1)
	add_child(farol)
	dialogo = Label3D.new()
	dialogo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	dialogo.no_depth_test = true
	dialogo.fixed_size = true
	dialogo.pixel_size = 0.0012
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
		animar("Idle_Torch_Loop")
		return
	_caminar(delta)


func _caminar(delta: float) -> void:
	if not moviendose():
		punto = (punto + 1) % puntos.size()
		ir_por(juego.nav.camino("guardia_superficie", celda(), puntos[punto]))
	var movio := mover(delta)
	animar("Walk_Loop" if movio else "Idle_Torch_Loop", ritmo("Walk") if movio else 0.7)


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
