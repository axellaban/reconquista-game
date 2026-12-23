class_name MarcasNivel
extends Control
## Carteles sobre el mundo: a dónde lleva cada escalera y quién está en otro nivel.

const TINTA := Ui.FONDO
const PAPEL := Ui.TEXTO
const ORO := Ui.ACENTO

var juego: Node
var fuente: Font
var enlaces: Array = []          # {desde: Vector3i, hasta: Vector3i, texto}
var _cajas: Array = []           # [Rect2, enlace] de lo dibujado en este cuadro
var _retratos := {}
var _t_titulo := 0.0
var _titulo := ""


func preparar(j: Node, f: Font) -> void:
	juego = j
	fuente = f
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in j.comandos:
		_retratos[c] = load("res://assets/ui/retrato_%s.png" % c.perfil)
	var S := Mision.Capa.SUPERFICIE
	for e in j.mision.escaleras:
		var a := Vector3i(e[0].x, e[0].y, S)
		var b := Vector3i(e[1].x, e[1].y, Mision.Capa.AZOTEA)
		enlaces.append({"desde": a, "hasta": b, "texto": "A la azotea"})
		enlaces.append({"desde": b, "hasta": a, "texto": "Al patio"})
	for t in j.mision.trampillas:
		var a := Vector3i(t.x, t.y, S)
		var b := Vector3i(t.x, t.y, Mision.Capa.SUBSUELO)
		enlaces.append({"desde": a, "hasta": b, "texto": "Al sótano"})
		var salida := a
		for s: Array in j.mision.subidas:
			if s[0] == b:
				salida = s[1]
		enlaces.append({"desde": b, "hasta": salida, "texto": "A la casa"})


func anunciar(n: int) -> void:
	_titulo = SelectorNivel.NOMBRES[n]
	_t_titulo = 1.5


func enlace_en(p: Vector2) -> Dictionary:
	for c in _cajas:
		if (c[0] as Rect2).grow(3.0).has_point(p):
			return c[1]
	return {}


## La escalera de mano que está bajo el mouse (no hace falta acertarle al cartel).
func escalera_en(p: Vector2) -> Dictionary:
	for e in enlaces:
		if e.desde.z != juego.nivel_vista or e.hasta.z == Mision.Capa.SUBSUELO or e.desde.z == Mision.Capa.SUBSUELO:
			continue
		var abajo: Vector3i = e.desde if e.desde.z < e.hasta.z else e.hasta
		var arriba: Vector3i = e.hasta if e.desde.z < e.hasta.z else e.desde
		var pie := Mision.celda_a_mundo(abajo)
		var d := Vector3(arriba.x - abajo.x, 0, arriba.y - abajo.y)
		var a: Vector2 = juego.camara.a_pantalla(pie + d * 0.3 + Vector3(0, 0.7, 0))
		var b: Vector2 = juego.camara.a_pantalla(pie + d * 0.6 + Vector3(0, Mision.ALTURA[Mision.Capa.AZOTEA] + 0.4, 0))
		if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < 14.0:
			return e
	return {}


func _process(delta: float) -> void:
	_t_titulo = maxf(0.0, _t_titulo - delta / maxf(Engine.time_scale, 0.01))
	queue_redraw()


func _draw() -> void:
	_cajas.clear()
	if not juego.empezado or juego.terminado or juego.fase != "juego":
		return
	var pantalla := Rect2(Vector2.ZERO, size).grow(40.0)
	var raton := get_viewport().get_mouse_position()
	for e in enlaces:
		if e.desde.z != juego.nivel_vista:
			continue
		var p: Vector2 = juego.camara.a_pantalla(Mision.celda_a_mundo(e.desde) + Vector3(0, 1.0, 0))
		if not pantalla.has_point(p):
			continue
		var an := Letra.negrita().get_string_size(e.texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var r := Rect2(p - Vector2((an + 40) * 0.5, 40), Vector2(an + 40, 26))
		_cajas.append([r, e])
		var sobre := r.grow(3.0).has_point(raton)
		draw_line(p + Vector2(0, -14), p + Vector2(0, 8), Color(PAPEL, 0.55), 1.2, true)
		draw_circle(p + Vector2(0, 9), 3.0, PAPEL, true, -1.0, true)
		Ui.redondo(self, r, 13, ORO if sobre else Color(TINTA, 0.80), Color(1, 1, 1, 0.16), 1.0)
		_flecha(r.position + Vector2(15, 13), e.hasta.z > e.desde.z, 5.0, TINTA if sobre else ORO)
		draw_string(Letra.negrita(), r.position + Vector2(27, 18), e.texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, TINTA if sobre else PAPEL)
	for u in juego.ocultos_por_nivel():
		if u is Fusilero:
			continue                  # van de a docenas: la bandera de la columna ya dice dónde están
		_ficha_oculta(u, pantalla)
	if _t_titulo > 0.0:
		var a := minf(clampf(_t_titulo * 2.5, 0.0, 1.0), clampf((1.5 - _t_titulo) * 6.0, 0.0, 1.0))
		var an := Letra.titulo().get_string_size(_titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
		var p := Vector2((size.x - an) * 0.5, size.y * 0.30)
		draw_string_outline(Letra.titulo(), p, _titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, 10, Color(TINTA, a * 0.55))
		draw_string(Letra.titulo(), p, _titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(PAPEL, a))


## Alguien que está más arriba o más abajo de lo que se mira: ficha con flecha y plomada al nivel visible.
func _ficha_oculta(u: Node3D, pantalla: Rect2) -> void:
	var capa := Mision.mundo_a_celda(u.global_position).z
	var arriba: bool = capa > juego.nivel_vista
	var piso: Vector2 = juego.camara.a_pantalla(Vector3(u.global_position.x, Mision.ALTURA[juego.nivel_vista], u.global_position.z))
	if not pantalla.has_point(piso):
		return
	var c := piso + Vector2(0, -34)
	draw_line(piso, c, Color(PAPEL, 0.7), 1.6)
	draw_set_transform(piso, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 7.0, Color(PAPEL, 0.8), false, 1.6)
	draw_set_transform(Vector2.ZERO)
	if u in _retratos:
		var q := Rect2(c - Vector2(17, 30), Vector2(34, 34))
		Ui.redondo(self, q.grow(3), 9, Color(TINTA, 0.85), ORO if u in juego.grupo else Color(1, 1, 1, 0.25), 2.0)
		var t: Texture2D = _retratos[u]
		draw_texture_rect_region(t, q, Rect2(t.get_size() * Vector2(0.10, 0.06), t.get_size() * 0.80))
		_globo(Vector2(q.end.x, q.position.y + 4), arriba, Ui.PROPIO.darkened(0.35))
	else:
		_globo(c, arriba, Ui.PELIGRO.darkened(0.15) if u is Guardia else Color(0.80, 0.52, 0.14))


func _globo(p: Vector2, arriba: bool, color: Color) -> void:
	draw_circle(p, 9.0, color, true, -1.0, true)
	_flecha(p, arriba, 5.0, PAPEL)


func _flecha(p: Vector2, arriba: bool, k: float, color: Color) -> void:
	var s := -1.0 if arriba else 1.0
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, s * k), p + Vector2(k, 0), p + Vector2(-k, 0)]), color)
	draw_rect(Rect2(p + Vector2(-k * 0.38, 0.0 if arriba else -k * 0.9), Vector2(k * 0.76, k * 0.9)), color)
