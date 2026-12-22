class_name Carro
extends Node3D
## El carro del aguatero. Quieto es un escondite más (una celda "c"); con Benito en las varas
## rueda detrás de él, y lo que vaya adentro —Bautista o un cuerpo— viaja sin que nadie lo vea.

const LARGO := 1.62            # del eje a las varas
const RADIO := 0.62
const MEDIAS := Vector2(0.72, 1.25)     # medio ancho y medio largo, con las varas
const PATA := 0.13             # inclinación cuando descansa sobre las varas

var juego: Node
var celda := Vector2i.ZERO
var lleva: Comando = null
var _rastro: Array[Vector3] = []
var polvora := false          # el barril de Bautista viaja tapado con una lona
var piso := "."               # lo que había en la celda antes de apoyarlo
var _modelo: Node3D
var _ruedas: Array[Node3D] = []
var _audio: AudioStreamPlayer3D
var _rueda_antes := Vector3.ZERO


func preparar(j: Node, c: Vector2i) -> void:
	juego = j
	celda = c
	position = Mision.celda_a_mundo(Vector3i(c.x, c.y, Mision.Capa.SUPERFICIE))
	_modelo = (load("res://assets/piezas/carro_agua.glb") as PackedScene).instantiate()
	add_child(_modelo)
	for n in _modelo.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			mi.set_surface_override_material(i, Estilo.material_foto(mi.mesh.surface_get_material(i)))
		if mi.name.begins_with("rueda"):
			_ruedas.append(mi)
	rotation.y = PI * 0.5
	_modelo.rotation.x = PATA
	_audio = AudioStreamPlayer3D.new()
	_audio.stream = juego.sonido.cargar("res://assets/audio/sfx/carro.ogg", true)
	_audio.bus = "Efectos"
	_audio.unit_size = 7.0
	_audio.volume_db = -60.0
	add_child(_audio)
	_rueda_antes = position
	_ocupar(true)


## Quieto estorba el paso; rodando se corre con quien lo lleva.
func _ocupar(si: bool) -> void:
	juego.nav.estorbo(self, position + global_basis.z * 0.45, MEDIAS if si else null, rotation.y)


func pasajero() -> Node:
	return juego.escondites.get(celda)


## Benito agarra las varas: la celda queda libre y el escondite viaja con el carro.
func tomar(c: Comando) -> void:
	lleva = c
	_ocupar(false)
	juego.cambiar_celda_calle(celda, piso)
	if _audio.stream:
		_audio.play()


## Bautista deja el barril adentro: ya no entra nadie más.
func cargar_polvora() -> void:
	polvora = true
	var barril := (load("res://assets/piezas/barril.glb") as PackedScene).instantiate() as Node3D
	for n in barril.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			mi.set_surface_override_material(i, Estilo.material_foto(mi.mesh.surface_get_material(i)))
	barril.scale = Vector3.ONE * 0.5
	barril.position = Vector3(0.0, 0.62, -0.62)
	_modelo.add_child(barril)


## Lo apoya donde está. Devuelve false si ahí estorba (una puerta, otro carro, alguien parado).
func apoyar() -> bool:
	var c: Variant = _lugar()
	if c == null:
		return false
	_mudar(c)
	piso = juego.mision.sup(celda.x, celda.y)
	juego.cambiar_celda_calle(celda, "c")
	lleva = null
	_rastro.clear()
	position = Mision.celda_a_mundo(Vector3i(c.x, c.y, Mision.Capa.SUPERFICIE))
	_ocupar(true)
	return true


func _lugar() -> Variant:
	var aqui := Vector2i(floori(position.x), floori(position.z))
	for d in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var c: Vector2i = aqui + d
		var es: String = juego.mision.sup(c.x, c.y)
		if not (es == "." or (es in "_P" and juego.mision.cuartel.has_point(c))) or (c != celda and juego.escondites.has(c)):
			continue
		var libre := true
		for u in juego.comandos:
			var cu: Vector3i = u.celda()
			if u != pasajero() and cu.z == Mision.Capa.SUPERFICIE and Vector2i(cu.x, cu.y) == c:
				libre = false
		if libre:
			return c
	return null


