class_name Columna
extends RefCounted
## Una columna inglesa: por dónde entra, cómo se ordena, qué la frena y cuánto ánimo le queda. Cuando el ánimo se
## acaba se rinde entera, con los que queden en pie.

const PASO := 1.45
const FILA := 4                      # hombres de frente
const ENTRE_FILAS := 1.25
const ENTRE_HOMBRES := 1.02
const CARGAR := 12.0

var guion: Guion
var juego: Node
var nombre := ""
var ruta: PackedVector2Array
var largo := 0.0
var s := 0.0                         # por dónde va el frente
var hombres: Array[Fusilero] = []
var moral := 100.0
var moral_vista := 100.0
var rota := false
var rompiendo: Obra = null
var oficial_en_pie := true
var _de_entrada := 0
var _t_descarga := 0.0               # segundos de la descarga en curso
var _carga := -1.0                   # <0: traen los mosquetes descargados
var _t_fuego := 99.0                 # hace cuánto que les tiraron
var _ultimo: Obra = null             # quién les tiró
var _t_bayoneta := 0.0
var _obstaculos: Array = []          # [obra, a qué distancia de la ruta]
var _t_grito := 0.0


func _init(g: Guion, n: String, puntos: PackedVector2Array) -> void:
	guion = g
	juego = g.juego
	nombre = n
	ruta = puntos
	for i in range(1, ruta.size()):
		largo += ruta[i].distance_to(ruta[i - 1])
	for o: Obra in g.obras:
		if o.clase in ["zanja", "barricada"]:
			var d := _sobre_la_ruta(Vector2(o.global_position.x, o.global_position.z))
			if d >= 0.0:
				_obstaculos.append([o, d])


func _sobre_la_ruta(p: Vector2) -> float:
	var va := 0.0
	for i in range(1, ruta.size()):
		var q := Geometry2D.get_closest_point_to_segment(p, ruta[i - 1], ruta[i])
		if q.distance_to(p) < 1.6:
			return va + q.distance_to(ruta[i - 1])
		va += ruta[i].distance_to(ruta[i - 1])
	return -1.0


## Punto de la ruta a `d` metros del comienzo (antes del comienzo sigue derecho).
func punto(d: float) -> Vector2:
	if d <= 0.0:
		return ruta[0] + (ruta[0] - ruta[1]).normalized() * -d
	for i in range(1, ruta.size()):
		var l := ruta[i].distance_to(ruta[i - 1])
		if d <= l or i == ruta.size() - 1:
			return ruta[i - 1] + (ruta[i] - ruta[i - 1]).normalized() * d
		d -= l
	return ruta[-1]


func rumbo(d: float) -> Vector3:
	var v := (punto(d + 0.6) - punto(d - 0.1)).normalized()
	return Vector3(v.x, 0, v.y)


func sumar(f: Fusilero) -> void:
	f.columna = self
	hombres.append(f)
	_de_entrada += 1


func formar() -> void:
	var i := 0
	for f in hombres:
		if f.rol != Fusilero.Rol.FILA and f.rol != Fusilero.Rol.CUBIERTO:
			continue
		if f.oficial:
			f.lugar = Vector2(-0.5, 2.15)
			continue
		f.lugar = Vector2((i / FILA) * ENTRE_FILAS, ((i % FILA) - (FILA - 1) * 0.5) * ENTRE_HOMBRES)
		i += 1


func puesto(f: Fusilero) -> Vector3:
	var d := s - f.lugar.x
	var p := punto(d)
	var r := rumbo(d)
	var q := p + Vector2(-r.z, r.x) * f.lugar.y
	return Vector3(q.x, 0, q.y)


func colocar() -> void:
	formar()
	for f in hombres:
		f.global_position = puesto(f)
		var r := rumbo(s - f.lugar.x)
		f.mirada = atan2(r.z, r.x)
		f.modelo.rotation.y = atan2(cos(f.mirada), sin(f.mirada))


