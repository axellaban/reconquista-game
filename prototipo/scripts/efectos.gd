class_name Efectos
extends Node3D
## Anillos de ruido, piedras en vuelo, polvo, humo, garúa y la explosión final.

const SHADER_FUEGO := preload("res://shaders/fuego.gdshader")
const SHADER_ANILLO := preload("res://shaders/anillo.gdshader")
const VIDA_ANILLO := 0.9

var _anillos: Array = []
var _piedras: Array = []
var _textura_suave: Texture2D


func textura_suave() -> Texture2D:
	if _textura_suave == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(0.5, 0.0)
		t.width = 64
		t.height = 64
		_textura_suave = t
	return _textura_suave


func material_particula(color: Color, aditivo := false, sin_luz := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if aditivo else BaseMaterial3D.BLEND_MODE_MIX
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if sin_luz else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_color = color
	m.albedo_texture = textura_suave()
	m.disable_receive_shadows = true
	return m


func _particulas(cantidad: int, tam: float, color: Color, aditivo := false) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = cantidad
	var q := QuadMesh.new()
	q.size = Vector2(tam, tam)
	q.material = material_particula(color, aditivo)
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var curva := Curve.new()
	curva.add_point(Vector2(0, 0.4))
	curva.add_point(Vector2(0.3, 1.0))
	curva.add_point(Vector2(1, 1.3))
	p.scale_amount_curve = curva
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.0))
	g.add_point(0.15, Color(1, 1, 1, 1.0))
	g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0.0))
	p.color_ramp = g
	return p


## Terrones y polvo que salta de la pala.
func polvo(pos: Vector3, piedra := false) -> void:
	var p := _particulas(14, 0.35, Color(0.62, 0.5, 0.36, 0.8) if not piedra else Color(0.7, 0.68, 0.62, 0.8))
	p.one_shot = true
	p.explosiveness = 0.9
	p.lifetime = 0.9
	p.direction = Vector3(0, 1, 0)
	p.spread = 70.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.8
	p.gravity = Vector3(0, -3.5, 0)
	p.position = pos
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)


var _salpicaduras: Array[CPUParticles3D] = []
var _sig_salpicadura := 0


## Gotas que salta el pie (o el casco) al pisar la calle mojada. Se reciclan doce emisores.
func salpicar(pos: Vector3, k := 1.0) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(pos) > 60.0:
		return
	if _salpicaduras.size() < 12:
		var n := CPUParticles3D.new()
		n.one_shot = true
		n.emitting = false
		n.amount = 9
		n.explosiveness = 0.95
		n.lifetime = 0.42
		var q := QuadMesh.new()
		q.size = Vector2(0.028, 0.055)
		q.material = material_particula(Color(0.62, 0.68, 0.78, 0.55))
		n.mesh = q
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.direction = Vector3.UP
		n.spread = 52.0
		n.gravity = Vector3(0, -9.8, 0)
		n.scale_amount_min = 0.5
		n.scale_amount_max = 1.2
		add_child(n)
		_salpicaduras.append(n)
	var p := _salpicaduras[_sig_salpicadura % _salpicaduras.size()]
	_sig_salpicadura += 1
	p.position = pos + Vector3(0, 0.03, 0)
	p.initial_velocity_min = 0.7 * k
	p.initial_velocity_max = 1.9 * k
	p.restart()


## Humo lento de una chimenea (queda encendido).
func humo(pos: Vector3) -> Node3D:
	var p := _particulas(18, 0.9, Color(0.62, 0.64, 0.72, 0.42))
	p.lifetime = 6.0
	p.direction = Vector3(0.3, 1, 0.1)
	p.spread = 12.0
	p.initial_velocity_min = 0.35
	p.initial_velocity_max = 0.6
	p.gravity = Vector3(0.18, 0.05, 0.06)
	p.position = pos
	p.preprocess = 6.0
	add_child(p)
	return p