## El escondite cambia de celda con todo lo que tenga adentro.
func _mudar(c: Vector2i) -> void:
	if c == celda or (juego.escondites.has(c) and c != celda):
		return
	var quien: Node = juego.escondites[celda]
	juego.escondites.erase(celda)
	juego.escondites[c] = quien
	celda = c
	if quien is Comando:
		(quien as Comando).escondite = c
	elif quien is Guardia:
		(quien as Guardia).escondido_en = c


func _process(delta: float) -> void:
	var antes := position
	if lleva:
		_seguir(delta)
	else:
		var centro := Mision.celda_a_mundo(Vector3i(celda.x, celda.y, Mision.Capa.SUPERFICIE))
		position = position.move_toward(centro, delta * 1.2)
	var paso := position - antes
	var avance := paso.dot(global_basis.z)
	for r in _ruedas:
		r.rotate_x(avance / RADIO)
	_modelo.rotation.x = lerpf(_modelo.rotation.x, 0.0 if lleva else PATA, clampf(delta * 5.0, 0.0, 1.0))
	var andando := lleva != null and paso.length() > 0.2 * delta
	_audio.volume_db = move_toward(_audio.volume_db, -7.0 if andando else -60.0, delta * (120.0 if andando else 70.0))
	if not lleva and _audio.playing and _audio.volume_db <= -59.0:
		_audio.stop()
	# el barro guarda el surco
	if position.distance_to(_rueda_antes) > 0.42:
		_rueda_antes = position
		for lado in [-0.62, 0.62]:
			var h: Node3D = juego.efectos.huella(position + global_basis.x * lado, rotation.y, false)
			h.scale = Vector3(0.7, 1.0, 1.7)
	var p := pasajero()
	if p is Node3D:
		(p as Node3D).global_position = position


## Remolque: el eje va siempre a un largo de varas de quien tira.
func _seguir(delta: float) -> void:
	var tiro := Vector3(lleva.global_position.x, 0.0, lleva.global_position.z)
	var d := tiro - position
	if d.length() < 0.05:
		d = global_basis.z
	# va por donde pasó quien tira: así dobla en el portón sin cortar camino por la pared
	if _rastro.is_empty() or _rastro[-1].distance_to(tiro) > 0.08:
		_rastro.append(tiro)
	while _rastro.size() > 1 and _rastro[1].distance_to(tiro) >= LARGO:
		_rastro.remove_at(0)
	if d.length() > LARGO:
		var meta := tiro - d.normalized() * LARGO
		if _rastro[0].distance_to(tiro) >= LARGO and _rastro.size() > 1:
			var u := _rastro[0]
			var v := _rastro[1]
			for i in 6:             # el punto del tramo que queda justo a un largo de varas
				var m := (u + v) * 0.5
				if m.distance_to(tiro) >= LARGO:
					u = m
				else:
					v = m
			meta = u
		position = position.move_toward(meta, delta * 3.2)
	rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), clampf(delta * 9.0, 0.0, 1.0))
	var c := Vector2i(floori(position.x), floori(position.z))
	if juego.mision.dentro(c.x, c.y):
		_mudar(c)


func estado_guardado() -> Dictionary:
	return {"celda": [celda.x, celda.y], "rot": rotation.y, "pos": [position.x, position.z], "lleva": lleva.id if lleva else "", "polvora": polvora}


func restaurar(e: Dictionary) -> void:
	var c := Vector2i(int(e.celda[0]), int(e.celda[1]))
	juego.cambiar_celda_calle(celda, piso)
	_mudar(c)
	piso = juego.mision.sup(c.x, c.y)
	if e.get("polvora", false):
		cargar_polvora()
	juego.cambiar_celda_calle(celda, "c")
	position = Vector3(e.pos[0], 0.0, e.pos[1])
	rotation.y = e.rot
	_ocupar(true)
	_rueda_antes = position