func paso(f: Fusilero) -> float:
	return PASO * (1.0 if quieta() else 1.12) if f.global_position.distance_to(puesto(f)) < 1.6 else 2.8


func quieta() -> bool:
	return _t_descarga > 0.0 or rompiendo != null


func en_pie() -> Array:
	return hombres.filter(func(f): return f.en_pie())


func llega(f: Fusilero) -> bool:
	return f.global_position.x > 42.2


func hay_pozo(p: Vector3) -> bool:
	for o: Array in _obstaculos:
		var ob: Obra = o[0]
		if ob.clase == "zanja" and ob.lista():
			var d := p - ob.global_position
			var m := Vector2(0.85, 1.95) if ob._a_lo_ancho else Vector2(1.95, 0.85)
			if absf(d.x) < m.x and absf(d.z) < m.y:
				return true
	return false


## La pared más cercana, para pegarse.
func pared_cerca(p: Vector3) -> Vector3:
	if p.z > 9.8 and p.z < 16.2:
		return Vector3(p.x + randf_range(-0.6, 0.6), 0, 10.42 if p.z < 13.0 else 15.58)
	return Vector3(20.42 if p.x < 23.0 else 25.58, 0, minf(p.z, 9.0))


func puerta_cerca(p: Vector3) -> Vector3:
	var mejor := Vector3(4.5, 0, 9.6)
	for x: float in [4.5, 14.5, 32.5, 41.5]:
		for z: float in [9.7, 16.3]:
			if Vector2(p.x - x, p.z - z).length() < Vector2(p.x - mejor.x, p.z - mejor.z).length():
				mejor = Vector3(x, 0, z)
	return mejor


func salida(f: Fusilero) -> Vector3:
	var p := punto(-14.0)
	if ruta[0].y < 5.0 and f.global_position.z > 9.0 and absf(f.global_position.x - 23.0) > 1.6:
		p = Vector2(23.0, 12.0)
	return Vector3(p.x, 0, p.y)


# ------------------------------------------------------------------ daño
func baja(f: Fusilero) -> void:
	var peso := 74.0 / _de_entrada
	if f.oficial:
		oficial_en_pie = false
		peso = 24.0
		guion.cayo_el_oficial(self)
	moral -= peso
	formar()
	_revisar()


func fuego(de: Obra, moral_menos: float) -> void:
	_t_fuego = 0.0
	if de:
		_ultimo = de
	moral -= moral_menos * (1.0 if oficial_en_pie else 1.4)
	if _carga < 0.0:
		_carga = CARGAR * 0.8
		guion.empiezan_a_cargar(self)
	_revisar()


func _revisar() -> void:
	if rota:
		return
	var quedan := en_pie()
	if moral > 0.0 and quedan.size() > maxi(1, int(_de_entrada * 0.22)):
		return
	rota = true
	moral = 0.0
	rompiendo = null
	var lejos := s < 14.0 + (10.0 if ruta[0].y < 5.0 else 0.0)
	for f: Fusilero in quedan:
		if f.rol == Fusilero.Rol.PASA:
			continue
		if lejos:
			f.poner_rol(Fusilero.Rol.HUYE)
		else:
			f.rendir()
	guion.columna_rota(self, quedan.size(), lejos)


