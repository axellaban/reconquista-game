class_name Escombros
extends Node3D
## Tablas, duelas, aros y cascotes con física de verdad: vuelan, rebotan contra el piso y las paredes y quedan tirados.

const VIDA := 14.0
const MAXIMO := 70

var _mundo: StaticBody3D = null
var _piezas: Array = []            # [cuerpo, segundos]
var mision: Mision


## Piso, azoteas y paredes como cajas: una por cada tramo recto de muro.
func _levantar_mundo() -> void:
	_mundo = StaticBody3D.new()
	add_child(_mundo)
	var piso := CollisionShape3D.new()
	piso.shape = WorldBoundaryShape3D.new()
	_mundo.add_child(piso)
	for y in mision.alto:
		var x := 0
		while x < mision.ancho:
			if not mision.sup(x, y) in "#W":
				x += 1
				continue
			var ini := x
			while x < mision.ancho and mision.sup(x, y) in "#W":
				x += 1
			var c := CollisionShape3D.new()
			var b := BoxShape3D.new()
			b.size = Vector3(x - ini, 4.0, 1.0)
			c.shape = b
			c.position = Vector3((ini + x) * 0.5, 2.0, y + 0.5)
			_mundo.add_child(c)


func volar(pos: Vector3, k: float) -> void:
	if _mundo == null:
		_levantar_mundo()
	var formas := [
		[Vector3(0.10, 0.028, 0.74), Color(0.30, 0.20, 0.12), 9], [Vector3(0.16, 0.035, 0.42), Color(0.24, 0.15, 0.09), 7],
		[Vector3(0.20, 0.13, 0.16), Color(0.42, 0.29, 0.22), 9], [Vector3(0.11, 0.09, 0.12), Color(0.38, 0.35, 0.31), 9]]
	for f: Array in formas:
		for i in int(f[2] * lerpf(0.5, 1.0, k)):
			var r := RigidBody3D.new()
			var t: Vector3 = f[0] * randf_range(0.65, 1.25)
			var malla := BoxMesh.new()
			malla.size = t
			var mi := MeshInstance3D.new()
			mi.mesh = malla
			mi.material_override = Estilo.material_acuarela(f[1], true, false, 0.0, "madera" if f[0].z > 0.3 else "ladrillo")
			var forma := CollisionShape3D.new()
			var caja := BoxShape3D.new()
			caja.size = t
			forma.shape = caja
			r.add_child(mi)
			r.add_child(forma)
			r.mass = maxf(t.x * t.y * t.z * 700.0, 0.2)
			r.linear_damp = 0.15
			r.angular_damp = 0.6
			var ang := randf() * TAU
			var dir := Vector3(cos(ang), randf_range(0.7, 1.9), sin(ang)).normalized()
			r.position = pos + Vector3(cos(ang) * 0.35, randf_range(0.3, 0.9), sin(ang) * 0.35)
			r.rotation = Vector3(randf(), randf(), randf()) * TAU
			add_child(r)
			r.linear_velocity = dir * randf_range(4.0, 11.5) * sqrt(maxf(k, 0.3))
			r.angular_velocity = Vector3(randf_range(-14, 14), randf_range(-14, 14), randf_range(-14, 14))
			_piezas.append([r, 0.0])
	while _piezas.size() > MAXIMO:
		(_piezas.pop_front()[0] as Node).queue_free()


func _process(delta: float) -> void:
	for p: Array in _piezas.duplicate():
		p[1] += delta
		var r: RigidBody3D = p[0]
		if p[1] > VIDA and not r.freeze:
			r.freeze = true                # ya está quieto: queda como resto, sin costo de física
