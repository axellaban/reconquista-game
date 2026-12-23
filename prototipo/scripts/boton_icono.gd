class_name BotonIcono
extends Button
## Botón de la interfaz: glifo plano, tecla, nombre, cantidad y reloj de espera.

var clave := ""
var icono: Texture2D
var rotulo := ""
var tecla := ""
var cantidad := -1
var espera := 0.0          # segundos que faltan
var espera_max := 1.0
var activo := false        # el modo de esta habilidad está armado
var fuente: Font
var aire := 20.0           # lo que sobra alrededor del glifo cuando no lleva rótulo


static func crear(c: String, r: String, t: String, f: Font, tam: Vector2) -> BotonIcono:
	var b := BotonIcono.new()
	b.clave = c
	b.icono = icono_de(c)
	b.rotulo = r
	b.tecla = t
	b.fuente = f
	b.custom_minimum_size = tam
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = "%s  [%s]" % [r, t]
	for e in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(e, StyleBoxEmpty.new())
	b.mouse_entered.connect(b.queue_redraw)
	b.mouse_exited.connect(b.queue_redraw)
	return b


static var _iconos := {}          # quien solo los dibuja no los retiene: sin esto se liberan antes de verse


static func icono_de(c: String) -> Texture2D:
	if not _iconos.has(c):
		_iconos[c] = load("res://assets/ui/iconos/%s.svg" % c)
	return _iconos[c]


func estado(faltan: float, armado: bool, n := -1) -> void:
	if absf(faltan - espera) < 0.05 and armado == activo and n == cantidad:
		return
	espera_max = maxf(faltan, espera_max if faltan > 0.0 else 1.0)
	espera = faltan
	activo = armado
	cantidad = n
	disabled = espera > 0.0 or cantidad == 0
	queue_redraw()


func _draw() -> void:
	var fondo := Color(1, 1, 1, 0.0)
	if activo:
		fondo = Color(Ui.ACENTO, 0.20)
	elif not disabled and is_hovered():
		fondo = Color(1, 1, 1, 0.11 if not button_pressed else 0.2)
	if fondo.a > 0.0:
		Ui.redondo(self, Rect2(Vector2.ONE, size - Vector2.ONE * 2), 7, fondo, Ui.ACENTO, 1.0 if activo else 0.0)
	var con_rotulo := not rotulo.is_empty() and size.y > 62.0
	var lado := 34.0 if con_rotulo else minf(size.x, size.y) - aire
	var o := Vector2((size.x - lado) * 0.5, 12.0 if con_rotulo else (size.y - lado) * 0.5)
	var tono := Ui.ACENTO if activo else Ui.TEXTO
	if disabled:
		tono = Color(Ui.TEXTO, 0.26)
	draw_texture_rect(icono, Rect2(o, Vector2(lado, lado)), false, tono)
	if espera > 0.0:
		var c := o + Vector2(lado, lado) * 0.5
		draw_arc(c, lado * 0.62, 0, TAU, 40, Color(1, 1, 1, 0.12), 3.0, true)
		draw_arc(c, lado * 0.62, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - espera / espera_max), 40, Ui.ACENTO, 3.0, true)
		_centrado(Letra.negrita(), "%d" % ceili(espera), c.y + 7.0, 19, Ui.TEXTO)
	if con_rotulo:
		_centrado(fuente, rotulo, size.y - 8.0, 13, Color(Ui.TEXTO, 0.35) if disabled else (Ui.ACENTO if activo else Ui.TENUE))
	if not tecla.is_empty():
		draw_string(Letra.negrita(), Vector2(7, 15), tecla, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(Ui.TENUE, 0.45 if disabled else 0.9))
	if cantidad >= 0:
		var tx := str(cantidad)
		var an := Letra.negrita().get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var q := Vector2(size.x - 14, 13)
		if cantidad > 0:
			draw_circle(q, 8.5, Ui.ACENTO, true, -1.0, true)
		draw_string(Letra.negrita(), q + Vector2(-an * 0.5, 4.8), tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Ui.FONDO if cantidad > 0 else Color(Ui.TENUE, 0.5))


func _centrado(f: Font, t: String, y: float, tam: int, color: Color) -> void:
	var an := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	while an > size.x - 4.0 and tam > 10:
		tam -= 1
		an = f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	draw_string(f, Vector2((size.x - an) * 0.5, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, color)
