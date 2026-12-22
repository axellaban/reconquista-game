class_name Gestos
extends Node
## Gestos del trackpad en el navegador. El motor los recibe a todos como "rueda" y pierde el pellizco y el
## movimiento lateral: acá se leen de la página (web/preparar_web.py los separa de la rueda de un mouse) y
## entran al juego como los mismos eventos que manda macOS en la versión de escritorio.

const PASO_PAN := 0.03            # lo que macOS manda por cada punto que se corren los dedos

var camara: CamaraTactica
var _recibir: JavaScriptObject    # hay que guardarlo: si no, el navegador pierde la función


static func es_mac() -> bool:
	return OS.has_feature("web_macos") or OS.has_feature("macos")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not OS.has_feature("web"):
		return
	_recibir = JavaScriptBridge.create_callback(_llego)
	var ventana := JavaScriptBridge.get_interface("window")
	if ventana:
		ventana.gestoDelMapa = _recibir


## [tipo, x, y, teclas]: x e y en altos de ventana para "mover"; escala y grados para "pellizco".
func _llego(a: Array) -> void:
	recibir(String(a[0]), float(a[1]), float(a[2]), int(a[3]))


func recibir(tipo: String, x: float, y: float, teclas: int) -> void:
	var vista := get_viewport()
	var e: InputEventGesture
	if tipo == "mover":
		var p := InputEventPanGesture.new()
		p.delta = Vector2(x, y) * vista.get_visible_rect().size.y * PASO_PAN
		CamaraTactica.escala_pan = 1.0 / PASO_PAN
		e = p
	else:
		var m := InputEventMagnifyGesture.new()
		m.factor = x
		e = m
		if y != 0.0:
			camara.torcer(y)
	e.position = vista.get_mouse_position()
	e.ctrl_pressed = teclas & 1
	e.alt_pressed = teclas & 2
	e.shift_pressed = teclas & 4
	vista.push_input(e, true)
