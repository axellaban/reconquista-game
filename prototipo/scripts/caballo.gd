class_name Caballo
extends Animal
## El caballo de los dragones. Con jinete lo lleva él; suelto, dispara calle abajo y se queda pastando.

const ASIENTO := Vector3(0, 1.625, -0.06)      # la cadera del jinete, con el caballo parado

var _hueso := -1
var _asiento_esq := Transform3D()
var _camino := PackedVector3Array()
var _t_susto := -1.0
var _t_casco := 0.0


func preparar() -> void:
	armar("caballo")
	_hueso = esqueleto.find_bone("cuerpo")
	var a := esqueleto.global_transform.affine_inverse() * global_transform * Transform3D(Basis(), ASIENTO)
	_asiento_esq = esqueleto.get_bone_global_rest(_hueso).affine_inverse() * a
	pose("Quieto")


## Dónde va la cadera del jinete en este cuadro, siguiendo el lomo.
func asiento() -> Transform3D:
	return esqueleto.global_transform * esqueleto.get_bone_global_pose(_hueso) * _asiento_esq


func encabritar() -> void:
	_t_susto = 0.0
	_anim = ""
	pose("Encabritar", 1.0, 0.08)


func encabritado() -> bool:
	return _t_susto >= 0.0


func disparar(camino: PackedVector3Array) -> void:
	_camino = camino


func suelto_quieto() -> bool:
	return _t_susto < 0.0 and _camino.is_empty()


## Se ocupa solo cuando no lleva jinete.
func suelto(delta: float, juego: Node) -> void:
	if _t_susto >= 0.0:
		_t_susto += delta
		if _t_susto > 1.6:
			_t_susto = -1.0
		return
	if _camino.is_empty():
		marchar(0.0)
		return
	var resta := position.distance_to(_camino[_camino.size() - 1])
	var vel := clampf(resta * 1.3, 1.2, 6.2)
	if avanzar(_camino[0], vel, delta):
		_camino.remove_at(0)
	marchar(vel)
	cascos(delta, vel, juego)


## El golpe de los cascos, al compás de la marcha.
func cascos(delta: float, vel: float, juego: Node) -> void:
	if vel < 0.3:
		return
	_t_casco -= delta
	if _t_casco > 0.0:
		return
	_t_casco = clampf(0.44 / maxf(vel, 0.5), 0.115, 0.42)
	juego.sonido.efecto("casco_%d" % randi_range(1, 3), global_position, -5.0 if vel > 2.3 else -9.0, 0.10)
	if not juego.clima.escampa:
		juego.efectos.salpicar(global_position + global_transform.basis.z.normalized() * randf_range(-0.7, 0.7), 1.3 if vel < 2.3 else 2.1)
