class_name Polvora
extends Node3D
## Un polvorín de la calle: tres barriles del regimiento. Bautista prende la mecha y hay que irse.

const MECHA := 9.0
const RADIO := 3.8           # hasta acá deja fuera de combate (y lastima a los propios)

var juego: Node
var celda := Vector2i.ZERO
var encendida := false
var gastada := false
var t := 0.0
var _chispa: OmniLight3D
var _chispas: CPUParticles3D
var _cuenta: Label3D
var _t_siseo := 0.0


func preparar(j: Node, c: Vector2i) -> void:
	juego = j
	celda = c
	position = Mision.celda_a_mundo(Vector3i(c.x, c.y, Mision.Capa.SUPERFICIE))
	var escena := (load("res://assets/piezas/barril.glb") as PackedScene).instantiate()
	var malla := (escena.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	escena.free()
	# barriles chicos, pintados del rojo con que el ejército marcaba la pólvora
	var mat := Estilo.material_foto(malla.surface_get_material(0), Color(1.0, 0.42, 0.30))
	for d in [[Vector3(-0.22, 0, -0.16), 0.3], [Vector3(0.24, 0, -0.06), 1.4], [Vector3(-0.02, 0, 0.27), 2.2], [Vector3(0.02, 0.575, 0.0), 0.9]]:
		var mi := MeshInstance3D.new()
		mi.mesh = malla
		mi.set_surface_override_material(0, mat)
		mi.position = d[0]
		mi.rotation.y = d[1]
		mi.scale = Vector3.ONE * 0.65
		add_child(mi)
	juego.nav.estorbo(self, position, Vector2(0.44, 0.42))


func encender() -> void:
	if encendida or gastada:
		return
	encendida = true
	t = MECHA
	_chispa = OmniLight3D.new()
	_chispa.light_color = Color(1.0, 0.7, 0.3)
	_chispa.omni_range = 4.0
	add_child(_chispa)
	_chispas = CPUParticles3D.new()
	_chispas.amount = 26
	_chispas.lifetime = 0.45
	var q := QuadMesh.new()
	q.size = Vector2(0.035, 0.035)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(1.0, 0.85, 0.45)
	q.material = m
	_chispas.mesh = q
	_chispas.spread = 70.0
	_chispas.direction = Vector3.UP
	_chispas.initial_velocity_min = 0.8
	_chispas.initial_velocity_max = 2.4
	_chispas.gravity = Vector3(0, -5, 0)
	add_child(_chispas)
	_cuenta = Label3D.new()
	_cuenta.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_cuenta.no_depth_test = true
	_cuenta.fixed_size = true
	_cuenta.pixel_size = 0.00114
	_cuenta.font = juego.hud.fuente
	_cuenta.font_size = 40
	_cuenta.outline_size = 12
	_cuenta.modulate = Color(1.0, 0.75, 0.35)
	_cuenta.position.y = 1.9
	add_child(_cuenta)


func _process(delta: float) -> void:
	if not encendida:
		return
	t -= delta
	# la mecha arde desde el piso hasta la tapa del barril de arriba
	var k := clampf(1.0 - t / MECHA, 0.0, 1.0)
	var punta := Vector3(0.9, 0.05, 0.7).lerp(Vector3(0.30, 0.10, 0.25), minf(k * 2.0, 1.0))
	if k > 0.5:
		punta = Vector3(0.30, 0.10, 0.25).lerp(Vector3(0.04, 1.16, 0.02), (k - 0.5) * 2.0)
	_chispa.position = punta + Vector3(0, 0.1, 0)
	_chispas.position = punta
	_chispa.light_energy = 1.6 + randf() * 1.2
	_cuenta.text = str(ceili(t))
	_t_siseo -= delta
	if _t_siseo <= 0.0:
		_t_siseo = 1.4
		juego.sonido.efecto("cebar", position, -8.0, 0.2)
	if t <= 0.0:
		quitar()
		juego.detonar(position, RADIO, 1.0)


func quitar() -> void:
	encendida = false
	gastada = true
	visible = false
	juego.nav.estorbo(self)
	juego.cambiar_celda_calle(celda, ".")
