class_name DefensaVista
extends Control
## La interfaz de la batalla: un ícono sobre cada obra (lo que cuesta, cuánto falta, si ya se puede usar), el ánimo de
## cada columna y, arriba, el tiempo, los materiales y cuántos pasaron.

const R := 19.0

var guion: GuionDefensa
var juego: Node
var _cajas: Array = []            # [centro, obra] de lo dibujado en este cuadro
var _sobre: Obra = null
var _panel: PanelContainer
var _fase: Label
var _reloj: Label
var _mat: HBoxContainer
var _mats := {}
var _boton: Button
var _k_lista := {}                # brillo de cada ícono, suavizado


func preparar(g: GuionDefensa) -> void:
	guion = g
	juego = g.juego
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	juego.hud.juego_ui.add_child(self)
	juego.hud.juego_ui.move_child(self, 1)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = Ui.panel(14, 10)
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.offset_right = -24
	_panel.offset_left = -24
	_panel.offset_top = 24
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_panel.add_child(v)
	var f := HBoxContainer.new()
	f.add_theme_constant_override("separation", 22)
	v.add_child(f)
	_fase = Label.new()
	_fase.add_theme_font_override("font", Letra.negrita())
	_fase.add_theme_font_size_override("font_size", 17)
	_fase.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.add_child(_fase)
	_reloj = Label.new()
	_reloj.add_theme_font_override("font", Letra.titulo())
	_reloj.add_theme_font_size_override("font_size", 26)
	_reloj.add_theme_color_override("font_color", Ui.ACENTO)
	f.add_child(_reloj)
	_mat = HBoxContainer.new()
	_mat.add_theme_constant_override("separation", 18)
	v.add_child(_mat)
	for d: Array in [["madera", "barricada", "Tablones: dos por barricada"], ["leña", "caldero", "Leña: una carga por caldero"], ["vecinos", "vecinos", "Familias que se animan a subir"], ["pólvora", "plantar", "Pólvora para una mina"]]:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		h.tooltip_text = d[2]
		_mat.add_child(h)
		h.add_child(juego.hud._icono(d[1], 22, Ui.TENUE))
		var l := Label.new()
		l.add_theme_font_override("font", Letra.negrita())
		l.add_theme_font_size_override("font_size", 17)
		h.add_child(l)
		_mats[d[0]] = l
	_boton = Button.new()
	_boton.text = "Que vengan  [Enter]"
	_boton.focus_mode = Control.FOCUS_NONE
	_boton.add_theme_font_size_override("font_size", 16)
	_boton.pressed.connect(guion.que_vengan)
	v.add_child(_boton)


func reloj(t: float) -> String:
	return "%d:%02d" % [int(ceilf(t)) / 60, int(ceilf(t)) % 60]


func cosa_en(pos: Vector2) -> Dictionary:
	var mejor: Obra = null
	var d := R + 7.0
	for c: Array in _cajas:
		var x: float = (c[0] as Vector2).distance_to(pos)
		if x < d:
			d = x
			mejor = c[1]
	return mejor.cosa if mejor else {}