## Una pitada: una bocanada de humo gris que sube y se deshace.
func humo_pitada(pos: Vector3) -> void:
	var p := _particulas(7, 0.32, Color(0.8, 0.8, 0.82, 0.55))
	p.one_shot = true
	p.explosiveness = 0.6
	p.lifetime = 2.2
	p.direction = Vector3(0.2, 1, 0)
	p.spread = 25.0
	p.initial_velocity_min = 0.25
	p.initial_velocity_max = 0.5
	p.gravity = Vector3(0.1, 0.12, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.6
	p.position = pos
	add_child(p)
	p.emitting = true
	get_tree().create_timer(2.6).timeout.connect(p.queue_free)


## Bocanadas con el shader de fuego: arrancan incandescentes y se apagan en humo.
func _bocanadas(pos: Vector3, cantidad: int, tam: float, vida: float, calor: float, humo_c: Color, vel: Vector2) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = maxi(cantidad, 1)
	p.one_shot = true
	p.explosiveness = 0.92
	p.lifetime = vida
	p.lifetime_randomness = 0.45
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	var m := ShaderMaterial.new()
	m.shader = SHADER_FUEGO
	m.set_shader_parameter("calor", calor)
	m.set_shader_parameter("humo", humo_c)
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = tam * 0.28
	p.direction = Vector3.UP
	p.spread = 78.0
	p.initial_velocity_min = vel.x
	p.initial_velocity_max = vel.y
	p.damping_min = vel.y * 1.1
	p.damping_max = vel.y * 1.8
	p.gravity = Vector3(0.25, 0.9, 0.0)
	p.angle_max = 360.0
	p.scale_amount_min = tam * 0.55
	p.scale_amount_max = tam * 1.15
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.35))
	c.add_point(Vector2(0.18, 0.85))
	c.add_point(Vector2(1.0, 1.5))
	c.max_value = 1.6
	p.scale_amount_curve = c
	p.position = pos
	add_child(p)
	p.emitting = true
	return p


func _restos(pos: Vector3, cantidad: int, caja: Vector3, color: Color, vel: Vector2) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = maxi(cantidad, 1)
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = 2.4
	var b := BoxMesh.new()
	b.size = caja
	b.material = Estilo.material_acuarela(color, false)
	p.mesh = b
	p.direction = Vector3.UP
	p.spread = 68.0
	p.initial_velocity_min = vel.x
	p.initial_velocity_max = vel.y
	p.gravity = Vector3(0, -14, 0)
	p.particle_flag_rotate_y = true
	p.angular_velocity_min = -540.0
	p.angular_velocity_max = 540.0
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.5
	p.position = pos
	add_child(p)
	p.emitting = true
	return p


## Una explosión de pólvora negra: fogonazo, bola de fuego que se hace humo, astillas, cascotes y chispas.
func explosion(pos: Vector3, k := 1.0) -> void:
	var luz := OmniLight3D.new()
	luz.light_color = Color(1.0, 0.62, 0.3)
	luz.light_energy = 0.0
	luz.omni_range = 26.0 * lerpf(0.4, 1.0, k)
	luz.position = pos + Vector3(0, 2.5, 0)
	add_child(luz)
	var tw := create_tween()
	tw.tween_property(luz, "light_energy", 14.0, 0.05)
	tw.tween_property(luz, "light_energy", 3.5, 0.35)
	tw.tween_property(luz, "light_energy", 0.0, 1.6)
	var t := lerpf(1.3, 3.6, k)           # tamaño de las bocanadas
	var nodos: Array = [luz]
	nodos.append(_bocanadas(pos + Vector3(0, t * 0.9, 0), int(26 * k) + 10, t * 1.25, 5.5, 0.0, Color(0.58, 0.54, 0.50), Vector2(1.0, 3.4) * sqrt(k)))
	nodos.append(_bocanadas(pos + Vector3(0, t * 0.35, 0), int(26 * k) + 14, t, 1.9, 1.0, Color(0.30, 0.265, 0.24), Vector2(2.0, 6.5) * sqrt(k)))
	# el polvo que barre el piso
	var piso := _bocanadas(pos + Vector3(0, 0.3, 0), int(16 * k) + 8, t * 0.8, 2.6, 0.0, Color(0.36, 0.29, 0.22), Vector2(4.0, 8.0) * sqrt(k))
	piso.spread = 180.0
	piso.flatness = 1.0
	piso.direction = Vector3.RIGHT
	nodos.append(piso)
	nodos.append(_restos(pos + Vector3(0, 0.6, 0), int(46 * k) + 12, Vector3(0.05, 0.03, 0.42), Color(0.20, 0.12, 0.07), Vector2(4.0, 12.0) * sqrt(maxf(k, 0.35))))
	nodos.append(_restos(pos + Vector3(0, 0.6, 0), int(60 * k), Vector3(0.13, 0.08, 0.10), Color(0.33, 0.21, 0.15), Vector2(5.0, 13.0) * sqrt(maxf(k, 0.35))))
	var chispas := _particulas(int(60 * k) + 24, 0.06, Color(1.0, 0.75, 0.35), true)
	chispas.one_shot = true
	chispas.explosiveness = 1.0
	chispas.lifetime = 1.3
	chispas.direction = Vector3.UP
	chispas.spread = 75.0
	chispas.initial_velocity_min = 4.0 * sqrt(k)
	chispas.initial_velocity_max = 14.0 * sqrt(k)
	chispas.gravity = Vector3(0, -9, 0)
	chispas.position = pos + Vector3(0, 0.6, 0)
	add_child(chispas)
	chispas.emitting = true
	nodos.append(chispas)
	get_tree().create_timer(9.0).timeout.connect(func():
		for n: Node in nodos:
			if is_instance_valid(n):
				n.queue_free())


