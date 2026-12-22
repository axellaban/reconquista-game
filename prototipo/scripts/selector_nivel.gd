class_name SelectorNivel
extends Control
## Azoteas, calle y sótano: qué nivel se está mirando, quién de los nuestros está en cada uno y cuántos
## soldados hay. Un clic cambia de nivel.

const NIVELES := [Mision.Capa.AZOTEA, Mision.Capa.SUPERFICIE, Mision.Capa.SUBSUELO]
const NOMBRES := {Mision.Capa.AZOTEA: "Azoteas", Mision.Capa.SUPERFICIE: "Calle y casas", Mision.Capa.SUBSUELO: "Sótano y túnel"}
const ICONOS := {Mision.Capa.AZOTEA: "azotea", Mision.Capa.SUPERFICIE: "superficie", Mision.Capa.SUBSUELO: "subsuelo"}
const ALTO := 42.0

var juego: Node
var fuente: Font
var _sobre := -9
var _capa: Control
var _glifos := {}


func preparar(j: Node, f: Font) -> void:
	juego = j
	fuente = f
	for n in NIVELES:
		_glifos[n] = BotonIcono.icono_de(ICONOS[n])
	custom_minimum_size = Vector2(236, ALTO * 3 + 8)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = "Nivel que se ve  [Tab]"
	var p := Ui.panel(0, 10)
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(p)
	_capa = Control.new()
	_capa.set_anchors_preset(Control.PRESET_FULL_RECT)
	_capa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capa.draw.connect(_dibujar)
	add_child(_capa)
	mouse_exited.connect(func(): _sobre = -9)


func _process(_d: float) -> void:
	_capa.queue_redraw()


func _nivel_en(p: Vector2) -> int:
	return NIVELES[clampi(int((p.y - 4.0) / ALTO), 0, 2)]


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_sobre = _nivel_en(e.position)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		juego.poner_nivel(_nivel_en(e.position))
		accept_event()


func _dibujar() -> void:
	for i in 3:
		_banda(NIVELES[i], Rect2(4, 4 + i * ALTO, size.x - 8, ALTO))


func _banda(n: int, r: Rect2) -> void:
	var c := _capa
	var activa: bool = juego.nivel_vista == n
	if activa:
		Ui.redondo(c, r, 7, Color(Ui.ACENTO, 0.17))
		Ui.redondo(c, Rect2(r.position + Vector2(0, 9), Vector2(3, r.size.y - 18)), 1, Ui.ACENTO)
	elif _sobre == n:
		Ui.redondo(c, r, 7, Color(1, 1, 1, 0.09))
	var tono := Ui.TEXTO if activa else Color(Ui.TENUE, 0.95 if _sobre == n else 0.75)
	var y := r.get_center().y
	c.draw_texture_rect(_glifos[n], Rect2(r.position.x + 12, y - 10, 20, 20), false, Ui.ACENTO if activa else tono)
	c.draw_string(Letra.negrita() if activa else fuente, Vector2(r.position.x + 41, y + 5), NOMBRES[n], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, tono)
	# a la derecha, quiénes están: puntos celestes los nuestros, rojo los soldados
	var x := r.end.x - 12.0
	var soldados := 0
	for g in juego.guardias:
		if g.activo() and Mision.mundo_a_celda(g.global_position).z == n:
			soldados += 1
	if soldados > 0:
		var t := str(soldados)
		var an := Letra.negrita().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		c.draw_string(Letra.negrita(), Vector2(x - an, y + 5), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Ui.PELIGRO)
		c.draw_circle(Vector2(x - an - 8, y), 3.5, Ui.PELIGRO, true, -1.0, true)
	x -= 34.0
	for u in juego.comandos:
		if u.capa() == n:
			c.draw_circle(Vector2(x, y), 5.0 if u == juego.seleccionado else 4.0, Ui.PROPIO, true, -1.0, true)
			if u == juego.seleccionado:
				c.draw_arc(Vector2(x, y), 7.5, 0, TAU, 24, Ui.PROPIO, 1.3, true)
			x -= 16.0
