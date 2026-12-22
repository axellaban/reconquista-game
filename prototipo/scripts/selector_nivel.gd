class_name SelectorNivel
extends Control
## La casa cortada como en un plano de arquitecto: azoteas, calle y sótano. Muestra qué nivel
## se está mirando, dónde está cada comando y cuántos soldados hay; un clic cambia de nivel.

const TINTA := Color(0.17, 0.10, 0.06)
const PAPEL := Color(0.95, 0.89, 0.77)
const ORO := Color(0.86, 0.55, 0.12)
const NIVELES := [Mision.Capa.AZOTEA, Mision.Capa.SUPERFICIE, Mision.Capa.SUBSUELO]
const NOMBRES := {Mision.Capa.AZOTEA: "Azoteas", Mision.Capa.SUPERFICIE: "Calle y casas", Mision.Capa.SUBSUELO: "Sótano y túnel"}
const ALTO := 58.0

var juego: Node
var fuente: Font
var _retratos := {}
var _sobre := -9


func preparar(j: Node, f: Font) -> void:
	juego = j
	fuente = f
	custom_minimum_size = Vector2(226, ALTO * 3 + 8)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = "Nivel que se ve  [Tab]"
	for c in j.comandos:
		_retratos[c] = load("res://assets/ui/retrato_%s.png" % c.perfil)
	mouse_exited.connect(func(): _sobre = -9)


func _process(_d: float) -> void:
	queue_redraw()


func _nivel_en(p: Vector2) -> int:
	return NIVELES[clampi(int((p.y - 4.0) / ALTO), 0, 2)]


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_sobre = _nivel_en(e.position)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		juego.poner_nivel(_nivel_en(e.position))
		accept_event()


func _draw() -> void:
	var an := size.x
	draw_rect(Rect2(Vector2.ZERO, size), PAPEL)
	for i in 3:
		_banda(NIVELES[i], Rect2(4, 4 + i * ALTO, an - 8, ALTO))
	draw_rect(Rect2(Vector2.ZERO, size), TINTA, false, 2.5)


func _banda(n: int, r: Rect2) -> void:
	var activa: bool = juego.nivel_vista == n
	var fondo := {Mision.Capa.AZOTEA: Color(0.36, 0.44, 0.62), Mision.Capa.SUPERFICIE: Color(0.93, 0.84, 0.66), Mision.Capa.SUBSUELO: Color(0.40, 0.27, 0.17)}
	draw_rect(r, fondo[n])
	var y := r.end.y
	match n:
		Mision.Capa.AZOTEA:
			# pretil, chimenea y luna
			draw_circle(r.position + Vector2(r.size.x - 20, 16), 7.0, Color(0.98, 0.95, 0.80))
			draw_rect(Rect2(r.position.x, y - 9, r.size.x, 9), Color(0.80, 0.42, 0.26))
			for x in [r.position.x, r.end.x - 7]:
				draw_rect(Rect2(x, y - 18, 7, 18), Color(0.95, 0.90, 0.80))
				draw_rect(Rect2(x, y - 18, 7, 18), TINTA, false, 1.2)
			draw_line(Vector2(r.position.x, y - 9), Vector2(r.end.x, y - 9), TINTA, 1.5)
		Mision.Capa.SUPERFICIE:
			# muros, puerta y ventana
			for x in [r.position.x, r.end.x - 7]:
				draw_rect(Rect2(x, r.position.y, 7, r.size.y), Color(0.97, 0.94, 0.86))
				draw_rect(Rect2(x, r.position.y, 7, r.size.y), TINTA, false, 1.2)
			draw_rect(Rect2(r.end.x - 34, y - 36, 18, 32), Color(0.20, 0.36, 0.34))
			draw_rect(Rect2(r.end.x - 34, y - 36, 18, 32), TINTA, false, 1.5)
			draw_rect(Rect2(r.position.x, y - 4, r.size.x, 4), Color(0.62, 0.34, 0.22))
		Mision.Capa.SUBSUELO:
			# tierra con piedras y un hueco de túnel
			for k in 9:
				var p := r.position + Vector2(12 + fmod(k * 53.0, r.size.x - 24), 9 + fmod(k * 31.0, r.size.y - 16))
				draw_circle(p, 2.5 + k % 3, Color(0.52, 0.38, 0.26))
			draw_rect(Rect2(r.end.x - 62, y - 30, 62, 26), Color(0.16, 0.10, 0.07))
			for x in [r.end.x - 58, r.end.x - 32, r.end.x - 8]:
				draw_line(Vector2(x, y - 30), Vector2(x, y - 4), Color(0.66, 0.46, 0.27), 3.0)
	if not activa:
		draw_rect(r, Color(0.10, 0.09, 0.13, 0.30 if _sobre == n else 0.50))
	# nombre
	var claro: bool = n != Mision.Capa.SUPERFICIE or not activa
	var pos := r.position + Vector2(14, 19)
	draw_string_outline(fuente, pos, NOMBRES[n], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 5, TINTA if claro else Color(1, 0.96, 0.86))
	draw_string(fuente, pos, NOMBRES[n], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(1, 0.96, 0.86) if claro else TINTA)
	# quiénes están
	var x := r.position.x + 14
	for c in juego.comandos:
		if c.capa() == n:
			var q := Rect2(x, r.position.y + 25, 28, 28)
			draw_rect(q, Color(0.86, 0.78, 0.60))
			var t: Texture2D = _retratos[c]
			draw_texture_rect_region(t, q, Rect2(t.get_size() * Vector2(0.18, 0.22), t.get_size() * 0.64))
			draw_rect(q, ORO if c == juego.seleccionado else TINTA, false, 3.0 if c == juego.seleccionado else 1.5)
			x += 34
	var soldados := 0
	for g in juego.guardias:
		if g.activo() and Mision.mundo_a_celda(g.global_position).z == n:
			soldados += 1
	if soldados > 0:
		var p := Vector2(r.position.x + 94, r.position.y + 40)
		draw_circle(p, 6.5, Color(0.80, 0.14, 0.10))
		draw_circle(p, 6.5, TINTA, false, 1.5)
		_texto(p + Vector2(11, 6), "× %d" % soldados, 17)
	if activa:
		draw_rect(r.grow(-1.5), ORO, false, 4.0)


func _texto(p: Vector2, t: String, tam: int) -> void:
	draw_string_outline(fuente, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 5, TINTA)
	draw_string(fuente, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(1, 0.96, 0.86))
