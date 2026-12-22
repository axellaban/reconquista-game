class_name Puerta
extends Node3D
## Hoja de tableros con herrajes: la abre quien pasa (hacia donde empuja) y se cierra sola. Cerrada, tapa la vista.

const ALTO := 2.40
const ANCHO := 0.96
const GRUESO := 0.06
const ABIERTA := deg_to_rad(96.0)
const ALCANCE := 1.15             # a esta distancia estira la mano y empuja
const ESPERA := 1.1               # segundos sin nadie cerca antes de cerrarse

var juego: Node
var celda := Vector2i.ZERO
var horizontal := true            # el vano corre de este a oeste
var _hoja := Node3D.new()
var _ang := 0.0
var _meta := 0.0
var _vel := 0.0
var _t_sin := 0.0


func preparar(j: Node, c: Vector2i) -> void:
	juego = j
	celda = c
	var m: Mision = juego.mision
	horizontal = m.sup(c.x - 1, c.y) in "#WDG" or m.sup(c.x + 1, c.y) in "#WDG"
	position = Vector3(c.x + 0.5, 0.0, c.y + 0.5)
	if not horizontal:
		rotation.y = PI * 0.5
	add_child(_hoja)
	_hoja.position.x = -ANCHO * 0.5
	var pintura := "verde_puerta" if c.y >= 15 else "madera"
	var mi := MeshInstance3D.new()
	mi.mesh = _malla()
	mi.set_surface_override_material(0, Estilo.material_acuarela(Estilo.COLOR_REAL[pintura], true, false, 0.0, pintura))
	mi.set_surface_override_material(1, Estilo.material_acuarela(Color(0.09, 0.09, 0.095), true, false, 0.0, "hierro"))
	_hoja.add_child(mi)
	m.puertas_cerradas[c] = true


static var _comun: ArrayMesh = null


static func _malla() -> ArrayMesh:
	if _comun:
		return _comun
	var madera := SurfaceTool.new()
	madera.begin(Mesh.PRIMITIVE_TRIANGLES)
	_caja(madera, Vector3(ANCHO * 0.5, ALTO * 0.5, 0), Vector3(ANCHO, ALTO, GRUESO * 0.55))
	# marco de la hoja y cuatro tableros en relieve, de los dos lados
	for x: float in [0.055, ANCHO * 0.5, ANCHO - 0.055]:
		_caja(madera, Vector3(x, ALTO * 0.5, 0), Vector3(0.10, ALTO, GRUESO))
	for y: float in [0.10, 0.98, ALTO - 0.07]:
		_caja(madera, Vector3(ANCHO * 0.5, y, 0), Vector3(ANCHO, 0.16, GRUESO))
	for x: float in [0.27, 0.69]:
		for y: Array in [[0.54, 0.56], [1.70, 1.02]]:
			_caja(madera, Vector3(x, y[0], 0), Vector3(0.23, y[1], GRUESO * 0.85))
	madera.generate_normals()
	var malla := madera.commit()
	var hierro := SurfaceTool.new()
	hierro.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y: float in [0.32, 1.22, 2.12]:
		_caja(hierro, Vector3(0.25, y, 0), Vector3(0.50, 0.045, GRUESO + 0.014))
	for z: float in [-1.0, 1.0]:
		_caja(hierro, Vector3(ANCHO - 0.07, 1.06, z * 0.045), Vector3(0.05, 0.16, 0.012))
		_caja(hierro, Vector3(ANCHO - 0.07, 1.06, z * 0.066), Vector3(0.022, 0.10, 0.030))
	hierro.generate_normals()
	_comun = hierro.commit(malla)
	return _comun


static func _caja(st: SurfaceTool, c: Vector3, t: Vector3) -> void:
	var h := t * 0.5
	for eje in 3:
		for s: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[eje] = s
			var u := Vector3.ZERO
			u[(eje + 1) % 3] = 1.0
			var v := n.cross(u)
			var q: Array[Vector3] = []
			for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				q.append(c + (n + u * k.x + v * k.y) * h)
			for i: int in [0, 2, 1, 0, 3, 2]:
				st.set_smooth_group(-1)
				st.set_uv(Vector2(q[i].x + q[i].z, q[i].y))
				st.add_vertex(q[i])


## ¿Va a pasar por acá? Solo cuenta quien está en el vano o tiene su camino por la puerta y ya la tiene a mano:
## al que camina por la vereda no se le abre.
func _la_cruza(u: Unidad) -> bool:
	var p := to_local(u.global_position)
	if absf(p.y) > 1.0 or absf(p.x) > 3.0 or absf(p.z) > 3.0:
		return false
	if absf(p.x) < 0.5 and absf(p.z) < 0.42:
		return true
	var falta := ALCANCE
	for q in u.camino_actual:
		var b := to_local(q)
		if absf(b.y - p.y) > 1.0:
			return false
		if p.z * b.z <= 0.0 and absf(p.z - b.z) > 0.001:
			var k := p.z / (p.z - b.z)
			var x := lerpf(p.x, b.x, k)
			return absf(x) < 0.5 and p.distance_to(p.lerp(b, k)) <= falta
		falta -= p.distance_to(b)
		if falta <= 0.0:
			return false
		p = b
	return false


func abierta() -> bool:
	return absf(_ang) > 0.5


func _process(delta: float) -> void:
	var quien: Unidad = null
	for u: Unidad in juego.comandos + juego.guardias:
		if _la_cruza(u):
			quien = u
			if _meta == 0.0:
				_meta = ABIERTA if to_local(u.global_position).z > 0.0 else -ABIERTA
				juego.sonido.efecto("puerta_abre", global_position + Vector3(0, 1.2, 0), -10.0, 0.10)
				juego.cuadrilla.puerta(self, u)
				u.empujar_puerta()
			break
	if quien:
		_t_sin = 0.0
	elif _meta != 0.0:
		_t_sin += delta
		if _t_sin > ESPERA:
			_meta = 0.0
	if absf(_ang - _meta) < 0.002 and absf(_vel) < 0.01:
		return
	# resorte amortiguado: pega el envión y se asienta
	var antes := absf(_ang)
	var rigidez := 58.0 if _meta != 0.0 else 13.0
	_vel += ((_meta - _ang) * rigidez - _vel * 2.0 * sqrt(rigidez) * 0.82) * delta
	_ang += _vel * delta
	if _meta == 0.0 and antes > 0.04 and absf(_ang) <= 0.04:
		juego.sonido.efecto("puerta_cierra", global_position + Vector3(0, 1.2, 0), -12.0, 0.10)
		_ang = 0.0
		_vel = 0.0
	_hoja.rotation.y = _ang
	juego.mision.puertas_cerradas[celda] = not abierta()
