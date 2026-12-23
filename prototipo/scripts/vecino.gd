class_name Vecino
extends Unidad
## Gente del barrio en la azotea: tira tejas cuando se lo piden, se agacha si le apuntan y festeja si ganan.

const SUELTA := 0.60                # a los cuántos segundos de la animación sale la teja

var meta := Vector3.ZERO
var frente := Vector3(0, 0, 1)
var cubierto := 0.0
var festeja := false
var herido := false
var _tiros: Array = []              # [segundos que faltan, blanco, al pegar]
var _ocupado := 0.0
var _t_ida := 0.0


func libre() -> bool:
	return _tiros.is_empty() and _ocupado <= 0.0 and not herido and global_position.distance_to(meta) < 0.1


func ocupa_lugar() -> bool:
	return false


func tirar(blancos: Array, demora: float, al_pegar: Callable) -> void:
	for i in blancos.size():
		_tiros.append([demora + i * 1.15, blancos[i], al_pegar, false])


func volcar() -> void:
	reproducir("Volcar", 0.12)
	_ocupado = 1.6


func lastimar() -> void:
	herido = true
	_tiros.clear()
	reproducir("Hit_Chest", 0.05)
	_ocupado = 0.8
	meta = global_position - frente * 3.4
	juego.sonido.efecto("herido", global_position, 0.0, 0.1)


func _process(delta: float) -> void:
	cubierto = maxf(0.0, cubierto - delta)
	_ocupado = maxf(0.0, _ocupado - delta)
	for t: Array in _tiros.duplicate():
		t[0] -= delta
		if t[0] <= 0.0 and not t[3]:
			t[3] = true
			reproducir("Arrojar", 0.10)
			_ocupado = 1.1
			t[0] = SUELTA
		elif t[0] <= 0.0:
			_tiros.erase(t)
			_soltar(t[1], t[2])
	if _ocupado > 0.0:
		if not _tiros.is_empty() and is_instance_valid(_tiros[0][1]):
			mirar_hacia((_tiros[0][1] as Node3D).global_position - global_position, delta)
		return
	var d := meta - global_position
	d.y = 0.0
	if d.length() > 0.06:
		vel_real = 1.0 if herido else 2.4
		global_position += d.normalized() * minf(d.length(), vel_real * delta)
		mirar_hacia(d, delta)
		if herido:
			animar("Walk_Loop", ritmo("Walk"))
		else:
			animar("Jog_Fwd_Loop", ritmo("Jog_Fwd"))
		return
	mirar_hacia(frente, delta, 6.0)
	if herido:
		agachado = true
		animar("Crouch_Idle_Loop")
	elif festeja:
		animar("Festejar_Loop", 0.9 + 0.2 * fmod(meta.x, 1.0))
	elif cubierto > 0.0:
		animar("Crouch_Idle_Loop")
	else:
		animar("Idle_Loop")


func _soltar(blanco: Node3D, al_pegar: Callable) -> void:
	if not is_instance_valid(blanco):
		return
	var teja := MeshInstance3D.new()
	var b := BoxMesh.new()
	var es_teja := randf() < 0.6
	b.size = Vector3(0.28, 0.05, 0.19) if es_teja else Vector3(0.16, 0.13, 0.15)
	teja.mesh = b
	teja.material_override = Estilo.material_acuarela(Color(0.56, 0.32, 0.21) if es_teja else Color(0.42, 0.39, 0.34), false, false, 0.0, "teja" if es_teja else "piedra")
	var desde := global_position + Vector3(0, 1.65, 0) + frente * 0.4
	var va: Vector3 = blanco.get("vel_mundo") if blanco.get("vel_mundo") != null else Vector3.ZERO
	var hasta := blanco.global_position + va * 0.55 + Vector3(randf_range(-0.25, 0.25), 1.2, randf_range(-0.25, 0.25))
	juego.efectos.piedra(desde, hasta, func():
		juego.efectos.polvo(hasta, true)
		juego.sonido.efecto("piedra", hasta, -2.0, 0.2)
		if is_instance_valid(blanco):
			al_pegar.call(blanco), teja)
