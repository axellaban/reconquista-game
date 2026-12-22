class_name Cuadrilla
extends RefCounted
## Lo que los soldados hacen juntos: se reparten la búsqueda, revisan los escondites, se piden compañía
## y se dan cuenta de que falta alguien o de que una puerta se abrió sola.

const DUR_RECELO := 45.0
const FALTA_TRAS := 70.0          # segundos sin cruzarse con el de la ronda antes de extrañarlo
const RADIO_PUERTA := 7.0

var juego: Node
var recelo := 0.0                 # desconfían: prestan más atención, sin alarma
var _pisados: Array[Vector3] = [] # lo que ya revisaron en esta búsqueda
var _destinos := {}               # soldado -> adónde va
var _escondites := {}             # escondites ya revisados
var _ultimo_ruido := {"p": Vector3.INF, "t": -100.0}
var _t := 0.0
var _t_mirar := 0.0


func _init(j: Node) -> void:
	juego = j


func procesar(delta: float) -> void:
	_t += delta
	if recelo > 0.0:
		recelo = maxf(0.0, recelo - delta)
	_t_mirar -= delta
	if _t_mirar <= 0.0:
		_t_mirar = 0.8
		_extrañar(0.8)


func recelar(cuanto := DUR_RECELO) -> void:
	recelo = maxf(recelo, cuanto)


# ------------------------------------------------------------------ buscar repartidos
func empezar_busqueda() -> void:
	_pisados.clear()
	_destinos.clear()
	_escondites.clear()


## Adónde manda a buscar a `g`. El primero va derecho; los demás cierran por los costados.
func entrada(g: Guardia, donde: Vector3, orden: int) -> Vector3:
	if orden == 0:
		return donde
	var d := donde - g.global_position
	d.y = 0.0
	if d.length() < 2.0:
		return donde
	var lado := d.normalized().rotated(Vector3.UP, (PI * 0.5) * (1.0 if orden % 2 == 1 else -1.0))
	var p: Vector3 = donde + d.normalized() * 3.0 + lado * (2.0 + orden)
	var c: Variant = juego.nav.mas_cercana(g.perfil, Mision.mundo_a_celda(p), 3)
	return Mision.celda_a_mundo(c) if c != null else donde


## El próximo lugar para revisar: primero los escondites pegados a donde los vieron, después lo que nadie pisó.
## Devuelve {p, escondite (o null)} o vacío.
func siguiente(g: Guardia, foco: Vector3) -> Dictionary:
	if g.capa_guardia == Mision.Capa.SUPERFICIE and juego.dificultad > 0 and not g.en_el_agua():
		var mejor: Variant = null
		var cerca := 4.6
		for e: Vector2i in juego.escondites:
			if _escondites.has(e):
				continue
			var d := Vector2(e.x + 0.5 - foco.x, e.y + 0.5 - foco.z).length()
			if d < cerca:
				cerca = d
				mejor = e
		if mejor != null:
			var junto: Variant = juego.celda_junto_a(mejor, g.celda())
			if junto != null:
				_escondites[mejor] = true
				_destinos[g] = Mision.celda_a_mundo(junto)
				return {"p": Mision.celda_a_mundo(junto), "escondite": mejor}
	var base := Mision.mundo_a_celda(foco)
	var elegido := Vector3.INF
	var nota := -INF
	for i in 14:
		var c := Vector3i(base.x + randi_range(-7, 7), base.y + randi_range(-5, 5), g.capa_guardia)
		if not juego.nav.transitable_para(g.perfil, c):
			continue
		var p := Mision.celda_a_mundo(c)
		var solo := 9.0
		for q in _pisados:
			solo = minf(solo, p.distance_to(q))
		for otro in _destinos:
			if otro != g:
				solo = minf(solo, p.distance_to(_destinos[otro]))
		var n := solo - p.distance_to(foco) * 0.35 - p.distance_to(g.global_position) * 0.15
		if n > nota:
			nota = n
			elegido = p
	if elegido == Vector3.INF:
		return {}
	_destinos[g] = elegido
	return {"p": elegido, "escondite": null}


func revisado(g: Guardia) -> void:
	_pisados.append(g.global_position)
	if _pisados.size() > 24:
		_pisados.remove_at(0)


