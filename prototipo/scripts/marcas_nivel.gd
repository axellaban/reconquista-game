class_name MarcasNivel
extends Control
## Carteles sobre el mundo: a dónde lleva cada escalera y quién está en otro nivel.

const TINTA := Color(0.13, 0.08, 0.05)
const PAPEL := Color(0.97, 0.91, 0.78)
const ORO := Color(0.95, 0.66, 0.18)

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
		enlaces.append({"desde": b, "hasta": a, "texto": "A la casa"})


func anunciar(n: int) -> void:
	_titulo = SelectorNivel.NOMBRES[n]
	_t_titulo = 1.5


func enlace_en(p: Vector2) -> Dictionary:
	for c in _cajas:
		if (c[0] as Rect2).grow(3.0).has_point(p):
			return c[1]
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
		var an := fuente.get_string_size(e.texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		var r := Rect2(p - Vector2((an + 38) * 0.5, 40), Vector2(an + 38, 26))
		_cajas.append([r, e])
		var sobre := r.grow(3.0).has_point(raton)
		draw_line(p + Vector2(0, -14), p + Vector2(0, 8), Color(PAPEL, 0.75), 2.0)
		draw_circle(p + Vector2(0, 9), 3.5, PAPEL)
		draw_rect(r, ORO if sobre else Color(TINTA, 0.86))
		draw_rect(r, PAPEL if sobre else ORO, false, 1.6)
		_flecha(r.position + Vector2(15, 13), e.hasta.z > e.desde.z, 7.0, TINTA if sobre else ORO)
		draw_string(fuente, r.position + Vector2(29, 19), e.texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, TINTA if sobre else PAPEL)
	for u in juego.ocultos_por_nivel():
		_ficha_oculta(u, pantalla)
	if _t_titulo > 0.0:
		var a := minf(clampf(_t_titulo * 2.5, 0.0, 1.0), clampf((1.5 - _t_titulo) * 6.0, 0.0, 1.0))
		var an := fuente.get_string_size(_titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
		var p := Vector2((size.x - an) * 0.5, size.y * 0.30)
		draw_string_outline(fuente, p, _titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, 12, Color(TINTA, a * 0.9))
		draw_string(fuente, p, _titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color(PAPEL, a))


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
		var q := Rect2(c - Vector2(19, 30), Vector2(34, 34))
		draw_rect(q, Color(0.86, 0.78, 0.60))
		var t: Texture2D = _retratos[u]
		draw_texture_rect_region(t, q, Rect2(t.get_size() * Vector2(0.18, 0.22), t.get_size() * 0.64))
		draw_rect(q, ORO if u in juego.grupo else TINTA, false, 3.0)
		_globo(Vector2(q.end.x, q.position.y + 4), arriba, Color(0.24, 0.52, 0.72))
	else:
		_globo(c, arriba, Color(0.78, 0.15, 0.10) if u is Guardia else Color(0.80, 0.52, 0.14))


func _globo(p: Vector2, arriba: bool, color: Color) -> void:
	draw_circle(p, 10.0, color)
	draw_circle(p, 10.0, TINTA, false, 1.8)
	_flecha(p, arriba, 5.0, PAPEL)


func _flecha(p: Vector2, arriba: bool, k: float, color: Color) -> void:
	var s := -1.0 if arriba else 1.0
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, s * k), p + Vector2(k, 0), p + Vector2(-k, 0)]), color)
	draw_rect(Rect2(p + Vector2(-k * 0.38, 0.0 if arriba else -k * 0.9), Vector2(k * 0.76, k * 0.9)), color)
