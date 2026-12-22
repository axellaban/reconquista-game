class_name Lancha
extends Guardia
## La lancha de ronda de la escuadra: dos marineros al remo y un infante de pie que otea. Oye la piedra en el agua y va a ver;
## con la alarma, persigue y tira. Si le izan la seña de llamada, vuelve a la nave como un corderito.

const RONDA := 1.25
const CAZA := 2.75
const LLAMADA := 75.0            # cuánto tarda en darse cuenta de que nadie la llamó
const ASIENTOS := [Vector3(-1.01, 0.15, 0), Vector3(0.31, 0.15, 0)]
const VIGIA := Vector3(1.95, 0.15, 0)

var casco: Casco
var remeros: Array[Node3D] = []
var _anims: Array[AnimationPlayer] = []
var t_llamada := 0.0
var hundida := false
var _lejos := Vector2i.ZERO
var _vista := 0.0


func configurar(d: Dictionary) -> void:
	super.configurar(d)
	perfil = "bote"
	velocidad_base = RONDA
	bolsillo = []
	var p0: Vector2i = d.puntos[0].celda
	global_position = juego.nav.acomodar("bote", Mision.celda_a_mundo(Vector3i(p0.x, p0.y, 0)))
	casco = Casco.new()
	casco.process_mode = Node.PROCESS_MODE_PAUSABLE
	juego.add_child(casco)
	for a: Vector3 in ASIENTOS:
		var m: Node3D = (load("res://assets/personajes/soldado.glb") as PackedScene).instantiate()
		casco.add_child(m)
		m.position = a
		m.rotation.y = -PI * 0.5       # de espaldas a la proa
		Estilo.aplicar(m, false)
		var an: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
		for n in ["Remar", "Remar_Quieto"]:
			an.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		an.play("Remar_Quieto")
		remeros.append(m)
		_anims.append(an)
	casco.preparar(juego, "lancha", 7.8, [[Vector3(-1.48, 0.86, 0.98), remeros[0]], [Vector3(-0.16, 0.86, 0.98), remeros[1]]])
	var p1: Vector2i = d.puntos[1 % d.puntos.size()].celda
	casco.rumbo = atan2(-float(p1.y - p0.y), float(p1.x - p0.x))
	_vista = -casco.rumbo
	mirada = _vista
	casco.flotar(global_position, 1.0)
	indicador.position.y = 2.6
	dialogo.position.y = 3.0


func nombre_visible() -> String:
	return "Lancha de ronda"


func velocidad() -> float:
	if estado == Estado.BUSCAR or estado == Estado.ALARMA:
		return CAZA
	return velocidad_base * (1.7 if t_llamada > 0.0 or estado == Estado.INVESTIGAR else (1.3 if juego.alarma_activa else 1.0))


## Embarcado: no lo alcanza un palazo y no va de compañía con los de la playa.
func a_caballo() -> bool:
	return true


func en_el_agua() -> bool:
	return true


func distraer(_q: Node3D) -> bool:
	return false


func ocupa_lugar() -> bool:
	return false


func cuerpo_a_la_vista() -> bool:
	return false


func mover(delta: float) -> bool:
	return casco.avanzar(self, velocidad(), delta)


# ------------------------------------------------------------------ la seña falsa
func llamar(lejos: Vector2i) -> void:
	if not activo() or estado in [Estado.ALARMA, Estado.BUSCAR]:
		return
	t_llamada = LLAMADA
	_lejos = lejos
	alerta = 0.0
	visto = null
	estado = Estado.RUTINA
	detener()
	_mostrar("Recall signal, lads. Back to the ship.", 3.2)


func _rutina(delta: float) -> bool:
	if t_llamada <= 0.0:
		return super._rutina(delta)
	t_llamada -= delta
	if t_llamada <= 0.0:
		_mostrar("Nobody called us? Then who hoisted it…?", 3.2)
		detener()
		return false
	if moviendose():
		return mover(delta)
	if Vector2(global_position.x - _lejos.x - 0.5, global_position.z - _lejos.y - 0.5).length() > 1.6:
		ir_por(juego.nav.camino("bote", celda(), Vector3i(_lejos.x, _lejos.y, 0)))
		return mover(delta)
	return false


