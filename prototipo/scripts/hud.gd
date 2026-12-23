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

const PAPEL := Ui.TEXTO
const TINTA := Ui.TEXTO
const ORO := Ui.ACENTO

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
var objetivos: Array = []        # [[casilla, texto]]
var pie_obj: Label
var aviso_caja: PanelContainer
var estado_ic: TextureRect
var campana_ic: TextureRect
var orden_ic: TextureRect
var plano_caja: Control
var _plano_paso := false
var _cursor := ""
var aviso_lbl: Label
var estado_lbl: Label
var campana_lbl: Label
var pausa_lbl: Label
var marcas: MarcasNivel
var niveles: SelectorNivel
var mapita: MiniMapa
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
	fuente = Letra.texto()
	fuente_it = Letra.cursiva()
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
	t.default_font_size = 19
	t.set_stylebox("panel", "PanelContainer", Ui.caja(12, 10))
	for estado in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		t.set_stylebox(estado, "Button", Ui.boton(estado))
	for c in ["font_color", "font_hover_color", "font_focus_color"]:
		t.set_color(c, "Button", Ui.TEXTO)
	for c in ["font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(c, "Button", Ui.ACENTO)
	t.set_color("font_disabled_color", "Button", Color(Ui.TENUE, 0.5))
	t.set_color("font_color", "Label", Ui.TEXTO)
	t.set_color("default_color", "RichTextLabel", Color(Ui.TEXTO, 0.88))
	t.set_font("normal_font", "RichTextLabel", fuente)
	t.set_font("italics_font", "RichTextLabel", fuente_it)
	t.set_font("bold_font", "RichTextLabel", Letra.negrita())
	t.set_font("font", "Button", Letra.negrita())
	for k in ["normal_font_size", "italics_font_size", "bold_font_size"]:
		t.set_font_size(k, "RichTextLabel", 18)
	t.set_constant("line_separation", "RichTextLabel", 4)
	# globo de ayuda
	var g := Ui.caja(8, 6)
	g.bg_color = Color(Ui.FONDO, 0.95)
	t.set_stylebox("panel", "TooltipPanel", g)
	t.set_color("font_color", "TooltipLabel", Ui.TEXTO)
	t.set_font_size("font_size", "TooltipLabel", 16)
	# deslizadores finos
	var riel := StyleBoxFlat.new()
	riel.bg_color = Color(1, 1, 1, 0.14)
	riel.set_corner_radius_all(2)
	riel.content_margin_top = 2
	riel.content_margin_bottom = 2
	t.set_stylebox("slider", "HSlider", riel)
	var lleno := riel.duplicate() as StyleBoxFlat
	lleno.bg_color = Ui.ACENTO
	t.set_stylebox("grabber_area", "HSlider", lleno)
	t.set_stylebox("grabber_area_highlight", "HSlider", lleno)
	return t


func _etiqueta_clara(tam: int, color := PAPEL) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.add_theme_constant_override("shadow_outline_size", clampi(tam / 3, 6, 14))
	return l


func _icono(clave: String, lado: float, tono := Ui.TEXTO) -> TextureRect:
	var t := TextureRect.new()
	t.texture = BotonIcono.icono_de(clave)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(lado, lado)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.modulate = tono
	return t


func _panel_objetivos(r: Control) -> void:
	# sin caja: el texto va sobre un degradé que se pierde en la imagen
	var g := Gradient.new()
	g.set_color(0, Color(Ui.FONDO, 0.80))
	g.set_color(1, Color(Ui.FONDO, 0.0))
	var tg := GradientTexture2D.new()
	tg.gradient = g
	tg.fill = GradientTexture2D.FILL_RADIAL
	tg.fill_from = Vector2(0.0, 0.5)
	tg.fill_to = Vector2(0.5, 0.5)
	tg.width = 256
	tg.height = 128
	var velo := TextureRect.new()
	velo.texture = tg
	velo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	velo.stretch_mode = TextureRect.STRETCH_SCALE
	velo.position = Vector2(0, -130)
	velo.size = Vector2(1000, 420)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(velo)
	var v := VBoxContainer.new()
	v.position = Vector2(26, 30)
	v.add_theme_constant_override("separation", 5)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(v)
	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 12)
	v.add_child(cab)
	var t := Label.new()
	t.text = juego.guion.nombre().to_upper()
	t.add_theme_font_override("font", Letra.rotulo())
	t.add_theme_font_size_override("font_size", 14)
	t.add_theme_color_override("font_color", Ui.ACENTO)
	cab.add_child(t)
	pie_obj = Label.new()
	pie_obj.add_theme_font_size_override("font_size", 14)
	pie_obj.add_theme_color_override("font_color", Ui.TENUE)
	cab.add_child(pie_obj)
	for ob: Array in juego.guion.objetivos():
		var texto: String = ob[0]
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 9)
		v.add_child(fila)
		var c := _icono("casilla", 17)
		fila.add_child(c)
		var l := Label.new()
		l.text = texto
		l.add_theme_font_size_override("font_size", 18)
		fila.add_child(l)
		objetivos.append([c, l, ob[1]])
	# arriba a la derecha: qué saben ellos y cuándo suenan las campanas
	var caja := VBoxContainer.new()
	_anclar(caja, Control.PRESET_TOP_RIGHT, Rect2(-420, 24, 396, 110))
	caja.add_theme_constant_override("separation", 6)
	r.add_child(caja)
	var d := _linea_estado(caja, "ojo", 19)
	estado_lbl = d[1]
	estado_ic = d[0]
	d = _linea_estado(caja, "campana", 15)
	campana_ic = d[0]
	campana_lbl = d[1]
	campana_lbl.add_theme_color_override("font_color", Ui.TENUE)
	campana_lbl.add_theme_font_override("font", fuente)
	campana_ic.modulate = Ui.TENUE
	campana_ic.get_parent().get_parent().visible = juego.guion.hay_campanas()
	estado_ic.get_parent().get_parent().visible = juego.guion.hay_sigilo()


