class_name Dragon
extends Guardia
## Dragón ligero del 20.º: ronda a caballo por la calle. Arriba no hay palazo que lo alcance, pero el caballo
## se espanta con una piedra a los pies o con un estallido: lo tira y dispara calle abajo. Cuando se
## despierta, va a buscarlo y vuelve a montar.

const VEL_TROTE := 3.3
const SUSTO := 1.9                # metros: qué tan cerca tiene que caer la piedra
const TIEMPO_CAIDO := 16.0

var caballo: Caballo
var montado := true
var rumbo := 0.0
var _cadera := Vector3(0, 0.95, 0)
var _t_caida := -1.0
var _t_resoplido := 6.0


func configurar(d: Dictionary) -> void:
	super.configurar(d)
	perfil = "jinete"
	velocidad_base = 1.25
	bolsillo = ["tabaco"]
	caballo = Caballo.new()
	caballo.process_mode = Node.PROCESS_MODE_PAUSABLE
	juego.add_child(caballo)
	caballo.position = position
	caballo.preparar()
	var esq: Skeleton3D = modelo.find_child("Skeleton3D", true, false)
	var h := esq.find_bone("DEF-hips")
	if h >= 0:
		_cadera = (esq.global_transform.affine_inverse() * modelo.global_transform).affine_inverse() * esq.get_bone_global_rest(h).origin
	_altura_carteles()


func _altura_carteles() -> void:
	# montado, su propio caballo no cuenta como tapadera
	Estilo.silueta(modelo, Color(1.0, 0.25, 0.18, 0.5), 1.35 if montado else 0.5)
	Estilo.silueta(caballo.modelo, Color(1.0, 0.45, 0.25, 0.35), 1.35)
	var k := 0.95 if montado else 0.0
	indicador.position.y = 2.55 + k
	dialogo.position.y = 2.95 + k


func nombre_visible() -> String:
	return "Dragón a caballo" if montado else "Dragón desmontado"


func velocidad() -> float:
	if not montado:
		return super.velocidad()
	if estado == Estado.BUSCAR or estado == Estado.ALARMA:
		return VEL_TROTE
	return velocidad_base * (1.3 if juego.alarma_activa else 1.0)


func a_caballo() -> bool:
	return montado


# ------------------------------------------------------------------ el susto
func oir(pos: Vector3, tipo: String) -> void:
	var d := Vector2(pos.x - global_position.x, pos.z - global_position.z).length()
	if montado and _t_caida < 0.0 and ((tipo == "piedra" and d < SUSTO) or (tipo == "explosion" and d < 11.0)):
		noquear()
		juego.stats.noqueados += 1
		juego.hud.aviso("¡El caballo se espantó y tiró al dragón! Aprovechen antes de que se levante.", 4.0)
		return
	super.oir(pos, tipo)


func noquear() -> void:
	if not montado:
		super.noquear()
		return
	# el caballo se para de manos; el jinete aguanta medio segundo y sale despedido
	estado = Estado.INCONSCIENTE
	t_estado = 0.0
	t_inconsciente = TIEMPO_CAIDO
	alerta = 0.0
	visto = null
	descubierto = false
	detener()
	_t_dialogo = 0.0
	indicador.text = ""
	_t_caida = 0.0
	caballo.encabritar()
	juego.sonido.efecto("relincho", global_position + Vector3(0, 1.8, 0), 3.0, 0.05)


func _caer(delta: float) -> void:
	var antes := _t_caida
	_t_caida += delta
	if _t_caida < 0.62:
		animar("Montado_Galope")
		_seguir_montura()
		return
	if antes < 0.62:
		_desmontar(true)
	# vuela hacia atrás y al costado hasta el suelo
	var k := clampf((_t_caida - 0.62) / 0.42, 0.0, 1.0)
	modelo.position = Vector3(0, lerpf(1.15, 0.0, k * k), 0)
	if k >= 1.0:
		_t_caida = -1.0
		modelo.position = Vector3.ZERO
		juego.sonido.efecto("cuerpo", global_position, 0.0, 0.08)
		juego.efectos.polvo(global_position + Vector3(0, 0.1, 0))


## Baja del caballo. Si lo tiró, cae al costado y el animal dispara hacia la punta más lejana de la calle.
func _desmontar(tirado: bool) -> void:
	montado = false
	perfil = "guardia_superficie"
	_altura_carteles()
	var atras := -Vector3(sin(rumbo), 0, cos(rumbo))
	var lado := Vector3(cos(rumbo), 0, -sin(rumbo))
	for p: Vector3 in [atras * 1.0 + lado * 0.8, atras * 1.0 - lado * 0.8, lado, -lado, atras * 1.4]:
		if juego.nav.tramo_libre("guardia_superficie", global_position, global_position + p):
			global_position = Vector3(global_position.x + p.x, global_position.y, global_position.z + p.z)
			break
	modelo.transform = Transform3D(Basis(Vector3.UP, rumbo), Vector3.ZERO)
	_anim_actual = ""
	if tirado:
		reproducir("Caida", 0.1)
		caballo.disparar(_escape())


func radio_de_paso() -> float:
	return 0.75 if montado else SEPARACION


