class_name Ui
extends RefCounted
## Lenguaje visual de la interfaz: vidrio oscuro, texto claro, un solo acento ámbar y rojo solo para el peligro.

const TEXTO := Color(0.94, 0.955, 0.97)
const TENUE := Color(0.66, 0.70, 0.75)
const FONDO := Color(0.040, 0.052, 0.068)
const ACENTO := Color(0.965, 0.70, 0.30)
const PELIGRO := Color(0.96, 0.35, 0.24)
const CALMA := Color(0.55, 0.80, 0.66)
const PROPIO := Color(0.40, 0.74, 0.96)
const TINTE := 0.74

static var _vidrio: ShaderMaterial


static func caja(margen := 12, radio := 8, borde := true) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = Color(FONDO, TINTE)
	b.set_corner_radius_all(radio)
	b.corner_detail = 6
	b.set_content_margin_all(margen)
	if borde:
		b.border_color = Color(0.21, 0.24, 0.28, TINTE)
		b.set_border_width_all(1)
	return b


## Desenfoque de fondo: solo en PC, en el navegador alcanza con el tinte.
static func vidrio(c: CanvasItem) -> void:
	if not Entorno.moderno():
		return
	if _vidrio == null:
		_vidrio = ShaderMaterial.new()
		_vidrio.shader = preload("res://shaders/vidrio.gdshader")
		_vidrio.set_shader_parameter("tinte", TINTE)
	c.material = _vidrio


static func panel(margen := 12, radio := 8) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", caja(margen, radio))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vidrio(p)
	return p


static func boton(estado: String, principal := false) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.set_corner_radius_all(6)
	b.corner_detail = 6
	b.content_margin_left = 20
	b.content_margin_right = 20
	b.content_margin_top = 10
	b.content_margin_bottom = 10
	b.bg_color = Color(1, 1, 1, 0.075)
	match estado:
		"hover":
			b.bg_color = Color(1, 1, 1, 0.16)
		"pressed", "hover_pressed":
			b.bg_color = Color(ACENTO, 0.22)
			b.border_color = ACENTO
			b.set_border_width_all(1)
		"focus":
			b.draw_center = false
		"disabled":
			b.bg_color = Color(1, 1, 1, 0.03)
	if principal and estado in ["normal", "hover", "pressed"]:
		b.bg_color = {"normal": ACENTO, "hover": ACENTO.lightened(0.18), "pressed": ACENTO.darkened(0.12)}[estado]
	return b


static func retrato(perfil: String) -> Texture2D:
	return load("res://assets/ui/retrato_%s.png" % perfil)


## Rectángulo de esquinas redondas, para dibujar a mano.
static func redondo(c: CanvasItem, r: Rect2, radio: float, relleno: Color, borde := Color.TRANSPARENT, ancho := 0.0) -> void:
	var b := StyleBoxFlat.new()
	b.set_corner_radius_all(int(radio))
	b.corner_detail = 6
	b.bg_color = relleno
	b.draw_center = relleno.a > 0.0
	if ancho > 0.0:
		b.border_color = borde
		b.set_border_width_all(int(ancho))
	c.draw_style_box(b, r)
