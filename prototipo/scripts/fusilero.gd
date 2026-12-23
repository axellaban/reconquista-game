class_name Fusilero
extends Guardia
## Infante inglés en formación, el 5 de julio de 1807. No vigila ni busca: sigue a su columna, cruza lo que le pongan
## adelante, tira a las azoteas cuando le dejan cargar y, si la columna se quiebra, levanta las manos o corre.

enum Rol { FILA, CUBIERTO, INVITADO, PRESO, RENDIDO, HUYE, PASA, CAIDO, IDO }

const TROTE := 3.0

var rol := Rol.FILA
var columna: Columna
var lugar := Vector2.ZERO            # en la formación: metros hacia atrás y al costado
var vel_mundo := Vector3.ZERO
var en_zanja := false
var _t_rol := 0.0
var _abrigo := Vector3.ZERO
var _sendero: Array[Vector3] = []
var _t_golpe := 0.0
var _tiro := -1.0                    # cuenta para disparar en la descarga
var _blanco := Vector3.ZERO
var _sacudon := 0.0


func nombre_visible() -> String:
	return "Oficial de la columna" if oficial else "Fusilero británico"


func texto_estado() -> String:
	match rol:
		Rol.CUBIERTO:
			return "Se cubrió contra la pared"
		Rol.INVITADO:
			return "Corre a lo de Rufina"
		Rol.PRESO:
			return "Encerrado en lo de Rufina"
		Rol.RENDIDO:
			return "Se rindió"
		Rol.HUYE:
			return "Se retira"
		Rol.CAIDO:
			return "Fuera de combate"
	return "Avanza hacia la plaza · ánimo de la columna %d %%" % int(columna.moral) if columna else ""


## ¿Sigue peleando?
func en_pie() -> bool:
	return rol in [Rol.FILA, Rol.CUBIERTO, Rol.PASA]


func activo() -> bool:
	return rol in [Rol.FILA, Rol.CUBIERTO, Rol.PASA, Rol.HUYE, Rol.INVITADO]


func ocupa_lugar() -> bool:
	return visible and rol in [Rol.FILA, Rol.CUBIERTO, Rol.RENDIDO]


func oir(_p: Vector3, _tipo: String) -> void:
	pass


func seguir_a(_c: Comando) -> bool:
	return false


func distraer(_c: Node3D) -> bool:
	return false


func que_mira() -> Variant:
	return null


func poner_rol(r: Rol) -> void:
	rol = r
	_t_rol = 0.0
	_tiro = -1.0


## Fuera de combate.
func noquear() -> void:
	if rol in [Rol.CAIDO, Rol.PRESO, Rol.IDO]:
		return
	var peleaba := en_pie()
	poner_rol(Rol.CAIDO)
	super.noquear()
	vel_mundo = Vector3.ZERO
	if columna and peleaba:
		columna.baja(self)


## Le pasó cerca: se sacude y a veces corre a cubrirse.
func tambalear() -> void:
	_sacudon = 0.5
	if rol == Rol.FILA and not oficial and _tiro < 0.0 and randf() < 0.30:
		cubrirse()


func cubrirse() -> void:
	poner_rol(Rol.CUBIERTO)
	_abrigo = columna.pared_cerca(global_position)
	_t_rol = -randf_range(5.0, 8.0)


func descargar_a(p: Vector3, demora: float) -> void:
	_tiro = 1.1 + demora
	_blanco = p


## Rufina le abre la puerta: corre adentro y no sale más.
func invitar(sendero: Array[Vector3]) -> void:
	poner_rol(Rol.INVITADO)
	_sendero = sendero


func rendir() -> void:
	poner_rol(Rol.RENDIDO)
	vel_mundo = Vector3.ZERO


func irse() -> void:
	poner_rol(Rol.IDO)
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED


