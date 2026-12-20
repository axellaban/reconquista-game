class_name ConoVision
extends MeshInstance3D
## Dibuja el cono de visión de un guardia "apoyado" sobre la ciudad: se corta en los
## muros y, si el guardia está en un techo, se apoya sobre techos o calle según la celda.

const SHADER := preload("res://shaders/cono.gdshader")
const RAYOS := 22
const PASO := 0.5

var guardia: Guardia
var mision: Mision
var _mat: ShaderMaterial
var _malla := ArrayMesh.new()
var _ultima_pos := Vector3(INF, 0, 0)
var _ultima_mirada := 0.0
var _ultimo_color := Color.BLACK


func preparar(g: Guardia, m: Mision) -> void:
	guardia = g
	mision = m
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = _malla
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("cerca", Guardia.CERCA / Guardia.ALCANCE)
	material_override = _mat
	global_transform = Transform3D.IDENTITY


func _process(_delta: float) -> void:
	var col := guardia.color_cono()
	if col != _ultimo_color:
		_mat.set_shader_parameter("color", col)
		_mat.set_shader_parameter("opacidad", 0.55 if guardia.estado == Guardia.Estado.ALARMA else 0.42)
		_ultimo_color = col
	var pos := guardia.global_position
	if pos.distance_to(_ultima_pos) < 0.04 and absf(angle_difference(guardia.mirada, _ultima_mirada)) < 0.01:
		return
	_ultima_pos = pos
	_ultima_mirada = guardia.mirada
	_reconstruir()


func _altura(x: float, z: float) -> float:
	if guardia.capa_guardia == Mision.Capa.AZOTEA and mision.techada(floori(x), floori(z)):
		return Mision.ALTURA[Mision.Capa.AZOTEA] + 0.05
	return 0.07


func _reconstruir() -> void:
	var origen := Vector2(guardia.global_position.x, guardia.global_position.z)
	var rayos: Array = []
	for i in RAYOS + 1:
		var ang := guardia.mirada - Guardia.FOV * 0.5 + Guardia.FOV * float(i) / RAYOS
		var dir := Vector2(cos(ang), sin(ang))
		var muestras := PackedVector3Array()
		var dists := PackedFloat32Array()
		var dist := 0.0
		while true:
			var p := origen + dir * dist
			if dist > 0.0 and guardia.capa_guardia == Mision.Capa.SUPERFICIE \
					and mision.bloquea_vision(Mision.Capa.SUPERFICIE, floori(p.x), floori(p.y)):
				break
			muestras.append(Vector3(p.x, _altura(p.x, p.y), p.y))
			dists.append(dist / Guardia.ALCANCE)
			if dist >= Guardia.ALCANCE:
				break
			dist = minf(dist + PASO, Guardia.ALCANCE)
		rayos.append([muestras, dists])
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	for i in RAYOS:
		var a: PackedVector3Array = rayos[i][0]
		var da: PackedFloat32Array = rayos[i][1]
		var b: PackedVector3Array = rayos[i + 1][0]
		var db: PackedFloat32Array = rayos[i + 1][1]
		var n := maxi(a.size(), b.size())
		for j in n - 1:
			var ja := mini(j, a.size() - 1)
			var ja1 := mini(j + 1, a.size() - 1)
			var jb := mini(j, b.size() - 1)
			var jb1 := mini(j + 1, b.size() - 1)
			if ja != ja1:
				_tri(verts, uvs, a[ja], da[ja], a[ja1], da[ja1], b[jb], db[jb])
			if jb != jb1:
				_tri(verts, uvs, a[ja1], da[ja1], b[jb1], db[jb1], b[jb], db[jb])
	_malla.clear_surfaces()
	if verts.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	_malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


func _tri(v: PackedVector3Array, uv: PackedVector2Array, p1: Vector3, d1: float, p2: Vector3, d2: float, p3: Vector3, d3: float) -> void:
	v.append(p1)
	v.append(p2)
	v.append(p3)
	uv.append(Vector2(d1, 0))
	uv.append(Vector2(d2, 0))
	uv.append(Vector2(d3, 0))
