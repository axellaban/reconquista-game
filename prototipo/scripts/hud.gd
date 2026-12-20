class_name Hud
extends CanvasLayer
## Interfaz: título, cinemáticas (franjas y subtítulos), retratos, habilidades,
## objetivos, avisos, campanas, menú de pausa y pantallas de inicio y fin.

signal seleccionar(id: String)
signal habilidad(nombre: String)
signal alternar_vista
signal alternar_pausa
signal empezar
signal reintentar
signal jugar
signal continuar

const PAPEL := Color(0.94, 0.89, 0.78)
const TINTA := Color(0.2, 0.13, 0.08)
const ROJO := Color(0.62, 0.12, 0.09)
const ORO := Color(1.0, 0.84, 0.45)

var juego: Node
var fuente: Font
var fuente_it: Font
var raiz: Control
var juego_ui: Control           # todo lo que se ve mientras se juega
var tarjetas := {}
var caja_habilidades: HBoxContainer
var botones_hab := {}
var caja_inventario: HBoxContainer
var botones_inv := {}
var objetivos: RichTextLabel
var aviso_lbl: Label
var estado_lbl: Label
var campana_lbl: Label
var pausa_lbl: Label
var vista_btn: Button
var capa_fin: Control
var capa_titulo: Control
var franja_sup: ColorRect
var franja_inf: ColorRect
var sub_quien: Label
var sub_texto: Label
var saltar_lbl: Label
var menu: Control
var fundido: ColorRect
var _t_aviso := 0.0
var _t_sub := 0.0
var caja_sel: Panel
var info_guardia: PanelContainer
var info_lbl: RichTextLabel
var plan_lbl: Label
var alertas: Control
var velo_herida: ColorRect
var ayuda: Control
var ayuda_visible := false


func construir(j: Node) -> void:
	juego = j
	layer = 2
	process_mode = Node.PROCESS_MODE_ALWAYS
	fuente = load("res://assets/fuentes/IMFeENrm28P.ttf")
	fuente_it = load("res://assets/fuentes/IMFeENit28P.ttf")
	raiz = Control.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.theme = _tema()
	add_child(raiz)
	juego_ui = Control.new()
	juego_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	juego_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(juego_ui)
	_panel_objetivos(juego_ui)
	_panel_inferior(juego_ui)
	_avisos(raiz)
	_extras(juego_ui)
	_cine(raiz)
	capa_fin = _capa()
	capa_titulo = _capa()
	menu = _capa()
	menu.visible = false
	fundido = ColorRect.new()
	fundido.color = Color(0.03, 0.03, 0.05, 0.0)
	fundido.set_anchors_preset(Control.PRESET_FULL_RECT)
	fundido.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(fundido)
	juego.sonido.subtitulo.connect(subtitular)


func _capa() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(c)
	return c


func _tema() -> Theme:
	var t := Theme.new()
	t.default_font = fuente
	t.default_font_size = 22
	var caja := StyleBoxFlat.new()
	caja.bg_color = PAPEL
	caja.border_color = Color(0.45, 0.32, 0.2)
	caja.set_border_width_all(2)
	caja.set_corner_radius_all(3)
	caja.set_content_margin_all(10)
	caja.shadow_color = Color(0, 0, 0, 0.35)
	caja.shadow_size = 6
	t.set_stylebox("panel", "PanelContainer", caja)
	for estado in ["normal", "hover", "pressed", "focus", "disabled"]:
		var b := caja.duplicate() as StyleBoxFlat
		b.shadow_size = 2
		b.set_content_margin_all(8)
		match estado:
			"hover":
				b.bg_color = Color(1.0, 0.95, 0.84)
			"pressed":
				b.bg_color = Color(0.85, 0.76, 0.6)
			"focus":
				b.draw_center = false
				b.border_color = Color(0, 0, 0, 0)
			"disabled":
				b.bg_color = Color(0.8, 0.76, 0.68)
		t.set_stylebox(estado, "Button", b)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(c, "Button", TINTA)
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.4, 0.35))
	t.set_color("font_color", "Label", TINTA)
	t.set_color("default_color", "RichTextLabel", TINTA)
	t.set_font("normal_font", "RichTextLabel", fuente)
	t.set_font("italics_font", "RichTextLabel", fuente_it)
	t.set_font("bold_font", "RichTextLabel", fuente)
	t.set_font_size("normal_font_size", "RichTextLabel", 21)
	t.set_font_size("italics_font_size", "RichTextLabel", 21)
	t.set_font_size("bold_font_size", "RichTextLabel", 22)
	return t


func _etiqueta_clara(tam: int, color := PAPEL) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.04))
	l.add_theme_constant_override("outline_size", maxi(6, tam / 3))
	return l


func _panel_objetivos(r: Control) -> void:
	var p := PanelContainer.new()
	p.position = Vector2(16, 14)
	p.custom_minimum_size = Vector2(390, 0)
	r.add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	var t := Label.new()
	t.text = "Las minas · Buenos Aires, julio de 1806"
	t.add_theme_font_size_override("font_size", 24)
	t.add_theme_color_override("font_color", ROJO)
	v.add_child(t)
	objetivos = RichTextLabel.new()
	objetivos.bbcode_enabled = true
	objetivos.fit_content = true
	objetivos.scroll_active = false
	objetivos.custom_minimum_size = Vector2(370, 0)
	v.add_child(objetivos)
	estado_lbl = _etiqueta_clara(26)
	_anclar(estado_lbl, Control.PRESET_TOP_RIGHT, Rect2(-420, 18, 400, 40))
	estado_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r.add_child(estado_lbl)
	campana_lbl = _etiqueta_clara(24, ORO)
	_anclar(campana_lbl, Control.PRESET_TOP_RIGHT, Rect2(-520, 56, 500, 70))
	campana_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r.add_child(campana_lbl)