func _linea_estado(caja: Control, icono: String, tam: int) -> Array:
	var p := Ui.panel(7, 8)
	var sb := p.get_theme_stylebox("panel") as StyleBoxFlat
	sb.content_margin_left = 13
	sb.content_margin_right = 14
	p.size_flags_horizontal = Control.SIZE_SHRINK_END
	caja.add_child(p)
	var f := HBoxContainer.new()
	f.add_theme_constant_override("separation", 10)
	p.add_child(f)
	var ic := _icono(icono, tam + 5)
	ic.pivot_offset = Vector2.ONE * (tam + 5) * 0.5
	f.add_child(ic)
	var l := Label.new()
	l.add_theme_font_override("font", Letra.negrita())
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", PAPEL)
	f.add_child(l)
	return [ic, l]


func _panel_inferior(r: Control) -> void:
	var fila := HBoxContainer.new()
	_anclar(fila, Control.PRESET_BOTTOM_LEFT, Rect2(24, -22, 0, 0))
	fila.grow_vertical = Control.GROW_DIRECTION_BEGIN
	fila.add_theme_constant_override("separation", 10)
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(fila)
	for c in juego.comandos:
		var b := Ficha.new()
		b.preparar(juego, c, juego.comandos.find(c) + 1, fuente, fuente_it)
		b.pressed.connect(func(): seleccionar.emit(c.id))
		b.mouse_entered.connect(func(): cursor("normal"))
		fila.add_child(b)
		tarjetas[c.id] = b
	# habilidades y morral del elegido, en una sola tira
	var tira := Ui.panel(6, 10)
	tira.mouse_filter = Control.MOUSE_FILTER_STOP
	tira.size_flags_vertical = Control.SIZE_SHRINK_END
	fila.add_child(tira)
	var dentro := HBoxContainer.new()
	dentro.add_theme_constant_override("separation", 8)
	dentro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tira.add_child(dentro)
	caja_habilidades = HBoxContainer.new()
	caja_habilidades.add_theme_constant_override("separation", 1)
	caja_habilidades.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dentro.add_child(caja_habilidades)
	var raya := ColorRect.new()
	raya.color = Color(1, 1, 1, 0.10)
	raya.custom_minimum_size = Vector2(1, 0)
	dentro.add_child(raya)
	caja_inventario = HBoxContainer.new()
	caja_inventario.add_theme_constant_override("separation", 1)
	caja_inventario.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dentro.add_child(caja_inventario)
	# abajo a la derecha: vista, plano, pausa y ayuda
	var marco_extra := Ui.panel(4, 10)
	marco_extra.mouse_filter = Control.MOUSE_FILTER_STOP
	_anclar(marco_extra, Control.PRESET_BOTTOM_RIGHT, Rect2(-24, -22, 0, 0))
	marco_extra.grow_vertical = Control.GROW_DIRECTION_BEGIN
	marco_extra.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	r.add_child(marco_extra)
	var extra := HBoxContainer.new()
	extra.add_theme_constant_override("separation", 1)
	marco_extra.add_child(extra)
	marcas = MarcasNivel.new()
	r.add_child(marcas)
	r.move_child(marcas, 0)
	marcas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	marcas.preparar(juego, fuente)
	niveles = SelectorNivel.new()
	niveles.preparar(juego, fuente)
	_anclar(niveles, Control.PRESET_BOTTOM_RIGHT, Rect2(-24 - niveles.size.x, -90 - niveles.size.y, niveles.size.x, niveles.size.y))
	niveles.mouse_entered.connect(func(): cursor("normal"))
	r.add_child(niveles)
	mapita = MiniMapa.new()
	mapita.preparar(juego, fuente)
	niveles.visible = juego.guion.hay_pisos()          # sin azoteas ni sótano no hay nada que elegir
	var alto_n := niveles.size.y + 10.0 if niveles.visible else 0.0
	_anclar(mapita, Control.PRESET_BOTTOM_RIGHT, Rect2(-24 - mapita.size.x, -90 - alto_n - mapita.size.y, mapita.size.x, mapita.size.y))
	r.add_child(mapita)
	_boton_extra(extra, "mapa", "Plano", "M", alternar_plano)
	_boton_extra(extra, "pausa", "Pausa", "Esp", func(): alternar_pausa.emit())
	_boton_extra(extra, "ayuda", "Ayuda", "F1", mostrar_ayuda)


