class_name Bicho
extends Animal
## Gallinas, gatos y ratas: andan en lo suyo y escapan de quien se les viene encima.
## Las gallinas cacarean si las corren, y eso se oye: por un patio se pasa agachado o despacio.

const DATOS := {      # paseo, huida, a qué distancia se asustan, pausa mínima y máxima
	"gallina": {"paseo": 0.32, "huida": 2.1, "susto": 1.5, "pausa": [1.5, 6.0], "radio": 3.0},
	"gato": {"paseo": 0.55, "huida": 3.6, "susto": 2.2, "pausa": [6.0, 18.0], "radio": 5.0},
	"rata": {"paseo": 1.7, "huida": 2.6, "susto": 2.4, "pausa": [2.0, 9.0], "radio": 5.0},
}
const RUIDO_GALLINA := 5.5

var juego: Node
var capa := 0
var _casa := Vector3.ZERO
var _meta := Vector3.ZERO
var _yendo := false
var _huye := false
var _t := 0.0
var _t_ruido := 0.0
var _quieto := "Quieto"


func preparar(j: Node, que: String, celda: Vector3i) -> void:
	juego = j
	capa = celda.z
	position = Mision.celda_a_mundo(celda) + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3))
	if not _libre(position):
		position = juego.nav.acomodar("aguatero", position)
	_casa = position
	armar(que)
	rumbo = randf() * TAU
	rotation.y = rumbo
	_t = randf_range(0.5, 5.0)
	_elegir_pose()


func _elegir_pose() -> void:
	_quieto = ["Quieto", "Sentado", "Sentado", "Dormir"].pick_random() if especie == "gato" else "Quieto"


func _libre(p: Vector3) -> bool:
	var c := Mision.mundo_a_celda(p)
	return juego.mision.transitable(capa, c.x, c.y, "") and juego.nav._sin_cosas("persona", capa, Vector2(p.x, p.z))


func _camino_libre(a: Vector3, b: Vector3) -> bool:
	var n := int(ceil(a.distance_to(b) / 0.3))
	for i in range(1, n + 1):
		if not _libre(a.lerp(b, float(i) / n)):
			return false
	return true


## Un punto a donde ir: cerca de su lugar, o lejos de quien lo asusta.
func _buscar_meta(huir_de: Variant) -> bool:
	var r: float = DATOS[especie].radio
	for i in 14:
		var p: Vector3
		if huir_de != null:
			var d: Vector3 = position - huir_de
			var ang := atan2(d.x, d.z) + randf_range(-1.1, 1.1) * (0.4 + i * 0.1)
			p = position + Vector3(sin(ang), 0, cos(ang)) * randf_range(1.6, 3.4)
		else:
			p = _casa + Vector3(randf_range(-r, r), 0, randf_range(-r, r))
		if _camino_libre(position, p):
			_meta = p
			return true
	return false


func _process(delta: float) -> void:
	_t -= delta
	_t_ruido -= delta
	var d: Dictionary = DATOS[especie]
	if not _huye:
		var quien: Variant = _quien_asusta(d.susto)
		if quien != null and _buscar_meta(quien):
			_huye = true
			_yendo = true
			_gritar()
	if _yendo:
		var vel: float = d.huida if _huye else d.paseo
		if avanzar(_meta, vel, delta):
			_yendo = false
			_huye = false
			_t = randf_range(d.pausa[0], d.pausa[1])
			_elegir_pose()
		else:
			marchar(vel)
		return
	marchar(0.0, _quieto)
	if _t <= 0.0:
		_t = 2.0
		_yendo = _buscar_meta(null)


## La posición de alguien que se acerca lo bastante rápido como para espantarlo.
func _quien_asusta(radio: float) -> Variant:
	for u: Unidad in juego.comandos + juego.guardias:
		if absf(u.global_position.y - position.y) > 1.0 or not u.moviendose():
			continue
		var r := radio * (1.5 if u.corriendo else 1.0) * (0.35 if u.agachado else 1.0)
		if Vector2(u.global_position.x - position.x, u.global_position.z - position.z).length() < r:
			return u.global_position
	return null


func _gritar() -> void:
	if _t_ruido > 0.0:
		return
	_t_ruido = 5.0
	match especie:
		"gallina":
			juego.sonido.efecto("cacareo", position, -4.0, 0.12)
			if juego.empezado and not juego.terminado:
				juego.emitir_ruido(position, RUIDO_GALLINA, "gallina", false)
		"gato":
			juego.sonido.efecto("maullido", position, -8.0, 0.12)
