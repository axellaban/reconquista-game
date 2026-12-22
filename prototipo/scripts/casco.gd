class_name Casco
extends Node3D
## Un bote en el agua: vira de a poco, cabecea, vara la proa en la arena, deja estela y lleva los remos
## enganchados en las manos de quien rema. Lo usan el bote propio y las lanchas inglesas. La proa es +X.

const AGUA := -0.30
const CALADO := 0.26             # cuánto casco va bajo el agua
const GIRO := 0.85               # rad/s
const EMPUJE := 1.1              # m/s²
const FRENO := 1.3
const APARTE := 2.6              # de centro a centro: más cerca, los botes se empujan

static var todos: Array[Casco] = []

var juego: Node
var largo := 6.3
var rumbo := 0.0
var vel := 0.0
var gira := 0.0
var palada := 0.0                # 0..1: en qué parte del golpe de remo va la tripulación
var agitado := 0.0
var _remos: Array[Dictionary] = []
var _t := randf() * 20.0
var _incl := 0.0
var _alza := 0.0
var _estela: ShaderMaterial
var hundido := 0.0


## `toletes`: [Vector3 del lado de babor (z negativa), Node3D del remero (o null)]; cada uno son dos remos.
func preparar(j: Node, clase: String, eslora: float, toletes: Array) -> void:
	juego = j
	largo = eslora
	process_priority = 10          # después de que se movieron todos: los remos siguen a las manos
	var casco: Node3D = (load("res://assets/barcos/%s.glb" % clase) as PackedScene).instantiate()
	add_child(casco)
	Estilo.aplicar_barco(casco)
	for t: Array in toletes:
		for lado: float in [-1.0, 1.0]:
			var r: Node3D = (load("res://assets/barcos/remo.glb") as PackedScene).instantiate()
			add_child(r)
			Estilo.aplicar_barco(r)
			_remos.append({"nodo": r, "tolete": Vector3(t[0].x, t[0].y, absf(t[0].z) * lado), "lado": lado, "esq": null, "mano": -1, "moja": false})
		if t[1]:
			poner_remero(_remos.size() / 2 - 1, t[1])
	var e := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(eslora * 2.4, 4.6)
	e.mesh = pl
	_estela = ShaderMaterial.new()
	_estela.shader = preload("res://shaders/estela.gdshader")
	e.material_override = _estela
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	e.position = Vector3(-eslora * 0.75, 0.05, 0)
	_estela.set_shader_parameter("medio", Vector2(eslora * 0.47, 0.92))
	e.name = "Estela"
	add_child(e)
	todos.append(self)


func _exit_tree() -> void:
	todos.erase(self)


## Quien se sienta en la bancada `i` (null: los remos quedan adentro, a lo largo).
func poner_remero(i: int, modelo: Node3D) -> void:
	for k in [i * 2, i * 2 + 1]:
		var r := _remos[k]
		r.esq = modelo.find_child("Skeleton3D", true, false) if modelo else null
		# mira a popa: la izquierda le queda del lado de +Z
		r.mano = (r.esq as Skeleton3D).find_bone("DEF-hand.L" if r.lado > 0.0 else "DEF-hand.R") if r.esq else -1


func proa() -> Vector3:
	return Vector3(cos(rumbo), 0, -sin(rumbo))


## Un punto del casco en el mundo.
func punto(local: Vector3) -> Vector3:
	return global_transform * local


## El fondo del río (o la playa) en ese lugar: la misma pendiente que en construir_rio.py.
func fondo(p: Vector3) -> float:
	var d: float = juego.guion.a_la_orilla(p)
	if d < 0.1:
		return 0.0
	return -0.05 - 0.50 * smoothstep(0.1, 1.5, d) - 1.7 * smoothstep(1.2, 26.0, d)


## Avanza a la unidad `u` por su camino. No va de costado: primero vira y después toma velocidad.
func avanzar(u: Unidad, v_obj: float, delta: float) -> bool:
	if u.camino_actual.is_empty():
		_parar(delta)
		return false
	var destino := u.camino_actual[0]
	var dif := Vector3(destino.x - u.global_position.x, 0, destino.z - u.global_position.z)
	var resto := dif.length()
	for n in range(1, u.camino_actual.size()):
		resto += u.camino_actual[n].distance_to(u.camino_actual[n - 1])
	var desvio := 0.0
	if dif.length() > 0.15:
		desvio = angle_difference(rumbo, atan2(-dif.z, dif.x))
	gira = move_toward(gira, clampf(desvio * 1.8, -GIRO, GIRO), delta * 1.9)
	rumbo = wrapf(rumbo + gira * delta, -PI, PI)
	var v := v_obj * smoothstep(0.30, 0.94, cos(desvio))
	v = minf(v, sqrt(2.0 * FRENO * resto) + 0.18)
	if u.camino_actual.size() > 1 and dif.length() < 1.6:
		var sig := u.camino_actual[1] - destino
		v *= lerpf(0.45, 1.0, clampf(dif.normalized().dot(sig.normalized()), 0.0, 1.0))
	vel = move_toward(vel, v, (EMPUJE if vel < v else FRENO) * delta)
	# el bote da un tirón con cada palada y después se deja llevar
	var paso := vel * delta * (1.0 + 0.24 * sin(palada * TAU - 0.6))
	if dif.length() <= maxf(paso, 0.04):
		u.global_position = Vector3(destino.x, u.global_position.y, destino.z)
		u.camino_actual.remove_at(0)
		if u.camino_actual.is_empty():
			u.llego.emit()
	else:
		u.global_position += dif.normalized() * paso
	u.vel_real = vel
	return true