func _panel_inferior(r: Control) -> void:
	var fila := HBoxContainer.new()
	_anclar(fila, Control.PRESET_BOTTOM_LEFT, Rect2(16, -16, 0, 0))
	fila.grow_vertical = Control.GROW_DIRECTION_BEGIN
	fila.add_theme_constant_override("separation", 12)
	r.add_child(fila)
	for c in juego.comandos:
		var b := Button.new()
		b.custom_minimum_size = Vector2(220, 136)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func(): seleccionar.emit(c.id))
		var v := VBoxContainer.new()
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.offset_left = 10
		v.offset_top = 6
		v.offset_right = -10
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		var n := Label.new()
		n.text = "%s  [%d]" % [c.nombre, juego.comandos.find(c) + 1]
		n.add_theme_font_size_override("font_size", 28)
		v.add_child(n)
		var o := Label.new()
		o.text = c.oficio
		o.add_theme_font_override("font", fuente_it)
		o.add_theme_font_size_override("font_size", 19)
		v.add_child(o)
		var fila_v := HBoxContainer.new()
		v.add_child(fila_v)
		var corazones := Label.new()
		corazones.add_theme_font_size_override("font_size", 18)
		corazones.add_theme_color_override("font_color", Color(0.75, 0.15, 0.1))
		fila_v.add_child(corazones)
		var visto := Label.new()
		visto.text = "  ¡LO VEN!"
		visto.add_theme_font_size_override("font_size", 18)
		visto.add_theme_color_override("font_color", Color(0.85, 0.1, 0.05))
		visto.visible = false
		fila_v.add_child(visto)
		var e := Label.new()
		e.add_theme_font_size_override("font_size", 17)
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(e)
		var barra := ProgressBar.new()
		barra.custom_minimum_size = Vector2(0, 8)
		barra.show_percentage = false
		barra.max_value = 1.0
		v.add_child(barra)
		fila.add_child(b)
		tarjetas[c.id] = {"boton": b, "estado": e, "barra": barra, "corazones": corazones, "visto": visto}
	var sep := Control.new()
	sep.custom_minimum_size = Vector2(10, 0)
	fila.add_child(sep)
	var columna := VBoxContainer.new()
	columna.alignment = BoxContainer.ALIGNMENT_END
	columna.add_theme_constant_override("separation", 6)
	fila.add_child(columna)
	# el morral: lo que lleva el elegido y la orden de revisar bolsillos
	caja_inventario = HBoxContainer.new()
	caja_inventario.add_theme_constant_override("separation", 6)
	columna.add_child(caja_inventario)
	caja_habilidades = HBoxContainer.new()
	caja_habilidades.add_theme_constant_override("separation", 8)
	caja_habilidades.alignment = BoxContainer.ALIGNMENT_END
	columna.add_child(caja_habilidades)
	var extra := VBoxContainer.new()
	extra.alignment = BoxContainer.ALIGNMENT_END
	fila.add_child(extra)
	vista_btn = Button.new()
	vista_btn.focus_mode = Control.FOCUS_NONE
	vista_btn.pressed.connect(func(): alternar_vista.emit())
	extra.add_child(vista_btn)
	var pausa_btn := Button.new()
	pausa_btn.text = "Pausa táctica  [Espacio]"
	pausa_btn.focus_mode = Control.FOCUS_NONE
	pausa_btn.pressed.connect(func(): alternar_pausa.emit())
	extra.add_child(pausa_btn)


func _avisos(r: Control) -> void:
	aviso_lbl = _etiqueta_clara(27)
	_anclar(aviso_lbl, Control.PRESET_CENTER_TOP, Rect2(-480, 116, 960, 60))
	aviso_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aviso_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.add_child(aviso_lbl)
	pausa_lbl = _etiqueta_clara(30, ORO)
	_anclar(pausa_lbl, Control.PRESET_CENTER_TOP, Rect2(-450, 70, 900, 40))
	pausa_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pausa_lbl.text = "PAUSA TÁCTICA · podés dar órdenes"
	pausa_lbl.visible = false
	r.add_child(pausa_lbl)


