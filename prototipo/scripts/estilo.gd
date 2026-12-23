class_name Estilo
extends RefCounted
## Reemplaza los materiales que vienen de Blender por el shader de acuarela,
## respetando el color que se eligió en Blender.

const SHADER_ACUARELA := preload("res://shaders/acuarela.gdshader")
const SHADER_PERSONAJE := preload("res://shaders/personaje.gdshader")
## Materiales del nivel cuya variación de tono viene pintada en los vértices.
const CON_COLOR_VERTICE := ["barro", "baldosa", "azotea"]
const EMISIVOS := {"luz": 2.6}
## material -> [patrón del shader, textura, metros por azulejo, relieve]
const TEXTURAS := {
	"cal": [1, "revoque", 2.6, 1.0], "cal_sombra": [1, "revoque", 2.6, 1.0], "cal_ocre": [1, "revoque", 2.6, 1.0],
	"cal_rosa": [1, "revoque", 2.6, 1.0], "cal_celeste": [1, "revoque", 2.6, 1.0], "zocalo": [2, "revoque", 2.2, 1.2],
	"cornisa": [2, "revoque", 2.2, 0.8],
	"ladrillo": [2, "ladrillo", 2.4, 1.0], "vereda": [2, "vereda", 2.2, 1.0], "baldosa": [2, "baldosa", 1.9, 1.0],
	"azotea": [2, "azotea", 2.1, 1.0], "barro": [4, "barro", 2.4, 1.0], "tierra": [2, "tierra", 2.4, 1.0],
	"arena": [5, "tierra", 3.1, 0.55], "limo": [5, "tierra", 3.1, 0.55],
	"piedra": [2, "piedra", 2.6, 1.0], "tosca": [2, "tosca", 4.0, 1.2],
	"madera": [2, "madera", 1.5, 1.0], "madera_clara": [2, "mueble", 0.9, 1.0], "verde_puerta": [2, "madera", 1.5, 0.8],
	"cubierta": [2, "madera", 1.8, 0.8], "casco": [2, "madera", 1.8, 0.8], "ocre": [2, "madera", 1.8, 0.8],
	"teja": [8, "teja", 2.3, 1.2], "pasto": [2, "pasto", 2.5, 1.0], "paja": [2, "paja", 0.9, 1.0],
	"terracota": [2, "tierra", 1.2, 0.5], "hierro": [2, "cuero", 0.6, 0.6], "farol": [2, "cuero", 0.6, 0.6], "cuero": [2, "cuero", 0.5, 1.0],
	"tela_1": [2, "tela", 0.5, 1.0], "tela_2": [2, "tela", 0.5, 1.0], "tela_3": [2, "tela", 0.5, 1.0],
	"arpillera": [2, "tela", 0.35, 1.6], "lona": [2, "tela", 1.0, 1.2], "casaca": [2, "lana", 0.4, 1.0], "casaca_vieja": [2, "lana", 0.4, 1.4], "vivos": [2, "lana", 0.4, 1.0],
	"alfombra_roja": [2, "lana", 0.5, 1.4], "alfombra_azul": [2, "lana", 0.5, 1.4], "alfombra_crema": [2, "lana", 0.5, 1.4],
	"blanco": [2, "tela", 0.5, 0.8], "vela": [2, "tela", 1.4, 1.0], "poncho": [2, "lana", 0.4, 1.0],
}
## Ropa y equipo de los personajes: van con las UV de la malla (en metros).
const TEXTURAS_ROPA := {
	"casaca": ["lana", 0.22, 1.0], "casaca_azul": ["lana", 0.22, 1.0], "piel_oso": ["lana", 0.16, 1.6], "poncho": ["lana", 0.26, 1.2], "capote": ["lana", 0.26, 1.2], "esclavina": ["lana", 0.26, 1.2],
	"manta": ["lana", 0.24, 1.2], "chaleco": ["lana", 0.22, 1.0], "vivos": ["lana", 0.22, 0.8], "faja": ["tela", 0.16, 1.0],
	"camisa": ["tela", 0.2, 1.0], "camisa_ocre": ["tela", 0.2, 1.0], "blanco": ["tela", 0.2, 0.8], "calzon": ["tela", 0.22, 1.2],
	"azul": ["tela", 0.2, 1.0], "gris": ["tela", 0.2, 1.0], "negro": ["cuero", 0.3, 0.8], "cuero": ["cuero", 0.3, 1.0],
	"paja": ["paja", 0.5, 1.0], "madera": ["mueble", 0.5, 0.6],
	"pollera": ["lana", 0.20, 1.0], "delantal": ["tela", 0.2, 1.0], "corpino": ["lana", 0.18, 0.9], "rebozo": ["lana", 0.24, 1.4], "pelo_negro": ["lana", 0.10, 0.8],
}
## Colores medidos para que se lean como material y no como pintura: reemplazan a los de Blender.
const COLOR_REAL := {
	"cal": Color(0.74, 0.70, 0.62), "cal_sombra": Color(0.68, 0.64, 0.57), "cal_ocre": Color(0.76, 0.62, 0.42),
	"cal_rosa": Color(0.72, 0.55, 0.47), "cal_celeste": Color(0.64, 0.68, 0.68), "zocalo": Color(0.44, 0.39, 0.33),
	"cornisa": Color(0.68, 0.64, 0.56), "ladrillo": Color(0.50, 0.38, 0.30), "vereda": Color(0.47, 0.36, 0.30),
	"baldosa": Color(0.55, 0.40, 0.29), "azotea": Color(0.60, 0.38, 0.28), "barro": Color(0.36, 0.29, 0.22),
	"piedra": Color(0.52, 0.48, 0.42), "tosca": Color(0.44, 0.39, 0.33), "madera": Color(0.36, 0.26, 0.18),
	"madera_clara": Color(0.50, 0.36, 0.23), "verde_puerta": Color(0.18, 0.28, 0.23), "teja": Color(0.56, 0.32, 0.21),
	"pasto": Color(0.30, 0.33, 0.19), "paja": Color(0.60, 0.50, 0.32), "terracota": Color(0.55, 0.33, 0.22),
	"hojas": Color(0.225, 0.235, 0.195), "hojas_ombu": Color(0.205, 0.225, 0.18), "hojas_sauce": Color(0.25, 0.25, 0.19),
	"hojas_parra": Color(0.27, 0.31, 0.21), "hojas_malvon": Color(0.28, 0.31, 0.24), "pastito": Color(0.34, 0.34, 0.25),
	"junco": Color(0.165, 0.158, 0.085), "arena": Color(0.60, 0.50, 0.36), "limo": Color(0.60, 0.50, 0.36), "tierra": Color(0.42, 0.33, 0.24),
	"casaca": Color(0.44, 0.10, 0.08), "casaca_azul": Color(0.115, 0.15, 0.27), "piel_oso": Color(0.055, 0.045, 0.040), "blanco": Color(0.64, 0.60, 0.52), "vivos": Color(0.62, 0.51, 0.33),
	"capote": Color(0.24, 0.26, 0.32), "esclavina": Color(0.29, 0.31, 0.37), "azul": Color(0.25, 0.32, 0.42), "chaleco": Color(0.24, 0.28, 0.27),
	"camisa": Color(0.66, 0.61, 0.52), "camisa_ocre": Color(0.58, 0.46, 0.30), "calzon": Color(0.37, 0.30, 0.22), "faja": Color(0.46, 0.11, 0.12),
	"manta": Color(0.40, 0.41, 0.42), "gris": Color(0.45, 0.45, 0.46), "negro": Color(0.13, 0.12, 0.115), "cuero": Color(0.32, 0.21, 0.13),
	"tela_1": Color(0.60, 0.56, 0.48), "tela_2": Color(0.30, 0.345, 0.38), "tela_3": Color(0.42, 0.27, 0.225),
	"casaca_vieja": Color(0.27, 0.075, 0.06), "arpillera": Color(0.47, 0.38, 0.26), "lona": Color(0.60, 0.56, 0.46),
	"alfombra_roja": Color(0.27, 0.075, 0.055), "alfombra_azul": Color(0.075, 0.095, 0.135), "alfombra_crema": Color(0.56, 0.47, 0.32),
	"pollera": Color(0.085, 0.175, 0.185), "delantal": Color(0.60, 0.54, 0.44), "corpino": Color(0.185, 0.075, 0.095), "rebozo": Color(0.37, 0.225, 0.105),
	"bronce": Color(0.68, 0.52, 0.24), "piel": Color(0.66, 0.46, 0.36), "piel_oscura": Color(0.34, 0.21, 0.145),
}

