class_name Plano
extends Control
## El plano de la manzana, dibujado a pluma desde el mapa de la misión. En el briefing cuenta
## el plan; durante la partida (M) marca a los propios, los faroles y lo que se sabe de los soldados.

const PAPEL := Color(0.90, 0.82, 0.65)
const TINTA := Color(0.19, 0.11, 0.06)
const ROJO := Color(0.64, 0.13, 0.10)
const AZUL := Color(0.16, 0.30, 0.46)
var juego: Node
var fuente: Font
var fuente_it: Font
var vivo := false            # durante la partida
var _k := 1.0
var _o := Vector2.ZERO
var _papel: Texture2D


func preparar(j: Node, f: Font, fi: Font, en_partida: bool, tam: Vector2) -> void:
	juego = j
	fuente = f
	fuente_it = fi
	vivo = en_partida
	custom_minimum_size = tam
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	var n := FastNoiseLite.new()
	n.frequency = 0.012
	n.fractal_octaves = 5
	var nt := NoiseTexture2D.new()
	nt.width = 512
	nt.height = 512
	nt.noise = n
	var g := Gradient.new()
	g.set_color(0, Color(0.80, 0.69, 0.49))
	g.set_color(1, Color(0.95, 0.89, 0.75))
	nt.color_ramp = g
	_papel = nt


func _process(_d: float) -> void:
	if visible:
		queue_redraw()


func _p(x: float, y: float) -> Vector2:
	return _o + Vector2(x, y) * _k