func _cine(r: Control) -> void:
	franja_sup = ColorRect.new()
	franja_sup.color = Color(0.02, 0.02, 0.03)
	_anclar(franja_sup, Control.PRESET_TOP_WIDE, Rect2(0, -110, 0, 110))
	franja_sup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(franja_sup)
	franja_inf = ColorRect.new()
	franja_inf.color = Color(0.02, 0.02, 0.03)
	_anclar(franja_inf, Control.PRESET_BOTTOM_WIDE, Rect2(0, 0, 0, 110))
	franja_inf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(franja_inf)
	sub_quien = _etiqueta_clara(24, Color(0.95, 0.55, 0.42))
	_anclar(sub_quien, Control.PRESET_CENTER_BOTTOM, Rect2(-640, -236, 1280, 32))
	sub_quien.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r.add_child(sub_quien)
	sub_texto = _etiqueta_clara(29)
	_anclar(sub_texto, Control.PRESET_CENTER_BOTTOM, Rect2(-640, -204, 1280, 80))
	sub_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.add_child(sub_texto)
	saltar_lbl = _etiqueta_clara(20, Color(0.8, 0.78, 0.72))
	_anclar(saltar_lbl, Control.PRESET_BOTTOM_RIGHT, Rect2(-330, -60, 310, 30))
	saltar_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	saltar_lbl.text = "Saltar  [Esc]"
	saltar_lbl.visible = false
	r.add_child(saltar_lbl)


## Ancla un control a un borde de la pantalla con desplazamientos en píxeles.
func _anclar(c: Control, preset: int, r: Rect2) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = r.position.x
	c.offset_top = r.position.y
	c.offset_right = r.position.x + r.size.x
	c.offset_bottom = r.position.y + r.size.y


func aviso(texto: String, duracion := 3.5) -> void:
	aviso_lbl.text = texto
	_t_aviso = duracion


func subtitular(quien: String, texto: String, duracion: float) -> void:
	if texto.is_empty():
		return
	sub_quien.text = quien
	sub_texto.text = texto
	_t_sub = duracion


## Franjas negras de cine: entran o salen.
func modo_cine(activo: bool, saltable := false) -> void:
	var tw := create_tween().set_parallel()
	tw.tween_property(franja_sup, "offset_top", 0.0 if activo else -110.0, 0.8)
	tw.tween_property(franja_sup, "offset_bottom", 110.0 if activo else 0.0, 0.8)
	tw.tween_property(franja_inf, "offset_top", -110.0 if activo else 0.0, 0.8)
	tw.tween_property(franja_inf, "offset_bottom", 0.0 if activo else 110.0, 0.8)
	tw.tween_property(juego_ui, "modulate:a", 0.0 if activo else 1.0, 0.6)
	saltar_lbl.visible = activo and saltable
	juego_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE


func fundir(a_negro: bool, dur := 1.2) -> void:
	create_tween().tween_property(fundido, "color:a", 1.0 if a_negro else 0.0, dur)


func _process(delta: float) -> void:
	_t_aviso -= delta
	_t_sub -= delta
	aviso_lbl.modulate.a = clampf(_t_aviso, 0.0, 1.0)
	var a_sub := clampf(_t_sub * 2.0, 0.0, 1.0)
	sub_quien.modulate.a = a_sub
	sub_texto.modulate.a = a_sub
	pausa_lbl.visible = get_tree().paused and juego.empezado and not juego.terminado and not menu.visible
	juego_ui.visible = juego.empezado
	if not juego.empezado:
		return
	for c in juego.comandos:
		var t: Dictionary = tarjetas[c.id]
		var sel: bool = c in juego.grupo
		t.boton.modulate = Color(1, 1, 1) if sel else Color(0.78, 0.74, 0.68)
		t.estado.text = c.texto_estado()
		t.corazones.text = "♥".repeat(maxi(c.heridas, 0)) + "♡".repeat(maxi(c.heridas_max - c.heridas, 0))
		var lo_ven := false
		for g in juego.guardias:
			if g.activo() and g.visto == c and (g.alerta > 0.05 or g.estado == Guardia.Estado.ALARMA):
				lo_ven = true
				break
		t.visto.visible = lo_ven and fmod(Time.get_ticks_msec() * 0.001, 0.6) < 0.42
		var pr: float = c.progreso_accion()
		t.barra.visible = pr >= 0.0
		t.barra.value = pr
	_actualizar_objetivos()
	_actualizar_estado()
	_actualizar_habilidades()
	_actualizar_info()
	_actualizar_plan()
	alertas.queue_redraw()
	velo_herida.color.a = maxf(0.0, velo_herida.color.a - delta * 0.6)
	vista_btn.text = ("Ver la superficie" if juego.vista_sub else "Ver el subsuelo") + "  [Tab]"


func _actualizar_objetivos() -> void:
	var cavado: bool = juego.llego_objetivo
	var plantado: bool = juego.carga_lista
	var lineas := [
		[cavado, "Cavar desde el sótano hasta debajo de la cuadra"],
		[plantado, "Colocar la pólvora en la zona roja"],
		[juego.terminado and juego.victoria, "Volver los dos a la casa alquilada"],
	]
	var txt := ""
	for l in lineas:
		txt += ("[color=#5a7a3a]✔[/color] [s]%s[/s]\n" if l[0] else "· %s\n") % l[1]
	txt += "[i]Te oyeron %d %s · %s[/i]" % [juego.veces_oido, "vez" if juego.veces_oido == 1 else "veces", _reloj(juego.t_juego)]
	objetivos.text = txt


func _reloj(t: float) -> String:
	return "%d:%02d" % [int(t) / 60, int(t) % 60]


