class_name Unidad
extends Node3D
## Base común de comandos y guardias: modelo animado y movimiento por caminos.

signal llego

const VEL_CAMINAR := 1.7
const VEL_AGACHADO := 1.0
const VEL_CORRER := 4.2
const VEL_ESCALERA := 1.6
const VEL_TENDIDO := 0.7
const ACELERACION := 6.5         # m/s²: arrancar no es instantáneo
const FRENADO := 7.5             # m/s²: frena antes de llegar
var _desviado := false
var _t_ocupado := 0.0
var _abre_hasta := 0             # estira la mano y empuja la puerta mientras camina
var _t_esquiva := 0.0            # cuánto hace que se estorba con alguien
const SEPARACION := 0.5          # de centro a centro, dos personas que se cruzan
const RADIO_CUERPO := 0.22       # para no rozar paredes al cortar camino
## Velocidad a la que "pisa" cada animación a ritmo 1 (medida con el pie apoyado, tests/medir_pasos.gd):
## el ritmo de la animación sigue a la velocidad real para que los pies no patinen.
const REF_ANIM := {"Walk": 0.98, "Jog_Fwd": 3.2, "Crouch_Fwd": 0.58, "Marcha": 0.98, "Trote": 3.2, "Arrastrar": 0.49}
const DESFASADAS := ["Firme", "Listo", "Charla", "Atado"]
const UNA_VEZ := ["Death01", "Hit_Chest", "Caida", "Disparo", "Recargar", "Palazo", "Alzar", "Silbar", "Alcanzar", "Ofrecer", "Abrir", "Arrojar", "Volcar"]

var juego: Node
var modelo: Node3D
var anim: AnimationPlayer
var camino_actual := PackedVector3Array()
var corriendo := false
var agachado := false:
	set(v):
		agachado = v
		if not v:
			tendido = false
var tendido := false             # cuerpo a tierra: implica agachado
var vel_real := 0.0              # velocidad actual, con aceleración y frenado
var velocidad_base := VEL_CAMINAR
var escala_anim := 1.0
var _anim_actual := ""


func preparar(j: Node, ruta_modelo: String, escala := 1.0) -> void:
	juego = j
	var escena: PackedScene = load(ruta_modelo)
	modelo = escena.instantiate()
	modelo.scale = Vector3.ONE * escala
	escala_anim = 1.0 / escala       # piernas más cortas: más pasos para la misma velocidad
	add_child(modelo)
	Estilo.aplicar(modelo, false)
	Estilo.sombra_unida(modelo)
	anim = modelo.find_child("AnimationPlayer", true, false)
	var esq: Skeleton3D = modelo.find_child("Skeleton3D", true, false)
	if esq:
		var ojos := Mirada.new()
		ojos.fuente = que_mira
		esq.add_child(ojos)
	if anim:
		# Godot quita el sufijo "_Loop" al importar; se repite todo salvo los golpes y caídas
		for nombre in anim.get_animation_list():
			if not nombre in UNA_VEZ:
				anim.get_animation(nombre).loop_mode = Animation.LOOP_LINEAR


## Lo que le llama la atención (un punto del mundo) o null: la cabeza se gira sola hacia ahí.
func que_mira() -> Variant:
	return null


func celda() -> Vector3i:
	return Mision.mundo_a_celda(global_position)


func capa() -> int:
	return celda().z


func animar(nombre_pedido: String, velocidad := 1.0) -> void:
	var nombre := nombre_pedido.trim_suffix("_Loop")
	if anim == null or not anim.has_animation(nombre):
		return
	# el ritmo va solo en speed_scale: si además se pasa a play() se multiplican
	# y la animación queda clavada en el ritmo lento del arranque
	if _anim_actual != nombre:
		anim.play(nombre, 0.18)
		_anim_actual = nombre
		if nombre in DESFASADAS:         # que dos centinelas no respiren al unísono
			anim.seek(randf() * anim.current_animation_length)
	anim.speed_scale = velocidad * escala_anim


## Animación de una vez (golpe, caída, disparo) a su ritmo propio.
func reproducir(nombre: String, mezcla := 0.1, velocidad := 1.0) -> void:
	if anim == null or not anim.has_animation(nombre):
		return
	anim.speed_scale = escala_anim
	anim.play(nombre, mezcla, velocidad)
	_anim_actual = nombre


func empujar_puerta() -> void:
	_abre_hasta = Time.get_ticks_msec() + 800


func ir_por(puntos: PackedVector3Array) -> void:
	camino_actual = suavizar(puntos)