func _boton_extra(caja: Control, clave: String, texto: String, tecla: String, accion: Callable) -> BotonIcono:
	var b := BotonIcono.crear(clave, "", "", fuente, Vector2(66, 50))
	b.tooltip_text = "%s  [%s]" % [texto, tecla]
	b.pressed.connect(accion)
	caja.add_child(b)
	return b


func _avisos(r: Control) -> void:
	aviso_caja = Ui.panel(10, 8)
	_anclar(aviso_caja, Control.PRESET_CENTER_TOP, Rect2(0, 96, 0, 0))
	aviso_caja.grow_horizontal = Control.GROW_DIRECTION_BOTH
	aviso_caja.modulate.a = 0.0
	var sb := aviso_caja.get_theme_stylebox("panel") as StyleBoxFlat
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	r.add_child(aviso_caja)
	aviso_lbl = Label.new()
	aviso_lbl.add_theme_font_size_override("font_size", 19)
	aviso_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aviso_caja.add_child(aviso_lbl)
	pausa_lbl = _etiqueta_clara(17, ORO)
	pausa_lbl.add_theme_font_override("font", Letra.rotulo())
	_anclar(pausa_lbl, Control.PRESET_CENTER_TOP, Rect2(-450, 52, 900, 30))
	pausa_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pausa_lbl.text = "PAUSA TÁCTICA  ·  PODÉS DAR ÓRDENES"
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
	sub_quien = _etiqueta_clara(15, Ui.ACENTO)
	sub_quien.add_theme_font_override("font", Letra.rotulo())
	sub_quien.uppercase = true
	_anclar(sub_quien, Control.PRESET_CENTER_BOTTOM, Rect2(-640, -236, 1280, 32))
	sub_quien.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r.add_child(sub_quien)
	sub_texto = _etiqueta_clara(26)
	_anclar(sub_texto, Control.PRESET_CENTER_BOTTOM, Rect2(-640, -204, 1280, 80))
	sub_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.add_child(sub_texto)
	saltar_lbl = _etiqueta_clara(15, Ui.TENUE)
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
	aviso_lbl.text = _en_renglones(texto, 19, 660.0)
	aviso_caja.reset_size()
	aviso_caja.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE)
	aviso_caja.position.y = 96
	_t_aviso = duracion


