extends SceneTree
## Retratos de la interfaz, sacados con los mismos modelos y materiales del juego y luz de estudio.
##   xvfb-run godot --path . --script res://tests/retratos.gd   (escribe assets/ui/retrato_*.png)
const LISTA := [["pocero", 20.0], ["aguatero", -18.0], ["pulpera", 24.0]]
var vp: SubViewport
var modelo: Node3D
var cam: Camera3D
var i := -1
var n := 0


func _initialize() -> void:
	RenderingServer.global_shader_parameter_set("moderno", 1.0)
	RenderingServer.global_shader_parameter_set("lluvia", 0.0)
	RenderingServer.global_shader_parameter_set("cine", 1.0)
	RenderingServer.global_shader_parameter_set("mapa_caja", Vector4(900, 900, 901, 901))
	vp = SubViewport.new()
	vp.size = Vector2i(1024, 1024)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.085, 0.115, 0.150)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.45, 0.58, 0.80)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.45
	e.ssao_enabled = true
	e.ssao_radius = 0.12
	e.ssil_enabled = true
	e.ssil_radius = 0.5
	var we := WorldEnvironment.new()
	we.environment = e
	vp.add_child(we)
	cam = Camera3D.new()
	cam.fov = 20.0
	vp.add_child(cam)
	# clave cálida de farol, relleno frío y contraluz
	for d in [[Vector3(-1.5, 2.0, 2.0), Color(1.0, 0.80, 0.58), 5.5, 0.5], [Vector3(0.7, 1.35, 2.3), Color(0.72, 0.82, 1.0), 3.0, 0.8], [Vector3(1.0, 2.6, -1.7), Color(0.66, 0.82, 1.0), 9.0, 0.3]]:
		var l := OmniLight3D.new()
		l.position = d[0]
		l.light_color = d[1]
		l.light_energy = d[2]
		l.light_size = d[3]
		l.omni_range = 8.0
		l.shadow_enabled = true
		l.shadow_bias = 0.02
		l.shadow_normal_bias = 0.6
		vp.add_child(l)


func _process(_d: float) -> bool:
	n -= 1
	if n > 0:
		return false
	if i >= 0:
		var img := vp.get_texture().get_image()
		img.resize(512, 512, Image.INTERPOLATE_LANCZOS)
		img.save_png("res://assets/ui/retrato_%s.png" % LISTA[i][0])
		print("RETRATO ", LISTA[i][0])
		modelo.queue_free()
	i += 1
	if i >= LISTA.size():
		return true
	modelo = (load("res://assets/personajes/%s.glb" % LISTA[i][0]) as PackedScene).instantiate()
	vp.add_child(modelo)
	Estilo.aplicar(modelo, false)
	modelo.rotation_degrees.y = LISTA[i][1]
	var an: AnimationPlayer = modelo.find_child("AnimationPlayer", true, false)
	if i == 0:
		print(an.get_animation_list())
	for q in ["Quieto", "Idle", "Idle_Loop"]:
		if an.has_animation(q):
			an.play(q)
			an.seek(0.4, true)
			break
	var esq: Skeleton3D = modelo.find_child("Skeleton3D", true, false)
	var b := -1
	for k in esq.get_bone_count():
		if esq.get_bone_name(k).to_lower().contains("head"):
			b = k
			break
	var cab: Vector3 = (esq.global_transform * esq.get_bone_global_pose(b)).origin
	cam.position = cab + Vector3(0, 0.0, 1.62)
	cam.look_at(cab + Vector3(0, 0.075, 0))
	n = 5
	return false
