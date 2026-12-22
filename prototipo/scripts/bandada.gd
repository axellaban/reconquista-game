class_name Bandada
extends MultiMeshInstance3D
## Palomas dormidas en las cornisas: un tiro o un estallido las levanta a todas, dan una vuelta y se vuelven a posar.

const SOMBREADOR := preload("res://shaders/paloma.gdshader")
const VUELTA := 17.0

var juego: Node
var _aves: Array = []


func preparar(j: Node, cornisas: Array, cuantas := 26) -> void:
	juego = j
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = _malla()
	multimesh.instance_count = cuantas
	var m := ShaderMaterial.new()
	m.shader = SOMBREADOR
	material_override = m
	extra_cull_margin = 40.0
	for i in cuantas:
		var c: Array = cornisas[i % cornisas.size()]      # [desde, hasta]
		var p: Vector3 = (c[0] as Vector3).lerp(c[1], randf())
		_aves.append({"casa": p, "pos": p, "rumbo": randf() * TAU, "t": -1.0, "fase": randf(), "radio": randf_range(6.0, 13.0), "alto": randf_range(5.0, 9.0), "sale": randf_range(0.0, 0.5)})
		_poner(i, 0.0)


func espantar(donde: Vector3, radio: float) -> void:
	var alguna := false
	for a: Dictionary in _aves:
		if a.t < 0.0 and (a.casa as Vector3).distance_to(donde) < radio:
			a.t = 0.0
			a.sale = randf_range(0.0, 0.45)
			alguna = true
	if alguna:
		juego.sonido.efecto("aleteo", donde + Vector3(0, 4, 0), 0.0, 0.08)


func _process(delta: float) -> void:
	for i in _aves.size():
		var a: Dictionary = _aves[i]
		if a.t < 0.0:
			continue
		a.t += delta
		var k := clampf((a.t - a.sale) / VUELTA, 0.0, 1.0)
		if k >= 1.0:
			a.t = -1.0
			a.pos = a.casa
			_poner(i, 0.0)
			continue
		# sube en espiral, da una vuelta larga y baja al mismo lugar
		var sube := sin(PI * clampf(pow(k, 0.55), 0.0, 1.0))
		var ang: float = a.fase * TAU + k * TAU * 1.6
		var c: Vector3 = a.casa
		var p := c + Vector3((cos(ang) - cos(a.fase * TAU)) * a.radio, a.alto * sube, (sin(ang) - sin(a.fase * TAU)) * a.radio) * smoothstep(0.0, 0.18, k) * smoothstep(1.0, 0.8, k)
		p.y = c.y + a.alto * sube
		var v: Vector3 = p - a.pos
		if v.length() > 0.002:
			a.rumbo = lerp_angle(a.rumbo, atan2(v.x, v.z), 0.25)
		a.pos = p
		_poner(i, 1.0 if k > 0.0 else 0.0)


func _poner(i: int, vuela: float) -> void:
	var a: Dictionary = _aves[i]
	multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, a.rumbo), a.pos))
	multimesh.set_instance_custom_data(i, Color(vuela, a.fase, 0, 0))


## Cuerpo afinado y dos alas; en UV2.x va cuánto se mueve cada vértice con el aleteo.
func _malla() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var perfil := [[0.15, 0.0, 0.0], [0.11, 0.030, 0.022], [0.05, 0.040, 0.0], [-0.04, 0.036, 0.0], [-0.10, 0.018, 0.0], [-0.19, 0.030, -0.002]]
	var lados := 6
	for i in perfil.size() - 1:
		for j in lados:
			var q: Array[Vector3] = []
			for par: Array in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var s: Array = perfil[par[0]]
				var ang := TAU * float(par[1]) / lados
				var fino := 0.25 if par[0] == perfil.size() - 1 else 1.0
				q.append(Vector3(cos(ang) * s[1], 0.05 + s[2] + sin(ang) * s[1] * fino, s[0]))
			for k: int in [0, 2, 1, 0, 3, 2]:
				st.set_uv2(Vector2.ZERO)
				st.set_uv(Vector2(0.0, 0.0))
				st.add_vertex(q[k])
	for lado: float in [-1.0, 1.0]:
		var a := Vector3(lado * 0.03, 0.075, 0.07)
		var b := Vector3(lado * 0.03, 0.075, -0.05)
		var c := Vector3(lado * 0.15, 0.075, 0.085)
		var d := Vector3(lado * 0.14, 0.075, -0.045)
		var e := Vector3(lado * 0.29, 0.075, -0.01)
		for v: Array in [[a, 0.0], [c, 0.5], [b, 0.0], [b, 0.0], [c, 0.5], [d, 0.5], [c, 0.5], [e, 1.0], [d, 0.5]]:
			st.set_uv2(Vector2(v[1], lado))
			st.set_uv(Vector2(1.0, 0.0))
			st.add_vertex(v[0])
	st.generate_normals()
	return st.commit()
