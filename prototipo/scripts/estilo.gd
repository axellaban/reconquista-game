class_name Estilo
extends RefCounted
## Reemplaza los materiales que vienen de Blender por el shader de acuarela,
## respetando el color que se eligió en Blender.

const SHADER_ACUARELA := preload("res://shaders/acuarela.gdshader")
## Materiales del nivel cuya variación de tono viene pintada en los vértices.
const CON_COLOR_VERTICE := ["barro", "baldosa", "azotea"]
const EMISIVOS := {"luz": 2.4}
const PATRONES := {"cal": 1, "cal_sombra": 1, "cal_ocre": 1, "cal_rosa": 1, "cal_celeste": 1,
		"verde_puerta": 5, "tosca": 6, "ladrillo": 2, "baldosa": 3, "barro": 4,
		"madera": 5, "madera_clara": 5, "piedra": 6, "azotea": 7, "teja": 8}

const SHADER_SILUETA := preload("res://shaders/silueta.gdshader")
static var _cache := {}


## Silueta rayada que se ve a través de los muros (como en Commandos 3).
static func silueta(raiz: Node, tinta: Color) -> void:
	var m := ShaderMaterial.new()
	m.shader = SHADER_SILUETA
	m.set_shader_parameter("tinta", tinta)
	for nodo in raiz.find_children("*", "MeshInstance3D", true, false):
		(nodo as MeshInstance3D).material_overlay = m


static func material_acuarela(color: Color, es_nivel: bool, color_vertice := false, emision := 0.0, patron := 0, doble := false) -> ShaderMaterial:
	var clave := "%s|%s|%s|%s|%d|%s" % [color.to_html(), es_nivel, color_vertice, emision, patron, doble]
	if _cache.has(clave):
		return _cache[clave]
	var m := ShaderMaterial.new()
	m.shader = SHADER_ACUARELA
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("es_nivel", 1.0 if es_nivel else 0.0)
	m.set_shader_parameter("usar_color_vertice", color_vertice)
	m.set_shader_parameter("emision", emision)
	m.set_shader_parameter("sombra_pie", 1.0 if es_nivel else 0.0)
	m.set_shader_parameter("patron", patron)
	m.set_shader_parameter("doble_cara", doble)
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
			var vertice := es_nivel and nombre in CON_COLOR_VERTICE
			var patron: int = PATRONES.get(nombre, 0) if es_nivel else 0
			mi.set_surface_override_material(i, material_acuarela(color, es_nivel, vertice, EMISIVOS.get(nombre, 0.0), patron, doble))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