func _process(delta: float) -> void:
	t_total += delta
	_t_rol += delta
	_sacudon = maxf(0.0, _sacudon - delta)
	_t_dialogo -= delta
	dialogo.visible = _t_dialogo > 0.0
	indicador.text = ""
	match rol:
		Rol.FILA:
			_en_fila(delta)
		Rol.CUBIERTO:
			if _t_rol >= 0.0 or columna.rota:
				poner_rol(Rol.FILA)
			elif not _ir(_abrigo, TROTE, delta):
				_mirar(columna.rumbo(columna.s), delta)
				animar("Cubrirse_Loop")
		Rol.INVITADO:
			if _sendero.is_empty():
				poner_rol(Rol.PRESO)
				juego.guion.uno_adentro(self)
			elif not _ir(_sendero[0], TROTE, delta):
				_sendero.pop_front()
			camino_actual = PackedVector3Array(_sendero)          # la puerta se abre para quien tiene el camino por ahí
		Rol.PRESO:
			animar("Atado_Loop")
		Rol.RENDIDO:
			animar("Rendirse_Loop")
			_hundir(delta)
			if _t_rol > 16.0 + absf(lugar.x):          # los vecinos se los van llevando
				var puerta := columna.puerta_cerca(global_position)
				if not _ir(puerta, 2.2, delta):
					irse()
		Rol.HUYE:
			if not _ir(columna.salida(self), TROTE * 1.1, delta) or _t_rol > 25.0:
				irse()
		Rol.PASA:
			if not _ir(Vector3(48.5, 0, 13.2) if global_position.x > 44.0 else Vector3(44.6, 0, 13.2), TROTE, delta) and global_position.x > 46.0:
				juego.guion.uno_paso(self)
				irse()
		Rol.CAIDO:
			_hundir(delta)
			if _t_rol > 3.0:
				process_mode = Node.PROCESS_MODE_DISABLED
				indicador.text = ""


func _en_fila(delta: float) -> void:
	if _tiro >= 0.0:
		_apuntar(delta)
		return
	if anim.is_playing() and _anim_actual in ["Recargar", "Disparo"] and columna.quieta():
		return
	if columna.llega(self):
		poner_rol(Rol.PASA)
		return
	var p := columna.puesto(self)
	var se_movio := _ir(p, columna.paso(self), delta)
	if se_movio:
		return
	_mirar(columna.rumbo(columna.s - lugar.x), delta)
	if columna.rompiendo and lugar.x < 1.0 and not oficial:
		animar("Culatazo_Loop", 0.92 + 0.02 * absi(_semilla % 9))
		_t_golpe -= delta
		if _t_golpe <= 0.0:
			_t_golpe = 1.15
			juego.sonido.efecto("golpe", global_position, -4.0, 0.2)
	else:
		animar("Listo_Loop")


func _apuntar(delta: float) -> void:
	_tiro -= delta
	_mirar(_blanco - global_position, delta)
	_hundir(delta)
	if _tiro > 0.12:
		animar("Apuntar_Loop")
	elif _anim_actual != "Disparo":
		reproducir("Disparo", 0.03)
		var boca := global_position + Vector3(0, 1.5, 0) + dir_mirada() * 1.2
		var fin := _blanco + Vector3(randf_range(-0.8, 0.8), randf_range(-0.3, 0.7), randf_range(-0.8, 0.8))
		juego.efectos.disparo(boca, fin)
		juego.sonido.efecto("mosquete", boca, 0.0, 0.12)
	if _tiro <= -0.7:
		_tiro = -1.0
		reproducir("Recargar", 0.2)


## Va derecho hacia `p`. Devuelve false cuando ya está.
func _ir(p: Vector3, v: float, delta: float) -> bool:
	var d := Vector3(p.x - global_position.x, 0, p.z - global_position.z)
	var largo := d.length()
	en_zanja = columna != null and columna.hay_pozo(global_position)
	if en_zanja:
		v *= 0.36
	_hundir(delta)
	if largo < 0.10:
		vel_real = 0.0
		vel_mundo = Vector3.ZERO
		return false
	v = minf(v, largo * 2.6 + 0.2)
	vel_real = move_toward(vel_real, v, 7.0 * delta)
	var antes := global_position
	global_position += d / largo * minf(vel_real * delta, largo)
	vel_mundo = (global_position - antes) / maxf(delta, 0.001)
	_mirar(d, delta)
	if vel_real > 2.1:
		animar("Trote_Loop", ritmo("Trote"))
	else:
		animar("Marcha_Loop", ritmo("Marcha"))
	_t_paso -= delta
	if _t_paso <= 0.0 and lugar.y < 0.0:
		_t_paso = 0.55
		juego.sonido.efecto("paso_%d" % randi_range(1, 4), global_position, -11.0, 0.12)
	return true


func _hundir(delta: float) -> void:
	var fondo := -0.85 if columna and columna.hay_pozo(global_position) else 0.0
	global_position.y = move_toward(global_position.y, fondo, delta * 2.2)


func _mirar(d: Vector3, delta: float) -> void:
	if Vector2(d.x, d.z).length() < 0.05:
		return
	mirada = lerp_angle(mirada, atan2(d.z, d.x), clampf(delta * 7.0, 0.0, 1.0))
	modelo.rotation.y = atan2(cos(mirada), sin(mirada))