func _actualizar_estado() -> void:
	var peor := 0
	for g in juego.guardias:
		if not g.activo():
			continue
		if g.estado == Guardia.Estado.ALARMA:
			peor = 4
		elif g.estado == Guardia.Estado.BUSCAR:
			peor = maxi(peor, 3)
		elif g.estado == Guardia.Estado.SOSPECHA:
			peor = maxi(peor, 2)
		elif g.estado == Guardia.Estado.INVESTIGAR:
			peor = maxi(peor, 1)
	if juego.alarma_activa:
		peor = maxi(peor, 3)
	var textos := ["Silencio", "Un soldado viene a ver…", "¡Te están viendo!", "Te buscan…", "¡ALARMA!"]
	var colores := [Color(0.85, 0.95, 0.75), Color(1, 0.85, 0.4), Color(1, 0.6, 0.25), Color(1, 0.5, 0.25), Color(1, 0.3, 0.2)]
	var txt: String = textos[peor]
	if juego.alarma_activa:
		txt += "  ·  tambores %d s" % ceili(juego.t_alarma)
		estado_lbl.modulate.a = 0.75 + sin(Time.get_ticks_msec() * 0.012) * 0.25
	else:
		estado_lbl.modulate.a = 1.0
	estado_lbl.text = txt
	estado_lbl.add_theme_color_override("font_color", colores[peor])
	var pedido := "" if juego.campana_pedida else "\nCampanas a pedido: una vez  [B]"
	if juego.campanas > 0.0:
		campana_lbl.text = "¡Campanas! El ruido se tapa · %d s" % ceili(juego.campanas)
		campana_lbl.modulate.a = 0.75 + sin(Time.get_ticks_msec() * 0.008) * 0.25
	else:
		campana_lbl.text = "Próximas campanas en %d s" % ceili(juego.t_campana) + pedido
		campana_lbl.modulate.a = 0.8


func refrescar_habilidades(c: Comando) -> void:
	for h in caja_habilidades.get_children():
		h.queue_free()
	botones_hab.clear()
	_boton_hab("agacharse", "Postura", "C")
	for h in c.habilidades():
		_boton_hab(h[0], h[1], h[2])
	for h in caja_inventario.get_children():
		h.queue_free()
	botones_inv.clear()
	var titulo := Label.new()
	titulo.text = "Morral:"
	titulo.add_theme_font_override("font", fuente_it)
	titulo.add_theme_font_size_override("font_size", 19)
	titulo.add_theme_color_override("font_color", PAPEL)
	titulo.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.03))
	titulo.add_theme_constant_override("outline_size", 6)
	caja_inventario.add_child(titulo)
	for d in [["revisar", "Revisar bolsillos", "R"], ["ginebra", "Ginebra", "J"], ["tabaco", "Tabaco", "K"]]:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 34)
		b.add_theme_font_size_override("font_size", 17)
		var nombre: String = d[0]
		b.pressed.connect(func(): habilidad.emit(nombre))
		caja_inventario.add_child(b)
		botones_inv[nombre] = [b, d[1], d[2]]
	var orden := Label.new()
	orden.name = "orden"
	orden.text = "  · orden de guardia"
	orden.add_theme_font_override("font", fuente_it)
	orden.add_theme_font_size_override("font_size", 17)
	orden.add_theme_color_override("font_color", Color(0.95, 0.85, 0.55))
	orden.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.03))
	orden.add_theme_constant_override("outline_size", 6)
	caja_inventario.add_child(orden)
	botones_inv["_orden"] = [orden]


func _boton_hab(nombre: String, texto: String, tecla: String) -> void:
	var b := Button.new()
	b.text = "%s\n[%s]" % [texto, tecla]
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(104, 76)
	b.pressed.connect(func(): habilidad.emit(nombre))
	caja_habilidades.add_child(b)
	botones_hab[nombre] = [b, texto, tecla]


func _actualizar_habilidades() -> void:
	var c: Comando = juego.seleccionado
	if c == null:
		return
	for nombre in botones_hab:
		var d: Array = botones_hab[nombre]
		var espera: float = c.enfriamiento.get(nombre, 0.0)
		var b: Button = d[0]
		b.disabled = espera > 0.0
		b.text = ("%s\n%d s" % [d[1], ceili(espera)]) if espera > 0.0 else ("%s\n[%s]" % [d[1], d[2]])
	for nombre in botones_inv:
		var d: Array = botones_inv[nombre]
		if nombre == "_orden":
			(d[0] as Label).visible = c.tiene("orden") > 0
			continue
		var b: Button = d[0]
		if nombre == "revisar":
			b.text = "%s [%s]" % [d[1], d[2]]
			continue
		var n: int = c.tiene(nombre)
		b.text = "%s ×%d [%s]" % [d[1], n, d[2]]
		b.disabled = n <= 0


# ------------------------------------------------------------------ pantallas
func _limpiar(capa: Control) -> void:
	for h in capa.get_children():
		h.queue_free()


func _panel_centrado(capa: Control, ancho: float, velo := 0.55) -> VBoxContainer:
	_limpiar(capa)
	capa.visible = true
	var v := ColorRect.new()
	v.color = Color(0.05, 0.04, 0.06, velo)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	capa.add_child(v)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	capa.add_child(centro)
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(ancho, 0)
	centro.add_child(p)
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 12)
	p.add_child(caja)
	return caja


func _titulo(caja: Control, texto: String, tam := 44) -> void:
	var t := Label.new()
	t.text = texto
	t.add_theme_font_size_override("font_size", tam)
	t.add_theme_color_override("font_color", ROJO)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caja.add_child(t)


