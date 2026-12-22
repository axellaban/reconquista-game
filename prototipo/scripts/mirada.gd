class_name Mirada
extends SkeletonModifier3D
## Gira cuello y cabeza hacia lo que le llama la atención, encima de la animación que esté corriendo.

const LADO := deg_to_rad(68.0)
const ALTURA := deg_to_rad(32.0)

var fuente := Callable()          # devuelve un Vector3 (mundo) o null
var _cuello := -1
var _cabeza := -1
var _ang := Vector2.ZERO
var _peso := 0.0


func _ready() -> void:
	var e := get_skeleton()
	_cuello = e.find_bone("DEF-neck")
	_cabeza = e.find_bone("DEF-head")


func _process_modification_with_delta(delta: float) -> void:
	var e := get_skeleton()
	if _cabeza < 0 or not fuente.is_valid():
		return
	var meta: Variant = fuente.call()
	var pide := 0.0
	if meta != null:
		var o := e.get_bone_global_pose(_cabeza).origin
		var d := e.global_transform.affine_inverse() * (meta as Vector3) - o
		var plano := Vector2(d.x, d.z).length()
		var lado := atan2(d.x, d.z)
		if absf(lado) < LADO * 1.45 and plano > 0.3:
			_ang = _ang.lerp(Vector2(clampf(lado, -LADO, LADO), clampf(atan2(d.y, plano), -ALTURA, ALTURA)), clampf(delta * 6.0, 0.0, 1.0))
			pide = 1.0
	_peso = move_toward(_peso, pide, delta * 2.6)
	if _peso < 0.01:
		return
	var k := smoothstep(0.0, 1.0, _peso)
	for b: Array in [[_cuello, 0.4], [_cabeza, 0.6]]:
		var g := e.get_bone_global_pose(b[0])
		var r := Basis(Vector3.UP, _ang.x * b[1] * k) * Basis(Vector3.RIGHT, -_ang.y * b[1] * k)
		g.basis = r * g.basis
		e.set_bone_global_pose(b[0], g)
