class_name ConoVision
extends MeshInstance3D
## Dibuja el cono de visión de un guardia "apoyado" sobre la ciudad: se corta en los
## muros y, si el guardia está en un techo, se apoya sobre techos o calle según la celda.

const SHADER := preload("res://shaders/cono.gdshader")
const RAYOS := 34
const PASO := 0.5

var guardia: Guardia
var mision: Mision
var _mat: ShaderMaterial
var _malla := ArrayMesh.new()
var _ultima_pos := Vector3(INF, 0, 0)
var _ultima_mirada := 0.0
var _ultimo_color := Color.BLACK
var _presencia := 0.0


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


## Como en los tácticos de hoy, no se dibujan todos a la vez: el que se mira con el mouse, el que
## sospecha o busca, y el que tiene a uno de los nuestros al alcance. Alt los muestra todos.
func _importa() -> bool:
	var j: Node = guardia.juego
	if j.mostrar_todo or guardia == j.guardia_hover or guardia == j.guardia_fijado:
		return true
	if not guardia.activo():
		return false
	if guardia.estado != Guardia.Estado.RUTINA or guardia.alerta > 0.02:
		return true
	for c: Comando in j.comandos:
		if c.capa() == Mision.Capa.SUBSUELO:
			continue
		var d := c.global_position - guardia.global_position
		var plano := Vector2(d.x, d.z)
		if plano.length() < Guardia.ALCANCE + 1.5 and absf(angle_difference(plano.angle(), guardia.mirada)) < Guardia.FOV * 0.5 + 0.35 \
				and mision.sup(c.celda().x, c.celda().y) != "_":
			return true
	return false


func _process(delta: float) -> void:
	_presencia = move_toward(_presencia, 1.0 if _importa() else 0.0, delta * 4.0)
	visible = _presencia > 0.01
	_mat.set_shader_parameter("presencia", _presencia)
	if not visible:
		return
	_mat.set_shader_parameter("alerta", guardia.alerta if guardia.estado == Guardia.Estado.SOSPECHA else 0.0)
	var col := guardia.color_cono()
	if col != _ultimo_color:
		_mat.set_shader_parameter("color", col)
		_mat.set_shader_parameter("opacidad", 0.5 if guardia.estado == Guardia.Estado.ALARMA else 0.27)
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
				# el cono termina justo contra el muro, no medio metro antes
				var a := dist - PASO
				var b := dist
				for _k in 5:
					var m := (a + b) * 0.5
					var pm := origen + dir * m
					if mision.bloquea_vision(Mision.Capa.SUPERFICIE, floori(pm.x), floori(pm.y)):
						b = m
					else:
						a = m
				var pf := origen + dir * a
				muestras.append(Vector3(pf.x, _altura(pf.x, pf.y), pf.y))
				dists.append(a / Guardia.ALCANCE)
				break
			var h := _altura(p.x, p.y)
			if dist > 0.0 and absf(h - muestras[-1].y) > 1.0:
				# borde del techo: dos puntos en el mismo lugar, uno arriba y otro abajo
				var a := dist - PASO
				var b := dist
				var ha := muestras[-1].y
				for _k in 5:
					var m := (a + b) * 0.5
					var pm := origen + dir * m
					if absf(_altura(pm.x, pm.y) - ha) < 0.5:
						a = m
					else:
						b = m
				var pa := origen + dir * a
				var pb := origen + dir * b
				muestras.append(Vector3(pa.x, ha, pa.y))
				dists.append(a / Guardia.ALCANCE)
				muestras.append(Vector3(pb.x, h, pb.y))
				dists.append(b / Guardia.ALCANCE)
			muestras.append(Vector3(p.x, h, p.y))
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
		var ua := float(i) / RAYOS
		var ub := float(i + 1) / RAYOS
		# se cosen los dos rayos avanzando siempre el más corto (tienen cortes en lugares distintos)
		var ja := 0
		var jb := 0
		while ja < a.size() - 1 or jb < b.size() - 1:
			var avanza_a := jb >= b.size() - 1 or (ja < a.size() - 1 and da[ja + 1] <= db[jb + 1])
			if avanza_a:
				if _mismo_nivel(a[ja], a[ja + 1], b[jb]):
					_tri(verts, uvs, a[ja], Vector2(da[ja], ua), a[ja + 1], Vector2(da[ja + 1], ua), b[jb], Vector2(db[jb], ub))
				ja += 1
			else:
				if _mismo_nivel(a[ja], b[jb + 1], b[jb]):
					_tri(verts, uvs, a[ja], Vector2(da[ja], ua), b[jb + 1], Vector2(db[jb + 1], ub), b[jb], Vector2(db[jb], ub))
				jb += 1
	_malla.clear_surfaces()
	if verts.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	_malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


func _mismo_nivel(p: Vector3, q: Vector3, r: Vector3) -> bool:
	return absf(p.y - q.y) < 1.0 and absf(q.y - r.y) < 1.0


func _tri(v: PackedVector3Array, uv: PackedVector2Array, p1: Vector3, u1: Vector2, p2: Vector3, u2: Vector2, p3: Vector3, u3: Vector2) -> void:
	v.append(p1)
	v.append(p2)
	v.append(p3)
	uv.append(u1)
	uv.append(u2)
	uv.append(u3)
