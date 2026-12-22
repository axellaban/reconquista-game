class_name Subsuelo
extends Node3D
## Vista en corte del subsuelo: bloques de tierra que desaparecen al cavar,
## cimientos de piedra, puntales de madera y la zona objetivo marcada en rojo.

const Y_PISO := -3.0
const ALTO_BLOQUE := 1.1      # el túnel se ve como zanja: la tierra no tapa a nadie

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
	piso.material_override = Estilo.material_acuarela(Color(0.62, 0.46, 0.31), false, false, 0.22, "tierra")
	add_child(piso)
	# el pozo: paredes de tierra desde la calle hasta donde se cortó
	var borde := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.flip_faces = true
	bb.size = Vector3(m.ancho, 1.96, m.alto)
	borde.mesh = bb
	borde.position = Vector3(m.ancho * 0.5, -1.0, m.alto * 0.5)
	borde.material_override = Estilo.material_acuarela(Color(0.36, 0.26, 0.18), false, false, 0.25, "tierra")
	borde.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(borde)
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
			var k := _rng.randf_range(0.95, 1.02)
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
	var mat := Estilo.material_acuarela(Color(1.0, 0.92, 0.84), false, true, 0.42, "tierra").duplicate()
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
	var madera := Estilo.material_acuarela(Color(0.62, 0.42, 0.25), false, false, 0.2, "madera")
	for dx in [-0.42, 0.42]:
		var poste := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.1, ALTO_BLOQUE + 0.12, 0.1)
		poste.mesh = b
		poste.material_override = madera
		poste.position = Vector3(x + 0.5 + dx, Y_PISO + (ALTO_BLOQUE + 0.12) * 0.5, y + 0.5)
		add_child(poste)
	# tablones que sostienen la tierra a los costados
	for dx in [-0.47, 0.47]:
		var tabla := MeshInstance3D.new()
		var bt := BoxMesh.new()
		bt.size = Vector3(0.05, 0.2, 0.96)
		tabla.mesh = bt
		tabla.material_override = madera
		tabla.position = Vector3(x + 0.5 + dx, Y_PISO + ALTO_BLOQUE - 0.14, y + 0.5)
		add_child(tabla)


func cavada(c: Vector2i) -> void:
	var i: int = _indices[c]
	_tierra.multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3(c.x + 0.5, Y_PISO, c.y + 0.5)))
	if _marcas_objetivo.has(c):
		_marcas_objetivo[c].position.y = Y_PISO + 0.03
	if (c.x * 7 + c.y * 3) % 3 == 0:
		_puntal(c.x, c.y)