func _texto(caja: Control, bb: String, tam := 22) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.text = bb
	for k in ["normal_font_size", "italics_font_size", "bold_font_size"]:
		r.add_theme_font_size_override(k, tam)
	caja.add_child(r)
	return r


func _boton(caja: Control, texto: String, accion: Callable, tam := 28) -> Button:
	var b := Button.new()
	b.text = texto
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", tam)
	b.pressed.connect(_pulsar.bind(accion))
	caja.add_child(b)
	return b


func _pulsar(accion: Callable) -> void:
	juego.sonido.efecto("papel", null, -4.0)
	accion.call()


func mostrar_titulo() -> void:
	_limpiar(capa_titulo)
	capa_titulo.visible = true
	var degrade := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.02, 0.02, 0.04, 0.0))
	g.set_color(1, Color(0.02, 0.02, 0.04, 0.85))
	var tg := GradientTexture2D.new()
	tg.gradient = g
	tg.fill_from = Vector2(0.5, 0.0)
	tg.fill_to = Vector2(0.5, 1.0)
	degrade.texture = tg
	degrade.set_anchors_preset(Control.PRESET_FULL_RECT)
	degrade.stretch_mode = TextureRect.STRETCH_SCALE
	degrade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_titulo.add_child(degrade)
	var v := VBoxContainer.new()
	_anclar(v, Control.PRESET_CENTER_BOTTOM, Rect2(-500, -470, 1000, 440))
	v.alignment = BoxContainer.ALIGNMENT_END
	v.add_theme_constant_override("separation", 6)
	capa_titulo.add_child(v)
	var t := _etiqueta_clara(150, Color(0.86, 0.2, 0.15))
	t.text = "RECONQUISTA"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_constant_override("outline_size", 22)
	v.add_child(t)
	var s := _etiqueta_clara(34)
	s.text = "Buenos Aires · 1806 · Misión: Las minas"
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.add_theme_font_override("font", fuente_it)
	v.add_child(s)
	var esp := Control.new()
	esp.custom_minimum_size = Vector2(0, 30)
	v.add_child(esp)
	var fila := HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_theme_constant_override("separation", 20)
	v.add_child(fila)
	var bj := _boton(fila, "   Jugar   ", func(): jugar.emit(), 34)
	bj.custom_minimum_size = Vector2(260, 64)
	var bc := _boton(fila, "Créditos", mostrar_creditos, 26)
	bc.custom_minimum_size = Vector2(200, 64)
	var fila_d := HBoxContainer.new()
	fila_d.alignment = BoxContainer.ALIGNMENT_CENTER
	fila_d.add_theme_constant_override("separation", 10)
	v.add_child(fila_d)
	var grupo_d := ButtonGroup.new()
	for i in juego.DIFICULTADES.size():
		var bd := Button.new()
		bd.text = juego.DIFICULTADES[i].nombre
		bd.toggle_mode = true
		bd.button_group = grupo_d
		bd.focus_mode = Control.FOCUS_NONE
		bd.custom_minimum_size = Vector2(150, 44)
		bd.add_theme_font_size_override("font_size", 22)
		bd.button_pressed = i == juego.dificultad
		bd.pressed.connect(_elegir_dificultad.bind(i))
		fila_d.add_child(bd)
	if FileAccess.file_exists(juego.RUTA_GUARDADO):
		var bcar := Button.new()
		bcar.text = "Cargar partida"
		bcar.focus_mode = Control.FOCUS_NONE
		bcar.custom_minimum_size = Vector2(190, 44)
		bcar.add_theme_font_size_override("font_size", 22)
		bcar.pressed.connect(_pulsar.bind(juego.cargar_partida))
		fila_d.add_child(bcar)
	var pie := _etiqueta_clara(18, Color(0.75, 0.72, 0.66))
	pie.text = "Sigilo táctico en la ciudad ocupada · Enter para empezar · F1: controles"
	pie.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(pie)


func _elegir_dificultad(i: int) -> void:
	juego.dificultad = i
	juego.sonido.efecto("papel", null, -6.0)


func ocultar_titulo() -> void:
	var tw := create_tween()
	tw.tween_property(capa_titulo, "modulate:a", 0.0, 0.8)
	tw.tween_callback(_titulo_oculto)


func _titulo_oculto() -> void:
	capa_titulo.visible = false
	capa_titulo.modulate.a = 1.0


func mostrar_creditos() -> void:
	var caja := _panel_centrado(menu, 760, 0.7)
	_titulo(caja, "Créditos", 40)
	_texto(caja, "[b]Reconquista[/b] · prototipo de la misión «Las minas».\n\n"
		+ "Hecho con [b]Godot Engine[/b] (MIT) y [b]Blender[/b]. Personajes sobre la Universal Animation Library "
		+ "de [b]Quaternius[/b] (CC0). Tipografía [b]IM Fell English[/b] de Igino Marini (OFL). "
		+ "Voces, efectos y música generados con [b]ElevenLabs[/b].\n\n"
		+ "[i]Los túneles de Álzaga, Sentenach y Esteve y Llach existieron. Bautista, Benito y el sereno son personajes de ficción.[/i]")
	_boton(caja, "Volver", func(): menu.visible = false)