## Perfil de navegación para cortar camino (vacío: no se suaviza).
func perfil_nav() -> String:
	return ""


## "Tirar del hilo": el A* de grilla zigzaguea; nos salteamos los puntos intermedios
## cuando hay paso libre en línea recta, así la marcha es natural y en cualquier ángulo.
func suavizar(puntos: PackedVector3Array) -> PackedVector3Array:
	var perfil := perfil_nav()
	if juego == null or perfil.is_empty() or puntos.is_empty():
		return puntos
	# desde donde está parado de verdad hasta el primer quiebre, también rodeando
	if puntos.size() > 1 and puntos[0].y > -0.5 and absf(puntos[0].y - global_position.y) < 0.05 and not tramo_libre(perfil, global_position, puntos[0]):
		var previo: PackedVector3Array = juego.nav.rodear(perfil, global_position, puntos[0])
		if previo.size() > 1:
			previo.append_array(puntos.slice(1))
			puntos = previo
	var r := PackedVector3Array()
	var desde := global_position
	var i := 0
	while i < puntos.size():
		var j := i
		var k := i + 1
		while k < puntos.size() and absf(puntos[k].y - puntos[k - 1].y) < 0.05 \
				and absf(puntos[k].y - desde.y) < 0.05 and tramo_libre(perfil, desde, puntos[k]):
			j = k
			k += 1
		r.append(puntos[j])
		desde = puntos[j]
		i = j + 1
	return r


func tramo_libre(perfil: String, a: Vector3, b: Vector3) -> bool:
	var capa_t := Mision.mundo_a_celda(a).z
	if Mision.mundo_a_celda(b).z != capa_t:
		return false
	if capa_t != Mision.Capa.SUBSUELO:
		return juego.nav.tramo_libre(perfil, a, b)
	var d := Vector2(b.x - a.x, b.z - a.z)
	var largo := d.length()
	if largo < 0.01:
		return true
	var lado := Vector2(-d.y, d.x) / largo * RADIO_CUERPO
	var pasos := int(ceil(largo / 0.2))
	for n in range(pasos + 1):
		var p := Vector2(a.x, a.z).lerp(Vector2(b.x, b.z), float(n) / pasos)
		for o in [Vector2.ZERO, lado, -lado]:
			var q: Vector2 = p + o
			if not juego.nav.transitable_para(perfil, Vector3i(floori(q.x), floori(q.y), capa_t)):
				return false
	return true


func detener() -> void:
	camino_actual = PackedVector3Array()


func moviendose() -> bool:
	return camino_actual.size() > 0


func velocidad() -> float:
	if tendido:
		return VEL_TENDIDO
	if agachado:
		return VEL_AGACHADO
	if corriendo:
		return VEL_CORRER
	return velocidad_base


## Avanza por el camino. Devuelve true si se movió en este cuadro.
func mover(delta: float) -> bool:
	if camino_actual.is_empty():
		vel_real = 0.0
		return false
	if _desviado:
		# se corrió para dejar pasar a alguien: que la vuelta al camino tampoco roce nada
		if tramo_libre(perfil_nav(), global_position, camino_actual[0]):
			_desviado = false
		else:
			var vuelta: PackedVector3Array = juego.nav.rodear(perfil_nav(), global_position, camino_actual[0])
			if vuelta.size() > 1:
				vuelta.append_array(camino_actual.slice(1))
				camino_actual = vuelta
	var destino := camino_actual[0]
	var dif := destino - global_position
	var horizontal := Vector2(dif.x, dif.z)
	var vertical := absf(dif.y) > 0.3
	var v_obj := VEL_ESCALERA if vertical else velocidad()
	# frena antes del final del camino y en las esquinas cerradas
	var restante := dif.length()
	for n in range(1, camino_actual.size()):
		restante += camino_actual[n].distance_to(camino_actual[n - 1])
	v_obj = minf(v_obj, sqrt(2.0 * FRENADO * restante) + 0.35)
	if camino_actual.size() > 1 and dif.length() < 0.6:
		var sig := camino_actual[1] - destino
		var giro := Vector2(dif.x, dif.z).angle_to(Vector2(sig.x, sig.z))
		v_obj = minf(v_obj, lerpf(v_obj, v_obj * 0.55, clampf(absf(giro) / PI * 2.0, 0.0, 1.0)))
	var tasa := ACELERACION if vel_real < v_obj else FRENADO
	vel_real = move_toward(maxf(vel_real, 0.35), v_obj, tasa * delta)
	var paso := vel_real * delta
	if dif.length() <= paso:
		global_position = destino
		camino_actual.remove_at(0)
		if camino_actual.is_empty():
			vel_real = 0.0
			llego.emit()
	else:
		global_position += dif.normalized() * paso
		if not vertical and _esquivar(horizontal.normalized(), delta) and camino_actual.size() == 1 and dif.length() < SEPARACION + 0.15:
			_t_ocupado += delta
		else:
			_t_ocupado = 0.0
		if _t_ocupado > (0.0 if cede_el_lugar() else 0.5):
			_t_ocupado = 0.0
			detener()             # en ese lugar ya hay alguien parado: se queda al lado
			vel_real = 0.0
			llego.emit()
			return true
	if horizontal.length() > 0.05:
		# gira más rápido cuando va despacio, como quien da media vuelta
		mirar_hacia(Vector3(horizontal.x, 0, horizontal.y), delta, lerpf(14.0, 7.0, clampf(vel_real / 4.0, 0.0, 1.0)))
	return true