## Barcos, botes, carretas y bueyes: van con las UV de la malla (en metros) y la sombra pintada en los vértices.
## material -> [color, textura, metros, relieve]
const BARCO := {
	"b_negro": [Color(0.075, 0.075, 0.082), "madera", 1.9, 0.7], "b_ocre": [Color(0.60, 0.43, 0.19), "madera", 1.9, 0.6],
	"b_cubierta": [Color(0.47, 0.39, 0.29), "madera", 1.5, 1.0], "b_madera": [Color(0.30, 0.205, 0.13), "mueble", 0.9, 1.0],
	"b_madera_clara": [Color(0.50, 0.375, 0.245), "mueble", 0.9, 1.0], "b_mastil": [Color(0.52, 0.385, 0.23), "mueble", 1.4, 0.8],
	"b_vela": [Color(0.44, 0.40, 0.32), "tela", 0.6, 1.4], "b_lona": [Color(0.40, 0.385, 0.33), "tela", 0.5, 1.0],
	"b_cabo": [Color(0.115, 0.095, 0.075), "", 1.0, 0.0], "b_cabo_claro": [Color(0.44, 0.35, 0.23), "lana", 0.12, 1.0],
	"b_hierro": [Color(0.075, 0.075, 0.08), "cuero", 0.6, 0.5], "b_bronce": [Color(0.55, 0.40, 0.18), "cuero", 0.6, 0.3],
	"b_rojo": [Color(0.36, 0.085, 0.06), "mueble", 0.9, 0.8], "b_hueco": [Color(0.015, 0.014, 0.014), "", 1.0, 0.0],
	"b_paja": [Color(0.66, 0.53, 0.33), "paja", 0.9, 1.3], "b_cana": [Color(0.50, 0.42, 0.24), "", 1.0, 0.0],
	"b_pelo": [Color(1.0, 1.0, 1.0), "lana", 0.5, 0.7], "b_pelo_liso": [Color(0.30, 0.20, 0.13), "lana", 0.3, 0.7],
	"b_cuerno": [Color(0.62, 0.56, 0.44), "", 1.0, 0.0],
	"b_crin": [Color(0.060, 0.045, 0.038), "lana", 0.22, 1.0], "b_cuero": [Color(0.24, 0.135, 0.075), "cuero", 0.35, 0.9],
	"b_pano": [Color(0.105, 0.135, 0.235), "lana", 0.22, 0.9], "b_pano_vivo": [Color(0.62, 0.53, 0.33), "lana", 0.22, 0.8],
}


