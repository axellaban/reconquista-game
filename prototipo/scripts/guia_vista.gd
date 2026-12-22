class_name GuiaVista
extends Control
## La tarjeta de la guía y su marca en el mundo (un faro si está a la vista, una flecha en el borde si no).

const ANCHO := 372.0

var guia: Guia
var _caja: PanelContainer
var _num: Label
var _titulo: Label
var _texto: Label
var _barra: Control
var _k := 0.0
var _hecho := 0.0
var _meta := 0.0


func preparar(g: Guia) -> void:
	guia = g
	set_anchors_and_offsets_preset.call_deferred(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caja = Ui.panel(16, 10)
	_caja.mouse_filter = Control.MOUSE_FILTER_STOP
	_caja.position = Vector2(26, 176)
	_caja.custom_minimum_size = Vector2(ANCHO, 0)
	add_child(_caja)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	_caja.add_child(v)
	var fila := HBoxContainer.new()
	v.add_child(fila)
	_num = Label.new()
	_num.add_theme_font_override("font", Letra.rotulo())
	_num.add_theme_font_size_override("font_size", 13)
	_num.add_theme_color_override("font_color", Ui.ACENTO)
	_num.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(_num)
	var s := Button.new()
	s.text = "Saltar guía"
	s.flat = true
	s.focus_mode = Control.FOCUS_NONE
	s.add_theme_font_size_override("font_size", 13)
	s.add_theme_color_override("font_color", Ui.TENUE)
	for e in ["normal", "hover", "pressed", "focus"]:
		s.add_theme_stylebox_override(e, StyleBoxEmpty.new())
	s.pressed.connect(func(): guia.saltar())
	fila.add_child(s)
	_titulo = Label.new()
	_titulo.add_theme_font_override("font", Letra.titulo())
	_titulo.add_theme_font_size_override("font_size", 25)
	v.add_child(_titulo)
	_texto = Label.new()
	_texto.add_theme_font_size_override("font_size", 17)
	_texto.add_theme_color_override("font_color", Color(Ui.TEXTO, 0.88))
	_texto.add_theme_constant_override("line_spacing", 4)
	v.add_child(_texto)
	_barra = Control.new()
	_barra.custom_minimum_size = Vector2(0, 6)
	_barra.draw.connect(_dibujar_barra)
	v.add_child(_barra)
	visible = false


func mostrar() -> void:
	var p := guia.paso()
	_num.text = "GUÍA  %d / %d" % [guia.actual + 1, guia.pasos.size()]
	_titulo.text = p.titulo
	_titulo.add_theme_color_override("font_color", Ui.TEXTO)
	var t := ""
	for renglon: String in String(p.texto).split("\n"):
		t += ("\n" if not t.is_empty() else "") + (guia.juego.hud as Hud)._en_renglones(renglon, 17, ANCHO - 34.0)
	_texto.text = t
	_caja.reset_size()
	_hecho = 0.0
	_meta = 1.0
	if not visible:
		_k = 0.0
	else:
		_k = 0.55
	visible = true
	_barra.queue_redraw()


func tildar() -> void:
	_hecho = 0.001
	_titulo.add_theme_color_override("font_color", Ui.CALMA)
	_barra.queue_redraw()


func esconder() -> void:
	_meta = 0.0


func _dibujar_barra() -> void:
	var n := guia.pasos.size()
	if n == 0:
		return
	var a := (_barra.size.x - 4.0 * (n - 1)) / n
	for i in n:
		var c := Ui.CALMA if i < guia.actual or (i == guia.actual and guia.festejando()) else (Ui.ACENTO if i == guia.actual else Color(1, 1, 1, 0.16))
		_barra.draw_rect(Rect2(i * (a + 4.0), 2, a, 3), c)


func _process(delta: float) -> void:
	if not visible:
		return
	_k = move_toward(_k, _meta, delta / maxf(Engine.time_scale, 0.01) * 4.0)
	_caja.modulate.a = _k
	_caja.position.x = 26.0 - (1.0 - smoothstep(0.0, 1.0, _k)) * 30.0
	if _meta == 0.0 and _k <= 0.0:
		visible = false
	queue_redraw()


func _draw() -> void:
	var m: Variant = guia.marca()
	if m == null or guia.juego.fase != "juego" or _meta == 0.0:
		return
	var p: Vector3 = m
	var cam: CamaraTactica = guia.juego.camara
	var t := Time.get_ticks_msec() * 0.001
	var q := cam.a_pantalla(p)
	var zona := Rect2(Vector2(90, 90), size - Vector2(180, 260))
	if zona.has_point(q):
		# en el piso, un aro que respira; arriba, la flecha que baja
		var r := cam.a_pantalla(p + Vector3(0.7, 0, 0)).distance_to(q)
		for i in 2:
			var k := fmod(t * 0.7 + i * 0.5, 1.0)
			draw_set_transform(q, 0.0, Vector2(1.0, 0.62))
			draw_arc(Vector2.ZERO, r * (0.5 + k * 0.9), 0, TAU, 48, Color(Ui.FONDO, (1.0 - k) * 0.55), 9.0, true)
			draw_arc(Vector2.ZERO, r * (0.5 + k * 0.9), 0, TAU, 48, Color(Ui.ACENTO, minf(1.0, (1.0 - k) * 1.6)), 5.0, true)
		draw_set_transform(Vector2.ZERO)
		var c := cam.a_pantalla(p + Vector3(0, 2.2, 0)) + Vector2(0, -26.0 - 9.0 * absf(sin(t * 3.2)))
		_flecha(c, PI * 0.5, 20.0)
	else:
		var centro := zona.get_center()
		var d := (q - centro).normalized()
		var k := minf(zona.size.x * 0.5 / maxf(absf(d.x), 0.001), zona.size.y * 0.5 / maxf(absf(d.y), 0.001))
		var c := centro + d * (k - 4.0 * absf(sin(t * 3.2)))
		draw_circle(c, 21.0, Color(Ui.FONDO, 0.8), true, -1.0, true)
		draw_arc(c, 21.0, 0, TAU, 32, Color(Ui.ACENTO, 0.7), 1.5, true)
		_flecha(c, d.angle(), 9.0)


func _flecha(c: Vector2, ang: float, k: float) -> void:
	var d := Vector2.from_angle(ang)
	var n := d.orthogonal()
	for borde: float in [5.0, 0.0]:
		var color := Color(Ui.FONDO, 0.85) if borde > 0.0 else Ui.ACENTO
		var punta := c + d * (k + borde * 1.6)
		var cola := c - d * (k * 0.75 + borde)
		draw_colored_polygon(PackedVector2Array([punta, cola + n * (k * 0.8 + borde * 1.3), cola - n * (k * 0.8 + borde * 1.3)]), color)