## El agujero que deja la mina en la azotea: borde de ladrillo roto, vigas partidas, brasas y la columna de humo.
func boquete(pos: Vector3, radio: float) -> void:
	quemado(pos, radio * 1.9)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1808
	# el hueco: un polígono negro de borde quebrado
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 22
	var borde: Array[Vector3] = []
	for i in n:
		var a := TAU * i / n
		borde.append(Vector3(cos(a) * 1.25, 0, sin(a) * 0.85) * radio * rng.randf_range(0.62, 0.92))
	for i in n:
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(borde[i])
		st.add_vertex(borde[(i + 1) % n])
	var hueco := MeshInstance3D.new()
	hueco.mesh = st.commit()
	var negro := StandardMaterial3D.new()
	negro.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	negro.cull_mode = BaseMaterial3D.CULL_DISABLED
	negro.albedo_color = Color(0.022, 0.016, 0.013)
	hueco.material_override = negro
	hueco.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hueco.position = pos + Vector3(0, 0.06, 0)
	add_child(hueco)
	var ladrillo := Estilo.material_acuarela(Color(0.46, 0.29, 0.21), true, false, 0.0, "ladrillo")
	var cal := Estilo.material_acuarela(Color(0.62, 0.57, 0.50), true, false, 0.0, "tosca")
	var viga := Estilo.material_acuarela(Color(0.16, 0.11, 0.08), true, false, 0.0, "madera")
	for i in 120:
		var b: Vector3 = borde[rng.randi() % n]
		var mi := MeshInstance3D.new()
		var caja := BoxMesh.new()
		var g := rng.randf()
		caja.size = Vector3(0.30, 0.09, 0.15) * rng.randf_range(0.7, 1.3) if g < 0.7 else Vector3(0.42, 0.20, 0.34) * rng.randf_range(0.5, 1.2)
		mi.mesh = caja
		mi.material_override = ladrillo if g < 0.7 else cal
		mi.position = pos + b * rng.randf_range(0.92, 1.0 + 0.9 * rng.randf() * rng.randf()) + Vector3(0, rng.randf_range(0.05, 0.26), 0)
		mi.rotation = Vector3(rng.randf_range(-0.7, 0.7), rng.randf() * TAU, rng.randf_range(-0.7, 0.7))
		add_child(mi)
	for i in 9:
		var b: Vector3 = borde[(i * 5 + 1) % n]
		var mi := MeshInstance3D.new()
		var caja := BoxMesh.new()
		caja.size = Vector3(0.16, 0.16, rng.randf_range(1.2, 2.3))
		mi.mesh = caja
		mi.material_override = viga
		mi.position = pos + b * 0.86 + Vector3(0, 0.18, 0)
		mi.rotation = Vector3(rng.randf_range(-0.55, -0.12), atan2(-b.x, -b.z) + rng.randf_range(-0.5, 0.5), 0)
		add_child(mi)
	# fuego adentro y la columna que se lleva el viento
	for k in 2:
		var p := _bocanadas(pos + Vector3(0, 0.5 + k * 1.2, 0), 26 if k == 0 else 34, 1.5 if k == 0 else 3.2, 1.3 if k == 0 else 7.0,
				1.0 if k == 0 else 0.0, Color(0.20, 0.17, 0.15) if k == 0 else Color(0.56, 0.52, 0.49), Vector2(0.8, 2.2) if k == 0 else Vector2(1.6, 3.4))
		p.one_shot = false
		p.explosiveness = 0.0
		p.emission_sphere_radius = radio * (0.6 if k == 0 else 0.4)
		p.spread = 16.0
		p.damping_min = 0.0
		p.damping_max = 0.3
		p.gravity = Vector3(0.7, 0.35, -0.35)
	var luz := OmniLight3D.new()
	luz.light_color = Color(1.0, 0.5, 0.2)
	luz.light_energy = 3.2
	luz.omni_range = 8.0
	luz.position = pos + Vector3(0, 1.0, 0)
	add_child(luz)