func mostrar_briefing() -> void:
	var caja := _panel_centrado(capa_fin, 900)
	_titulo(caja, "Las minas")
	_texto(caja, "[b]Objetivo:[/b] Bautista cava desde el sótano de la casa alquilada hasta debajo de la cuadra de la "
		+ "Ranchería y coloca la pólvora. Después, los dos vuelven a la casa sin que suene la alarma.\n\n"
		+ "• [b]Las campanas[/b] tapan el ruido: cuando suenan, cavá tranquilo. Entre campana y campana, cada golpe se oye.\n"
		+ "• Si un soldado se para [b]justo encima del túnel[/b] mientras cavás, descubre la mina. Pará a tiempo (clic derecho).\n"
		+ "• [b]Benito pasa por aguatero[/b] en la calle si camina tranquilo: los soldados no lo miran. Puede "
		+ "[b]ofrecerles agua[/b] para entretenerlos, silbar o tirar una piedra.\n"
		+ "• Ojo con [b]el sereno[/b] y su farol, y con [b]el perro[/b] del patio vecino.\n"
		+ "• Agachados, solo los ven en la parte lisa del cono. Desde la calle nadie mira a las azoteas.\n"
		+ "• [b]Sin muertes:[/b] Bautista noquea (X) y carga cuerpos (V); Benito los ata (X). Escondelos en "
		+ "barriles y carretas: un cuerpo a la vista da la alarma. Ellos también se esconden (Z).\n"
		+ "• [b]La seña:[/b] con Shift preparás una orden para cada uno; con T actúan a la vez.\n"
		+ "• Una alarma no es el fin: tambores, refuerzos y tiros. Solo se pierde si descubren la mina o los atrapan.\n\n"
		+ "[i]Clic: elegir y mover (doble clic corre) · arrastrar: elegir a los dos · Clic derecho: cancelar · "
		+ "Tab: subsuelo · Espacio: pausa táctica · Alt: ver todo · B: campanas · F5/F9: guardar/cargar · F1: controles[/i] · "
		+ "[i]Dificultad: %s[/i]" % juego.DIFICULTADES[juego.dificultad].nombre, 20)
	_boton(caja, "Empezar  [Enter]", func(): empezar.emit())


func mostrar_menu() -> void:
	var caja := _panel_centrado(menu, 560, 0.6)
	_titulo(caja, "Pausa", 40)
	_boton(caja, "Continuar", func(): continuar.emit())
	_boton(caja, "Guardar partida  [F5]", _guardar_desde_menu, 24)
	if FileAccess.file_exists(juego.RUTA_GUARDADO):
		_boton(caja, "Cargar partida  [F9]", juego.cargar_partida, 24)
	_boton(caja, "Controles  [F1]", mostrar_ayuda, 22)
	_boton(caja, "Reiniciar la misión", func(): reintentar.emit())
	for par in [["Musica", "Música"], ["Efectos", "Efectos"], ["Voces", "Voces"], ["Ambiente", "Ambiente"]]:
		var fila := HBoxContainer.new()
		var l := Label.new()
		l.text = par[1]
		l.custom_minimum_size = Vector2(150, 0)
		fila.add_child(l)
		var s := HSlider.new()
		s.min_value = 0.0
		s.max_value = 1.0
		s.step = 0.05
		s.value = juego.sonido.volumen[par[0]]
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.focus_mode = Control.FOCUS_NONE
		var bus: String = par[0]
		s.value_changed.connect(func(v): juego.sonido.fijar_volumen(bus, v))
		fila.add_child(s)
		caja.add_child(fila)
	_boton(caja, "Pantalla completa", _alternar_pantalla, 22)
	_boton(caja, "Créditos", mostrar_creditos, 22)


func _guardar_desde_menu() -> void:
	juego.guardar_partida()
	continuar.emit()


func _alternar_pantalla() -> void:
	var w := DisplayServer.window_get_mode()
	var completa := w == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if completa else DisplayServer.WINDOW_MODE_FULLSCREEN)


func ocultar_menu() -> void:
	menu.visible = false


