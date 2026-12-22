class_name Perro
extends Animal
## Perro de patio: duerme hasta que alguien pasa cerca (también por la azotea de al
## lado) y entonces ladra. El ladrido se oye lejos y los soldados vienen a ver.

const RADIO := 3.3
const RADIO_AGACHADO := 1.8
const RUIDO := 9.5

var juego: Node
var etiqueta: Label3D
var _t := 0.0
var _t_ladrido := 0.0
var _ladrando := 0.0
var _despierto := 0.0
var _hacia := 0.0


func preparar(j: Node, celda: Vector2i) -> void:
	juego = j
	position = Mision.celda_a_mundo(Vector3i(celda.x, celda.y, Mision.Capa.SUPERFICIE))
	armar("perro")
	rumbo = deg_to_rad(55.0)
	rotation.y = rumbo
	pose("Dormir")
	etiqueta = Label3D.new()
	etiqueta.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	etiqueta.no_depth_test = true
	etiqueta.fixed_size = true
	etiqueta.pixel_size = 0.00062
	etiqueta.font_size = 30
	etiqueta.outline_size = 10
	etiqueta.outline_modulate = Color(0.12, 0.08, 0.06)
	etiqueta.position = Vector3(0, 1.1, 0)
	add_child(etiqueta)


func _process(delta: float) -> void:
	_t += delta
	_t_ladrido -= delta
	_ladrando -= delta
	if _ladrando > 0.0:
		girar_a(_hacia, delta, 9.0)
		pose("Ladrar", 1.0, 0.12)
		etiqueta.text = "¡Guau! ¡Guau!"
		etiqueta.modulate = Color(1, 0.85, 0.5)
	elif _despierto > 0.0:
		# un rato queda atento, y después se echa de nuevo
		_despierto -= delta
		pose("Quieto" if _despierto > 6.0 else "Sentado")
		etiqueta.text = ""
	else:
		pose("Dormir", 1.0, 0.6)
		etiqueta.text = "z z z" if fmod(_t, 4.0) < 2.4 else ""
		etiqueta.modulate = Color(0.85, 0.9, 1.0, 0.7)
	if not juego.empezado or juego.terminado or _t_ladrido > 0.0:
		return
	for c in juego.comandos:
		var cc: Vector3i = c.celda()
		if cc.z == Mision.Capa.SUBSUELO:
			continue
		var d := Vector2(c.global_position.x - position.x, c.global_position.z - position.z).length()
		var limite := RADIO_AGACHADO if c.agachado else RADIO
		if cc.z == Mision.Capa.AZOTEA:
			limite *= 0.8
		if d < limite:
			_hacia = atan2(c.global_position.x - position.x, c.global_position.z - position.z)
			_ladrar()
			break


func _ladrar() -> void:
	_t_ladrido = 7.0
	_ladrando = 2.2
	_despierto = 16.0
	juego.sonido.efecto("perro", position + Vector3(0, 0.5, 0), 2.0)
	juego.emitir_ruido(position, RUIDO, "perro", false)
	juego.hud.aviso("¡El perro del vecino ladra! Los soldados vienen a ver.", 3.0)