func _process(delta: float) -> void:
	if not juego.empezado:
		return
	var azotea: bool = juego.nivel_vista == Mision.Capa.AZOTEA
	for o in guion.obras:
		if o.celda.z == Mision.Capa.AZOTEA or o.clase == "vecinos":
			o.visible = azotea
			for v in o.gente:
				v.visible = azotea
	var peleando := guion.fase != "preparar"
	_mat.visible = not peleando
	_boton.visible = not peleando
	if not peleando:
		_fase.text = "Preparativos"
		_reloj.text = reloj(maxf(guion.t_prep, 0.0))
		_reloj.add_theme_color_override("font_color", Ui.PELIGRO if guion.t_prep < 30.0 else Ui.ACENTO)
		for k: String in _mats:
			(_mats[k] as Label).text = str(guion.materiales[k])
			(_mats[k] as Label).add_theme_color_override("font_color", Ui.TEXTO if guion.materiales[k] > 0 else Color(Ui.TENUE, 0.5))
	else:
		var tope: int = GuionDefensa.PASAN[juego.dificultad]
		_fase.text = "Oleada %d de %d" % [clampi(guion.oleada + 1, 1, 3), GuionDefensa.OLEADAS.size()] if guion.oleada >= 0 else "Ya vienen"
		_reloj.text = "pasaron %d de %d" % [guion.pasaron, tope]
		_reloj.add_theme_font_size_override("font_size", 20)
		_reloj.add_theme_color_override("font_color", Ui.CALMA if guion.pasaron == 0 else (Ui.PELIGRO if guion.pasaron >= tope - 3 else Ui.ACENTO))
	for o in guion.obras:
		var listo := o.directa() and peleando and o.espera <= 0.0 and _hay_blanco(o)
		_k_lista[o] = move_toward(_k_lista.get(o, 0.0), 1.0 if listo else 0.0, delta / maxf(Engine.time_scale, 0.01) * 5.0)
	queue_redraw()


func _hay_blanco(o: Obra) -> bool:
	match o.clase:
		"vecinos":
			return o.cubiertos <= 0.0 and not guion.a_tiro(o.global_position, Obra.ALCANCE_VECINOS).is_empty()
		"caldero":
			return not guion.a_tiro(o.global_position + o.frente * 2.3, Obra.ALCANCE_AGUA).is_empty()
	return not guion.a_tiro(o.global_position, Obra.RADIO_MINA).is_empty()


func _draw() -> void:
	_cajas.clear()
	if not juego.empezado or juego.terminado or juego.fase != "juego" or juego.vista_sub:
		return
	var marco := Rect2(Vector2.ZERO, size).grow(30.0)
	var raton := get_viewport().get_mouse_position()
	var peleando := guion.fase != "preparar"
	_sobre = null
	for o in guion.obras:
		if o.estado == Obra.PERDIDA or (o.gente.is_empty() and o.lista() and o.clase in ["vecinos", "caldero"]):
			continue
		if peleando and ((o.clase == "zanja" and o.lista()) or (o.estado == Obra.LIBRE and not o.pagada and not _alcanza(o))):
			continue
		var p: Vector2 = juego.camara.a_pantalla(o.global_position + Vector3(0, o.cosa.alto + 1.5, 0))
		if not marco.has_point(p):
			continue
		_cajas.append([p, o])
		if p.distance_to(raton) < R + 7.0:
			_sobre = o
	for c: Array in _cajas:
		_ficha(c[0], c[1], peleando)
	for col in guion.columnas:
		if not col.rota:
			_bandera(col)
	if _sobre and juego.modo.is_empty():
		_globo(_sobre, raton)


func _alcanza(o: Obra) -> bool:
	for k: String in Obra.DATOS[o.clase].costo:
		if guion.materiales.get(k, 0) < Obra.DATOS[o.clase].costo[k]:
			return false
	return true


