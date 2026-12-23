class_name Ficha
extends Button
## Ficha de un comando: retrato, vida, cuánta luz lo delata y qué está haciendo.

const RET := Rect2(8, 8, 84, 84)
var comando: Comando
var juego: Node
var fuente: Font
var numero := 1
var elegido := false
const ANCHO := 238.0
const CHICA := 100.0      # con tres o más, los que no están elegidos se achican al retrato
var alerta := 0.0         # la peor alerta de un soldado que lo está mirando
var luz := 0.0
var _foto: TextureRect
var _sobre: Control
var _sol: Texture2D
var _luna: Texture2D
var _corazon: Texture2D


func preparar(j: Node, c: Comando, n: int, f: Font, _fi: Font) -> void:
	juego = j
	comando = c
	numero = n
	fuente = f
	_sol = BotonIcono.icono_de("luz")
	_luna = BotonIcono.icono_de("sombra")
	_corazon = BotonIcono.icono_de("corazon")
	custom_minimum_size = Vector2(ANCHO, 100)
	focus_mode = Control.FOCUS_NONE
	for e in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(e, Ui.caja(0, 10) if e != "focus" else StyleBoxEmpty.new())
	Ui.vidrio(self)
	_foto = TextureRect.new()
	_foto.texture = Ui.retrato(c.perfil)
	_foto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_foto.stretch_mode = TextureRect.STRETCH_SCALE
	_foto.position = RET.position
	_foto.size = RET.size
	_foto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/retrato.gdshader")
	_foto.material = m
	add_child(_foto)
	# lo dibujado va en un hijo: el vidrio del panel es otro material
	_sobre = Control.new()
	_sobre.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sobre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sobre.draw.connect(_dibujar)
	add_child(_sobre)


func actualizar(sel: bool) -> void:
	elegido = sel
	var quiero := CHICA if juego.comandos.size() > 2 and comando != juego.seleccionado else ANCHO
	if custom_minimum_size.x != quiero:
		custom_minimum_size.x = move_toward(custom_minimum_size.x, quiero, 1400.0 * get_process_delta_time())
	tooltip_text = "%s, %s · %s" % [comando.nombre, comando.oficio, comando.texto_estado()]
	luz = lerpf(luz, juego.luz_en(comando.global_position), 0.2)
	alerta = 0.0
	for g in juego.guardias:
		if g.activo() and g.visto == comando:
			alerta = maxf(alerta, 1.0 if g.estado == Guardia.Estado.ALARMA else g.alerta)
	(_foto.material as ShaderMaterial).set_shader_parameter("vida", 0.0 if comando.heridas <= 0 else (1.0 if elegido else 0.55))
	_foto.modulate = Color(1, 0.72, 0.68) if comando.herido() else Color.WHITE
	_sobre.queue_redraw()


func _dibujar() -> void:
	var c := _sobre
	var t := Time.get_ticks_msec() * 0.001
	var r := RET
	var marco := Ui.ACENTO if elegido else Color(1, 1, 1, 0.16)
	var ancho := 2.0 if elegido else 1.0
	if alerta > 0.02:
		marco = Ui.PELIGRO.lerp(Color(1, 0.8, 0.7), 0.5 + 0.5 * sin(t * 14.0))
		ancho = 3.0
	Ui.redondo(c, r.grow(ancho), 12.0, Color.TRANSPARENT, marco, ancho)
	if size.x < ANCHO - 30.0:
		_dibujar_chica()
		return
	var x := r.end.x + 12.0
	c.draw_string(Letra.negrita(), Vector2(x, 27), comando.nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Ui.TEXTO if elegido else Color(Ui.TEXTO, 0.72))
	var n := str(numero)
	c.draw_string(Letra.negrita(), Vector2(size.x - 20, 26), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(Ui.TENUE, 0.8))
	for i in comando.heridas_max:
		c.draw_texture_rect(_corazon, Rect2(x + i * 17, 34, 15, 15), false, Ui.PELIGRO if i < comando.heridas else Color(1, 1, 1, 0.16))
	# medidor de luz: a oscuras cuesta el doble verlo
	var oscuro := luz < Luces.OSCURO
	c.draw_texture_rect(_luna if oscuro else _sol, Rect2(x, 56, 14, 14), false, Ui.PROPIO if oscuro else Ui.ACENTO)
	var b := Rect2(x + 20, 61, size.x - x - 34, 4)
	Ui.redondo(c, b, 2, Color(1, 1, 1, 0.14))
	if comando.capa() != Mision.Capa.SUBSUELO:
		var col := Ui.PROPIO.lerp(Ui.ACENTO, smoothstep(Luces.OSCURO, Luces.CLARO, luz))
		Ui.redondo(c, Rect2(b.position, Vector2(b.size.x * clampf(luz, 0.05, 1.0), b.size.y)), 2, col)
	var e := comando.texto_estado()
	if alerta > 0.05:
		e = "¡lo están viendo!"
	if e.contains(" · ") and fuente.get_string_size(e, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x > size.x - x - 8:
		e = e.get_slice(" · ", 0)          # no entra: queda lo que está haciendo
	var tam := 15
	while fuente.get_string_size(e, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > size.x - x - 8 and tam > 11:
		tam -= 1
	c.draw_string(fuente, Vector2(x, 88), e, HORIZONTAL_ALIGNMENT_LEFT, size.x - x - 4, tam, Ui.PELIGRO if alerta > 0.05 else Ui.TENUE)
	_progreso(r)


## Solo el retrato, con el número, la vida y si está a la luz.
func _dibujar_chica() -> void:
	var c := _sobre
	Ui.redondo(c, Rect2(RET.position + Vector2(4, 4), Vector2(20, 20)), 5, Color(0, 0, 0, 0.62))
	c.draw_string(Letra.negrita(), RET.position + Vector2(9.5, 19.5), str(numero), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Ui.TEXTO)
	var pie := Rect2(RET.position.x + 4, RET.end.y - 22, RET.size.x - 8, 18)
	Ui.redondo(c, pie, 5, Color(0, 0, 0, 0.62))
	for i in comando.heridas_max:
		c.draw_texture_rect(_corazon, Rect2(pie.position.x + 5 + i * 15, pie.position.y + 2.5, 13, 13), false, Ui.PELIGRO if i < comando.heridas else Color(1, 1, 1, 0.2))
	var oscuro := luz < Luces.OSCURO
	c.draw_texture_rect(_luna if oscuro else _sol, Rect2(pie.end.x - 18, pie.position.y + 2.5, 13, 13), false, Ui.PROPIO if oscuro else Ui.ACENTO)
	_progreso(Rect2(RET.position, RET.size - Vector2(0, 16)))


func _progreso(r: Rect2) -> void:
	var c := _sobre
	var pr := comando.progreso_accion()
	if pr >= 0.0:
		var p := Rect2(r.position.x + 6, r.end.y - 11, r.size.x - 12, 5)
		Ui.redondo(c, p.grow(1), 3, Color(0, 0, 0, 0.6))
		Ui.redondo(c, Rect2(p.position, Vector2(p.size.x * clampf(pr, 0.04, 1.0), p.size.y)), 2, Ui.ACENTO)