func mostrar_fin(victoria: bool, texto: String, puntaje: Dictionary = {}, stats: Dictionary = {}) -> void:
	var caja := _panel_centrado(capa_fin, 900)
	var titulo := "La mina está lista"
	if not victoria:
		titulo = "¡Los atraparon!" if texto.contains("rodearon") else "¡Descubrieron la mina!"
	_titulo(caja, titulo)
	if victoria and not puntaje.is_empty():
		var estrellas := Label.new()
		estrellas.text = "★".repeat(puntaje.estrellas) + "☆".repeat(3 - puntaje.estrellas) + "   " + puntaje.rango
		estrellas.add_theme_font_size_override("font_size", 34)
		estrellas.add_theme_color_override("font_color", Color(0.7, 0.5, 0.12))
		estrellas.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caja.add_child(estrellas)
		if not String(puntaje.get("mencion", "")).is_empty():
			var m := Label.new()
			m.text = "Mención: " + puntaje.mencion
			m.add_theme_font_override("font", fuente_it)
			m.add_theme_font_size_override("font_size", 22)
			m.add_theme_color_override("font_color", TINTA)
			m.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			caja.add_child(m)
	_texto(caja, texto, 22)
	if not stats.is_empty():
		var tabla := GridContainer.new()
		tabla.columns = 4
		tabla.add_theme_constant_override("h_separation", 28)
		var filas := [["Tiempo", _reloj(juego.t_juego)], ["Dificultad", juego.DIFICULTADES[juego.dificultad].nombre],
			["Noqueados", str(stats.get("noqueados", 0))], ["Atados", str(stats.get("atados", 0))],
			["Cuerpos escondidos", str(stats.get("cuerpos_escondidos", 0))], ["Cuerpos hallados", str(stats.get("cuerpos_descubiertos", 0))],
			["Alarmas", str(stats.get("alarmas", 0))], ["Heridas", str(stats.get("heridas", 0))],
			["Distracciones", str(stats.get("distracciones", 0))], ["Señuelos", str(stats.get("senuelos", 0))],
			["Bolsillos revisados", str(stats.get("revisados", 0))], ["Guardados", str(stats.get("guardados", 0))]]
		for f in filas:
			var a := Label.new()
			a.text = f[0]
			a.add_theme_font_override("font", fuente_it)
			a.add_theme_font_size_override("font_size", 19)
			a.add_theme_color_override("font_color", TINTA)
			tabla.add_child(a)
			var b := Label.new()
			b.text = f[1]
			b.add_theme_font_size_override("font_size", 19)
			b.add_theme_color_override("font_color", TINTA)
			tabla.add_child(b)
		var centro := CenterContainer.new()
		centro.add_child(tabla)
		caja.add_child(centro)
	var fila := HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_theme_constant_override("separation", 16)
	caja.add_child(fila)
	_boton(fila, "Jugar de nuevo  [R]", func(): reintentar.emit())
	if not victoria and FileAccess.file_exists(juego.RUTA_GUARDADO):
		_boton(fila, "Cargar partida  [F9]", juego.cargar_partida)


# ------------------------------------------------------------------ extras de juego
func _extras(r: Control) -> void:
	caja_sel = Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 0.85, 0.4, 0.12)
	sb.border_color = Color(1.0, 0.85, 0.4, 0.9)
	sb.set_border_width_all(2)
	caja_sel.add_theme_stylebox_override("panel", sb)
	caja_sel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caja_sel.visible = false
	r.add_child(caja_sel)
	info_guardia = PanelContainer.new()
	var sb2 := StyleBoxFlat.new()
	sb2.bg_color = Color(0.94, 0.89, 0.78, 0.94)
	sb2.border_color = Color(0.35, 0.22, 0.12)
	sb2.set_border_width_all(2)
	sb2.set_content_margin_all(8)
	info_guardia.add_theme_stylebox_override("panel", sb2)
	info_guardia.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_guardia.visible = false
	info_lbl = RichTextLabel.new()
	info_lbl.bbcode_enabled = true
	info_lbl.fit_content = true
	info_lbl.scroll_active = false
	info_lbl.custom_minimum_size = Vector2(270, 0)
	info_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_lbl.add_theme_color_override("default_color", TINTA)
	info_lbl.add_theme_font_override("normal_font", fuente)
	info_lbl.add_theme_font_override("italics_font", fuente_it)
	info_lbl.add_theme_font_size_override("normal_font_size", 19)
	info_lbl.add_theme_font_size_override("italics_font_size", 17)
	info_lbl.add_theme_font_size_override("bold_font_size", 21)
	info_guardia.add_child(info_lbl)
	r.add_child(info_guardia)
	plan_lbl = _etiqueta_clara(24, Color(0.6, 0.88, 1.0))
	_anclar(plan_lbl, Control.PRESET_CENTER_TOP, Rect2(-450, 176, 900, 36))
	plan_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r.add_child(plan_lbl)
	alertas = Control.new()
	alertas.set_anchors_preset(Control.PRESET_FULL_RECT)
	alertas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	alertas.draw.connect(_dibujar_alertas)
	r.add_child(alertas)
	velo_herida = ColorRect.new()
	velo_herida.color = Color(0.6, 0.02, 0.0, 0.0)
	velo_herida.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo_herida.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(velo_herida)


func caja_seleccion(rect: Rect2) -> void:
	caja_sel.visible = rect.size.length() > 4.0
	caja_sel.position = rect.position
	caja_sel.size = rect.size


func herido(c: Comando) -> void:
	velo_herida.color.a = 0.45
	aviso("¡%s está herido! (%d de %d)" % [c.nombre, maxi(c.heridas, 0), c.heridas_max], 2.5)


func _actualizar_info() -> void:
	var g: Guardia = juego.guardia_hover
	if g == null or not is_instance_valid(g) or get_tree().paused and menu.visible:
		info_guardia.visible = false
		return
	var accion: String = juego.accion_sobre(g)
	var textos_acc := {"golpear": "Clic: Bautista lo noquea", "atar": "Clic: Benito lo ata",
		"cargar": "Clic: Bautista lo carga", "soltar": "Clic: soltar el cuerpo"}
	var t := "[b]%s[/b]\n%s" % [g.nombre_visible(), g.texto_estado()]
	if g.oficial and g.activo():
		t += "\n[i]No se deja engañar por el aguatero ni se distrae.[/i]"
	if g.escondido_en.x >= 0:
		t += "\n[i]Escondido[/i]"
	if not accion.is_empty():
		t += "\n[color=#7a2a14]%s[/color]" % textos_acc.get(accion, "")
	info_lbl.text = t
	info_guardia.visible = true
	var m := get_viewport().get_mouse_position()
	var tam := get_viewport().get_visible_rect().size
	info_guardia.reset_size()
	info_guardia.position = Vector2(minf(m.x + 22, tam.x - info_guardia.size.x - 8), minf(m.y + 18, tam.y - info_guardia.size.y - 160))


