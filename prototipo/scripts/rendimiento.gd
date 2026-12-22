class_name Rendimiento
extends Node
## Mantiene fluido el juego sin tocar lo que se eligió: afloja de a poco la nitidez del 3D (la interfaz queda nítida)
## y las sombras de los faroles más lejanos, y las devuelve cuando sobra. Solo en automático baja también los efectos.

const META := 50.0                # por debajo de esto, afloja un escalón
const SOBRA := 57.0               # con esto sostenido, prueba subir uno
const VENTANA := 2.0              # segundos de cada medición
const PIXELES := 2600000.0        # de base, no más puntos que estos: una pantalla retina entera son 5 millones y no se nota
## [nitidez, faroles con sombra]
const ESCALONES := [[1.0, 4], [0.92, 3], [0.84, 3], [0.77, 2], [0.70, 2], [0.62, 1], [0.54, 1]]

var juego: Node
var escalon := 0
var fps := 60.0
var lento := 60.0                 # los peores cuadros de la última medición
var _tiempos: PackedFloat32Array = []
var _t := 0.0
var _bien := 0.0                  # cuánto hace que sobra
var _veda := 0.0                  # después de subir y tener que volver, no insiste por un rato
var _subio := -100.0
var _reloj := 0.0
var _panel: PanelContainer
var _texto: Label


func preparar(j: Node) -> void:
	juego = j
	process_mode = Node.PROCESS_MODE_ALWAYS
	aplicar()
	get_viewport().size_changed.connect(aplicar)


## Nitidez de base: en una pantalla retina se dibujan menos puntos que los de la pantalla.
func base() -> float:
	var v := get_viewport()
	var t := Vector2(v.size) if v is Window else v.get_visible_rect().size
	return clampf(sqrt(PIXELES / maxf(t.x * t.y, 1.0)), 0.6, 1.0)


func nitidez() -> float:
	return base() * float(ESCALONES[escalon][0]) * (0.8 if juego.calidad == 2 else 1.0)


func aplicar() -> void:
	if DisplayServer.get_name() != "headless":
		var n := maxf(nitidez(), 0.4)
		get_viewport().scaling_3d_scale = n
		if Entorno.moderno():
			get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if n < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR


func faroles_con_sombra() -> int:
	return 0 if juego.calidad == 2 else mini(ESCALONES[escalon][1], 4 - juego.calidad * 2)


func _process(delta: float) -> void:
	if DisplayServer.get_name() == "headless" or OS.has_feature("movie"):
		return
	var real := delta / maxf(Engine.time_scale, 0.01)
	_reloj += real
	if real > 0.4:                 # volvió de otra pestaña o compiló un efecto: no cuenta
		_tiempos.clear()
		_t = 0.0
		return
	_tiempos.append(real)
	_t += real
	if _t < VENTANA:
		return
	_tiempos.sort()
	fps = _tiempos.size() / _t
	lento = 1.0 / maxf(_tiempos[mini(_tiempos.size() - 1, int(_tiempos.size() * 0.95))], 0.001)
	_t = 0.0
	_tiempos.clear()
	if _panel and _panel.visible:
		_texto.text = informe()
	if OS.get_environment("RECONQUISTA_SIN_INTRO") != "1" and juego.empezado and not get_tree().paused:
		_ajustar()


func _ajustar() -> void:
	_veda = maxf(0.0, _veda - VENTANA)
	if fps < META:
		_bien = 0.0
		if _reloj - _subio < 6.0:
			_veda = 60.0           # recién había subido y no dio: por un minuto no prueba más
		var salto := 2 if fps < 28.0 else 1
		if escalon < ESCALONES.size() - 1:
			escalon = mini(escalon + salto, ESCALONES.size() - 1)
			aplicar()
		elif juego.calidad_auto and juego.calidad < 2 and fps < 32.0:
			juego.poner_calidad(juego.calidad + 1)
			escalon = 2
			aplicar()
	elif fps > SOBRA and escalon > 0 and _veda <= 0.0:
		_bien += VENTANA
		if _bien >= 8.0:
			_bien = 0.0
			escalon -= 1
			_subio = _reloj
			aplicar()
	else:
		_bien = 0.0


# ------------------------------------------------------------------ el medidor
func informe() -> String:
	var t: Vector2 = Vector2(get_window().size)
	var n := get_viewport().scaling_3d_scale
	return "%d cuadros por segundo  (los peores: %d)\nPlaca: %s\nMotor: %s\nVentana: %d × %d  ·  3D: %d × %d (%d %%)\nCalidad: %s%s  ·  escalón %d de %d\nDibujos: %d  ·  triángulos: %.1f M\nMemoria de video: %d MB" % [
		roundi(fps), roundi(lento), RenderingServer.get_video_adapter_name(), "Forward+" if Entorno.moderno() else "web",
		t.x, t.y, t.x * n, t.y * n, roundi(n * 100.0), juego.CALIDADES[juego.calidad], " (automática)" if juego.calidad_auto else "",
		escalon, ESCALONES.size() - 1, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000000.0,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576]


func alternar_medidor() -> void:
	if _panel == null:
		_panel = Ui.panel(14, 8)
		_panel.mouse_filter = Control.MOUSE_FILTER_STOP
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 8)
		_panel.add_child(v)
		_texto = Label.new()
		_texto.add_theme_font_size_override("font_size", 14)
		_texto.add_theme_color_override("font_color", Ui.TEXTO)
		v.add_child(_texto)
		var b := Button.new()
		b.text = "Copiar"
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.pressed.connect(func():
			DisplayServer.clipboard_set(informe())
			b.text = "Copiado")
		v.add_child(b)
		juego.hud.raiz.add_child(_panel)
		_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		_panel.position.y = 14
		_panel.visible = false
	_panel.visible = not _panel.visible
	_texto.text = informe()
