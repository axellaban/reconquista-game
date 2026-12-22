class_name Subsuelo
extends Node3D
## El sótano y el túnel vistos en corte. Lo cavado se arma con malla propia, celda por celda:
## piso con cascotes, paredes de tierra con vetas y salientes, puntales de quebracho y velas.

const Y_PISO := -3.0
const ALTO_BLOQUE := 1.1      # el túnel se ve como zanja: la tierra no tapa a nadie
const N := 7                  # subdivisiones por metro
const VECINAS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const ALCANCE_LUZ := 3.4

var mision: Mision
var _celdas := {}             # Vector2i -> MeshInstance3D
var _marcos := {}             # Vector2i -> Node3D
var _marcas_objetivo := {}
var _velas: Array = []        # [luz, llama, celda]
var _img_celdas: Image
var _img_cerca: Image
var _tex_celdas: ImageTexture
var _tex_cerca: ImageTexture
var _ruido := FastNoiseLite.new()
var _mat_pared: ShaderMaterial
var _mat_madera: ShaderMaterial
var _mat_ladrillo: ShaderMaterial
var _mat_baldosa: ShaderMaterial
var _sotano := Rect2i()
var _t := 0.0
var _fuerza_vela := 1.0 if Entorno.moderno() else 0.8


func preparar(m: Mision) -> void:
	mision = m
	_ruido.seed = 1806
	_ruido.frequency = 0.85
	_ruido.fractal_octaves = 3
	_mat_pared = Estilo.material_acuarela(Color(1, 1, 1), false, true, 0.0, "tierra").duplicate()
	_mat_pared.set_shader_parameter("metros", 1.7)
	_mat_pared.set_shader_parameter("relieve", 1.5)
	_mat_pared.set_shader_parameter("doble_cara", true)
	_mat_madera = Estilo.material_acuarela(Color(0.40, 0.27, 0.17), false, false, 0.0, "madera").duplicate()
	_mat_madera.set_shader_parameter("bajo_tierra", true)
	_mat_ladrillo = Estilo.material_acuarela(Color(1, 1, 1), false, true, 0.0, "ladrillo").duplicate()
	_mat_ladrillo.set_shader_parameter("doble_cara", true)
	_mat_baldosa = Estilo.material_acuarela(Color(1, 1, 1), false, true, 0.0, "baldosa").duplicate()
	# las celdas tienen el origen en y = 0: sin esto se esconderían con lo de arriba
	for mat: ShaderMaterial in [_mat_pared, _mat_ladrillo, _mat_baldosa]:
		mat.set_shader_parameter("bajo_tierra", true)
	for y in m.alto:
		for x in m.ancho:
			if m.sub(x, y) == "o":
				var c := Rect2i(x, y, 1, 1)
				_sotano = c if _sotano.size == Vector2i.ZERO else _sotano.merge(c)
	_mapas()
	_tapa()
	for y in m.alto:
		for x in m.ancho:
			if _hueco(Vector2i(x, y)):
				_armar(Vector2i(x, y))
	for p in m.objetivo:
		var marca := MeshInstance3D.new()
		var q := PlaneMesh.new()
		q.size = Vector2(1.0, 1.0)
		marca.mesh = q
		marca.material_override = _material_marca()
		marca.position = Vector3(p.x + 0.5, Y_PISO + 0.07, p.y + 0.5)
		marca.visible = false
		add_child(marca)
		_marcas_objetivo[Vector2i(p.x, p.y)] = marca
	_amueblar_sotano()


func _hueco(c: Vector2i) -> bool:
	return mision.dentro(c.x, c.y) and mision.sub(c.x, c.y) in "o_"


# ------------------------------------------------------------------ la tierra sin cavar
func _mapas() -> void:
	_img_celdas = Image.create(mision.ancho, mision.alto, false, Image.FORMAT_RGB8)
	_img_cerca = Image.create(mision.ancho * 3, mision.alto * 3, false, Image.FORMAT_L8)
	for y in mision.alto:
		for x in mision.ancho:
			_pintar(Vector2i(x, y))
			if _hueco(Vector2i(x, y)):
				_acercar(Vector2i(x, y))
	_tex_celdas = ImageTexture.create_from_image(_img_celdas)
	_tex_cerca = ImageTexture.create_from_image(_img_cerca)


func _pintar(c: Vector2i) -> void:
	var objetivo := mision.es_objetivo(c.x, c.y)
	_img_celdas.set_pixel(c.x, c.y, Color(1.0 if _hueco(c) else 0.0, 1.0 if mision.sub(c.x, c.y) == "#" else 0.0, 1.0 if objetivo else 0.0))