static func aplicar_barco(raiz: Node, sombras := true, vivo := false) -> void:
	for mi: MeshInstance3D in raiz.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sombras else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mi.mesh.get_surface_count():
			var nombre := mi.mesh.surface_get_material(i).resource_name
			if nombre == "luz":
				mi.set_surface_override_material(i, material_acuarela(Color(1.0, 0.72, 0.36), true, false, EMISIVOS["luz"], "luz", true))
				continue
			var b: Array = BARCO[nombre]
			# los animales van con el sombreador de personajes: su plantilla evita que la silueta se dibuje sobre ellos
			var clave := ("vivo|" if vivo else "") + nombre
			if not _cache.has(clave):
				var m := ShaderMaterial.new()
				m.shader = SHADER_PERSONAJE if vivo else SHADER_ACUARELA
				if vivo:
					m.set_shader_parameter("es_nivel", 0.0)
				m.set_shader_parameter("color", b[0])
				m.set_shader_parameter("usar_color_vertice", true)
				m.set_shader_parameter("doble_cara", true)
				m.set_shader_parameter("sombra_pie", 0.0)
				m.set_shader_parameter("aparejo", not vivo)
				if b[1] != "":
					m.set_shader_parameter("patron", 16)
					m.set_shader_parameter("tex_color", _tex(b[1] + "_color"))
					m.set_shader_parameter("tex_relieve", _tex(b[1] + "_relieve"))
					m.set_shader_parameter("metros", b[2])
					m.set_shader_parameter("relieve", b[3])
				_cache[clave] = m
			mi.set_surface_override_material(i, _cache[clave])


const SHADER_SILUETA := preload("res://shaders/silueta.gdshader")
static var _cache := {}


## Silueta rayada que se ve a través de los muros (como en Commandos 3).
static func silueta(raiz: Node, tinta: Color, margen := 0.5) -> void:
	var m := ShaderMaterial.new()
	m.shader = SHADER_SILUETA
	m.set_shader_parameter("tinta", tinta)
	m.set_shader_parameter("margen", margen)
	for nodo in raiz.find_children("*", "MeshInstance3D", true, false):
		(nodo as MeshInstance3D).material_overlay = m


