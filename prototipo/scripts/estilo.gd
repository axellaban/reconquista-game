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
	"cal": [1, "revoque", 6.0, 1.0], "cal_sombra": [1, "revoque", 6.0, 1.0], "cal_ocre": [1, "revoque", 6.0, 1.0],
	"cal_rosa": [1, "revoque", 6.0, 1.0], "cal_celeste": [1, "revoque", 6.0, 1.0], "zocalo": [2, "revoque", 6.0, 1.0],
	"cornisa": [2, "revoque", 6.0, 1.0],
	"ladrillo": [2, "ladrillo", 3.0, 1.0], "vereda": [2, "azotea", 4.0, 1.2], "baldosa": [2, "baldosa", 3.2, 1.0],
	"azotea": [2, "azotea", 4.0, 1.0], "barro": [4, "barro", 8.0, 1.0],
	"piedra": [2, "piedra", 4.0, 1.0], "tosca": [2, "tosca", 8.0, 1.0],
	"madera": [2, "madera", 1.8, 1.0], "madera_clara": [2, "madera", 1.8, 1.0], "verde_puerta": [2, "madera", 1.8, 0.8],
	"cubierta": [2, "madera", 1.8, 0.8], "casco": [2, "madera", 1.8, 0.8], "ocre": [2, "madera", 1.8, 0.8],
	"teja": [8, "teja", 1.92, 1.0], "pasto": [2, "pasto", 4.0, 0.8], "paja": [2, "paja", 2.0, 1.0],
	"tela_1": [2, "tela", 1.2, 1.0], "tela_2": [2, "tela", 1.2, 1.0], "tela_3": [2, "tela", 1.2, 1.0],
	"blanco": [2, "tela", 1.2, 0.6], "vela": [2, "tela", 2.4, 1.0], "poncho": [2, "tela", 1.2, 0.8],
}

const SHADER_SILUETA := preload("res://shaders/silueta.gdshader")
static var _cache := {}


## Silueta rayada que se ve a través de los muros (como en Commandos 3).
static func silueta(raiz: Node, tinta: Color) -> void:
	var m := ShaderMaterial.new()
	m.shader = SHADER_SILUETA
	m.set_shader_parameter("tinta", tinta)
	for nodo in raiz.find_children("*", "MeshInstance3D", true, false):
		(nodo as MeshInstance3D).material_overlay = m


const SHADER_HOJAS := preload("res://shaders/hojas.gdshader")
## follaje: material -> [atlas, viento]
const FOLLAJE := {"hojas": ["hojas", 0.6], "hojas_ombu": ["hojas", 1.0], "hojas_sauce": ["sauce", 1.3],
		"hojas_parra": ["parra", 0.6], "hojas_malvon": ["parra", 0.4], "pastito": ["pastito", 0.9]}


static func material_hojas(nombre: String, color: Color) -> ShaderMaterial:
	if _cache.has(nombre):
		return _cache[nombre]
	var m := ShaderMaterial.new()
	m.shader = SHADER_HOJAS
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("tex", _tex(FOLLAJE[nombre][0]))
	m.set_shader_parameter("viento", FOLLAJE[nombre][1])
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
	if TEXTURAS.has(textura):
		var t: Array = TEXTURAS[textura]
		m.set_shader_parameter("patron", t[0])
		m.set_shader_parameter("tex_color", _tex(t[1] + "_color"))
		m.set_shader_parameter("tex_relieve", _tex(t[1] + "_relieve"))
		m.set_shader_parameter("metros", t[2])
		m.set_shader_parameter("relieve", t[3])
		if t[0] == 1:
			m.set_shader_parameter("tex_ladrillo", _tex("ladrillo_color"))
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
				color = (original as BaseMaterial3D).albedo_color
				nombre = original.resource_name
			if FOLLAJE.has(nombre):
				mi.set_surface_override_material(i, material_hojas(nombre, color))
				continue
			var vertice := es_nivel and nombre in CON_COLOR_VERTICE
			mi.set_surface_override_material(i, material_acuarela(color, es_nivel, vertice, EMISIVOS.get(nombre, 0.0), nombre if es_nivel else "", doble))
		# los yuyos no proyectan sombra (son cientos y no se nota)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if "pastito" in mi.name else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