func _actualizar_plan() -> void:
	var n: int = juego.plan.size()
	plan_lbl.visible = n > 0
	if n > 0:
		plan_lbl.text = "Seña lista: %d %s · T para dar la seña" % [n, "orden" if n == 1 else "órdenes"]


## Flechas en el borde para soldados que ven, sospechan o buscan fuera de la pantalla.
func _dibujar_alertas() -> void:
	if not juego.empezado or juego.terminado:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var tam := alertas.size
	var centro := tam * 0.5
	var margen := 46.0
	for g in juego.guardias:
		if not g.activo():
			continue
		var color := Color()
		match g.estado:
			Guardia.Estado.ALARMA:
				color = Color(0.95, 0.2, 0.12)
			Guardia.Estado.SOSPECHA:
				color = Color(1.0, 0.6, 0.2)
			Guardia.Estado.BUSCAR, Guardia.Estado.INVESTIGAR:
				color = Color(1.0, 0.85, 0.35)
			_:
				continue
		var p3: Vector3 = g.global_position + Vector3(0, 1.8, 0)
		var detras := cam.is_position_behind(p3)
		var p := cam.unproject_position(p3)
		if not detras and Rect2(Vector2.ZERO, tam).grow(-20).has_point(p):
			continue
		var dir := (p - centro)
		if detras:
			dir = -dir
		if dir.length() < 1.0:
			dir = Vector2(0, 1)
		dir = dir.normalized()
		var esc := minf((centro.x - margen) / maxf(absf(dir.x), 0.001), (centro.y - margen) / maxf(absf(dir.y), 0.001))
		var punta := centro + dir * esc
		var lado := dir.orthogonal()
		var pts := PackedVector2Array([punta + dir * 18.0, punta - dir * 10.0 + lado * 13.0, punta - dir * 10.0 - lado * 13.0])
		alertas.draw_colored_polygon(pts, color)
		alertas.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), Color(0.1, 0.05, 0.03), 2.0)
		alertas.draw_circle(punta - dir * 24.0, 9.0, color)


func mostrar_ayuda() -> void:
	if ayuda and is_instance_valid(ayuda):
		ayuda.queue_free()
	ayuda = _capa()
	ayuda_visible = true
	var caja := _panel_centrado(ayuda, 980, 0.65)
	_titulo(caja, "Controles", 38)
	_texto(caja, "[b]Ratón[/b]\n"
		+ "Clic: elegir / mover · doble clic: correr · arrastrar: elegir varios · Ctrl+clic: sumar al grupo\n"
		+ "Clic sobre un soldado: golpear, atar o cargar (según quién esté elegido) · Clic derecho: cancelar\n"
		+ "Shift + cualquier orden: prepararla para la seña · pasar el ratón sobre un soldado: ver su ronda y su estado\n\n"
		+ "[b]Teclado[/b]\n"
		+ "1 / 2: Bautista / Benito · C: postura (agachado / cuerpo a tierra) · Tab: subsuelo · Espacio: pausa táctica\n"
		+ "[b]Bautista:[/b] F cavar · G pólvora · X golpear · V cargar/soltar · Z esconderse\n"
		+ "[b]Benito:[/b] F silbar · G piedra · H ofrecer agua · X atar · Z esconderse\n"
		+ "T: dar la seña · B: campanas a pedido (una vez) · Alt: ver escondites y rondas\n"
		+ "[b]Morral:[/b] R revisar los bolsillos de un soldado desmayado o atado · J dejar ginebra · K dejar tabaco\n"
		+ "[i]El soldado que ve el tabaco va a buscarlo y se queda fumando sin mirar nada; con la ginebra queda borracho: ve y oye poco. El oficial no cae, pero lleva la orden de guardia: leerla muestra todas las rondas.[/i]\n"
		+ "F5: guardar · F9: cargar · Esc: menú\n"
		+ "[b]Cámara:[/b] rueda: acercar hacia el mouse · Q / E: girar 90° · Alt + rueda: girar suave · Shift + rueda o RePág/AvPág: inclinar\n"
		+ "Ctrl + botón del medio: giro libre de 360° · botón del medio: arrastrar · Inicio: vista normal · F3: seguir al elegido · 1 1: centrar\n"
		+ "[i]Con el mouse sobre una casa se le bajan los muros y se ve adentro; a través de los techos se ve a los tuyos y la silueta de los soldados.[/i]\n\n"
		+ "[i]Un cuerpo escondido en un barril o una carreta no lo ve nadie. Un soldado noqueado despierta y da la alarma: atalo.[/i]", 20)
	_boton(caja, "Cerrar  [Esc]", ocultar_ayuda)
	raiz.move_child(ayuda, raiz.get_child_count() - 1)


func ocultar_ayuda() -> void:
	ayuda_visible = false
	if ayuda and is_instance_valid(ayuda):
		ayuda.queue_free()
	ayuda = null
