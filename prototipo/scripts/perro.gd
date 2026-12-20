class_name Perro
extends Node3D
## Perro de patio: duerme hasta que alguien pasa cerca (también por la azotea de al
## lado) y entonces ladra. El ladrido se oye lejos y los soldados vienen a ver.

const RADIO := 3.3
const RADIO_AGACHADO := 1.8
const RUIDO := 9.5

var juego: Node
var cuerpo := Node3D.new()
var cabeza := Node3D.new()
var cola: MeshInstance3D
var etiqueta: Label3D
var _t := 0.0
var _t_ladrido := 0.0
var _ladrando := 0.0


func preparar(j: Node, celda: Vector2i) -> void:
	juego = j
	position = Mision.celda_a_mundo(Vector3i(celda.x, celda.y, Mision.Capa.SUPERFICIE))
	add_child(cuerpo)
	var pelo := Estilo.material_acuarela(Color(0.55, 0.38, 0.22), false)
	var oscuro := Estilo.material_acuarela(Color(0.25, 0.17, 0.11), false)
	_pieza(cuerpo, _capsula(0.17, 0.7), pelo, Vector3(0, 0.2, 0), Vector3(0, 0, 90))
	for x in [-0.22, 0.22]:
		_pieza(cuerpo, _caja(Vector3(0.1, 0.08, 0.32)), pelo, Vector3(x, 0.05, 0.22), Vector3.ZERO)
	cabeza.position = Vector3(0.38, 0.3, 0)
	cuerpo.add_child(cabeza)
	_pieza(cabeza, _caja(Vector3(0.22, 0.2, 0.2)), pelo, Vector3.ZERO, Vector3.ZERO)
	_pieza(cabeza, _caja(Vector3(0.14, 0.1, 0.12)), pelo, Vector3(0.14, -0.04, 0), Vector3.ZERO)
	_pieza(cabeza, _caja(Vector3(0.04, 0.04, 0.05)), oscuro, Vector3(0.22, -0.02, 0), Vector3.ZERO)
	for z in [-0.08, 0.08]:
		_pieza(cabeza, _caja(Vector3(0.06, 0.12, 0.04)), oscuro, Vector3(-0.04, 0.13, z), Vector3(0, 0, -20))
	cola = _pieza(cuerpo, _capsula(0.03, 0.3), pelo, Vector3(-0.45, 0.28, 0), Vector3(0, 0, 50))
	cuerpo.rotation_degrees.y = -35.0
	etiqueta = Label3D.new()
	etiqueta.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	etiqueta.no_depth_test = true
	etiqueta.fixed_size = true
	etiqueta.pixel_size = 0.0012
	etiqueta.font_size = 30
	etiqueta.outline_size = 10
	etiqueta.outline_modulate = Color(0.12, 0.08, 0.06)
	etiqueta.position = Vector3(0, 1.1, 0)
	add_child(etiqueta)


func _capsula(r: float, alto: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = alto
	m.radial_segments = 10
	m.rings = 4
	return m


func _caja(t: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = t
	return m


func _pieza(padre: Node3D, malla: Mesh, mat: Material, pos: Vector3, rot: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = malla
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	padre.add_child(mi)
	return mi


func _process(delta: float) -> void:
	_t += delta
	_t_ladrido -= delta
	_ladrando -= delta
	if _ladrando > 0.0:
		cabeza.position.y = 0.42 + absf(sin(_t * 14.0)) * 0.06
		cabeza.rotation_degrees.z = 25.0
		cola.rotation_degrees.z = 50.0 + sin(_t * 30.0) * 25.0
		etiqueta.text = "¡Guau! ¡Guau!"
		etiqueta.modulate = Color(1, 0.85, 0.5)
	else:
		cabeza.position.y = lerpf(cabeza.position.y, 0.3, delta * 3.0)
		cabeza.rotation_degrees.z = lerpf(cabeza.rotation_degrees.z, 0.0, delta * 3.0)
		cuerpo.scale.y = 1.0 + sin(_t * 1.6) * 0.025   # respira dormido
		etiqueta.text = "z z z" if fmod(_t, 4.0) < 2.4 else ""
		etiqueta.modulate = Color(0.85, 0.9, 1.0, 0.7)
	if not juego.empezado or juego.terminado or _t_ladrido > 0.0:
		return
	for c in juego.comandos:
		var cc: Vector3i = c.celda()
		if cc.z == Mision.Capa.SUBSUELO:
			continue
		var d := Vector2(c.global_position.x - position.x, c.global_position.z - position.z).length()
		var limite := RADIO_AGACHADO if c.agachado else RADIO
		if cc.z == Mision.Capa.AZOTEA:
			limite *= 0.8
		if d < limite:
			_ladrar()
			break


func _ladrar() -> void:
	_t_ladrido = 7.0
	_ladrando = 2.2
	juego.sonido.efecto("perro", position + Vector3(0, 0.5, 0), 2.0)
	juego.emitir_ruido(position, RUIDO, "perro", false)
	juego.hud.aviso("¡El perro del vecino ladra! Los soldados vienen a ver.", 3.0)