## Parte el texto en renglones parejos. (El corte automático de un Label mide el alto con el ancho viejo y el
## panel quedaba gigante.)
func _en_renglones(texto: String, tam: int, ancho: float) -> String:
	var largo := fuente.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	if largo <= ancho:
		return texto
	var meta := largo / ceilf(largo / ancho)
	var r := ""
	var renglon := ""
	for palabra in texto.split(" "):
		var junto := palabra if renglon.is_empty() else renglon + " " + palabra
		if not renglon.is_empty() and fuente.get_string_size(junto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > meta + 26.0:
			r += renglon + "\n"
			renglon = palabra
		else:
			renglon = junto
	return r + renglon


func subtitular(quien: String, texto: String, duracion: float) -> void:
	if texto.is_empty():
		return
	sub_quien.text = quien
	sub_texto.add_theme_font_override("font", Letra.libro() if quien.is_empty() else Letra.texto())
	sub_texto.text = texto
	_t_sub = duracion


## Franjas negras de cine: entran o salen.
func modo_cine(activo: bool, saltable := false) -> void:
	RenderingServer.global_shader_parameter_set("cine", 1.0 if activo else 0.0)
	if activo:
		_t_aviso = 0.0          # en el cine no van consejos de juego
	var tw := create_tween().set_parallel()
	tw.tween_property(franja_sup, "offset_top", 0.0 if activo else -110.0, 0.8)
	tw.tween_property(franja_sup, "offset_bottom", 110.0 if activo else 0.0, 0.8)
	tw.tween_property(franja_inf, "offset_top", -110.0 if activo else 0.0, 0.8)
	tw.tween_property(franja_inf, "offset_bottom", 0.0 if activo else 110.0, 0.8)
	tw.tween_property(juego_ui, "modulate:a", 0.0 if activo else 1.0, 0.6)
	# en el cine la narración va sobre la franja negra, no encima de la imagen
	for par in [[sub_quien, -138.0, -236.0, 32.0], [sub_texto, -104.0, -204.0, 84.0]]:
		var y: float = par[1] if activo else par[2]
		tw.tween_property(par[0], "offset_top", y, 0.5)
		tw.tween_property(par[0], "offset_bottom", y + float(par[3]), 0.5)
	saltar_lbl.visible = activo and saltable
	juego_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE


func fundir(a_negro: bool, dur := 1.2) -> void:
	create_tween().tween_property(fundido, "color:a", 1.0 if a_negro else 0.0, dur)


func _process(delta: float) -> void:
	_t_aviso -= delta
	_t_sub -= delta
	aviso_caja.modulate.a = clampf(_t_aviso * 2.0, 0.0, 1.0)
	var a_sub := clampf(_t_sub * 2.0, 0.0, 1.0)
	sub_quien.modulate.a = a_sub
	sub_texto.modulate.a = a_sub
	pausa_lbl.visible = plano_caja == null and get_tree().paused and juego.empezado and not juego.terminado and not menu.visible
	juego_ui.visible = juego.empezado
	if not juego.empezado:
		return
	for c in juego.comandos:
		(tarjetas[c.id] as Ficha).actualizar(c in juego.grupo)
	_actualizar_objetivos()
	_actualizar_estado()
	_actualizar_habilidades()
	_actualizar_info()
	_actualizar_plan()
	alertas.queue_redraw()
	velo_herida.color.a = maxf(0.0, velo_herida.color.a - delta * 0.6)


func _actualizar_objetivos() -> void:
	for d: Array in objetivos:
		if not d.has("ok") and (d[2] as Callable).call():
			d.append("ok")
			(d[0] as TextureRect).texture = BotonIcono.icono_de("casilla_ok")
			(d[0] as TextureRect).modulate = Ui.CALMA
			(d[1] as Label).add_theme_color_override("font_color", Color(Ui.TENUE, 0.8))
	pie_obj.text = _reloj(juego.t_juego) + ("" if juego.veces_oido == 0 else "  ·  te oyeron %d %s" % [juego.veces_oido, "vez" if juego.veces_oido == 1 else "veces"])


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
	var colores := [Ui.CALMA, Ui.ACENTO, Color(1, 0.56, 0.26), Color(1, 0.48, 0.26), Ui.PELIGRO]
	var txt: String = textos[peor]
	var ms := Time.get_ticks_msec() * 0.001
	if juego.alarma_activa:
		txt += "  ·  tambores %d s" % ceili(juego.t_alarma)
	estado_ic.scale = Vector2.ONE * (1.0 + (0.12 * absf(sin(ms * 6.0)) if peor >= 2 else 0.0))
	estado_lbl.text = txt
	estado_lbl.add_theme_color_override("font_color", colores[peor])
	estado_ic.modulate = colores[peor]
	if juego.campanas > 0.0:
		campana_lbl.text = "¡Campanas! El ruido se tapa · %d s" % ceili(juego.campanas)
		campana_ic.rotation = sin(ms * 9.0) * 0.35
	else:
		campana_lbl.text = "Campanas en %d s" % ceili(juego.t_campana) + ("" if juego.campana_pedida else "  ·  pedirlas [B]")
		campana_ic.rotation = 0.0


func refrescar_habilidades(c: Comando) -> void:
	for caja in [caja_habilidades, caja_inventario]:
		for h in caja.get_children():
			caja.remove_child(h)
			h.queue_free()
	botones_hab.clear()
	botones_inv.clear()
	_boton_hab("agacharse", "Postura", "C", "postura")
	for h in c.habilidades():
		_boton_hab(h[0], h[1], h[2], h[0])
	caja_inventario.visible = juego.guion.hay_sigilo()
	for d in [["revisar", "Revisar", "R"], ["ginebra", "Ginebra", "J"], ["tabaco", "Tabaco", "K"]]:
		var b := BotonIcono.crear(d[0], d[1], d[2], fuente, Vector2(70, 72))
		b.pressed.connect(func(): habilidad.emit(d[0]))
		caja_inventario.add_child(b)
		botones_inv[d[0]] = b
	orden_ic = _icono("orden", 30, Ui.ACENTO)
	orden_ic.tooltip_text = "Orden de guardia: se ven todas las rondas"
	orden_ic.visible = false
	caja_inventario.add_child(orden_ic)


func _boton_hab(nombre: String, texto: String, tecla: String, icono: String) -> void:
	var b := BotonIcono.crear(icono, texto, tecla, fuente, Vector2(72, 72))
	b.pressed.connect(func(): habilidad.emit(nombre))
	caja_habilidades.add_child(b)
	botones_hab[nombre] = b


func _actualizar_habilidades() -> void:
	var c: Comando = juego.seleccionado
	if c == null:
		return
	for nombre in botones_hab:
		(botones_hab[nombre] as BotonIcono).estado(c.enfriamiento.get(nombre, 0.0), juego.modo == nombre or c.accion == nombre)
	for nombre in botones_inv:
		(botones_inv[nombre] as BotonIcono).estado(0.0, juego.modo == nombre, -1 if nombre == "revisar" else c.tiene(nombre))
	orden_ic.visible = c.tiene("orden") > 0


## Cursor según lo que haría el clic (se cambia solo cuando hace falta).
func cursor(cual: String) -> void:
	if cual == _cursor or DisplayServer.get_name() == "headless":
		return
	_cursor = cual
	Input.set_custom_mouse_cursor(load("res://assets/ui/cursores/%s.svg" % cual), Input.CURSOR_ARROW, Vector2(3, 3))


## El plano (M): la partida se detiene mientras se mira.
func alternar_plano() -> void:
	if plano_caja and is_instance_valid(plano_caja):
		plano_caja.queue_free()
		plano_caja = null
		if _plano_paso:
			get_tree().paused = false
		return
	juego.sonido.efecto("papel", null, -4.0)
	_plano_paso = not get_tree().paused
	get_tree().paused = true
	plano_caja = _capa()
	var caja := _panel_centrado(plano_caja, 1230, 0.6)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 20)
	caja.add_child(fila)
	var pl := Plano.new()
	pl.preparar(juego, fuente, fuente_it, true, Vector2(850, 700))
	fila.add_child(pl)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(330, 0)
	v.add_theme_constant_override("separation", 10)
	fila.add_child(v)
	_titulo(v, "Desafíos", 26)
	_desafios(v, juego.desafios())
	var esp := Control.new()
	esp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(esp)
	_texto(v, "[i]%s[/i]" % juego.guion.consejo_plano(), 19)
	_boton(v, "Volver  [M]", alternar_plano, 24)