func _acercar(c: Vector2i) -> void:
	var r := int(ceil(ALCANCE_LUZ * 3.0)) + 3
	for y in range(maxi(0, c.y * 3 - r), mini(mision.alto * 3, c.y * 3 + r)):
		for x in range(maxi(0, c.x * 3 - r), mini(mision.ancho * 3, c.x * 3 + r)):
			var p := Vector2((x + 0.5) / 3.0, (y + 0.5) / 3.0)
			var d := Vector2(maxf(absf(p.x - c.x - 0.5) - 0.5, 0.0), maxf(absf(p.y - c.y - 0.5) - 0.5, 0.0)).length()
			var v := clampf(1.0 - d / ALCANCE_LUZ, 0.0, 1.0)
			if v > _img_cerca.get_pixel(x, y).r:
				_img_cerca.set_pixel(x, y, Color(v, v, v))


func _plano_de_arriba() -> ImageTexture:
	var img := Image.create(mision.ancho, mision.alto, false, Image.FORMAT_R8)
	for y in mision.alto:
		for x in mision.ancho:
			if mision.sup(x, y) in "#WDG":
				img.set_pixel(x, y, Color.WHITE)
	return ImageTexture.create_from_image(img)


func _tapa() -> void:
	var mi := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(mision.ancho, mision.alto)
	mi.mesh = q
	mi.position = Vector3(mision.ancho * 0.5, Y_PISO + ALTO_BLOQUE, mision.alto * 0.5)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/tierra_corte.gdshader")
	m.set_shader_parameter("celdas", _tex_celdas)
	m.set_shader_parameter("plano", _plano_de_arriba())
	m.set_shader_parameter("tex_ladrillo", Estilo._tex("ladrillo_color"))
	m.set_shader_parameter("sotano", Vector4(_sotano.position.x, _sotano.position.y, _sotano.end.x, _sotano.end.y))
	m.set_shader_parameter("cercania", _tex_cerca)
	m.set_shader_parameter("tex_color", Estilo._tex("tierra_color"))
	m.set_shader_parameter("tex_relieve", Estilo._tex("tierra_relieve"))
	m.set_shader_parameter("tamano", Vector2(mision.ancho, mision.alto))
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# el borde del pozo, desde la calle hasta el corte
	var borde := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.flip_faces = true
	bb.size = Vector3(mision.ancho, 3.4, mision.alto)      # el fondo queda por debajo del piso del túnel
	borde.mesh = bb
	borde.position = Vector3(mision.ancho * 0.5, -1.72, mision.alto * 0.5)
	borde.material_override = Estilo.material_acuarela(Color(0.13, 0.095, 0.07), false, false, 0.05, "tierra")
	borde.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(borde)


# ------------------------------------------------------------------ lo cavado
## Cuánto sobresale la pared hacia adentro en un punto (metros).
func _saliente(p: Vector3) -> float:
	var v := _ruido.get_noise_3d(p.x * 1.6, p.y * 1.9, p.z * 1.6) * 0.5 + 0.5
	return 0.02 + 0.20 * v * v + 0.05 * clampf((Y_PISO + 0.25 - p.y) / 0.25, 0.0, 1.0)


func _alto_piso(x: float, z: float) -> float:
	return Y_PISO + 0.02 + 0.05 * (_ruido.get_noise_2d(x * 2.3, z * 2.3) * 0.5 + 0.5)


## Las vetas: humus arriba, tierra colorada en el medio y tosca clara abajo.
func _veta(p: Vector3) -> Color:
	var h := (p.y - Y_PISO) / ALTO_BLOQUE + _ruido.get_noise_2d(p.x * 0.9 + 31.0, p.z * 0.9) * 0.16
	var c := Color(0.50, 0.44, 0.35).lerp(Color(0.44, 0.315, 0.215), smoothstep(0.20, 0.34, h))
	c = c.lerp(Color(0.25, 0.19, 0.145), smoothstep(0.72, 0.88, h))
	return c * 1.15 * (0.55 + 0.45 * smoothstep(0.0, 0.30, (p.y - Y_PISO) / ALTO_BLOQUE))      # el rincón junta sombra


func _grilla(st: SurfaceTool, base: int, na: int, nb: int, dar_vuelta: bool) -> int:
	for b in nb:
		for a in na:
			var i := base + b * (na + 1) + a
			var q := [i, i + 1, i + na + 2, i, i + na + 2, i + na + 1]
			if dar_vuelta:
				q.reverse()
			for k in q:
				st.add_index(k)
	return base + (na + 1) * (nb + 1)