func _draw() -> void:
	var m: Mision = juego.mision
	draw_texture_rect(_papel, Rect2(Vector2.ZERO, size), false)
	_k = minf((size.x - 44.0) / m.ancho, (size.y - 74.0) / m.alto)
	_o = Vector2((size.x - m.ancho * _k) * 0.5, 52.0)
	var t := Time.get_ticks_msec() * 0.001
	# la luz de los faroles, aguada amarilla
	for f in juego.faroles:
		var c := _p(f.celda.x + 0.5, f.celda.y + 0.5)
		if f.encendido:
			for i in 5:
				draw_circle(c, _k * (1.4 + i * 0.95), Color(0.95, 0.66, 0.16, 0.10))
	# construcciones: aguada y rayado a pluma
	for y in m.alto:
		for x in m.ancho:
			var ch: String = m.sup(x, y)
			var r := Rect2(_p(x, y), Vector2(_k, _k))
			if m.techada(x, y):
				draw_rect(r, Color(0.66, 0.34, 0.22, 0.30) if y < 11 else Color(0.55, 0.45, 0.32, 0.24))
			if ch in "#W":
				draw_rect(r, Color(TINTA, 0.80 if ch == "#" else 0.45))
			elif ch == "c" or ch == "b":
				draw_rect(r.grow(-_k * 0.2), Color(TINTA, 0.55))
			elif ch == "p":
				draw_circle(r.get_center(), _k * 0.36, Color(0.64, 0.15, 0.11, 0.85))
			elif ch == "n":
				draw_line(r.get_center() + Vector2(-_k * 0.5, 0), r.get_center() + Vector2(_k * 0.4, 0), Color(TINTA, 0.9), _k * 0.28)
			elif ch == "A":
				draw_arc(r.get_center(), _k * 0.4, 0, TAU, 14, TINTA, 1.5)
			elif ch in "P" and (x + y) % 3 == 0:
				draw_line(r.position + r.size * 0.35, r.position + r.size * 0.55, Color(0.30, 0.38, 0.18, 0.6), 1.3)
	for i in range(0, m.ancho + m.alto, 1):
		if i >= 4 + 7 and i < 4 + 28 + 10:
			var a := Vector2(clampf(i - 7, 4, 32), 0)
			a.y = i - a.x
			var b := Vector2(clampf(i - 11, 4, 32), 0)
			b.y = i - b.x
			if a.y >= 7 and b.y <= 11:
				draw_line(_p(a.x, a.y), _p(b.x, b.y), Color(TINTA, 0.22), 1.0)
	_texto("RANCHERÍA", _p(18, 5.0), 26, Color(TINTA, 0.75), true)
	_texto("cuartel del 71º", _p(18, 6.6), 17, Color(TINTA, 0.65), true, fuente_it)
	_texto("Calle de la Ranchería", _p(26.5, 13.3), 17, Color(TINTA, 0.6), true, fuente_it)
	_texto("pulpería", _p(30.4, 17.1), 15, Color(TINTA, 0.75), true, fuente_it)
	# el objetivo: la cuadra
	var ob := Rect2(_p(11, 8), Vector2(4, 2) * _k)
	draw_rect(ob, Color(ROJO, 0.28 + 0.10 * sin(t * 3.0)))
	draw_rect(ob, ROJO, false, 2.5)
	_nota("la pólvora va acá abajo", ob.get_center() + Vector2(-_k * 6.2, -_k * 4.3), ob.get_center())
	# la casa alquilada y el túnel
	var z := m.zona_inicio
	var casa := Rect2(_p(z.position.x, z.position.y), Vector2(z.size) * _k)
	draw_rect(casa, Color(AZUL, 0.22))
	draw_rect(casa, AZUL, false, 2.5)
	_nota("casa alquilada: sótano", casa.get_center() + Vector2(-_k * 3.0, _k * 6.3), casa.get_center())
	var y0 := 18.0
	while y0 > 10.2:
		draw_line(_p(12, y0), _p(12, y0 - 0.45), AZUL, 3.0)
		y0 -= 0.85
	draw_colored_polygon(PackedVector2Array([_p(12, 9.7), _p(11.6, 10.6), _p(12.4, 10.6)]), AZUL)
	if vivo:
		for y in m.alto:
			for x in m.ancho:
				if m.sub(x, y) == "_":
					draw_rect(Rect2(_p(x + 0.15, y + 0.15), Vector2(_k, _k) * 0.7), Color(AZUL, 0.75))
	for i in juego.faroles.size():
		var f: Dictionary = juego.faroles[i]
		var c := _p(f.celda.x + 0.5, f.celda.y + 0.5)
		draw_circle(c, _k * 0.42, Color(1.0, 0.76, 0.25) if f.encendido else Color(0.30, 0.34, 0.42))
		draw_arc(c, _k * 0.42, 0, TAU, 16, TINTA, 1.8)
		if f.roto:
			draw_line(c - Vector2(_k, _k) * 0.4, c + Vector2(_k, _k) * 0.4, ROJO, 2.5)
	# soldados: puestos (briefing) o lo que ve la vigilancia de los vecinos
	for g in juego.guardias:
		if g.datos.tipo == "patrulla" and (not vivo or juego.orden_leida):
			var antes := Vector2.ZERO
			for pt in g.datos.puntos:
				var q := _p(pt.celda.x + 0.5, pt.celda.y + 0.5)
				if antes != Vector2.ZERO:
					draw_dashed_line(antes, q, Color(ROJO, 0.65), 1.8, 7.0)
				antes = q
		if not g.visible:
			continue
		var c := _p(g.global_position.x, g.global_position.z)
		if g.activo():
			var pts := PackedVector2Array([c])
			for i in 7:
				var a: float = g.mirada - 0.6 + 0.2 * i
				pts.append(c + Vector2(cos(a), sin(a)) * _k * 2.6)
			draw_colored_polygon(pts, Color(ROJO, 0.22))
		draw_circle(c, _k * 0.40, ROJO if g.activo() else Color(0.45, 0.38, 0.33))
		draw_arc(c, _k * 0.40, 0, TAU, 16, TINTA, 1.6)
		if g.oficial:
			draw_circle(c, _k * 0.17, Color(1.0, 0.85, 0.4))
	if juego.sereno:
		var c := _p(juego.sereno.global_position.x, juego.sereno.global_position.z)
		draw_circle(c, _k * 0.40, Color(0.80, 0.52, 0.14))
		draw_arc(c, _k * 0.40, 0, TAU, 16, TINTA, 1.6)
	for c in juego.comandos:
		var q := _p(c.global_position.x, c.global_position.z)
		draw_circle(q, _k * 0.50, AZUL)
		draw_arc(q, _k * 0.50, 0, TAU, 18, Color(0.96, 0.9, 0.76), 2.0)
		_texto("B" if c.perfil == "pocero" else "N", q + Vector2(0, 5), 14, Color(0.96, 0.9, 0.76), true)
	# título, rosa de los vientos y referencias
	_texto("Plano de la manzana de la Ranchería", Vector2(size.x * 0.5, 34), 25, TINTA, true)
	_rosa(Vector2(size.x - 42, 40), 21.0)
	var y := size.y - 13.0
	var x := 26.0
	for par in [[ROJO, "soldado"], [Color(0.80, 0.52, 0.14), "sereno"], [AZUL, "los nuestros"], [Color(1.0, 0.76, 0.25), "farol"]]:
		draw_circle(Vector2(x, y - 5), 6.0, par[0])
		draw_arc(Vector2(x, y - 5), 6.0, 0, TAU, 12, TINTA, 1.4)
		_texto(par[1], Vector2(x + 12, y), 16, TINTA, false)
		x += 34.0 + fuente.get_string_size(par[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	if vivo and not juego.orden_leida:
		_texto("Las rondas figuran en la orden de guardia del oficial.", Vector2(x + 8, y), 15, Color(TINTA, 0.7), false, fuente_it)
	draw_rect(Rect2(Vector2(7, 7), size - Vector2(14, 14)), Color(TINTA, 0.8), false, 2.0)
	draw_rect(Rect2(Vector2(12, 12), size - Vector2(24, 24)), Color(TINTA, 0.5), false, 1.0)


func _texto(s: String, p: Vector2, tam: int, c: Color, centrado: bool, f: Font = null) -> void:
	var fu := f if f else fuente
	if centrado:
		p.x -= fu.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x * 0.5
	draw_string(fu, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, c)


func _nota(s: String, donde: Vector2, hasta: Vector2) -> void:
	var an := fuente_it.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	donde.x = clampf(donde.x, an * 0.5 + 18.0, size.x - an * 0.5 - 18.0)
	var r := Rect2(donde - Vector2(an * 0.5 + 6, 15), Vector2(an + 12, 21))
	draw_line(donde, hasta, Color(TINTA, 0.8), 1.4, true)
	draw_circle(hasta, 3.0, TINTA)
	draw_rect(r, Color(0.96, 0.91, 0.78, 0.95))
	draw_rect(r, Color(TINTA, 0.6), false, 1.0)
	_texto(s, donde + Vector2(0, 2), 18, TINTA, true, fuente_it)


func _rosa(c: Vector2, r: float) -> void:
	for i in 4:
		var a := i * PI * 0.5 - PI * 0.5
		var d := Vector2(cos(a), sin(a))
		var l := d.orthogonal() * r * 0.22
		draw_colored_polygon(PackedVector2Array([c + d * r, c + l, c]), TINTA)
		draw_polyline(PackedVector2Array([c + d * r, c - l, c]), TINTA, 1.2)
	_texto("N", c + Vector2(0, -r - 2), 14, TINTA, true)