static var _sombras := {}


## La sombra de un personaje no necesita sus catorce materiales: una sola pieza, con un tercio de los triángulos.
static func sombra_unida(raiz: Node) -> void:
	for nodo in raiz.find_children("*", "MeshInstance3D", true, false):
		var mi := nodo as MeshInstance3D
		if mi.skin == null or mi.mesh.get_surface_count() < 3 or mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			continue
		if not _sombras.has(mi.mesh):
			_sombras[mi.mesh] = _malla_de_sombra(mi.mesh)
		if _sombras[mi.mesh] == null:
			continue
		var s := MeshInstance3D.new()
		s.name = "sombra"
		s.mesh = _sombras[mi.mesh]
		s.skin = mi.skin
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		mi.add_sibling(s)
		s.transform = mi.transform
		s.skeleton = mi.skeleton
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _malla_de_sombra(m: Mesh) -> Mesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var h := PackedInt32Array()
	var w := PackedFloat32Array()
	var ind := PackedInt32Array()
	for i in m.get_surface_count():
		var a := m.surface_get_arrays(i)
		var av: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		if a[Mesh.ARRAY_BONES] == null or a[Mesh.ARRAY_INDEX] == null:
			return null
		var ah: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var aw: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var por := ah.size() / av.size()
		if por != 4:
			return null
		var ai: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var total := ai.size()
		for l: Dictionary in RenderingServer.mesh_get_surface(m.get_rid(), i).get("lods", []):          # el nivel de detalle que ya hizo la importación
			var b: PackedByteArray = l.index_data
			var q := PackedInt32Array()
			if av.size() <= 65536:
				q.resize(b.size() / 2)
				for k in q.size():
					q[k] = b.decode_u16(k * 2)
			else:
				q = b.to_int32_array()
			if q.size() < total * 0.22:
				break
			ai = q
		var nuevo := {}          # solo los vértices que quedaron en uso
		for k in ai:
			if not nuevo.has(k):
				nuevo[k] = v.size()
				v.append(av[k])
				n.append(Vector3.UP)
				for j in 4:
					h.append(ah[k * 4 + j])
					w.append(aw[k * 4 + j])
			ind.append(nuevo[k])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_BONES] = h
	arr[Mesh.ARRAY_WEIGHTS] = w
	arr[Mesh.ARRAY_INDEX] = ind
	var r := ArrayMesh.new()
	r.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	r.custom_aabb = m.get_aabb()
	return r


const SHADER_HOJAS := preload("res://shaders/hojas.gdshader")
const SHADER_FRUTA := preload("res://shaders/fruta.gdshader")
## follaje: material -> [atlas, viento]
const FOLLAJE := {"hojas": ["hojas", 0.6], "hojas_ombu": ["hojas", 1.0], "hojas_sauce": ["sauce", 1.3],
		"hojas_parra": ["parra", 0.6], "hojas_malvon": ["parra", 0.4], "pastito": ["pastito", 0.9], "junco": ["pastito", 0.8], "naranja": ["", 0.0]}


static func material_hojas(nombre: String, color: Color) -> ShaderMaterial:
	if _cache.has(nombre):
		return _cache[nombre]
	var m := ShaderMaterial.new()
	m.shader = SHADER_HOJAS if FOLLAJE[nombre][0] else SHADER_FRUTA
	m.set_shader_parameter("color", color)
	if not FOLLAJE[nombre][0]:
		_cache[nombre] = m
		return m
	m.set_shader_parameter("tex", _tex(FOLLAJE[nombre][0]))
	m.set_shader_parameter("mecido", FOLLAJE[nombre][1])
	_cache[nombre] = m
	return m


static func _tex(nombre: String) -> Texture2D:
	return load("res://assets/texturas/%s.webp" % nombre)