func _armar(c: Vector2i) -> void:
	if _celdas.has(c):
		(_celdas[c] as Node).queue_free()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := 0
	var de_ladrillo := mision.sub(c.x, c.y) == "o"
	for b in N + 1:
		for a in N + 1:
			var x := c.x + float(a) / N
			var z := c.y + float(b) / N
			# contra las paredes el piso se oscurece
			var luz := 1.0
			for d: Vector2i in VECINAS:
				if not _hueco(c + d):
					var dist := (1.0 - float(a) / N if d.x > 0 else float(a) / N) if d.x != 0 else (1.0 - float(b) / N if d.y > 0 else float(b) / N)
					luz = minf(luz, 0.42 + 0.58 * smoothstep(0.05, 0.42, dist))
			st.set_color((Color(0.50, 0.42, 0.35) if de_ladrillo else Color(0.52, 0.415, 0.315)) * luz)
			st.set_smooth_group(0)
			st.add_vertex(Vector3(x, Y_PISO + 0.03 if de_ladrillo else _alto_piso(x, z), z))
	base = _grilla(st, base, N, N, false)
	st.generate_normals()
	var malla := st.commit()
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	base = 0
	for d: Vector2i in VECINAS:
		if _hueco(c + d):
			continue
		var lado := Vector2i(absi(d.y), absi(d.x))
		# en las esquinas que doblan hacia afuera la pared no puede salirse
		var libre_a := _hueco(c - lado) and _hueco(c - lado + d)
		var libre_b := _hueco(c + lado) and _hueco(c + lado + d)
		var filas := N + 1            # la última fila es el labio de arriba
		for b in filas + 1:
			for a in N + 1:
				var f := float(a) / N
				var p := Vector3(c.x + 0.5 + d.x * 0.5, 0.0, c.y + 0.5 + d.y * 0.5) + Vector3(lado.x, 0, lado.y) * (f - 0.5)
				p.y = Y_PISO + ALTO_BLOQUE * minf(float(b) / N, 1.0)
				var s := 0.015 if de_ladrillo else _saliente(p)
				if libre_a:
					s *= smoothstep(0.0, 0.3, f)
				if libre_b:
					s *= smoothstep(0.0, 0.3, 1.0 - f)
				if b == filas:
					s = -0.02
				if de_ladrillo:
					# encalado viejo sobre el ladrillo: más limpio arriba, húmedo abajo
					var hh := (p.y - Y_PISO) / ALTO_BLOQUE
					st.set_color(Color(0.56, 0.47, 0.39) * (0.50 + 0.50 * smoothstep(0.0, 0.55, hh + _ruido.get_noise_2d(p.x * 2.0 + p.z * 2.0, 7.0) * 0.25)))
				else:
					st.set_color(_veta(p))
				st.set_smooth_group(b if b == filas else 1)
				st.add_vertex(p - Vector3(d.x, 0, d.y) * s)
		base = _grilla(st, base, N, filas, d.x > 0 or d.y < 0)
	if base > 0:
		st.generate_normals()
		malla = st.commit(malla)
	var mi := MeshInstance3D.new()
	mi.mesh = malla
	mi.set_surface_override_material(0, _mat_baldosa if de_ladrillo else _mat_pared)
	if base > 0:
		mi.set_surface_override_material(1, _mat_ladrillo if de_ladrillo else _mat_pared)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_celdas[c] = mi


func cavada(c: Vector2i) -> void:
	_pintar(c)
	_acercar(c)
	_tex_celdas.update(_img_celdas)
	_tex_cerca.update(_img_cerca)
	_armar(c)
	for d: Vector2i in VECINAS:
		if _hueco(c + d):
			_armar(c + d)
			_revisar_marco(c + d)
	for d in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		if _hueco(c + d):
			_armar(c + d)
	if _marcas_objetivo.has(c):
		_marcas_objetivo[c].visible = true
	_cascotes(c)
	# un marco cada dos metros, en la celda que ya quedó atrás
	for d: Vector2i in VECINAS:
		var a := c + d
		if _hueco(a) and mision.sub(a.x, a.y) == "_" and (a.x + a.y) % 2 == 0 and not _marcos.has(a):
			_marco(a)


## 0: no hay dónde apoyar · 1: el túnel corre en z · 2: corre en x
func _rumbo(c: Vector2i) -> int:
	if not _hueco(c + Vector2i(1, 0)) and not _hueco(c + Vector2i(-1, 0)):
		return 1
	if not _hueco(c + Vector2i(0, 1)) and not _hueco(c + Vector2i(0, -1)):
		return 2
	return 0


