class_name MiniMapa
extends Control
## Radar de la esquina: la manzana girada igual que la cámara (arriba es arriba), quién está dónde y qué parte
## se está viendo. Un clic o arrastrar lleva la vista ahí. Debajo, los botones de la cámara para jugar solo con el mouse.

const ANCHO := 236.0
const MAPA := 178.0
const BOTONES := 40.0

var juego: Node
var _capa: Control
var _tex: ImageTexture
var _llevando := false
var _k := 3.9


func preparar(j: Node, f: Font) -> void:
	juego = j
	custom_minimum_size = Vector2(ANCHO, MAPA + BOTONES + 6)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	var p := Ui.panel(0, 10)
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(p)
	_capa = Control.new()
	_capa.position = Vector2(4, 4)
	_capa.size = Vector2(ANCHO - 8, MAPA)
	_capa.clip_contents = true
	_capa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capa.draw.connect(_dibujar)
	add_child(_capa)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 1)
	fila.position = Vector2(4, MAPA + 5)
	add_child(fila)
	var cam: CamaraTactica = juego.camara
	for d: Array in [["girar_izq", "Girar a la izquierda", "Q", func(): cam.girar(-1)], ["girar_der", "Girar a la derecha", "E", func(): cam.girar(1)],
			["alejar", "Alejar", "rueda", func(): cam.acercar(1.35)], ["acercar", "Acercar", "rueda", func(): cam.acercar(1.0 / 1.35)],
			["centrar", "Ir al elegido", "Inicio", func(): juego.ir_al_elegido()]]:
		var b := BotonIcono.crear(d[0], "", "", f, Vector2((ANCHO - 12) / 5.0, BOTONES - 4))
		b.aire = 13.0
		b.tooltip_text = "%s  [%s]" % [d[1], d[2]]
		b.pressed.connect(d[3])
		fila.add_child(b)
	_pintar_base()
	mouse_entered.connect(func(): juego.hud.cursor("normal"))


func _pintar_base() -> void:
	var m: Mision = juego.mision
	var img := Image.create(m.ancho, m.alto, false, Image.FORMAT_RGBA8)
	for y in m.alto:
		for x in m.ancho:
			var ch: String = m.sup(x, y)
			var c := Color(0.36, 0.33, 0.29)                      # la calle
			if ch in "#W":
				c = Color(0.80, 0.83, 0.86)
			elif m.techada(x, y):
				c = Color(0.34, 0.20, 0.18) if y < 11 else Color(0.20, 0.26, 0.33)
			elif ch in "PAb":
				c = Color(0.17, 0.21, 0.19)
			elif ch in "~j":
				c = Color(0.13, 0.24, 0.31) if ch == "~" else Color(0.26, 0.36, 0.20)
			elif ch in "Xq":
				c = Color(0.55, 0.50, 0.44) if ch == "X" else Color(0.40, 0.41, 0.42)
			elif not m.barcos.is_empty():
				c = Color(0.50, 0.45, 0.36)                      # la arena
			img.set_pixel(x, y, c)
	_tex = ImageTexture.create_from_image(img)


func _process(_d: float) -> void:
	if is_visible_in_tree():
		_capa.queue_redraw()


## Del mundo al radar: el centro de la manzana queda en el medio y todo gira con la cámara.
func _t() -> Transform2D:
	var m: Mision = juego.mision
	var g := deg_to_rad(juego.camara.giro)
	return Transform2D(0.0, _capa.size * 0.5) * Transform2D(g, Vector2.ZERO).scaled(Vector2(_k, _k)) * Transform2D(0.0, -Vector2(m.ancho, m.alto) * 0.5)


func a_radar(p: Vector3) -> Vector2:
	return _t() * Vector2(p.x, p.z)


func a_mundo(q: Vector2) -> Vector3:
	var v := _t().affine_inverse() * q
	return Vector3(v.x, 0, v.y)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_llevando = e.pressed and e.position.y < MAPA + 4.0
		if _llevando:
			juego.camara.ir_a(a_mundo(e.position - _capa.position))
		accept_event()
	elif e is InputEventMouseMotion and _llevando:
		juego.camara.ir_a(a_mundo(e.position - _capa.position), 16.0)
		accept_event()
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var paso := CamaraTactica.paso_de_rueda(e)
		juego.camara.acercar(pow(1.12, paso if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -paso))
		accept_event()


func _dibujar() -> void:
	var m: Mision = juego.mision
	var t := _t()
	_capa.draw_set_transform_matrix(t)
	_capa.draw_texture_rect(_tex, Rect2(0, 0, m.ancho, m.alto), false, Color(1, 1, 1, 0.92 if not juego.vista_sub else 0.45))
	for y in m.alto:
		for x in m.ancho:
			if m.sub(x, y) in "_o":
				_capa.draw_rect(Rect2(x, y, 1, 1), Color(Ui.PROPIO, 0.85 if juego.vista_sub else 0.30))
	_capa.draw_set_transform_matrix(Transform2D.IDENTITY)
	# adónde hay que llegar
	var me: Rect2 = juego.guion.meta()
	var ob := PackedVector2Array([t * me.position, t * Vector2(me.end.x, me.position.y), t * me.end, t * Vector2(me.position.x, me.end.y)])
	var late := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.004)
	if me.has_area():
		_capa.draw_colored_polygon(ob, Color(Ui.PELIGRO, 0.30 + 0.25 * late))
	for b in juego.botes:
		var f := t.basis_xform(Vector2(cos(b.casco.rumbo), -sin(b.casco.rumbo))).normalized() * 9.0
		var o := a_radar(b.global_position)
		_capa.draw_colored_polygon(PackedVector2Array([o + f, o + f.orthogonal() * 0.36, o - f * 0.8, o - f.orthogonal() * 0.36]), Color(0.93, 0.86, 0.70))
	# lo que se ve en pantalla
	var v := juego.get_viewport().get_visible_rect().size as Vector2
	var marco := PackedVector2Array()
	for q: Vector2 in [Vector2.ZERO, Vector2(v.x, 0), v, Vector2(0, v.y), Vector2.ZERO]:
		marco.append(a_radar(juego.camara.punto_en_piso(q)))
	_capa.draw_polyline(marco, Color(0, 0, 0, 0.55), 4.0, true)
	_capa.draw_polyline(marco, Color(Ui.ACENTO, 0.95), 1.8, true)
	for g in juego.guardias:
		if g.visible:
			var c := a_radar(g.global_position)
			if g.activo():
				var frente := t.basis_xform(Vector2(cos(g.mirada), sin(g.mirada))).normalized()
				var lado := frente.orthogonal() * 3.6
				_capa.draw_colored_polygon(PackedVector2Array([c, c + frente * 10.0 + lado, c + frente * 10.0 - lado]), Color(Ui.PELIGRO, 0.35))
			_capa.draw_circle(c, 3.2, Ui.PELIGRO if g.activo() else Color(0.55, 0.57, 0.6), true, -1.0, true)
	for c in juego.comandos:
		var q := a_radar(c.global_position)
		if c in juego.grupo:
			_capa.draw_circle(q, 7.0, Color(Ui.ACENTO, 0.95), false, 1.8, true)
		_capa.draw_circle(q, 4.2, Color(0.02, 0.03, 0.05), true, -1.0, true)
		_capa.draw_circle(q, 3.4, Ui.PROPIO, true, -1.0, true)