func _ficha(p: Vector2, o: Obra, peleando: bool) -> void:
	var pie: Vector2 = juego.camara.a_pantalla(o.global_position + Vector3(0, o.cosa.alto * 0.5, 0))
	var en_uso: bool = juego.comandos.any(func(c): return c.accion in ["usar", "ir_cosa"] and c._uso.get("obra") == o)
	var k: float = _k_lista.get(o, 0.0)
	var sobre := o == _sobre
	var r := R + (2.0 if sobre else 0.0) + 3.0 * k * (0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.011))
	var apagada := o.estado == Obra.LIBRE and not o.pagada and not _alcanza(o)
	var tono := Ui.TEXTO
	var fuerza := 0.92
	if apagada:
		tono = Color(Ui.TENUE, 0.45)
		fuerza = 0.55
	elif o.lista():
		tono = Ui.CALMA if not peleando or o.clase == "barricada" else Ui.TEXTO
	draw_line(p + Vector2(0, r), pie, Color(tono, 0.35), 1.2, true)
	draw_circle(pie, 2.2, Color(tono, 0.6), true, -1.0, true)
	if k > 0.01:
		draw_circle(p, r + 6.0, Color(Ui.ACENTO, 0.22 * k), true, -1.0, true)
	draw_circle(p, r, Color(Ui.FONDO, fuerza).lerp(Ui.ACENTO, k), true, -1.0, true)
	draw_arc(p, r, 0, TAU, 40, Color(1, 1, 1, 0.30 if sobre else 0.14), 1.4, true)
	var lado := 22.0
	var tinta := tono.lerp(Ui.FONDO, k)
	if peleando and o.directa() and k < 0.5:
		tinta = Color(Ui.TENUE, 0.75)
	draw_texture_rect(BotonIcono.icono_de(Obra.DATOS[o.clase].icono), Rect2(p - Vector2(lado, lado) * 0.5, Vector2(lado, lado)), false, tinta)
	# el aro: lo que va hecho, lo que le queda a la barricada o lo que falta para usarla otra vez
	if o.estado == Obra.LIBRE and (o.avance > 0.0 or en_uso):
		draw_arc(p, r + 3.5, -PI * 0.5, -PI * 0.5 + TAU * maxf(o.avance, 0.012), 44, Ui.PROPIO, 3.4, true)
	elif o.lista() and o.clase == "barricada":
		draw_arc(p, r + 3.5, -PI * 0.5, -PI * 0.5 + TAU * clampf(o.vida, 0.0, 1.0), 44, Ui.PELIGRO.lerp(Ui.CALMA, clampf(o.vida, 0.0, 1.0)), 3.4, true)
	elif o.lista() and o.espera > 0.0:
		draw_arc(p, r + 3.5, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - o.espera / o.espera_max), 44, Ui.ACENTO, 3.0, true)
	elif o.lista() and not peleando:
		var q := p + Vector2(r * 0.72, -r * 0.72)
		draw_circle(q, 7.0, Ui.CALMA, true, -1.0, true)
		draw_polyline(PackedVector2Array([q + Vector2(-3, 0), q + Vector2(-0.8, 2.6), q + Vector2(3.4, -2.6)]), Ui.FONDO, 1.8, true)
	if o.cubiertos > 0.0 and o.clase == "vecinos":
		draw_line(p + Vector2(-r, r) * 0.7, p + Vector2(r, -r) * 0.7, Ui.PELIGRO, 2.4, true)


func _bandera(col: Columna) -> void:
	var p3 := col.frente() + Vector3(0, 2.9, 0)
	var en_pie := col.en_pie()
	if en_pie.is_empty():
		return
	var suma := Vector3.ZERO
	for f: Fusilero in en_pie:
		suma += f.global_position
	p3 = suma / en_pie.size() + Vector3(0, 2.7, 0)
	var p: Vector2 = juego.camara.a_pantalla(p3)
	var adentro := Rect2(Vector2.ZERO, size).grow(-60.0)
	if not adentro.has_point(p):
		# fuera de la vista: una flecha en el borde
		var c := size * 0.5
		var cam: Camera3D = get_viewport().get_camera_3d()
		var d := (p - c).normalized() * (-1.0 if cam and cam.is_position_behind(p3) else 1.0)
		var e := minf((c.x - 74.0) / maxf(absf(d.x), 0.001), (c.y - 74.0) / maxf(absf(d.y), 0.001))
		var q := c + d * e
		draw_circle(q, 21.0, Color(Ui.FONDO, 0.9), true, -1.0, true)
		draw_arc(q, 21.0, -PI * 0.5, -PI * 0.5 + TAU * col.moral_vista / 100.0, 40, Ui.PELIGRO, 3.0, true)
		draw_colored_polygon(PackedVector2Array([q + d * 36.0, q + d * 25.0 + d.orthogonal() * 9.0, q + d * 25.0 - d.orthogonal() * 9.0]), Ui.PELIGRO)
		_centrado("%d" % en_pie.size(), q + Vector2(0, 6), 17, Ui.TEXTO)
		return
	var an := 116.0
	var r := Rect2(p - Vector2(an * 0.5, 17), Vector2(an, 32))
	Ui.redondo(self, r, 7, Color(Ui.FONDO, 0.88))
	var color := Ui.PELIGRO.lerp(Ui.ACENTO, 1.0 - col.moral_vista / 100.0)
	var b := Rect2(r.position + Vector2(38, 18), Vector2(an - 48, 5))
	Ui.redondo(self, b, 2.5, Color(1, 1, 1, 0.14))
	if col.moral_vista > 2.0:
		Ui.redondo(self, Rect2(b.position, Vector2(b.size.x * col.moral_vista / 100.0, b.size.y)), 2.5, color)
	draw_string(Letra.negrita(), r.position + Vector2(10, 23), "%d" % en_pie.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Ui.TEXTO)
	draw_string(Letra.texto(), r.position + Vector2(38, 13.5), "a la carga" if col.rompiendo else ("apuntan" if col._t_descarga > 0.0 else ("sin oficial" if not col.oficial_en_pie else "ánimo")), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Ui.TENUE)


