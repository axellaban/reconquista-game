class_name Ficha
extends Button
## Ficha de un comando: retrato grabado, corazones, cuánta luz lo delata y qué está haciendo.

const TINTA := Color(0.17, 0.10, 0.06)
const ROJO := Color(0.62, 0.12, 0.09)
var comando: Comando
var juego: Node
var fuente: Font
var fuente_it: Font
var retrato: Texture2D
var numero := 1
var elegido := false
var alerta := 0.0         # la peor alerta de un soldado que lo está mirando
var luz := 0.0
var _sol: Texture2D
var _luna: Texture2D


func preparar(j: Node, c: Comando, n: int, f: Font, fi: Font) -> void:
	juego = j
	comando = c
	numero = n
	fuente = f
	fuente_it = fi
	retrato = load("res://assets/ui/retrato_%s.png" % c.perfil)
	_sol = BotonIcono.icono_de("luz")
	_luna = BotonIcono.icono_de("sombra")
	custom_minimum_size = Vector2(292, 128)
	focus_mode = Control.FOCUS_NONE


func actualizar(sel: bool) -> void:
	elegido = sel
	luz = lerpf(luz, juego.luz_en(comando.global_position), 0.2)
	alerta = 0.0
	for g in juego.guardias:
		if g.activo() and g.visto == comando:
			alerta = maxf(alerta, 1.0 if g.estado == Guardia.Estado.ALARMA else g.alerta)
	queue_redraw()


func _draw() -> void:
	var t := Time.get_ticks_msec() * 0.001
	var r := Rect2(8, 8, 112, 112)
	draw_rect(r, Color(0.86, 0.78, 0.60))
	draw_texture_rect_region(retrato, r, Rect2(retrato.get_size() * Vector2(0.08, 0.16), retrato.get_size() * 0.84), Color.WHITE if comando.heridas > 0 else Color(0.5, 0.42, 0.4))
	if not elegido:
		draw_rect(r, Color(0.20, 0.14, 0.10, 0.28))
	if comando.herido():
		draw_rect(r, Color(0.6, 0.02, 0.0, 0.16 + 0.08 * sin(t * 4.0)))
	var marco := Color(0.80, 0.50, 0.10) if elegido else TINTA
	if alerta > 0.02:
		marco = Color(0.9, 0.42, 0.1).lerp(Color(0.86, 0.08, 0.04), alerta)
		if fmod(t, 0.4) < 0.2:
			marco = marco.lightened(0.35)
	draw_rect(r, marco, false, 5.0 if elegido or alerta > 0.02 else 2.5)
	draw_rect(r.grow(-5), Color(TINTA, 0.5), false, 1.0)
	# número en el ángulo
	draw_rect(Rect2(8, 8, 22, 24), Color(TINTA, 0.9))
	draw_string(fuente, Vector2(14, 27), str(numero), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(0.96, 0.9, 0.76))
	var x := 130.0
	draw_string(fuente, Vector2(x, 30), comando.nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, ROJO if elegido else TINTA)
	draw_string(fuente_it, Vector2(x, 48), comando.oficio, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(TINTA, 0.8))
	for i in comando.heridas_max:
		_corazon(Vector2(x + 9 + i * 21, 62), i < comando.heridas)
	# medidor de luz: a oscuras cuesta el doble verlo
	var y := 80.0
	var ic := _luna if luz < Luces.OSCURO else _sol
	draw_texture_rect(ic, Rect2(x - 2, y - 2, 20, 20), false)
	var b := Rect2(x + 22, y + 3, 122, 9)
	draw_rect(b, Color(0.13, 0.13, 0.22))
	var bajo_tierra := comando.capa() == Mision.Capa.SUBSUELO
	if not bajo_tierra:
		var col := Color(0.35, 0.48, 0.62).lerp(Color(0.96, 0.68, 0.22), smoothstep(Luces.OSCURO, Luces.CLARO, luz))
		draw_rect(Rect2(b.position, Vector2(b.size.x * clampf(luz, 0.04, 1.0), b.size.y)), col)
	draw_line(Vector2(b.position.x + b.size.x * Luces.OSCURO, b.position.y), Vector2(b.position.x + b.size.x * Luces.OSCURO, b.end.y), Color(1, 1, 1, 0.6), 1.0)
	draw_rect(b, TINTA, false, 1.5)
	var e := comando.texto_estado()
	if alerta > 0.05:
		e = "¡lo están viendo!"
	var tam := 16
	while fuente.get_string_size(e, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > 156.0 and tam > 11:
		tam -= 1
	draw_string(fuente, Vector2(x, 114), e, HORIZONTAL_ALIGNMENT_LEFT, 158, tam, ROJO if alerta > 0.05 else TINTA)
	var pr := comando.progreso_accion()
	if pr >= 0.0:
		var p := Rect2(13, 108, 102, 8)
		draw_rect(p.grow(1.5), TINTA)
		draw_rect(Rect2(p.position, Vector2(p.size.x * clampf(pr, 0.0, 1.0), p.size.y)), Color(0.93, 0.68, 0.2))


func _corazon(c: Vector2, lleno: bool) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(c + Vector2(16.0 * pow(sin(a), 3.0), -(13.0 * cos(a) - 5.0 * cos(2 * a) - 2.0 * cos(3 * a) - cos(4 * a))) * 0.52)
	if lleno:
		draw_colored_polygon(pts, Color(0.72, 0.13, 0.10))
	pts.append(pts[0])
	draw_polyline(pts, TINTA, 1.8, true)