func _desafios(caja: Control, lista: Array) -> void:
	for d in lista:
		var f := HBoxContainer.new()
		f.add_theme_constant_override("separation", 10)
		caja.add_child(f)
		f.add_child(_icono("casilla_ok" if d[2] else "casilla", 22, Ui.CALMA if d[2] else Ui.TENUE))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		f.add_child(v)
		var a := Label.new()
		a.text = d[0]
		a.add_theme_font_override("font", Letra.negrita())
		a.add_theme_font_size_override("font_size", 17)
		a.add_theme_color_override("font_color", TINTA if d[2] else Color(TINTA, 0.8))
		v.add_child(a)
		var b := Label.new()
		b.text = d[1]
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_color_override("font_color", Ui.TENUE)
		v.add_child(b)


# ------------------------------------------------------------------ pantallas
func _limpiar(capa: Control) -> void:
	for h in capa.get_children():
		h.queue_free()


func _panel_centrado(capa: Control, ancho: float, velo := 0.55) -> VBoxContainer:
	_limpiar(capa)
	capa.visible = true
	var v := ColorRect.new()
	v.color = Color(0.015, 0.02, 0.03, velo)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	capa.add_child(v)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	capa.add_child(centro)
	var p := Ui.panel(26, 14)
	p.custom_minimum_size = Vector2(ancho, 0)
	centro.add_child(p)
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 12)
	p.add_child(caja)
	return caja


func _titulo(caja: Control, texto: String, tam := 44) -> void:
	var t := Label.new()
	t.text = texto
	t.add_theme_font_override("font", Letra.titulo())
	t.add_theme_font_size_override("font_size", tam)
	caja.add_child(t)


func _texto(caja: Control, bb: String, tam := 18) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.text = bb
	for k in ["normal_font_size", "italics_font_size", "bold_font_size"]:
		r.add_theme_font_size_override(k, tam)
	caja.add_child(r)
	return r


func _boton(caja: Control, texto: String, accion: Callable, tam := 19, principal := false) -> Button:
	var b := Button.new()
	b.text = texto
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", tam)
	if principal:
		for estado in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(estado, Ui.boton(estado, true))
		for c in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(c, Ui.FONDO)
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
	g.set_color(0, Color(0.015, 0.02, 0.03, 0.80))
	g.set_color(1, Color(0.015, 0.02, 0.03, 0.0))
	var tg := GradientTexture2D.new()
	tg.gradient = g
	tg.fill_from = Vector2(0.0, 0.75)
	tg.fill_to = Vector2(0.66, 0.36)
	degrade.texture = tg
	degrade.set_anchors_preset(Control.PRESET_FULL_RECT)
	degrade.stretch_mode = TextureRect.STRETCH_SCALE
	degrade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_titulo.add_child(degrade)
	var v := VBoxContainer.new()
	_anclar(v, Control.PRESET_BOTTOM_LEFT, Rect2(92, -600, 900, 520))
	v.alignment = BoxContainer.ALIGNMENT_END
	v.add_theme_constant_override("separation", 10)
	capa_titulo.add_child(v)
	var s := _etiqueta_clara(17, Ui.ACENTO)
	s.text = juego.guion.bajada().to_upper()
	s.add_theme_font_override("font", Letra.rotulo())
	v.add_child(s)
	var t := _etiqueta_clara(94)
	t.text = "RECONQUISTA"
	t.remove_theme_color_override("font_shadow_color")
	t.add_theme_font_override("font", Letra.titulo(-1))
	v.add_child(t)
	var pie := _etiqueta_clara(22, Color(Ui.TEXTO, 0.82))
	pie.text = "Sigilo táctico en la ciudad ocupada"
	v.add_child(pie)
	var esp := Control.new()
	esp.custom_minimum_size = Vector2(0, 26)
	v.add_child(esp)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 12)
	v.add_child(fila)
	# las misiones: cada una se elige y el fondo pasa a ser su lugar
	var fila_m := HBoxContainer.new()
	fila_m.add_theme_constant_override("separation", 8)
	v.add_child(fila_m)
	v.move_child(fila_m, fila.get_index())
	for i in juego.MISIONES.size():
		var clave: String = juego.MISIONES[i]
		var bm := Button.new()
		var est := int(Ajustes.resultado(clave).get("estrellas", 0))
		bm.text = "%d · %s%s" % [i + 1, Guion.de(clave).nombre(), "   %d/3" % est if est > 0 else ""]
		bm.toggle_mode = true
		bm.button_pressed = clave == juego.cual
		bm.disabled = clave == juego.cual
		bm.focus_mode = Control.FOCUS_NONE
		bm.add_theme_font_size_override("font_size", 18)
		bm.add_theme_color_override("font_disabled_color", Ui.ACENTO)
		bm.pressed.connect(func(): juego.ir_a_mision(clave))
		fila_m.add_child(bm)
	var bj := _boton(fila, "Jugar: %s" % juego.guion.nombre(), func(): jugar.emit(), 22, true)
	bj.custom_minimum_size = Vector2(250, 56)
	if FileAccess.file_exists(juego.RUTA_GUARDADO):
		var bcar := _boton(fila, "Cargar partida", juego.cargar_partida)
		bcar.custom_minimum_size = Vector2(190, 56)
	var bc := _boton(fila, "Créditos", mostrar_creditos)
	bc.custom_minimum_size = Vector2(140, 56)
	var fila_d := HBoxContainer.new()
	fila_d.add_theme_constant_override("separation", 6)
	v.add_child(fila_d)
	var ld := _etiqueta_clara(16, Ui.TENUE)
	ld.text = "Dificultad   "
	fila_d.add_child(ld)
	var grupo_d := ButtonGroup.new()
	for i in juego.DIFICULTADES.size():
		var bd := Button.new()
		bd.text = juego.DIFICULTADES[i].nombre
		bd.toggle_mode = true
		bd.button_group = grupo_d
		bd.focus_mode = Control.FOCUS_NONE
		bd.add_theme_font_size_override("font_size", 16)
		bd.button_pressed = i == juego.dificultad
		bd.pressed.connect(_elegir_dificultad.bind(i))
		fila_d.add_child(bd)
	var ay := _etiqueta_clara(15, Ui.TENUE)
	ay.text = "Enter: empezar     F1: controles"
	v.add_child(ay)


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
	_texto(caja, "[b]Reconquista[/b] · prototipo con las misiones «Las minas», «La seña del río» y «La Defensa».\n\n"
		+ "Hecho con [b]Godot Engine[/b] (MIT) y [b]Blender[/b]. Personajes sobre la Universal Animation Library "
		+ "de [b]Quaternius[/b] (CC0). Tipografía [b]Archivo[/b] de Omnibus-Type, Buenos Aires (OFL). "
		+ "Voces, efectos y música generados con [b]ElevenLabs[/b].\n\n"
		+ "[i]Los túneles de Álzaga, Sentenach y Esteve y Llach existieron. Bautista, Benito, Rufina y el sereno son personajes de ficción; a Rufina la inspira Martina Céspedes, que en 1807 encerró en su casa a doce soldados ingleses.[/i]")
	_boton(caja, "Volver", func(): menu.visible = false)


