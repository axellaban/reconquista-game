extends SceneTree
## Sonda: muestra poses de animación de lado para ajustar alturas.
var n := 0
var poses := ["Swim_Fwd", "Swim_Fwd", "Swim_Fwd", "Crouch_Fwd"]
var ajustes := [[0.0, 0.0], [-0.8, 18.0], [-0.75, 24.0], [0.0, 0.0]]
var mods: Array = []
func _initialize() -> void:
	var raiz := Node3D.new()
	root.add_child(raiz)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 4.0
	cam.position = Vector3(3.0, 0.9, 6)
	raiz.add_child(cam)
	var luz := DirectionalLight3D.new()
	luz.rotation_degrees = Vector3(-40, 30, 0)
	raiz.add_child(luz)
	var piso := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(20, 4)
	piso.mesh = pm
	raiz.add_child(piso)
	for i in poses.size():
		var m: Node3D = (load("res://assets/personajes/pocero.glb") as PackedScene).instantiate()
		m.position = Vector3(i * 2.0, 0, 0)
		var piv := Node3D.new()
		piv.position = m.position
		m.position = Vector3(0, ajustes[i][0], 0)
		piv.rotation_degrees.y = 90
		m.rotation_degrees.x = ajustes[i][1]
		raiz.add_child(piv)
		piv.add_child(m)
		var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
		print(poses[i], " ", ap.has_animation(poses[i]))
		ap.play(poses[i])
		mods.append(m)
func _process(_d: float) -> bool:
	n += 1
	if n == 20:
		root.get_viewport().get_texture().get_image().save_png("/tmp/claude-0/s/970367038617/scratchpad/probe/poses.png")
		return true
	return false
