class_name Plano
extends Control
## El mapa táctico de la manzana, dibujado desde el mapa de la misión. En el briefing cuenta
## el plan; durante la partida (M) marca a los propios, los faroles y lo que se sabe de los soldados.

const PAPEL := Color(0.050, 0.064, 0.082)
const TINTA := Color(0.80, 0.85, 0.90)
const ROJO := Ui.PELIGRO
const AZUL := Ui.PROPIO
var juego: Node
var fuente: Font
var fuente_it: Font
var vivo := false            # durante la partida
var _k := 1.0
var _o := Vector2.ZERO


func preparar(j: Node, f: Font, fi: Font, en_partida: bool, tam: Vector2) -> void:
	juego = j
	fuente = f
	fuente_it = fi
	vivo = en_partida
	custom_minimum_size = tam
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _process(_d: float) -> void:
	if visible:
		queue_redraw()


func _p(x: float, y: float) -> Vector2:
	return _o + Vector2(x, y) * _k


func _draw() -> void:
	var m: Mision = juego.mision
	Ui.redondo(self, Rect2(Vector2.ZERO, size), 10, PAPEL, Color(1, 1, 1, 0.09), 1.0)
	_k = minf((size.x - 44.0) / m.ancho, (size.y - 74.0) / m.alto)
	_o = Vector2((size.x - m.ancho * _k) * 0.5, 56.0)
	var t := Time.get_ticks_msec() * 0.001
	# cuadrícula y calles
	for x in range(0, m.ancho + 1, 4):
		draw_line(_p(x, 0), _p(x, m.alto), Color(1, 1, 1, 0.035), 1.0)
	for y in range(0, m.alto + 1, 4):
		draw_line(_p(0, y), _p(m.ancho, y), Color(1, 1, 1, 0.035), 1.0)
	# la luz de los faroles
	for f in juego.faroles:
		var c := _p(f.celda.x + 0.5, f.celda.y + 0.5)
		if f.encendido:
			for i in 5:
				draw_circle(c, _k * (1.4 + i * 0.95), Color(Ui.ACENTO, 0.055))
	# construcciones
	for y in m.alto:
		for x in m.ancho:
			var ch: String = m.sup(x, y)
			var r := Rect2(_p(x, y), Vector2(_k, _k))
			if m.techada(x, y):
				draw_rect(r, Color(0.90, 0.42, 0.34, 0.13) if y < 11 or not juego.guion.hay_campanas() else Color(0.62, 0.72, 0.82, 0.12))
			elif Entorno.de_dia and ch not in "~jqX#W":
				draw_rect(r, Color(0.72, 0.60, 0.40, 0.17))          # la playa
			if ch in "~jqX":
				draw_rect(r, Color(0.16, 0.30, 0.38, 0.55) if ch != "X" else Color(TINTA, 0.30))
				if ch == "j":
					for i in 3:
						var q := r.position + Vector2(_k * (0.2 + i * 0.3), _k * 0.85)
						draw_line(q, q + Vector2((i - 1) * _k * 0.12, -_k * 0.65), Color(0.55, 0.72, 0.42, 0.75), 1.2, true)
				elif ch == "q":
					draw_circle(r.get_center(), _k * 0.42, Color(0.45, 0.47, 0.50))
			if ch == "v":
				draw_line(r.get_center() + Vector2(0, _k * 0.6), r.get_center() - Vector2(0, _k * 1.1), TINTA, 2.0)
			if ch in "#W":
				for tr: Rect2 in m.partes_de_muro(x, y):
					draw_rect(Rect2(_p(tr.position.x, tr.position.y), tr.size * _k), Color(TINTA, 0.55 if ch == "#" else 0.30))
			elif ch == "c" or ch == "b":
				draw_rect(r.grow(-_k * 0.2), Color(TINTA, 0.55))
			elif ch == "p":
				draw_circle(r.get_center(), _k * 0.36, Color(Ui.PELIGRO, 0.8))
			elif ch == "n":
				draw_line(r.get_center() + Vector2(-_k * 0.5, 0), r.get_center() + Vector2(_k * 0.4, 0), Color(TINTA, 0.9), _k * 0.28)
			elif ch == "A":
				draw_arc(r.get_center(), _k * 0.4, 0, TAU, 14, TINTA, 1.5)
			elif ch in "P" and (x + y) % 3 == 0:
				draw_line(r.position + r.size * 0.35, r.position + r.size * 0.55, Color(0.5, 0.7, 0.45, 0.35), 1.3)
	for r: Array in juego.guion.rotulos_plano():
		_texto(r[0], _p(r[1], r[2]), r[3], Color(TINTA, r[4]), true, Letra.rotulo() if r[0] == String(r[0]).to_upper() else null)
	juego.guion.dibujar_plano(self)
	if vivo:
		for y in m.alto:
			for x in m.ancho:
				if m.sub(x, y) == "_":
					draw_rect(Rect2(_p(x + 0.15, y + 0.15), Vector2(_k, _k) * 0.7), Color(AZUL, 0.75))
	for i in juego.faroles.size():
		var f: Dictionary = juego.faroles[i]
		var c := _p(f.celda.x + 0.5, f.celda.y + 0.5)
		draw_circle(c, _k * 0.42, Ui.ACENTO if f.encendido else Color(0.30, 0.34, 0.42))
		if f.roto:
			draw_line(c - Vector2(_k, _k) * 0.4, c + Vector2(_k, _k) * 0.4, ROJO, 2.5)
	# soldados: puestos (briefing) o lo que ve la vigilancia de los vecinos
	for g in juego.guardias:
		if g.datos.tipo == "patrulla" and (not vivo or juego.orden_leida or g.escuchado):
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
		draw_circle(c, _k * 0.40, ROJO if g.activo() else Color(0.40, 0.42, 0.46))
		if g.oficial:
			draw_circle(c, _k * 0.17, Color(1.0, 0.85, 0.4))
	if juego.sereno:
		var c := _p(juego.sereno.global_position.x, juego.sereno.global_position.z)
		draw_circle(c, _k * 0.40, Color(0.86, 0.62, 0.30))
	for c in juego.comandos:
		var q := _p(c.global_position.x, c.global_position.z)
		draw_circle(q, _k * 0.50, AZUL)
		_texto({"pocero": "B", "pulpera": "R"}.get(c.perfil, "N"), q + Vector2(0, 5), 14, PAPEL, true, Letra.negrita())
	# título, rosa de los vientos y referencias
	_texto(juego.guion.titulo_plano(), Vector2(24, 36), 15, Ui.ACENTO, false, Letra.rotulo())
	_rosa(Vector2(size.x - 34, 32), 12.0)
	var y := size.y - 13.0
	var x := 26.0
	for par in ([[ROJO, "soldado"], [Color(0.86, 0.62, 0.30), "sereno"], [AZUL, "los nuestros"], [Ui.ACENTO, "farol"]] if juego.sereno else [[ROJO, "soldado o lancha" if juego.guion.hay_sigilo() else "por dónde vienen"], [AZUL, "los nuestros"]]):
		draw_circle(Vector2(x, y - 5), 5.0, par[0], true, -1.0, true)
		_texto(par[1], Vector2(x + 12, y), 14, Color(TINTA, 0.8), false)
		x += 34.0 + fuente.get_string_size(par[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	if vivo and not juego.orden_leida and juego.guion.hay_sigilo():
		_texto("Las rondas figuran en la orden de guardia del oficial.", Vector2(x + 8, y), 14, Color(TINTA, 0.6), false)


func _texto(s: String, p: Vector2, tam: int, c: Color, centrado: bool, f: Font = null) -> void:
	var fu := f if f else fuente
	if centrado:
		p.x -= fu.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x * 0.5
	draw_string(fu, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, c)


func _nota(s: String, donde: Vector2, hasta: Vector2) -> void:
	var an := Letra.negrita().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	donde.x = clampf(donde.x, an * 0.5 + 18.0, size.x - an * 0.5 - 18.0)
	var r := Rect2(donde - Vector2(an * 0.5 + 10, 16), Vector2(an + 20, 25))
	draw_line(donde, hasta, Color(TINTA, 0.7), 1.2, true)
	draw_circle(hasta, 3.0, TINTA, true, -1.0, true)
	Ui.redondo(self, r, 6, Color(0.10, 0.125, 0.155, 0.96), Color(1, 1, 1, 0.16), 1.0)
	_texto(s, donde + Vector2(0, 2), 14, TINTA, true, Letra.negrita())


func _rosa(c: Vector2, r: float) -> void:
	for i in 4:
		var a := i * PI * 0.5 - PI * 0.5
		var d := Vector2(cos(a), sin(a))
		var l := d.orthogonal() * r * 0.22
		draw_colored_polygon(PackedVector2Array([c + d * r, c + l, c]), TINTA)
		draw_polyline(PackedVector2Array([c + d * r, c - l, c]), TINTA, 1.2)
	_texto("N", c + Vector2(0, -r - 2), 14, TINTA, true)