func _revisar_marco(c: Vector2i) -> void:
	if _marcos.has(c) and _marcos[c].get_meta("rumbo") != _rumbo(c):
		_velas = _velas.filter(func(v): return v[2] != c)
		(_marcos[c] as Node).queue_free()
		_marcos.erase(c)


func _palo(padre: Node3D, desde: Vector3, hasta: Vector3, grueso: float) -> void:
	var mi := MeshInstance3D.new()
	var cil := CylinderMesh.new()
	cil.top_radius = grueso * 0.9
	cil.bottom_radius = grueso
	cil.height = desde.distance_to(hasta)
	cil.radial_segments = 9
	cil.rings = 1
	mi.mesh = cil
	mi.material_override = _mat_madera
	var eje := (hasta - desde).normalized()
	var otro := Vector3.RIGHT if absf(eje.x) < 0.9 else Vector3.FORWARD
	var bx := otro.cross(eje).normalized()
	mi.transform = Transform3D(Basis(bx, eje, bx.cross(eje)), (desde + hasta) * 0.5)
	padre.add_child(mi)


func _marco(c: Vector2i) -> void:
	var rumbo := _rumbo(c)
	if rumbo == 0:
		return
	var n := Node3D.new()
	n.set_meta("rumbo", rumbo)
	n.position = Vector3(c.x + 0.5, Y_PISO, c.y + 0.5)
	n.rotation.y = 0.0 if rumbo == 1 else PI * 0.5
	add_child(n)
	_marcos[c] = n
	var torc := _ruido.get_noise_2d(c.x * 9.1, c.y * 7.3) * 0.12
	var alto := ALTO_BLOQUE + 0.10
	_palo(n, Vector3(-0.38, 0, torc), Vector3(-0.35, alto, torc * 0.3), 0.062)
	_palo(n, Vector3(0.38, 0, -torc * 0.5), Vector3(0.36, alto, torc * 0.3), 0.066)
	_palo(n, Vector3(-0.62, alto + 0.04, torc * 0.3), Vector3(0.62, alto + 0.05, torc * 0.3 + 0.03), 0.07)
	# tablas que atajan la tierra
	for lado in [-1.0, 1.0]:
		for h in [0.42, 0.78]:
			var tabla := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.035, 0.17, 0.92)
			tabla.mesh = b
			tabla.material_override = _mat_madera
			tabla.position = Vector3(lado * 0.435, h, 0.0)
			tabla.rotation = Vector3(torc * 0.5 * lado, 0, 0)
			n.add_child(tabla)
	if (c.x + c.y) % 4 == 0:
		_vela(n, Vector3(0.29, 0.62, torc * 0.3), c)


func _vela(padre: Node3D, pos: Vector3, c: Vector2i) -> void:
	var repisa := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.13, 0.025, 0.13)
	repisa.mesh = b
	repisa.material_override = _mat_madera
	repisa.position = pos
	padre.add_child(repisa)
	var cera := MeshInstance3D.new()
	var cil := CylinderMesh.new()
	cil.top_radius = 0.022
	cil.bottom_radius = 0.028
	cil.height = 0.13
	cil.radial_segments = 8
	cera.mesh = cil
	cera.material_override = Estilo.material_acuarela(Color(0.85, 0.76, 0.55), false, false, 0.5)
	cera.position = pos + Vector3(0, 0.077, 0)
	padre.add_child(cera)
	var llama := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.10, 0.20)
	llama.mesh = q
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/llama.gdshader")
	m.set_shader_parameter("abajo", 1.0)
	llama.material_override = m
	llama.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	llama.position = pos + Vector3(0, 0.22, 0)
	padre.add_child(llama)
	var halo := MeshInstance3D.new()
	var qh := QuadMesh.new()
	halo.mesh = qh
	halo.scale = Vector3.ONE * 1.5
	var mh := ShaderMaterial.new()
	mh.shader = preload("res://shaders/halo.gdshader")
	mh.set_shader_parameter("abajo", 1.0)
	mh.set_shader_parameter("color", Color(1.0, 0.58, 0.24))
	mh.set_shader_parameter("fuerza", 0.30)
	halo.material_override = mh
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.position = llama.position
	padre.add_child(halo)
	var luz := OmniLight3D.new()
	luz.light_color = Color(1.0, 0.82, 0.62)
	luz.omni_range = 5.0
	luz.omni_attenuation = 1.3
	luz.light_energy = _fuerza_vela
	luz.position = Vector3(pos.x * 0.35, 1.25, pos.z) if c.x >= 0 else pos + Vector3(0, 0.75, 0)      # algo más alta: baña las dos paredes
	padre.add_child(luz)
	_velas.append([luz, llama, c])