func mostrar_briefing() -> void:
	var caja := _panel_centrado(capa_fin, 1400)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 22)
	caja.add_child(fila)
	var pl := Plano.new()
	pl.preparar(juego, fuente, fuente_it, false, Vector2(860, 720))
	fila.add_child(pl)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(490, 0)
	v.add_theme_constant_override("separation", 14)
	fila.add_child(v)
	_titulo(v, juego.guion.nombre(), 40)
	_texto(v, juego.guion.resumen(), 18)
	for d: Array in juego.guion.consignas():
		var f := HBoxContainer.new()
		f.add_theme_constant_override("separation", 18)
		v.add_child(f)
		var ic := _icono(d[0], 30, Ui.ACENTO)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		f.add_child(ic)
		var t := _texto(f, d[1], 18)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var esp := Control.new()
	esp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(esp)
	_texto(v, "[i]Clic mueve, doble clic corre, clic derecho cancela. Espacio: pausa táctica. M: este plano. F1: todos los controles. Dificultad: %s.[/i]" % juego.DIFICULTADES[juego.dificultad].nombre, 15)
	_boton(v, "Empezar  [Enter]", func(): empezar.emit(), 21, true)


func mostrar_menu() -> void:
	var caja := _panel_centrado(menu, 560, 0.6)
	_titulo(caja, "Pausa", 34)
	_boton(caja, "Continuar", func(): continuar.emit(), 19, true)
	_boton(caja, "Guardar partida  [F5]", _guardar_desde_menu, 17)
	if FileAccess.file_exists(juego.RUTA_GUARDADO):
		_boton(caja, "Cargar partida  [F9]", juego.cargar_partida, 17)
	_boton(caja, "Controles  [F1]", mostrar_ayuda, 17)
	_boton(caja, "Ver la guía de nuevo", func():
		continuar.emit()
		juego.guia.empezar(true), 17)
	_boton(caja, "Reiniciar la misión", func(): reintentar.emit(), 17)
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
	_boton(caja, "Pantalla completa", _alternar_pantalla, 17)
	var bq := _boton(caja, _texto_calidad(), func(): pass, 17)
	bq.pressed.connect(func():
		if juego.calidad_auto:
			juego.calidad_auto = false
			juego.poner_calidad(0)
		elif juego.calidad < 2:
			juego.poner_calidad(juego.calidad + 1)
		else:
			juego.calidad_auto = true
			juego.poner_calidad(0)
		Ajustes.guardar("video", "calidad", juego.calidad)
		Ajustes.guardar("video", "auto", juego.calidad_auto)
		bq.text = _texto_calidad())
	_boton(caja, "Medidor de rendimiento", func(): juego.rendimiento.alternar_medidor(), 17)
	var bb := _boton(caja, _texto_borde(), func(): pass, 17)
	bb.pressed.connect(func():
		CamaraTactica.con_borde = not CamaraTactica.con_borde
		bb.text = _texto_borde())
	if Gestos.es_mac() or CamaraTactica.con_trackpad:
		var bd := _boton(caja, _texto_dedos(), func(): pass, 17)
		bd.pressed.connect(func():
			CamaraTactica.dedos_acercan = not CamaraTactica.dedos_acercan
			bd.text = _texto_dedos())
		var br := _boton(caja, _texto_rapidez(), func(): pass, 17)
		br.pressed.connect(func():
			CamaraTactica.rapidez = {1.0: 1.5, 1.5: 0.6, 0.6: 1.0}[CamaraTactica.rapidez]
			br.text = _texto_rapidez())
	_boton(caja, "Créditos", mostrar_creditos, 17)


