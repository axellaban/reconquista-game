class_name Animal
extends Node3D
## Un animal con esqueleto: elige la marcha según la velocidad para que las patas no patinen.
## Mira a +Z, como los personajes.

## especie -> [[animación, velocidad a ritmo 1, hasta qué velocidad se usa], …]
const MARCHAS := {
	"caballo": [["Paso", 1.11, 2.3], ["Trote", 2.89, 4.6], ["Galope", 7.3, 99.0]],
	"perro": [["Paso", 0.53, 1.1], ["Correr", 3.95, 99.0]],
	"gato": [["Paso", 0.31, 0.8], ["Correr", 2.4, 99.0]],
	"gallina": [["Paso", 0.33, 0.6], ["Correr", 0.8, 99.0]],
	"rata": [["Correr", 0.7, 99.0]],
}
const UNA_VEZ := ["Encabritar"]

var especie := ""
var modelo: Node3D
var anim: AnimationPlayer
var esqueleto: Skeleton3D
var rumbo := 0.0
var _anim := ""


func armar(que: String) -> void:
	especie = que
	modelo = (load("res://assets/animales/%s.glb" % que) as PackedScene).instantiate()
	modelo.rotation_degrees.y = -90.0
	add_child(modelo)
	Estilo.aplicar_barco(modelo, true, true)
	anim = modelo.find_child("AnimationPlayer", true, false)
	esqueleto = modelo.find_child("Skeleton3D", true, false)
	for n in anim.get_animation_list():
		if not n in UNA_VEZ:
			anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR


func pose(nombre: String, ritmo := 1.0, mezcla := 0.25) -> void:
	if _anim != nombre:
		_anim = nombre
		anim.play(nombre, mezcla)
		if ritmo == 1.0 and not nombre in UNA_VEZ:
			anim.seek(randf() * anim.current_animation_length)
	anim.speed_scale = ritmo


## La marcha que corresponde a esa velocidad (o `quieto` si no se mueve).
func marchar(vel: float, quieto := "Quieto") -> void:
	if vel < 0.08:
		pose(quieto)
		return
	for m: Array in MARCHAS[especie]:
		if vel <= m[2]:
			pose(m[0], clampf(vel / m[1], 0.45, 2.4), 0.18)
			return


func girar_a(ang: float, delta: float, rapidez: float) -> void:
	rumbo = lerp_angle(rumbo, ang, clampf(delta * rapidez, 0.0, 1.0))
	rotation.y = rumbo


## Avanza hacia p. Devuelve true al llegar.
func avanzar(p: Vector3, vel: float, delta: float) -> bool:
	var d := Vector3(p.x - position.x, 0, p.z - position.z)
	if d.length() < maxf(vel * delta, 0.04):
		return true
	girar_a(atan2(d.x, d.z), delta, 7.0)
	position += d.normalized() * vel * delta
	return false