func _escape() -> PackedVector3Array:
	var m: Mision = juego.mision
	var desde := Mision.mundo_a_celda(caballo.global_position)
	var mejor := PackedVector3Array()
	for x: int in [2, m.ancho - 3]:
		var c: Variant = juego.nav.mas_cercana("jinete", Vector3i(x, desde.y, Mision.Capa.SUPERFICIE), 5)
		if c == null:
			continue
		var r: PackedVector3Array = juego.nav.camino("jinete", desde, c)
		if r.size() > mejor.size():
			mejor = r
	return mejor


func montar() -> void:
	montado = true
	perfil = "jinete"
	global_position = Vector3(caballo.global_position.x, global_position.y, caballo.global_position.z)
	rumbo = caballo.rumbo
	mirada = atan2(cos(rumbo), sin(rumbo))
	_altura_carteles()
	detener()
	_anim_actual = ""
	juego.sonido.efecto("resoplido", global_position + Vector3(0, 1.8, 0), -4.0, 0.08)


# ------------------------------------------------------------------ ciclo
func _process(delta: float) -> void:
	if _t_caida >= 0.0:
		dialogo.visible = false
		_caer(delta)
		caballo.suelto(delta, juego)
		return
	super._process(delta)
	if not montado:
		caballo.suelto(delta, juego)
		return
	var vel := vel_real if moviendose() else 0.0
	var meta := atan2(cos(mirada), sin(mirada))
	if vel > 0.1:
		rumbo = lerp_angle(rumbo, meta, clampf(delta * 5.0, 0.0, 1.0))
	elif absf(angle_difference(rumbo, meta)) > 0.9 or estado == Estado.ALARMA:
		rumbo = lerp_angle(rumbo, meta, clampf(delta * 2.2, 0.0, 1.0))      # parado, gira el jinete antes que el caballo
		vel = 0.5 if absf(angle_difference(rumbo, meta)) > 0.12 else 0.0
	caballo.global_position = global_position
	caballo.rumbo = rumbo
	caballo.rotation.y = rumbo
	caballo.marchar(vel)
	caballo.cascos(delta, vel, juego)
	_seguir_montura(clampf(angle_difference(rumbo, meta), -0.9, 0.9) * 0.6)
	_t_resoplido -= delta
	if _t_resoplido <= 0.0 and juego.empezado:
		_t_resoplido = randf_range(9.0, 22.0)
		juego.sonido.efecto("resoplido", global_position + Vector3(0, 1.8, 0), -9.0, 0.12)


## El jinete va pegado al lomo: sube, baja y se inclina con él.
func _seguir_montura(torsion := 0.0) -> void:
	modelo.global_transform = caballo.asiento() * Transform3D(Basis(Vector3.UP, torsion), Vector3.ZERO) * Transform3D(Basis(), -_cadera)


func _rutina(delta: float) -> bool:
	if montado:
		return super._rutina(delta)
	if not caballo.suelto_quieto():
		return false
	var d := Vector2(caballo.global_position.x - global_position.x, caballo.global_position.z - global_position.z).length()
	if d < 1.4:
		montar()
		return false
	if not moviendose():
		_ir_a(caballo.global_position)
		if not moviendose():
			return false
	return mover(delta)


func _pasos(delta: float, se_movio: bool) -> void:
	if not montado:
		super._pasos(delta, se_movio)


func _senuelos() -> void:
	if not montado:           # no se baja por un paquete de tabaco
		super._senuelos()


func animar(nombre: String, velocidad_ := 1.0) -> void:
	if montado and not nombre.begins_with("Montado"):
		match nombre.trim_suffix("_Loop"):
			"Trote":
				nombre = "Montado_Galope"
			"Apuntar":
				nombre = "Montado_Apuntar"
			_:
				nombre = "Montado"
		velocidad_ = 1.0
	super.animar(nombre, velocidad_)


func _animar(se_movio: bool) -> void:
	if not montado:
		super._animar(se_movio)
		return
	if _anim_actual == "Montado_Disparo" and anim.is_playing():
		return
	if estado == Estado.ALARMA and t_apuntar > 0.0 and not se_movio:
		animar("Montado_Apuntar")
	elif se_movio and vel_real > 2.3:
		animar("Montado_Galope")
	else:
		animar("Montado")


func reproducir(nombre: String, mezcla := 0.1, velocidad_ := 1.0) -> void:
	if montado and nombre == "Disparo":
		nombre = "Montado_Disparo"
	super.reproducir(nombre, mezcla, velocidad_)


func texto_estado() -> String:
	var t := super.texto_estado()
	if montado and activo():
		return t + " · el caballo se espanta con una piedra"
	return t


# ------------------------------------------------------------------ guardado
func estado_guardado() -> Dictionary:
	var e := super.estado_guardado()
	e["montado"] = montado
	e["caballo"] = [caballo.global_position.x, caballo.global_position.z, caballo.rumbo]
	return e


func restaurar(e: Dictionary) -> void:
	_t_caida = -1.0
	montado = e.get("montado", true)
	perfil = "jinete" if montado else "guardia_superficie"
	modelo.transform = Transform3D.IDENTITY
	var c: Array = e.get("caballo", [e.pos[0], e.pos[2], 0.0])
	caballo.disparar(PackedVector3Array())
	caballo.global_position = Vector3(c[0], global_position.y, c[1])
	caballo.rumbo = c[2]
	caballo.rotation.y = c[2]
	rumbo = c[2]
	_altura_carteles()
	super.restaurar(e)


func volar(desde: Vector3, fuerza: float) -> void:
	if _t_caida < 0.0:              # si lo está tirando el caballo, ya vuela por su cuenta
		super.volar(desde, fuerza)