func _texto_dedos() -> String:
	return "Dos dedos en el trackpad: %s" % ("acercar" if CamaraTactica.dedos_acercan else "mover el mapa")


func _texto_rapidez() -> String:
	return "Velocidad del trackpad: %s" % {0.6: "lenta", 1.0: "normal", 1.5: "rápida"}[CamaraTactica.rapidez]


func _texto_borde() -> String:
	return "Mover el mapa con el mouse en el borde: %s" % ("sí" if CamaraTactica.con_borde else "no")


func _texto_calidad() -> String:
	return "Calidad: %s%s" % [juego.CALIDADES[juego.calidad], " (automática)" if juego.calidad_auto else ""]


func _guardar_desde_menu() -> void:
	juego.guardar_partida()
	continuar.emit()


func _alternar_pantalla() -> void:
	var w := DisplayServer.window_get_mode()
	var completa := w == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if completa else DisplayServer.WINDOW_MODE_FULLSCREEN)


func ocultar_menu() -> void:
	menu.visible = false


func mostrar_fin(victoria: bool, texto: String, puntaje: Dictionary = {}, stats: Dictionary = {}, titulo := "") -> void:
	var caja := _panel_centrado(capa_fin, 960)
	caja.add_theme_constant_override("separation", 8)
	if victoria:
		titulo = juego.guion.titulo_victoria()
	_titulo(caja, titulo, 40)
	(caja.get_child(0) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if victoria and not puntaje.is_empty():
		var centro_e := CenterContainer.new()
		centro_e.add_child(Estrellas.crear(puntaje.estrellas))
		caja.add_child(centro_e)
		var estrellas := Label.new()
		estrellas.text = puntaje.rango
		estrellas.add_theme_font_override("font", Letra.titulo())
		estrellas.add_theme_font_size_override("font_size", 28)
		estrellas.add_theme_color_override("font_color", Ui.ACENTO)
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
	if puntaje.has("desafios"):
		var gd := GridContainer.new()
		gd.columns = 3
		gd.add_theme_constant_override("h_separation", 30)
		gd.add_theme_constant_override("v_separation", 8)
		_desafios(gd, puntaje.desafios)
		var cd := CenterContainer.new()
		cd.add_child(gd)
		caja.add_child(cd)
	_texto(caja, texto, 19)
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
		if not juego.guion.balance().is_empty():
			filas = juego.guion.balance()
		for f in filas:
			var a := Label.new()
			a.text = f[0]
			a.add_theme_font_size_override("font_size", 16)
			a.add_theme_color_override("font_color", Ui.TENUE)
			tabla.add_child(a)
			var b := Label.new()
			b.text = f[1]
			b.add_theme_font_size_override("font_size", 16)
			b.add_theme_color_override("font_color", TINTA)
			tabla.add_child(b)
		var centro := CenterContainer.new()
		centro.add_child(tabla)
		caja.add_child(centro)
	var fila := HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_theme_constant_override("separation", 16)
	caja.add_child(fila)
	var sig: int = juego.MISIONES.find(juego.cual) + 1
	if victoria and sig < juego.MISIONES.size():
		_boton(fila, "Siguiente: %s" % Guion.de(juego.MISIONES[sig]).nombre(), func(): juego.ir_a_mision(juego.MISIONES[sig], true), 19, true)
	_boton(fila, "Jugar de nuevo  [R]", func(): reintentar.emit(), 19, not (victoria and sig < juego.MISIONES.size()))
	if not victoria and FileAccess.file_exists(juego.RUTA_GUARDADO):
		_boton(fila, "Cargar partida  [F9]", juego.cargar_partida)


# ------------------------------------------------------------------ extras de juego
func _extras(r: Control) -> void:
	caja_sel = Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Ui.PROPIO, 0.10)
	sb.border_color = Color(Ui.PROPIO, 0.85)
	sb.set_border_width_all(1)
	caja_sel.add_theme_stylebox_override("panel", sb)
	caja_sel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caja_sel.visible = false
	r.add_child(caja_sel)
	info_guardia = Ui.panel(12, 8)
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
	info_lbl.add_theme_font_size_override("normal_font_size", 16)
	info_lbl.add_theme_font_size_override("italics_font_size", 15)
	info_lbl.add_theme_font_size_override("bold_font_size", 18)
	info_guardia.add_child(info_lbl)
	r.add_child(info_guardia)
	plan_lbl = _etiqueta_clara(18, Ui.PROPIO)
	_anclar(plan_lbl, Control.PRESET_CENTER_TOP, Rect2(-450, 176, 900, 36))
	plan_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r.add_child(plan_lbl)
	alertas = Control.new()
	alertas.set_anchors_preset(Control.PRESET_FULL_RECT)
	alertas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	alertas.draw.connect(_dibujar_alertas)
	r.add_child(alertas)
	alertas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
	var textos_acc := {"golpear": "Clic: Bautista lo noquea", "atar": "Clic: %s lo ata" % juego.seleccionado.nombre,
		"cargar": "Clic: Bautista lo carga", "soltar": "Clic: soltar el cuerpo"}
	var t := "[b]%s[/b]\n%s" % [g.nombre_visible(), g.texto_estado()]
	if g.oficial and g.activo():
		t += "\n[i]No se deja engañar por el aguatero ni se distrae. A Rufina, en cambio, ni la mira.[/i]"
	if g.escondido_en.x >= 0:
		t += "\n[i]Escondido[/i]"
	if not accion.is_empty():
		t += "\n[color=#f7b34d]%s[/color]" % textos_acc.get(accion, "")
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
		alertas.draw_circle(punta - dir * 20.0, 4.0, color, true, -1.0, true)


