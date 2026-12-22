class_name Trampilla
extends Node3D
## La tapa del sótano: se levanta cuando alguien sube o baja, deja ver el hueco y se cierra sola.

const LADO := 0.90
const ABIERTA := deg_to_rad(104.0)

var juego: Node
var hacia := Vector3.LEFT        # para ese lado se baja: la escalera cuelga de ese borde
var _bisagra := Node3D.new()
var _hueco: MeshInstance3D
var _luz: SpotLight3D            # la claridad de la casa que cae al sótano
var _ang := 0.0
var _vel := 0.0
var _t := 0.0


func preparar(j: Node, base: Vector3i, d: Vector3) -> void:
	juego = j
	hacia = d
	position = Vector3(base.x + 0.5, 0.0, base.y + 0.5)
	rotation.y = atan2(-d.z, d.x)            # el eje x propio mira hacia el lado por donde se sale
	var madera := Estilo.material_acuarela(Color(0.33, 0.235, 0.155), true, false, 0.0, "madera")
	var hierro := Estilo.material_acuarela(Color(0.09, 0.09, 0.095), true, false, 0.0, "hierro")
	var h := LADO * 0.5
	for m: Array in [[Vector3(0, 0.022, -h - 0.03), Vector3(LADO + 0.12, 0.05, 0.07)], [Vector3(0, 0.022, h + 0.03), Vector3(LADO + 0.12, 0.05, 0.07)],
			[Vector3(-h - 0.03, 0.022, 0), Vector3(0.07, 0.05, LADO)], [Vector3(h + 0.03, 0.022, 0), Vector3(0.07, 0.05, LADO)]]:
		_caja(self, m[0], m[1], madera)
	# la tapa se vuelca hacia el fondo de la imagen: nunca tapa a quien baja (la cámara arranca mirando desde +x +z)
	var lado := Node3D.new()
	add_child(lado)
	lado.rotation.y = PI * 0.5 if to_global(Vector3(0, 0, 1)).z < to_global(Vector3(0, 0, -1)).z else -PI * 0.5
	lado.add_child(_bisagra)
	_bisagra.position = Vector3(-h, 0.035, 0)
	for i in 5:
		_caja(_bisagra, Vector3(h, 0.0, (i - 2) * LADO / 5.0), Vector3(LADO, 0.036, LADO / 5.0 - 0.008), madera)
	for x: float in [0.16, LADO - 0.16]:
		_caja(_bisagra, Vector3(x, 0.026, 0), Vector3(0.10, 0.026, LADO - 0.06), madera)
		_caja(_bisagra, Vector3(x, -0.026, 0), Vector3(0.10, 0.026, LADO - 0.06), madera)
	for z: float in [-0.27, 0.27]:
		_caja(_bisagra, Vector3(0.17, 0.044, z), Vector3(0.36, 0.012, 0.05), hierro)
	var argolla := MeshInstance3D.new()
	var toro := TorusMesh.new()
	toro.inner_radius = 0.045
	toro.outer_radius = 0.062
	toro.rings = 16
	toro.ring_segments = 6
	argolla.mesh = toro
	argolla.material_override = hierro
	argolla.position = Vector3(LADO - 0.30, 0.03, 0)
	_bisagra.add_child(argolla)
	_hueco = MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(LADO, LADO)
	_hueco.mesh = q
	_hueco.position.y = 0.040
	var mh := ShaderMaterial.new()
	mh.shader = preload("res://shaders/hueco.gdshader")
	mh.set_shader_parameter("tex_ladrillo", Estilo._tex("ladrillo_color"))
	_hueco.material_override = mh
	_hueco.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hueco.visible = false
	add_child(_hueco)
	_luz = SpotLight3D.new()
	_luz.light_color = Color(1.0, 0.86, 0.66)
	_luz.spot_range = 4.6
	_luz.spot_angle = 24.0
	_luz.spot_attenuation = 0.6
	_luz.light_energy = 0.0
	_luz.position = Vector3(0, -0.35, 0)
	_luz.rotation.x = -PI * 0.5
	add_child(_luz)


static func _caja(padre: Node3D, pos: Vector3, medida: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = medida
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	padre.add_child(mi)


func abrir() -> void:
	if _t <= 0.0:
		juego.sonido.efecto("trampilla", global_position, -4.0, 0.08)
	_t = 0.55


func abierta() -> bool:
	return _ang > 0.9


func _process(delta: float) -> void:
	var antes := _t
	_t = maxf(0.0, _t - delta)
	if antes > 0.0 and _t <= 0.0:
		juego.sonido.efecto("trampilla", global_position, -7.0, 0.12)
	var meta := ABIERTA if _t > 0.0 else 0.0
	if absf(_ang - meta) > 0.002 or absf(_vel) > 0.01:
		var rig := 62.0 if meta > 0.0 else 30.0
		_vel += ((meta - _ang) * rig - _vel * 2.0 * sqrt(rig) * 0.85) * delta
		_ang = maxf(0.0, _ang + _vel * delta)
		if _ang == 0.0:
			_vel = 0.0
		_bisagra.rotation.z = _ang
	# mirando el subsuelo la tapa estorba: queda solo la claridad que entra
	for n in get_children():
		if n != _luz:
			n.visible = not juego.vista_sub
	_hueco.visible = _ang > 0.02 and not juego.vista_sub
	var k := clampf(_ang / ABIERTA, 0.0, 1.0)
	_luz.visible = juego.vista_sub
	_luz.light_energy = lerpf(0.55, 4.5, k)
