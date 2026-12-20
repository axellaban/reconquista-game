class_name Subsuelo
extends Node3D
## Vista en corte del subsuelo: bloques de tierra que desaparecen al cavar,
## cimientos de piedra, puntales de madera y la zona objetivo marcada en rojo.

const Y_PISO := -3.0
const ALTO_BLOQUE := 2.6

var mision: Mision
var _tierra := MultiMeshInstance3D.new()
var _indices := {}
var _marcas_objetivo := {}
var _rng := RandomNumberGenerator.new()


func preparar(m: Mision) -> void:
	mision = m
	_rng.seed = 1806
	# piso del túnel
	var piso := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = Vector2(m.ancho, m.alto)
	piso.mesh = plano
	piso.position = Vector3(m.ancho * 0.5, Y_PISO, m.alto * 0.5)
	piso.material_override = Estilo.material_acuarela(Color(0.5, 0.38, 0.26), false)
	add_child(piso)
	# bloques de tierra
	var caja := BoxMesh.new()
	caja.size = Vector3(1.0, ALTO_BLOQUE, 1.0)
	caja.material = _material_tierra()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = caja
	mm.instance_count = m.ancho * m.alto
	_tierra.multimesh = mm
	_tierra.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_tierra)
	var i := 0
	for y in m.alto:
		for x in m.ancho:
			_indices[Vector2i(x, y)] = i
			var c := m.sub(x, y)
			var t := Transform3D(Basis(), Vector3(x + 0.5, Y_PISO + ALTO_BLOQUE * 0.5, y + 0.5))
			if c in "o_":
				t = t.scaled_local(Vector3.ZERO)
			mm.set_instance_transform(i, t)
			var k := _rng.randf_range(0.85, 1.05)
			var col := Color(0.42 * k, 0.31 * k, 0.21 * k)
			if c == "#":
				col = Color(0.5 * k, 0.5 * k, 0.48 * k)
			elif c == "!":
				col = Color(0.55 * k, 0.24 * k, 0.18 * k)
			mm.set_instance_color(i, col)
			i += 1
	for p in m.objetivo:
		var marca := MeshInstance3D.new()
		var q := PlaneMesh.new()
		q.size = Vector2(0.96, 0.96)
		marca.mesh = q
		marca.material_override = _material_marca()
		marca.position = Vector3(p.x + 0.5, Y_PISO + ALTO_BLOQUE + 0.02, p.y + 0.5)
		add_child(marca)
		_marcas_objetivo[p] = marca
	_agregar_sotano()


func _material_tierra() -> ShaderMaterial:
	var mat := Estilo.material_acuarela(Color.WHITE, false, true).duplicate()
	return mat


func _material_marca() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.85, 0.15, 0.1, 0.45)
	return mat


func _agregar_sotano() -> void:
	# barriles y un farol en el sótano de la casa alquilada
	for y in mision.alto:
		for x in mision.ancho:
			if mision.sub(x, y) == "o" and (x + y) % 3 == 0:
				_puntal(x, y)


func _puntal(x: int, y: int) -> void:
	var madera := Estilo.material_acuarela(Color(0.42, 0.28, 0.17), false)
	for dx in [-0.42, 0.42]:
		var poste := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.1, 2.3, 0.1)
		poste.mesh = b
		poste.material_override = madera
		poste.position = Vector3(x + 0.5 + dx, Y_PISO + 1.15, y + 0.5)
		add_child(poste)
	var viga := MeshInstance3D.new()
	var bv := BoxMesh.new()
	bv.size = Vector3(1.0, 0.12, 0.14)
	viga.mesh = bv
	viga.material_override = madera
	viga.position = Vector3(x + 0.5, Y_PISO + 2.3, y + 0.5)
	add_child(viga)


func cavada(c: Vector2i) -> void:
	var i: int = _indices[c]
	_tierra.multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3(c.x + 0.5, Y_PISO, c.y + 0.5)))
	if _marcas_objetivo.has(c):
		_marcas_objetivo[c].position.y = Y_PISO + 0.03
	if (c.x * 7 + c.y * 3) % 3 == 0:
		_puntal(c.x, c.y)
