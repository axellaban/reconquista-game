class_name BotonIcono
extends Button
## Botón de la interfaz con ícono grabado, tecla, nombre, cantidad y reloj de espera.

const TINTA := Color(0.17, 0.10, 0.06)
var clave := ""
var icono: Texture2D
var rotulo := ""
var tecla := ""
var cantidad := -1
var espera := 0.0          # segundos que faltan
var espera_max := 1.0
var activo := false        # el modo de esta habilidad está armado
var fuente: Font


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
	return b


static func icono_de(c: String) -> Texture2D:
	return load("res://assets/ui/iconos/%s.svg" % c)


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
	var con_rotulo := size.y > 70.0
	var lado := minf(size.x - 12.0, size.y - (26.0 if con_rotulo else 10.0))
	var o := Vector2((size.x - lado) * 0.5, 4.0 if con_rotulo else (size.y - lado) * 0.5)
	draw_texture_rect(icono, Rect2(o, Vector2(lado, lado)), false, Color(1, 1, 1, 0.38) if disabled else Color.WHITE)
	if espera > 0.0:
		var c := o + Vector2(lado, lado) * 0.5
		var pts := PackedVector2Array([c])
		for i in 25:
			var a := -PI * 0.5 - TAU * (espera / espera_max) * i / 24.0
			pts.append(c + Vector2(cos(a), sin(a)) * lado * 0.48)
		if espera / espera_max > 0.02:
			draw_colored_polygon(pts, Color(0.17, 0.10, 0.06, 0.45))
		_centrado("%d" % ceili(espera), c.y + 9.0, 25, Color(1, 0.96, 0.85), 7)
	if con_rotulo:
		_centrado(rotulo, size.y - 7.0, 15, TINTA if not disabled else Color(0.4, 0.33, 0.27), 0)
	# la tecla, en su esquina
	if not tecla.is_empty():
		var r := Rect2(Vector2(size.x - 19, 2), Vector2(17, 18))
		draw_rect(r, Color(0.17, 0.10, 0.06, 0.88))
		var an := fuente.get_string_size(tecla, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(fuente, r.position + Vector2((17 - an) * 0.5, 14), tecla, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.96, 0.9, 0.76))
	if cantidad >= 0:
		draw_circle(Vector2(11, size.y - 11), 9.5, Color(0.62, 0.12, 0.09) if cantidad > 0 else Color(0.45, 0.38, 0.32))
		var tx := str(cantidad)
		var an := fuente.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_string(fuente, Vector2(11 - an * 0.5, size.y - 6), tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 0.95, 0.85))
	if activo:
		draw_rect(Rect2(Vector2.ONE, size - Vector2.ONE * 2), Color(0.80, 0.50, 0.10), false, 4.0)


func _centrado(t: String, y: float, tam: int, color: Color, borde: int) -> void:
	var an := fuente.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	var p := Vector2((size.x - an) * 0.5, y)
	if borde > 0:
		draw_string_outline(fuente, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, borde, TINTA)
	draw_string(fuente, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, color)