# ------------------------------------------------------------------ marcha
func procesar(delta: float) -> void:
	moral_vista = lerpf(moral_vista, maxf(moral, 0.0), clampf(delta * 4.0, 0.0, 1.0))
	if rota:
		return
	_t_fuego += delta
	if _t_fuego > 9.0 and moral < 100.0:
		moral = minf(100.0, moral + delta * (1.0 if oficial_en_pie else 0.3))
	if _carga > 0.0:
		_carga = maxf(0.0, _carga - delta)
	_bayonetas(delta)
	if _t_descarga > 0.0:
		_t_descarga -= delta
		return
	rompiendo = null
	for o: Array in _obstaculos:
		var ob: Obra = o[0]
		if ob.clase == "barricada" and ob.lista() and s >= float(o[1]) - 1.45 and s < float(o[1]) + 0.5:
			rompiendo = ob
	if _carga == 0.0 and _descargar():
		return
	if rompiendo:
		var n := 0
		for f in hombres:
			if f.rol == Fusilero.Rol.FILA and f.lugar.x < 1.0 and f.global_position.distance_to(puesto(f)) < 0.5:
				n += 1
		rompiendo.castigar(delta * n * guion.fuerza_culatas() * (1.0 if oficial_en_pie else 0.7))
		return
	# el frente no se escapa: si la cola quedó en la zanja, espera
	var atraso := 0.0
	var cuantos := 0
	for f in hombres:
		if f.rol == Fusilero.Rol.FILA:
			atraso += f.global_position.distance_to(puesto(f))
			cuantos += 1
	if cuantos == 0:
		return
	atraso /= cuantos
	var v := PASO * clampf(1.5 - atraso, 0.12, 1.0)
	for o: Array in _obstaculos:          # al borde de una barricada sana se paran
		var ob: Obra = o[0]
		if ob.clase == "barricada" and ob.lista() and s < float(o[1]) - 1.4:
			v = minf(v, maxf((float(o[1]) - 1.4 - s) * 2.0, 0.05))
	s = minf(s + v * delta, largo)


## Los de adelante apuntan y tiran juntos: a la azotea que los castigó, o a quien vean en la calle.
func _descargar() -> bool:
	var blanco: Variant = null
	var quien: Comando = null
	for c: Comando in juego.comandos:
		if c.capa() == Mision.Capa.SUPERFICIE and not c.escondido() and not juego.mision.techada(c.celda().x, c.celda().y):
			var f := frente()
			if c.global_position.distance_to(f) < 11.0 and juego.nav.tramo_libre("guardia_superficie", f, c.global_position) and not _tapado(f, c.global_position):
				blanco = c.global_position + Vector3(0, 1.0, 0)
				quien = c
	var obra: Obra = null
	if quien == null and _t_fuego < 5.0 and _ultimo and not _ultimo.gente.is_empty():
		obra = _ultimo
		blanco = obra.global_position + Vector3(0, 1.0, 0)
	if blanco == null:
		return false
	var tiradores := 0
	for f in hombres:
		if f.rol == Fusilero.Rol.FILA and not f.oficial and f.lugar.x < ENTRE_FILAS * 1.5 and tiradores < 7:
			f.descargar_a(blanco, randf() * 0.35)
			tiradores += 1
	if tiradores == 0:
		return false
	_t_descarga = 2.5
	_carga = CARGAR
	guion.descarga(self)
	juego.get_tree().create_timer(1.35, false).timeout.connect(func():
		if rota or juego.terminado:
			return
		if quien:
			if randf() < 0.055 * tiradores:
				juego.herir(quien, null)
		elif is_instance_valid(obra):
			obra.recibir_descarga())
	return true


## Una barricada en pie, de por medio, para las balas.
func _tapado(de: Vector3, a: Vector3) -> bool:
	for o: Array in _obstaculos:
		var ob: Obra = o[0]
		if ob.clase == "barricada" and ob.lista():
			var p := ob.global_position
			if (ob._a_lo_ancho and (de.x < p.x) != (a.x < p.x)) or (not ob._a_lo_ancho and (de.z < p.z) != (a.z < p.z)):
				return true
	return false


func frente() -> Vector3:
	var p := punto(s)
	return Vector3(p.x, 0, p.y)


## Al que se les para adelante lo corren a bayoneta.
func _bayonetas(delta: float) -> void:
	_t_bayoneta -= delta
	if _t_bayoneta > 0.0:
		return
	for c: Comando in juego.comandos:
		if c.capa() != Mision.Capa.SUPERFICIE or c.escondido():
			continue
		for f in hombres:
			if f.rol == Fusilero.Rol.FILA and f.global_position.distance_to(c.global_position) < 1.35:
				_t_bayoneta = 2.2
				f._mirar(c.global_position - f.global_position, 1.0)
				juego.herir(c, null)
				return
