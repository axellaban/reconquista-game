class_name Canon
extends Node3D
## Cañón de campaña. Bautista lo carga, lo gira y dispara: el de los ingleses tiene un solo tiro a mano; el de la Defensa, tres.

const ALCANCE := 30.0
const RADIO := 2.6
const ESCALA := 0.8
const MEDIAS := Vector2(1.55, 0.54)      # medio largo (cureña y caño) y medio ancho: por ahí no se pasa
const GIRO := deg_to_rad(38.0)

var juego: Node
var celda := Vector2i.ZERO
var gastado := false
var tiros := 1
var recarga := 0.0                       # lo que tarda en cargarse de nuevo, si le quedan tiros
var espera := 0.0
var _retroceso := 0.0
var _modelo: Node3D


func preparar(j: Node, c: Vector2i) -> void:
	juego = j
	celda = c
	position = Mision.celda_a_mundo(Vector3i(c.x, c.y, Mision.Capa.SUPERFICIE)) + Vector3(0, 0, -0.1)
	_modelo = (load("res://assets/piezas/canon.glb") as PackedScene).instantiate()
	_modelo.rotation.y = PI * 0.5            # el caño del modelo mira a +Z; acá el frente es +X
	_modelo.scale = Vector3.ONE * ESCALA
	add_child(_modelo)
	for n in _modelo.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			mi.set_surface_override_material(i, Estilo.material_foto(mi.mesh.surface_get_material(i)))
	rotation.y = PI       # la boca hacia el oeste, a lo largo de la calle
	ocupar()


func ocupar() -> void:
	juego.nav.estorbo(self, position, MEDIAS, rotation.y)


## Dónde se para el que lo sirve: atrás de la culata, y gira con él.
func puesto_artillero() -> Vector3:
	var atras := -global_basis.x
	return position + atras * (MEDIAS.x + 0.42) + global_basis.z * 0.25


func rumbo_a(p: Vector3) -> float:
	return atan2(-(p.z - position.z), p.x - position.x)


## Gira hacia el blanco. Devuelve true cuando ya apunta.
func apuntar(p: Vector3, delta: float) -> bool:
	var r := rumbo_a(p)
	var dif := angle_difference(rotation.y, r)
	rotation.y += clampf(dif, -GIRO * delta, GIRO * delta)
	return absf(dif) < 0.02


## Hasta dónde llega la bala: el blanco, o la primera pared.
func impacto(p: Vector3) -> Vector3:
	var a := Vector2(position.x, position.z)
	var b := Vector2(p.x, p.z)
	var largo := minf(a.distance_to(b), ALCANCE)
	var dir := (b - a).normalized()
	var d := 0.9
	while d < largo:
		var q := a + dir * d
		if juego.mision.bloquea_vision(Mision.Capa.SUPERFICIE, floori(q.x), floori(q.y)):
			d -= 0.35
			break
		d += 0.2
	var f := a + dir * minf(d, largo)
	return Vector3(f.x, 0.0, f.y)


func disparar(p: Vector3) -> void:
	tiros -= 1
	gastado = tiros <= 0
	espera = recarga
	ocupar()
	var fin := impacto(p)
	var dir := (fin - position).normalized()
	var boca := position + dir * 1.62 + Vector3(0, 0.86, 0)
	juego.efectos.disparo(boca, fin + Vector3(0, 0.6, 0))
	juego.efectos.disparo(boca + dir * 0.3, fin + Vector3(0, 0.6, 0))
	juego.sonido.efecto("explosion", position, 2.0, 0.05)
	juego.camara.sacudir(0.7)
	_retroceso = 0.65
	juego.efectos.bala_de_canon(boca, fin, func(): juego.detonar(fin, RADIO, 0.55))


func _process(delta: float) -> void:
	espera = maxf(0.0, espera - delta)
	_retroceso = move_toward(_retroceso, 0.0, delta * 0.8)
	_modelo.position.x = -_retroceso