# ------------------------------------------------------------------ pedir compañía
## Dos ruidos en el mismo lugar ya no son un gato: el que escuchó llama a otro y van juntos.
func oyo(g: Guardia, p: Vector3) -> void:
	var repetido: bool = _t - _ultimo_ruido.t < 35.0 and p.distance_to(_ultimo_ruido.p) < 7.0
	_ultimo_ruido = {"p": p, "t": _t}
	if repetido:
		acompañar(g, p)


func acompañar(g: Guardia, p: Vector3) -> Guardia:
	var otro := _libre_cerca(g, 13.0)
	if otro == null:
		return null
	g._mostrar("Twice now. Come with me.", 2.4)
	otro._investigar(entrada(otro, p, 1), false)
	otro.get_tree().create_timer(1.1).timeout.connect(func():
		if is_instance_valid(otro) and otro.activo():
			otro._mostrar("Right behind you.", 2.0))
	juego.hud.aviso("Oyeron lo mismo dos veces: ahora vienen de a dos.", 3.0)
	return otro


func _libre_cerca(g: Guardia, radio: float) -> Guardia:
	var mejor: Guardia = null
	for o: Guardia in juego.guardias:
		if o == g or not o.activo() or o.oficial or o.a_caballo() or o.capa_guardia != g.capa_guardia:
			continue
		if not o.estado in [Guardia.Estado.RUTINA, Guardia.Estado.VOLVER] or o.datos.tipo == "centinela":
			continue
		var d := o.global_position.distance_to(g.global_position)
		if d < radio:
			radio = d
			mejor = o
	return mejor


# ------------------------------------------------------------------ alguien falta
## Un puesto vacío se nota al pasar; un compañero de ronda, cuando hace rato que no aparece.
func _extrañar(dt: float) -> void:
	if juego.alarma_activa:
		return
	for f: Guardia in juego.guardias:
		if f.activo() or f.extrañado:
			continue
		f.t_ausente += dt
		if f.descubierto or f.t_ausente < 6.0:
			continue
		var puesto := f.puesto if f.datos.tipo == "centinela" else Vector3.INF
		for g: Guardia in juego.guardias:
			if not g.activo() or g.estado != Guardia.Estado.RUTINA or g.capa_guardia != f.capa_guardia:
				continue
			if puesto != Vector3.INF:
				if not g._ve_punto(puesto, false, 7.5):
					continue
			elif f.t_ausente < FALTA_TRAS or g.global_position.distance_to(f.global_position) > 14.0 or g.datos.tipo == "centinela":
				continue
			_notar_falta(g, f, puesto)
			return


func _notar_falta(g: Guardia, f: Guardia, puesto: Vector3) -> void:
	f.extrañado = true
	recelar()
	g._investigar(puesto if puesto != Vector3.INF else f.global_position, false)
	g._mostrar("Where's the sentry gone?" if puesto != Vector3.INF else "Has anyone seen Tommy?", 2.8)
	juego.hud.aviso("Notaron que falta %s. Lo salen a buscar y desconfían un rato." % ("un centinela en su puesto" if puesto != Vector3.INF else "un soldado de la ronda"), 4.5)


# ------------------------------------------------------------------ una puerta que se abre sola
func puerta(p: Puerta, quien: Unidad) -> void:
	var c := quien as Comando
	if c == null or juego.alarma_activa or juego.disfrazado_para_soldados(c):
		return
	# las casas tienen vecinos: sus puertas solo llaman la atención si ya desconfían
	if not juego.mision.cuartel.has_point(p.celda) and recelo <= 0.0:
		return
	var donde := p.global_position
	for g: Guardia in juego.guardias:
		if not g.activo() or g.estado != Guardia.Estado.RUTINA or g.capa_guardia != Mision.Capa.SUPERFICIE:
			continue
		if g.factor_vision(c) > 0.0 or not g._ve_punto(donde + g.global_position.direction_to(donde) * -0.7, false, RADIO_PUERTA):
			continue
		g._investigar(donde, false)
		g._mostrar("That door… moved.", 2.4)
		juego.hud.aviso("Un soldado vio moverse la puerta y va a mirar.", 3.0)
		return


func guardado() -> Dictionary:
	return {"recelo": recelo}


func restaurar(d: Dictionary) -> void:
	recelo = d.get("recelo", 0.0)