func _centrado(t: String, p: Vector2, tam: int, color: Color) -> void:
	var an := Letra.negrita().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	draw_string(Letra.negrita(), p - Vector2(an * 0.5, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, color)


## Qué es, cuánto cuesta y cuánto le llevaría al elegido.
func _globo(o: Obra, raton: Vector2) -> void:
	var c: Comando = juego.seleccionado
	var d: Dictionary = Obra.DATOS[o.clase]
	var renglones: Array = []
	if o.estado == Obra.LIBRE:
		var no := o.puede(c)
		var costo := o.costo_texto()
		if not costo.is_empty() and not o.pagada:
			renglones.append(["Lleva " + costo, Ui.TENUE])
		if no.is_empty():
			renglones.append(["%s: %d s%s" % [c.nombre, ceili(o.dura_para(c) * (1.0 - o.avance)), "" if String(d.quien).is_empty() or c.perfil == d.quien else "  ·  %s es más rápid%s" % {"pocero": ["Bautista", "o"], "aguatero": ["Benito", "o"], "pulpera": ["Rufina", "a"]}[d.quien]], Ui.ACENTO])
		else:
			renglones.append([no, Ui.PELIGRO])
	elif o.clase == "barricada":
		renglones.append(["Aguanta %d %%%s" % [int(o.vida * 100.0), "  ·  clic para reparar" if o.vida < 0.98 else ""], Ui.TENUE])
	elif o.directa():
		renglones.append([{"vecinos": "Un clic: tiran todos juntos", "caldero": "Un clic: lo vuelcan a la calle", "mina": "Un clic: encienden la mecha"}[o.clase] if o.espera <= 0.0 else "Lista en %d s" % ceili(o.espera), Ui.TENUE])
	else:
		renglones.append(["Lista", Ui.CALMA])
	var an := Letra.negrita().get_string_size(d.nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	for x: Array in renglones:
		an = maxf(an, Letra.texto().get_string_size(x[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x)
	var tam := Vector2(an + 26, 34 + renglones.size() * 21)
	var r := Rect2(Vector2(clampf(raton.x + 24, 8, size.x - tam.x - 8), clampf(raton.y + 14, 8, size.y - tam.y - 150)), tam)
	Ui.redondo(self, r, 8, Color(Ui.FONDO, 0.94))
	draw_string(Letra.negrita(), r.position + Vector2(13, 24), d.nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Ui.TEXTO)
	for i in renglones.size():
		draw_string(Letra.texto(), r.position + Vector2(13, 45 + i * 21), renglones[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, renglones[i][1])
