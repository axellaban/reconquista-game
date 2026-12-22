class_name Entorno
extends RefCounted
## Luz y aire de la escena. En PC (Forward+) usa lo que da un motor de hoy: bruma con volumen que atraviesan los
## faroles, rebote de luz, reflejos en lo mojado, oclusión y sombras que se ablandan con la distancia.
## En el navegador (Compatibility) queda la versión liviana.

static var _moderno := -1


static func moderno() -> bool:
	if _moderno < 0:
		_moderno = 1 if RenderingServer.get_rendering_device() != null else 0
	return _moderno == 1


static func crear() -> Environment:
	var e := Environment.new()
	e.glow_enabled = true
	e.fog_enabled = true
	if not moderno():
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color(0.045, 0.055, 0.080)
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(0.50, 0.60, 0.80)
		e.ambient_light_energy = 0.40
		e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		e.tonemap_white = 3.5
		e.glow_intensity = 0.5
		e.glow_strength = 1.0
		e.glow_bloom = 0.0
		e.glow_hdr_threshold = 0.95
		e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
		e.fog_light_color = Color(0.16, 0.19, 0.25)
		e.fog_density = 0.003
		# bruma rasante sobre el río, no sobre la calle: el agua y los barcos quedan nítidos
		e.fog_height = -6.5
		e.fog_height_density = 0.12
		e.fog_sky_affect = 0.0
		return e
	# cielo encapotado con luna detrás de las nubes: es lo que se refleja en la piedra mojada
	var cielo := ShaderMaterial.new()
	cielo.shader = preload("res://shaders/cielo.gdshader")
	var s := Sky.new()
	s.sky_material = cielo
	s.radiance_size = Sky.RADIANCE_SIZE_256
	s.process_mode = Sky.PROCESS_MODE_QUALITY
	e.background_mode = Environment.BG_SKY
	e.sky = s
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_sky_contribution = 1.0
	e.ambient_light_energy = 2.2
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.45
	e.tonemap_white = 6.0
	e.ssao_enabled = true
	e.ssao_radius = 1.1
	e.ssao_intensity = 2.6
	e.ssao_power = 1.5
	e.ssao_detail = 0.6
	e.ssao_light_affect = 0.12
	e.ssil_enabled = true
	e.ssil_radius = 5.0
	e.ssil_intensity = 1.3
	e.ssr_enabled = true
	e.ssr_max_steps = 56
	e.ssr_fade_in = 0.2
	e.ssr_fade_out = 2.0
	e.ssr_depth_tolerance = 0.35
	e.glow_intensity = 0.55
	e.glow_strength = 1.0
	e.glow_bloom = 0.03
	e.glow_hdr_threshold = 1.1
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	e.fog_light_color = Color(0.095, 0.12, 0.165)
	e.fog_density = 0.0009
	e.fog_aerial_perspective = 0.3
	e.volumetric_fog_enabled = true
	e.volumetric_fog_density = 0.0
	e.volumetric_fog_albedo = Color(0.86, 0.90, 1.0)
	e.volumetric_fog_length = 130.0
	e.volumetric_fog_detail_spread = 1.0
	e.volumetric_fog_anisotropy = 0.35
	e.volumetric_fog_ambient_inject = 0.35
	e.volumetric_fog_sky_affect = 0.0
	return e


## El aire húmedo está sobre la ciudad, no delante de la cámara.
static func bruma(raiz: Node3D) -> void:
	var f := FogVolume.new()
	f.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	f.size = Vector3(190, 11, 170)
	f.position = Vector3(18, 5.0, 8)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/bruma.gdshader")
	f.material = m
	raiz.add_child(f)


static func luna(l: DirectionalLight3D) -> void:
	l.light_energy = 1.05
	l.light_color = Color(0.62, 0.75, 1.0)
	l.light_angular_distance = 1.1
	l.light_volumetric_fog_energy = 0.7
	l.shadow_bias = 0.04
	l.shadow_normal_bias = 1.6
	l.shadow_blur = 1.2
	l.shadow_opacity = 1.0
	l.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	l.directional_shadow_max_distance = 150.0
	l.directional_shadow_blend_splits = true


static func farol(l: OmniLight3D) -> void:
	l.light_size = 0.16
	calida(l)
	l.shadow_bias = 0.05
	l.shadow_normal_bias = 1.4
	l.shadow_blur = 1.0
	l.light_volumetric_fog_energy = 2.2
	l.light_specular = 1.0


## La llama es cálida, no naranja: con el tonemap de cine un color muy saturado se va al rojo.
static func calida(l: Light3D) -> void:
	l.light_color = l.light_color.lerp(Color(1.0, 0.85, 0.68), 0.5)


static func calidad(e: Environment, n: int) -> void:
	e.ssil_enabled = n == 0
	e.ssr_enabled = n < 2
	e.volumetric_fog_enabled = n < 2
	e.ssao_enabled = n < 2