## Lo que cae de la pala: terrones sueltos contra las paredes.
func _cascotes(c: Vector2i) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = c.x * 977 + c.y * 131
	var malla := _malla_de("roca")
	if malla == null:
		return
	for i in 5:
		var mi := MeshInstance3D.new()
		mi.mesh = malla
		mi.material_override = _mat_terron()
		var lado := -1.0 if rng.randf() < 0.5 else 1.0
		mi.position = Vector3(c.x + 0.5 + lado * rng.randf_range(0.18, 0.36), Y_PISO + 0.03, c.y + rng.randf_range(0.1, 0.9))
		if _rumbo(c) == 2:
			mi.position = Vector3(c.x + rng.randf_range(0.1, 0.9), Y_PISO + 0.03, c.y + 0.5 + lado * rng.randf_range(0.18, 0.36))
		mi.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, 0)
		mi.scale = Vector3.ONE * (rng.randf_range(0.05, 0.13) / maxf(malla.get_aabb().get_longest_axis_size(), 0.01))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


func _mat_terron() -> ShaderMaterial:
	return Estilo.material_acuarela(Color(0.34, 0.225, 0.145), false, false, 0.0, "tierra")


func _malla_de(pieza: String) -> Mesh:
	var escena := (load("res://assets/piezas/%s.glb" % pieza) as PackedScene).instantiate()
	var mallas := escena.find_children("*", "MeshInstance3D", true, false)
	var malla: Mesh = (mallas[0] as MeshInstance3D).mesh if mallas.size() == 1 else null
	escena.free()
	return malla


func _material_marca() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.85, 0.12, 0.06, 0.16)
	return mat


# ------------------------------------------------------------------ el sótano de la casa alquilada
func _pieza(nombre: String, pos: Vector3, giro: float, escala := 1.0) -> void:
	var escena := (load("res://assets/piezas/%s.glb" % nombre) as PackedScene).instantiate() as Node3D
	for mi: MeshInstance3D in escena.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i)
			if mat is BaseMaterial3D:
				mi.set_surface_override_material(i, Estilo.material_foto(mat, Color.WHITE, false))
	escena.position = pos
	escena.rotation.y = giro
	escena.scale = Vector3.ONE * escala
	add_child(escena)


func _amueblar_sotano() -> void:
	if _sotano.size == Vector2i.ZERO:
		return
	var a := _sotano.position
	var b := _sotano.end
	# todo contra las paredes: el paso queda libre
	var y := Y_PISO + 0.03
	_pieza("barril", Vector3(a.x + 0.36, y, a.y + 0.36), 0.4, 0.74)
	_pieza("barril", Vector3(a.x + 1.02, y, a.y + 0.34), 1.9, 0.70)
	_pieza("cajon", Vector3(a.x + 0.40, y, b.y - 0.36), 0.12, 0.72)
	_pieza("balde", Vector3(b.x - 0.28, y, a.y + 0.34), 0.0, 0.85)
	_pieza("cajon", Vector3(b.x - 0.36, y, b.y - 0.36), 0.5, 0.55)
	var n := Node3D.new()
	add_child(n)
	_vela(n, Vector3(b.x - 0.10, Y_PISO + 0.72, b.y - 1.25), Vector2i(-1, -1))
	_vela(n, Vector3(a.x + 1.55, Y_PISO + 0.72, b.y - 0.10), Vector2i(-2, -1))
	for s: Array in mision.subidas:
		if s[0].z == Mision.Capa.SUBSUELO:
			_escalera(n, Mision.celda_a_mundo(s[0]), Vector3(s[1].x - s[0].x, 0, s[1].y - s[0].y))


## La escalera de mano que cuelga de la trampilla (mismas medidas que las de los patios).
func _escalera(n: Node3D, pie: Vector3, d: Vector3) -> void:
	var lado := Vector3(-d.z, 0, d.x)
	var en := func(h: float, s: float) -> Vector3: return pie + d * (0.18 + 0.059 * h) + lado * s + Vector3(0, h, 0)
	for s: float in [-0.23, 0.23]:
		_palo(n, en.call(0.02, s), en.call(2.93, s), 0.036)
	for i in range(1, 9):
		_palo(n, en.call(i * 0.34, -0.25), en.call(i * 0.34, 0.25), 0.024)


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	for i in _velas.size():
		var f := sin(_t * 11.0 + i * 2.3) * 0.10 + sin(_t * 27.0 + i * 0.9) * 0.07
		(_velas[i][0] as OmniLight3D).light_energy = _fuerza_vela * (1.0 + f * 0.9)
		(_velas[i][1] as Node3D).scale = Vector3(1.0, 1.0 + f, 1.0)