## La quemadura que queda en el piso después de una explosión.
func quemado(pos: Vector3, radio: float) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * radio * 2.0
	q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = textura_suave()
	m.albedo_color = Color(0.02, 0.015, 0.012, 0.9)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos + Vector3(0, 0.04, 0)
	add_child(mi)


func bala_de_canon(desde: Vector3, hasta: Vector3, al_llegar: Callable) -> void:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.11
	s.height = 0.22
	mi.mesh = s
	mi.material_override = Estilo.material_acuarela(Color(0.09, 0.09, 0.10), false)
	mi.position = desde
	add_child(mi)
	var tw := create_tween()
	tw.tween_property(mi, "position", hasta + Vector3(0, 0.3, 0), clampf(desde.distance_to(hasta) / 55.0, 0.08, 0.6))
	tw.tween_callback(func():
		mi.queue_free()
		al_llegar.call())


func anillo(pos: Vector3, radio: float, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(radio * 2.0, radio * 2.0)
	mi.mesh = q
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_ANILLO
	mat.set_shader_parameter("color", color)
	mat.set_shader_parameter("radio", radio)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos + Vector3(0, 0.09, 0)
	add_child(mi)
	_anillos.append([mi, mat, 0.0])


func piedra(desde: Vector3, hasta: Vector3, al_caer: Callable, nodo: Node3D = null) -> void:
	if nodo:
		nodo.position = desde
		add_child(nodo)
		_piedras.append({"nodo": nodo, "desde": desde, "hasta": hasta, "t": 0.0, "dur": clampf(desde.distance_to(hasta) / 9.0, 0.35, 0.8), "cb": al_caer, "gira": true})
		return
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.08
	s.height = 0.16
	mi.mesh = s
	mi.material_override = Estilo.material_acuarela(Color(0.45, 0.43, 0.4), false)
	mi.position = desde
	add_child(mi)
	var dur := clampf(desde.distance_to(hasta) / 12.0, 0.35, 0.9)
	_piedras.append({"nodo": mi, "desde": desde, "hasta": hasta, "t": 0.0, "dur": dur, "cb": al_caer})


func _process(delta: float) -> void:
	for a in _anillos.duplicate():
		a[2] += delta
		var t: float = a[2] / VIDA_ANILLO
		a[1].set_shader_parameter("progreso", t)
		if t >= 1.0:
			a[0].queue_free()
			_anillos.erase(a)
	for p in _piedras.duplicate():
		p.t += delta
		var k: float = clampf(p.t / p.dur, 0.0, 1.0)
		var pos: Vector3 = p.desde.lerp(p.hasta, k)
		pos.y += sin(k * PI) * minf(2.5, (p.desde as Vector3).distance_to(p.hasta) * 0.35)
		p.nodo.position = pos
		if p.has("gira"):
			p.nodo.rotation = Vector3(p.t * 9.0, p.t * 3.0, 0.0)
		if k >= 1.0:
			p.nodo.queue_free()
			_piedras.erase(p)
			p.cb.call()


# ------------------------------------------------------------------ mosquetes y huellas
var _lineas := {}          # guardia -> [MeshInstance3D, StandardMaterial3D, vida]
var _huellas: Array = []   # [MeshInstance3D, material, edad]
var _mat_huella: StandardMaterial3D
var _malla_huella: QuadMesh


## Línea roja de puntería mientras el soldado apunta (se llena al acercarse el tiro).
func linea_tiro(g: Node3D, c: Node3D, avance: float) -> void:
	var datos: Array = _lineas.get(g, [])
	if datos.is_empty():
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.035, 0.035, 1.0)
		mi.mesh = b
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.no_depth_test = true
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		datos = [mi, m, 0.0]
		_lineas[g] = datos
	var a := g.global_position + Vector3(0, 1.4, 0)
	var z := c.global_position + Vector3(0, 1.0, 0)
	var mi: MeshInstance3D = datos[0]
	mi.visible = true
	var largo := a.distance_to(z)
	mi.global_transform = Transform3D(Basis.looking_at(z - a, Vector3.UP).scaled(Vector3(1, 1, largo)), a.lerp(z, 0.5))
	datos[1].albedo_color = Color(1.0, 0.15 + 0.5 * (1.0 - avance), 0.1, 0.35 + 0.55 * avance)
	datos[2] = 0.12