func mostrar_ayuda() -> void:
	if ayuda and is_instance_valid(ayuda):
		ayuda.queue_free()
	ayuda = _capa()
	ayuda_visible = true
	var caja := _panel_centrado(ayuda, 980, 0.65)
	_titulo(caja, "Controles", 38)
	_texto(caja, "[b]Moverse por el mapa[/b]\n"
		+ ("[b]Trackpad:[/b] dos dedos: mover el mapa · pellizcar: acercar y alejar · [b]Ctrl apretado y mover el puntero[/b]: girar en 360° e inclinar (también Opción + dos dedos)\n" if Gestos.es_mac() else "")
		+ "Mouse contra el borde de la pantalla, WASD o flechas (Shift: más rápido) · [b]arrastrar con el botón derecho[/b]: agarrar el mapa y llevarlo\n"
		+ "Rueda: acercar hacia el mouse · [b]Ctrl apretado y mover el mouse[/b]: girar libre en 360° e inclinar (también arrastrando con el botón del medio) · Q / E: un toque gira 90°, apretada gira de corrido · + / -: acercar y alejar\n"
		+ "Clic en el mapita: ir a ese lugar · dos veces 1 / 2 / 3 o el retrato: ir a ese personaje · Inicio: vista normal en el elegido · F3: seguirlo\n\n"
		+ "[b]Ratón[/b]\n"
		+ "Clic: elegir / mover · clic en una escalera o en su cartel: subir o bajar · doble clic: correr · arrastrar: elegir varios · Shift+clic o Ctrl+clic en otro personaje: sumarlo al grupo\n"
		+ "Clic sobre un soldado: golpear, atar o cargar (según quién esté elegido) · Clic derecho: cancelar\n"
		+ "Shift + cualquier orden: prepararla para la seña · pasar el ratón sobre un soldado: ver su ronda y su estado\n\n"
		+ "[b]Teclado[/b]\n"
		+ "1 / 2 / 3: Bautista / Benito / Rufina · C: postura (agachado / cuerpo a tierra) · Tab: cambiar de nivel (azoteas, calle, sótano) · Espacio: pausa táctica\n"
		+ "[b]Bautista:[/b] F cavar · G pólvora (en la calle: mecha o cañón) · X golpear · N al acecho · V cargar/soltar · Z esconderse\n"
		+ "[b]Benito:[/b] F silbar · G piedra · H ofrecer agua · X atar · L apagar un farol · N llevar o soltar el carro · Z esconderse\n"
		+ "[b]Rufina:[/b] F llamar a un soldado (la sigue; otra vez F: que se vaya) · G servirle caña y dormirlo · H escuchar su ronda · X atar · Z esconderse\n"
		+ "[b]El bote (en el río):[/b] clic en el bote o B: subir y bajar · clic en el agua: remar en silencio, doble clic: rápido y con ruido · C: echarse en el fondo · clic en la playa: arrimar y bajar\n"
		+ "M: plano y desafíos · T: dar la seña · B: campanas a pedido (una vez) · Alt: ver escondites y rondas\n"
		+ "[b]Morral:[/b] R revisar los bolsillos de un soldado desmayado o atado · J dejar ginebra · K dejar tabaco · clic en lo que dejaste: lo vuelve a levantar\n"
		+ "[i]El soldado que ve el tabaco va a buscarlo y se queda fumando sin mirar nada; con la ginebra queda borracho: ve y oye poco. El oficial no cae, pero lleva la orden de guardia: leerla muestra todas las rondas.[/i]\n"
		+ "F5: guardar · F9: cargar · Esc: menú\n"
		+ "[i]El corte de la casa, abajo a la derecha, muestra el nivel que se mira y quién está en cada uno. Los carteles de las escaleras llevan de un nivel a otro.[/i]\n\n"
		+ "[i]Un cuerpo escondido en un barril o una carreta no lo ve nadie. Un soldado noqueado despierta y da la alarma: atalo.[/i]", 16)
	_boton(caja, "Cerrar  [Esc]", ocultar_ayuda)
	raiz.move_child(ayuda, raiz.get_child_count() - 1)


func ocultar_ayuda() -> void:
	ayuda_visible = false
	if ayuda and is_instance_valid(ayuda):
		ayuda.queue_free()
	ayuda = null