func _parar(delta: float) -> void:
	vel = move_toward(vel, 0.0, FRENO * delta)
	gira = move_toward(gira, 0.0, delta * 1.6)
	rumbo = wrapf(rumbo + gira * delta, -PI, PI)


## Dos botes no ocupan el mismo lugar: el que se mueve se corre.
func apartarse(u: Unidad, delta: float) -> void:
	for c in todos:
		if c == self or c.hundido > 0.0:
			continue
		var d := Vector2(u.global_position.x - c.global_position.x, u.global_position.z - c.global_position.z)
		if d.length() >= APARTE or d.length() < 0.01:
			continue
		var q := Vector2(u.global_position.x, u.global_position.z) + d.normalized() * minf(APARTE - d.length(), 1.2 * delta)
		if juego.nav.libre("bote", Mision.Capa.SUPERFICIE, q):
			u.global_position.x = q.x
			u.global_position.z = q.y


## Lo acomoda en el agua en el lugar de `p`.
func flotar(p: Vector3, delta: float) -> void:
	_t += delta
	agitado = move_toward(agitado, clampf(vel / 2.6, 0.0, 1.0), delta * 0.8)
	var f := proa() * largo * 0.42
	# donde el fondo no le da, la proa (o la popa) se levanta y se apoya en la arena
	var a := maxf(0.0, fondo(p + f) - (AGUA - CALADO))
	var b := maxf(0.0, fondo(p - f) - (AGUA - CALADO))
	var k := clampf(delta * 3.0, 0.0, 1.0)
	_incl = lerpf(_incl, atan2(a - b, largo * 0.84), k)
	_alza = lerpf(_alza, (a + b) * 0.5, k)
	var suelto := 1.0 - clampf((a + b) * 2.0, 0.0, 0.85)
	position = Vector3(p.x, AGUA + _alza + sin(_t * 1.1) * 0.028 * suelto - hundido, p.z)
	var bal := (sin(_t * 0.9) * 0.022 + sin(_t * 1.7 + 1.0) * 0.010) * suelto - gira * 0.05
	basis = Basis(Vector3.UP, rumbo) * Basis(Vector3.BACK, _incl + sin(_t * 0.75) * 0.010 * suelto + sin(palada * TAU) * 0.007 * agitado + hundido * 0.35) * Basis(Vector3.RIGHT, bal)
	_estela.set_shader_parameter("fuerza", agitado)
	_estela.set_shader_parameter("quieto", clampf(1.0 - agitado * 2.0, 0.0, 1.0) * suelto)


func _process(_d: float) -> void:
	for r in _remos:
		var n: Node3D = r.nodo
		if r.esq == null or not is_instance_valid(r.esq):
			# adentro, apoyados en las bancadas
			n.transform = Transform3D(Basis(Vector3.UP, 0.05 * r.lado), Vector3(r.tolete.x - 1.35, r.tolete.y - 0.20, r.lado * 0.42))
			continue
		var esq: Skeleton3D = r.esq
		var mano: Vector3 = to_local(esq.global_transform * esq.get_bone_global_pose(r.mano).origin)
		var x: Vector3 = (r.tolete - mano).normalized()
		if x.length() < 0.5:
			continue
		var z := x.cross(Vector3.UP).normalized()
		n.transform = Transform3D(Basis(x, z.cross(x), z), mano)
		# la pala que entra al agua salpica y suena
		var pala: Vector3 = mano + x * 2.9
		var moja := pala.y < 0.10
		if moja and not r.moja and (vel > 0.25 or absf(gira) > 0.12):
			var p := to_global(Vector3(pala.x, 0.0, pala.z))
			juego.efectos.salpicar(Vector3(p.x, AGUA + 0.02, p.z), 0.7 + agitado * 0.9)
			if r.lado > 0.0:
				juego.sonido.efecto("remo", p, lerpf(-15.0, -4.0, agitado), 0.14)
		r.moja = moja