# ------------------------------------------------------------------ ciclo
func _process(delta: float) -> void:
	if hundida:
		casco.hundido = minf(casco.hundido + delta * 0.22, 3.0)
		casco.flotar(global_position, delta)
		casco.visible = casco.hundido < 2.4
		return
	mirada = _vista
	super._process(delta)
	if not moviendose():
		casco._parar(delta)
	casco.apartarse(self, delta)
	casco.flotar(global_position, delta)
	if estado in [Estado.RUTINA, Estado.VOLVER] and _t_dialogo < 2.0:
		# otea a los dos lados de la proa; cuando la llamaron, mira a la nave
		var al_frente := -casco.rumbo + (0.0 if t_llamada > 0.0 else sin(t_total * 0.62 + _semilla % 7) * 1.05)
		_vista = lerp_angle(_vista, al_frente, clampf(delta * 1.6, 0.0, 1.0))
		mirada = _vista
		modelo.rotation.y = atan2(cos(mirada), sin(mirada))
	else:
		_vista = mirada
	modelo.global_position = casco.punto(VIGIA)
	var rema := casco.vel > 0.12 or absf(casco.gira) > 0.10
	for an in _anims:
		var n := "Remar" if rema else "Remar_Quieto"
		if an.current_animation != n:
			an.play(n, 0.35)
		an.speed_scale = (clampf(casco.vel / RONDA, 0.55, 1.7) * 0.85) if rema else 1.0
	if rema:
		casco.palada = _anims[0].current_animation_position / maxf(_anims[0].current_animation_length, 0.01)


## Desde el agua no ve huellas ni tabaco, y a un caído en la playa lo encuentran los de tierra.
func _huellas() -> void:
	pass


func _senuelos() -> void:
	pass


func _cuerpos() -> void:
	pass


func _pasos(_delta: float, _se_movio: bool) -> void:
	pass


func _animar(se_movio: bool) -> void:
	super._animar(false if se_movio else se_movio)


## Una bala de cañón o un barril: se va a pique. Los marineros ganan la orilla a nado, sin ganas de seguir.
func noquear() -> void:
	if hundida:
		return
	hundida = true
	estado = Estado.INCONSCIENTE
	t_inconsciente = INF
	alerta = 0.0
	visto = null
	extrañado = true
	detener()
	_t_dialogo = 0.0
	dialogo.visible = false
	indicador.text = ""
	modelo.visible = false
	for m in remeros:
		m.visible = false
	for i in 6:
		juego.efectos.salpicar(global_position + Vector3(randf_range(-2, 2), Casco.AGUA, randf_range(-1, 1)), 2.6)
	juego.sonido.efecto("agua", global_position, 4.0, 0.1)
	juego.hud.aviso("¡La lancha se va a pique! Los marineros nadan hasta la orilla.", 4.0)


func volar(_desde: Vector3, _fuerza: float) -> void:
	pass


func texto_estado() -> String:
	if hundida:
		return "En el fondo del río"
	if t_llamada > 0.0 and estado == Estado.RUTINA:
		return "Vuelve a la nave: creyó la seña (%d s)" % ceili(t_llamada)
	return super.texto_estado() + " · una piedra en el agua la atrae"


func estado_guardado() -> Dictionary:
	var e := super.estado_guardado()
	e["lancha"] = [casco.rumbo, t_llamada, _lejos.x, _lejos.y, hundida]
	e["t_inc"] = 0.0
	if hundida:
		e["estado"] = Estado.RUTINA
	return e


func restaurar(e: Dictionary) -> void:
	super.restaurar(e)
	var l: Array = e.lancha
	casco.rumbo = l[0]
	casco.vel = 0.0
	t_llamada = l[1]
	_lejos = Vector2i(int(l[2]), int(l[3]))
	_vista = mirada
	if l[4]:
		noquear()
		casco.hundido = 3.0
