class_name Guia
extends Node
## La guía del principio: un paso por vez, con la marca en el lugar del mundo donde hay que hacerlo. Avanza sola cuando
## el jugador lo hace (o si ya lo hizo por su cuenta); se puede saltar y no vuelve a aparecer.

signal termino

var juego: Node
var pasos: Array = []
var actual := -1
var activa := false
var vista: GuiaVista
var _t := 0.0
var _festejo := 0.0


func preparar(j: Node) -> void:
	juego = j
	process_mode = Node.PROCESS_MODE_PAUSABLE
	vista = GuiaVista.new()
	vista.preparar(self)
	j.hud.juego_ui.add_child(vista)


func empezar(forzar := false) -> void:
	if not forzar and Ajustes.leer("guia", juego.cual, false):
		return
	pasos = juego.guion.pasos_guia()
	if pasos.is_empty():
		return
	activa = true
	actual = 0
	_t = 0.0
	_festejo = 0.0
	vista.mostrar()


func paso() -> Dictionary:
	return pasos[actual] if activa and actual >= 0 and actual < pasos.size() else {}


## Lo hecho queda tildado un momento antes de pasar al que sigue.
func festejando() -> bool:
	return _festejo > 0.0


func saltar() -> void:
	_cerrar()


func _cerrar() -> void:
	activa = false
	Ajustes.guardar("guia", juego.cual, true)
	vista.esconder()
	termino.emit()


func marca() -> Variant:
	var p := paso()
	return (p.marca as Callable).call() if p.has("marca") and not festejando() else null


func _process(delta: float) -> void:
	if not activa:
		return
	if juego.terminado:
		vista.visible = false
		return
	if _festejo > 0.0:
		_festejo -= delta
		if _festejo <= 0.0:
			actual += 1
			_t = 0.0
			if actual >= pasos.size():
				_cerrar()
			else:
				vista.mostrar()
		return
	_t += delta
	var p := paso()
	if p.has("dura"):
		if _t > float(p.dura):
			_cerrar()
	elif _t > 0.7 and (p.listo as Callable).call():
		_festejo = 1.0
		juego.sonido.efecto("papel", null, -9.0, 0.05)
		vista.tildar()