## `textura`: clave de TEXTURAS (vacío = color liso con su pigmento).
static func material_acuarela(color: Color, es_nivel: bool, color_vertice := false, emision := 0.0, textura := "", doble := false) -> ShaderMaterial:
	var clave := "%s|%s|%s|%s|%s|%s" % [color.to_html(), es_nivel, color_vertice, emision, textura, doble]
	if _cache.has(clave):
		return _cache[clave]
	var m := ShaderMaterial.new()
	m.shader = SHADER_ACUARELA if es_nivel else SHADER_PERSONAJE
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("es_nivel", 1.0 if es_nivel else 0.0)
	m.set_shader_parameter("usar_color_vertice", color_vertice)
	m.set_shader_parameter("emision", emision)
	m.set_shader_parameter("sombra_pie", 1.0 if es_nivel else 0.0)
	m.set_shader_parameter("doble_cara", doble)
	if not es_nivel and TEXTURAS_ROPA.has(textura) and color_vertice:
		var r: Array = TEXTURAS_ROPA[textura]
		m.set_shader_parameter("patron", 16)
		m.set_shader_parameter("tex_color", _tex(r[0] + "_color"))
		m.set_shader_parameter("tex_relieve", _tex(r[0] + "_relieve"))
		m.set_shader_parameter("metros", r[1])
		m.set_shader_parameter("pliegues", 0.0 if r[0] == "paja" or r[0] == "mueble" else (0.12 if r[0] == "cuero" else 0.22))
		m.set_shader_parameter("relieve", r[2])
	elif TEXTURAS.has(textura):
		var t: Array = TEXTURAS[textura]
		m.set_shader_parameter("patron", t[0])
		m.set_shader_parameter("tex_color", _tex(t[1] + "_color"))
		m.set_shader_parameter("tex_relieve", _tex(t[1] + "_relieve"))
		m.set_shader_parameter("metros", t[2])
		m.set_shader_parameter("relieve", t[3])
	if textura.begins_with("piel"):
		m.set_shader_parameter("piel", 1.0)
	if textura == "luz" and es_nivel:
		m.set_shader_parameter("patron", 18)
	_cache[clave] = m
	return m


## Piezas escaneadas: conservan sus propias texturas (color, normal, rugosidad) y se cortan con el nivel.
static func material_foto(original: BaseMaterial3D, tinte := Color.WHITE, es_nivel := true, piel := false) -> ShaderMaterial:
	var clave := "foto|%d|%s|%s" % [original.get_instance_id(), tinte.to_html(), es_nivel]
	if _cache.has(clave):
		return _cache[clave]
	var m := ShaderMaterial.new()
	m.shader = SHADER_ACUARELA if es_nivel else SHADER_PERSONAJE
	m.set_shader_parameter("es_nivel", 1.0 if es_nivel else 0.0)
	m.set_shader_parameter("doble_cara", not piel)
	m.set_shader_parameter("usar_color_vertice", piel)
	m.set_shader_parameter("piel", 1.0 if piel else 0.0)
	m.set_shader_parameter("patron", 17 if original.albedo_texture else 0)
	m.set_shader_parameter("color", original.albedo_color * tinte)
	m.set_shader_parameter("tex_color", original.albedo_texture)
	m.set_shader_parameter("tex_relieve", original.normal_texture)
	m.set_shader_parameter("tex_rugosidad", original.roughness_texture)
	m.set_shader_parameter("relieve", 1.0 if original.normal_texture else 0.0)
	m.set_shader_parameter("metros", 1.0)
	_cache[clave] = m
	return m


static func aplicar(raiz: Node, es_nivel: bool, doble := false) -> void:
	for nodo in raiz.find_children("*", "MeshInstance3D", true, false):
		var mi := nodo as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var original := mi.mesh.surface_get_material(i)
			var color := Color.WHITE
			var nombre := ""
			if original is BaseMaterial3D:
				nombre = original.resource_name
				color = COLOR_REAL.get(nombre, (original as BaseMaterial3D).albedo_color)
			if nombre == "cara" and original is BaseMaterial3D:
				mi.set_surface_override_material(i, material_foto(original, Color.WHITE, false, true))
				continue
			if FOLLAJE.has(nombre):
				mi.set_surface_override_material(i, material_hojas(nombre, color))
				continue
			# los personajes traen en los vértices la sombra de los pliegues y la mugre de la ropa
			var vertice: bool = nombre in CON_COLOR_VERTICE if es_nivel else bool(mi.mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR)
			mi.set_surface_override_material(i, material_acuarela(color, es_nivel, vertice, EMISIVOS.get(nombre, 0.0), nombre if es_nivel or vertice else "", doble))
		# los yuyos no proyectan sombra (son cientos y no se nota); el armazón del farol tampoco: taparía su propia llama
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if "pastito" in mi.name or "junco" in mi.name or "_farol_" in mi.name else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