## ¿Ocupa lugar para los demás? (ni escondido, ni caído, ni a cuestas)
func ocupa_lugar() -> bool:
	return visible


func radio_de_paso() -> float:
	return SEPARACION


func cede_el_lugar() -> bool:
	return false


## A quién no hay que esquivar porque justamente va hacia él.
func va_hacia(_u: Unidad) -> bool:
	return false


## Nadie camina por adentro de otro: al cruzarse, cada uno se abre para su lado.
func _esquivar(rumbo: Vector2, delta: float) -> bool:
	var perfil := perfil_nav()
	if juego == null or perfil.is_empty() or global_position.y < -0.5 or not ocupa_lugar():
		return false
	if _t_esquiva > 1.6:
		# en un paso angosto no hay para dónde abrirse: se escurren de costado y siguen
		_t_esquiva += delta
		if _t_esquiva > 3.0:
			_t_esquiva = 0.0
		return false
	var toco := false
	for u: Unidad in juego.gente():
		if u == self or absf(u.global_position.y - global_position.y) > 0.6 or not u.ocupa_lugar() or va_hacia(u):
			continue
		var v := Vector2(global_position.x - u.global_position.x, global_position.z - u.global_position.z)
		var minimo := maxf(radio_de_paso(), u.radio_de_paso())
		if v.length() >= minimo:
			continue
		toco = true
		var lado := Vector2(-rumbo.y, rumbo.x)
		if v.dot(lado) < -0.04:
			lado = -lado
		var corre := (lado + v.normalized() * 0.35).normalized() * minf(minimo - v.length(), 1.5 * delta)
		var nuevo := Vector2(global_position.x, global_position.z) + corre
		if juego.nav.libre(perfil, Mision.mundo_a_celda(global_position).z, nuevo):
			global_position.x = nuevo.x
			global_position.z = nuevo.y
			_desviado = true
	_t_esquiva = _t_esquiva + delta if toco else maxf(0.0, _t_esquiva - delta)
	return toco


func mirar_hacia(dir: Vector3, delta: float, rapidez := 10.0) -> void:
	if dir.length() < 0.001:
		return
	var objetivo := atan2(dir.x, dir.z)
	modelo.rotation.y = lerp_angle(modelo.rotation.y, objetivo, clampf(delta * rapidez, 0.0, 1.0))


## Velocidad de reproducción para que los pies acompañen a la velocidad real.
func ritmo(nombre: String, factor := 1.0) -> float:
	return clampf(vel_real / REF_ANIM.get(nombre, VEL_CAMINAR) * factor, 0.3, 2.2)


## ¿Se ve cuerpo a tierra ahora? (los comandos se paran para trabajar)
func pose_tendida() -> bool:
	return tendido


func animacion_de_movimiento(se_movio: bool) -> void:
	if se_movio:
		if tendido:
			animar("Arrastrar_Loop", ritmo("Arrastrar"))
		elif agachado:
			animar("Crouch_Fwd_Loop", ritmo("Crouch_Fwd"))
		elif corriendo:
			animar("Jog_Fwd_Loop", ritmo("Jog_Fwd"))
		elif Time.get_ticks_msec() < _abre_hasta and anim and anim.has_animation("Abrir"):
			animar("Abrir", ritmo("Walk"))
		else:
			animar("Walk_Loop", ritmo("Walk"))
	elif tendido:
		animar("Arrastrar_Quieto_Loop")
	else:
		animar("Crouch_Idle_Loop" if agachado else "Idle_Loop")