## Fogonazo, humo blanco de pólvora negra y el rastro de la bala.
func disparo(boca: Vector3, destino: Vector3) -> void:
	var luz := OmniLight3D.new()
	luz.light_color = Color(1.0, 0.75, 0.4)
	luz.light_energy = 6.0
	luz.omni_range = 7.0
	luz.position = boca
	add_child(luz)
	create_tween().tween_property(luz, "light_energy", 0.0, 0.18).finished.connect(luz.queue_free)
	var fogon := _particulas(10, 0.35, Color(1.0, 0.8, 0.4), true)
	fogon.one_shot = true
	fogon.explosiveness = 1.0
	fogon.lifetime = 0.15
	fogon.direction = (destino - boca).normalized()
	fogon.spread = 12.0
	fogon.initial_velocity_min = 4.0
	fogon.initial_velocity_max = 7.0
	fogon.gravity = Vector3.ZERO
	fogon.position = boca
	add_child(fogon)
	fogon.emitting = true
	var humo_t := _particulas(26, 0.9, Color(0.86, 0.86, 0.84, 0.75))
	humo_t.one_shot = true
	humo_t.explosiveness = 0.85
	humo_t.lifetime = 2.6
	humo_t.direction = (destino - boca).normalized()
	humo_t.spread = 25.0
	humo_t.initial_velocity_min = 0.6
	humo_t.initial_velocity_max = 2.2
	humo_t.gravity = Vector3(0.3, 0.35, 0)
	humo_t.damping_min = 1.0
	humo_t.damping_max = 2.0
	humo_t.position = boca
	add_child(humo_t)
	humo_t.emitting = true
	get_tree().create_timer(3.2).timeout.connect(humo_t.queue_free)
	get_tree().create_timer(0.6).timeout.connect(fogon.queue_free)


## Una huella en el barro; se borra sola con la garúa.
func huella(pos: Vector3, giro: float, honda: bool) -> MeshInstance3D:
	if _mat_huella == null:
		_mat_huella = StandardMaterial3D.new()
		_mat_huella.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat_huella.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat_huella.albedo_texture = textura_suave()
		_mat_huella.vertex_color_use_as_albedo = true
		_malla_huella = QuadMesh.new()
		_malla_huella.size = Vector2(0.13, 0.27)
		_malla_huella.orientation = PlaneMesh.FACE_Y
	var mi := MeshInstance3D.new()
	mi.mesh = _malla_huella
	var m := _mat_huella.duplicate() as StandardMaterial3D
	m.albedo_color = Color(0.13, 0.09, 0.06, 0.75 if honda else 0.5)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(pos.x, 0.035, pos.z)
	mi.rotation.y = giro
	add_child(mi)
	_huellas.append([mi, m, 0.0, 0.75 if honda else 0.5])
	if _huellas.size() > 220:
		var vieja: Array = _huellas.pop_front()
		vieja[0].queue_free()
	return mi


func _physics_process(delta: float) -> void:
	for g in _lineas.keys():
		var d: Array = _lineas[g]
		d[2] -= delta
		if d[2] <= 0.0 or not is_instance_valid(g):
			d[0].visible = false
	for h in _huellas.duplicate():
		h[2] += delta
		var a: float = h[3] * clampf(1.0 - (h[2] - 18.0) / 12.0, 0.0, 1.0)
		h[1].albedo_color.a = a
		if h[2] > 30.0:
			h[0].queue_free()
			_huellas.erase(h)
