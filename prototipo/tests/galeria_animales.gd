extends SceneTree
## Galería de animales en distintos momentos de cada animación.  SALIDA=/tmp/x  ANIMALES=caballo
var vp: SubViewport
var n := 6

func _initialize() -> void:
	RenderingServer.global_shader_parameter_set("moderno", 1.0)
	RenderingServer.global_shader_parameter_set("lluvia", 0.0)
	RenderingServer.global_shader_parameter_set("mapa_caja", Vector4(900, 900, 901, 901))
	var cual := OS.get_environment("ANIMALES")
	var k := {"caballo": 1.0, "perro": 0.36, "gato": 0.24, "gallina": 0.22, "rata": 0.12}[cual] as float
	vp = SubViewport.new()
	vp.size = Vector2i(1500, 900)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.09, 0.11, 0.14)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.6, 0.7, 0.85)
	e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.4
	var we := WorldEnvironment.new()
	we.environment = e
	vp.add_child(we)
	var l := DirectionalLight3D.new()
	l.rotation_degrees = Vector3(-48, -30, 0)
	l.light_color = Color(1, 0.88, 0.74)
	l.light_energy = 2.4
	l.shadow_enabled = true
	vp.add_child(l)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 9.6 * k
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 12, 24), Vector3(0, 0.5 * k, 0))
	var i := 0
	var an0: Node = (load("res://assets/animales/%s.glb" % cual) as PackedScene).instantiate()
	var lista: PackedStringArray = (an0.find_child("AnimationPlayer", true, false) as AnimationPlayer).get_animation_list()
	print("ANIM ", cual, lista)
	for f in 3:
		for c in 5:
			var m: Node3D = (load("res://assets/animales/%s.glb" % cual) as PackedScene).instantiate()
			vp.add_child(m)
			Estilo.aplicar_barco(m)
			m.position = Vector3((c - 2) * 3.1, 0, (f - 1) * 4.6) * k
			m.rotation_degrees.y = [0.0, -35.0, 30.0][f]
			var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
			var a := lista[i * lista.size() / 15]
			ap.play(a)
			ap.seek(ap.get_animation(a).length * fmod(i * 0.21, 1.0), true)
			ap.pause()
			i += 1

func _process(_d: float) -> bool:
	n -= 1
	if n > 0:
		return false
	vp.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("SALIDA"), OS.get_environment("ANIMALES")])
	return true
