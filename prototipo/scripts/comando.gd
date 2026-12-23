class_name Comando
extends Unidad
## Personaje del jugador: Bautista (pocero), Benito (aguatero) o Rufina (pulpera).
## Bautista cava, coloca la pólvora, noquea de un palazo y carga cuerpos.
## Benito pasa por aguatero en la calle, distrae (silbido, piedra, agua) y ata.
## Rufina pasa por lo que es, una vecina: llama a un soldado, que la sigue; le sirve caña con adormidera; escucha las rondas.
## Los tres se esconden en barriles y carretas.

const RUIDO_CAVAR := 4.0
const RUIDO_CIMIENTO := 5.0
const RUIDO_PLANTAR := 5.0
const RUIDO_SILBIDO := 7.5
const RUIDO_PIEDRA := 5.0
const ALCANCE_ACECHO := 2.6
const TIEMPO_MECHA := 1.8
const TIEMPO_CANON := 3.5
const VEL_CARRO := 1.35
const RUIDO_GOLPE := 2.5
const GRACIA_HERIDA := 3.0
const ALCANCE_PIEDRA := 11.0
const ALCANCE_MANO := 1.25
const TIEMPO_PLANTAR := 4.0
const TIEMPO_CARGAR_CARRO := 2.6
const TIEMPO_SOGA := 2.3           # revolea el gancho y tensa
const ALTO_SOGA := 2.13            # de los pies a la soga, colgado (los mismos números de animaciones.py)
const AVANCE_SOGA := 0.80
const VEL_SOGA := 0.62
const TIEMPO_ATAR := 2.2
const TIEMPO_ALZAR := 1.1
const ALZAR_TOMA := 0.5           # cuándo se lo echa al hombro
const GOLPE_TOCA := 0.36          # cuándo cae la pala
const ALCANCE_AGUA := 2.6
const ALCANCE_LLAMAR := 7.5
const ALCANCE_SERVIR := 2.4
const ALCANCE_ESCUCHAR := 3.6
const TIEMPO_ESCUCHAR := 5.0
const TRAGOS := 2                  # lo que entra en el porrón: se vuelve a llenar en la pulpería
const VEL_CARGANDO := 1.25
const PASO_HUELLA := 0.62
const TIEMPO_REVISAR := 1.6
const TIEMPO_APAGAR := 1.4
const ALCANCE_SENUELO := 7.0
## Lo que se puede llevar encima: [nombre visible, artículo]
const OBJETOS := {"tabaco": ["tabaco", "el"], "ginebra": ["ginebra", "la"], "orden": ["orden de guardia", "la"]}

var id := ""
var nombre := ""
var oficio := ""
var perfil := ""
## "", cavar, plantar, silbar, agua, acercarse, golpe, atar, alzar, esconderse
var accion := ""
var progreso := 0.0
var cola_cavar: Array[Vector2i] = []
var celda_cavando := Vector2i(-1, -1)
var enfriamiento := {}
var heridas := 2
var heridas_max := 2
var t_gracia := 0.0                  # tras una herida, unos segundos para reaccionar
var cargando: Guardia = null
var escondite := Vector2i(-1, -1)
var carro: Carro = null              # el carro que lleva Benito
var bote: Bote = null                # en el que va embarcado
var _salto := {}                     # entre la orilla y el bote: {desde, medio, bote, celda, correr, t}
var _uso := {}                       # lo que va a hacer con una cosa de la misión (el libro, el mástil)
var cosa: Node3D = null              # carro, barril de pólvora o cañón hacia el que va
var _blanco := Vector3.ZERO
var _desde_acecho := false
var quemado := false                  # lo vieron con la alarma dada: el disfraz ya no sirve
var objetivo: Guardia = null          # a quién va a golpear, atar o alzar
var _que_hara := ""
var objetivo_escondite := Vector2i(-1, -1)
var farol_objetivo := -1
var _t_repath := 0.0
var _tic_ruido := 0.0
var _vela: OmniLight3D
## Mientras está en una escalera: {base, tope, d, sube, hasta, fase, t, h, trampa, desde}. Nada lo interrumpe a mitad de camino.
var _trepa := {}
const ESPERA_APOYO := 9.0          # segundos quieto antes de recostarse
const ESPALDA := 0.30               # del centro del cuerpo a la espalda, recostado
var _t_quieto := 0.0
var _apoyo := {}
var trae_agua := false                # entró al cuartel con el carro: hasta que salga, es el aguatero que trae el agua
var _tiro := Callable()               # lo que va a salir de la mano cuando complete el gesto
var _t_paso := 0.0
var _capa_antes := 0
var _pala_antes := 0.0
var _alza_desde := Vector3.ZERO
var _alza_giro := 0.0
var _dist_huella := 0.0
var _pie := 0
var _pos_antes := Vector3.ZERO
var _dijo := {}
var _senuelo := {}                    # el del piso que va a levantar
var inventario := {}                  # objeto -> cantidad
var tragos := TRAGOS                  # caña con adormidera que le queda a Rufina


func configurar(datos: Dictionary) -> void:
	id = datos.id
	_capa_antes = datos.capa
	match id:
		"bautista":
			nombre = "Bautista"
			oficio = "el Pocero"
			perfil = "pocero"
		"benito":
			nombre = "Benito"
			oficio = "el Aguatero"
			perfil = "aguatero"
		"rufina":
			nombre = "Rufina"
			oficio = "la Pulpera"
			perfil = "pulpera"
	# lo que traen de la casa: Bautista un atado de tabaco negro, Benito un frasco de ginebra; Rufina, el porrón
	inventario = {"pocero": {"tabaco": 1}, "aguatero": {"ginebra": 1}}.get(perfil, {})
	if perfil == "pocero":
		_vela = OmniLight3D.new()
		_vela.light_color = Color(1.0, 0.84, 0.64)
		_vela.light_energy = 2.2
		_vela.omni_range = 5.0
		_vela.position = Vector3(0.3, 1.6, 0.2)
		_vela.visible = false
		add_child(_vela)


func fijar_heridas(n: int) -> void:
	heridas_max = n
	heridas = n


func puede(habilidad: String) -> bool:
	return enfriamiento.get(habilidad, 0.0) <= 0.0


## [clave, texto del botón, tecla]
func habilidades() -> Array:
	var propias: Array = juego.guion.habilidades(self)
	if not propias.is_empty():
		return propias
	if bote:
		return [["bote", "Bajar", "B"]] if perfil == "pocero" else [["piedra", "Piedra", "G"], ["bote", "Bajar", "B"]]
	if not juego.botes.is_empty():
		var al_bote := ["bote", "Al bote", "B"]
		if perfil == "pocero":
			return [["golpear", "Golpear", "X"], ["cargar", "Soltar" if cargando else "Cargar", "V"], ["plantar", "Cañón", "G"],
					["acechar", "Al acecho", "N"], ["esconder", "Salir" if escondido() else "Esconderse", "Z"], al_bote]
		return [["silbar", "Silbar", "F"], ["piedra", "Piedra", "G"], ["agua", "Agua", "H"],
				["atar", "Atar", "X"], ["esconder", "Salir" if escondido() else "Esconderse", "Z"], al_bote]
	if perfil == "pocero":
		return [["cavar", "Cavar", "F"], ["plantar", "Pólvora", "G"], ["golpear", "Golpear", "X"],
				["cargar", "Soltar" if cargando else "Cargar", "V"], ["acechar", "Al acecho", "N"], ["esconder", "Salir" if escondido() else "Esconderse", "Z"]]
	if perfil == "pulpera":
		return [["llamar", "Llamar", "F"], ["servir", "Caña %d" % tragos, "G"], ["escuchar", "Escuchar", "H"],
				["atar", "Atar", "X"], ["esconder", "Salir" if escondido() else "Esconderse", "Z"]]
	return [["silbar", "Silbar", "F"], ["piedra", "Piedra", "G"], ["agua", "Agua", "H"],
			["atar", "Atar", "X"], ["apagar", "Apagar", "L"], ["carro", "Soltar carro" if carro else "Carro", "N"], ["esconder", "Salir" if escondido() else "Esconderse", "Z"]]


func escondido() -> bool:
	return escondite.x >= 0


func herido() -> bool:
	return heridas < heridas_max


func velocidad() -> float:
	var v := super.velocidad()
	if cargando:
		v = VEL_CARGANDO
	if carro:
		v = minf(v, VEL_CARRO)
	if heridas == 1 and heridas_max > 1:
		v *= 0.85
	return v


func _decir_una_vez(clave: String, voz: String) -> void:
	if _dijo.has(clave):
		return
	_dijo[clave] = true
	juego.sonido.voz(voz, id, global_position + Vector3(0, 1.6, 0))


## Orden de movimiento: cancela lo que estuviera haciendo.
func ordenar_ir(destino: Vector3i, correr: bool) -> bool:
	if not _salto.is_empty():
		return false
	if bote:
		return _ir_en_bote(destino, correr)
	cancelar_accion()
	if carro and destino.z != Mision.Capa.SUPERFICIE and not juego.nav.camino(perfil, celda(), destino).is_empty():
		soltar_carro()          # con el carro a cuestas no se trepa
	if escondido():
		salir_del_escondite()
	var puntos: PackedVector3Array = juego.nav.camino(perfil_nav(), celda(), destino)
	if puntos.is_empty():
		return false
	corriendo = correr and not agachado and cargando == null and carro == null
	ir_por(puntos)
	return true


func cancelar_accion() -> void:
	_soltar_tiro()
	if bote:
		bote.detener()
		bote.desembarcan.erase(self)
	_uso = {}
	accion = ""
	_desde_acecho = false
	cosa = null
	cola_cavar.clear()
	celda_cavando = Vector2i(-1, -1)
	progreso = 0.0
	objetivo = null
	_que_hara = ""
	objetivo_escondite = Vector2i(-1, -1)
	detener()


## C alterna la postura: de pie → agachado → cuerpo a tierra → de pie.
func alternar_agachado() -> void:
	if cargando or escondido() or not _salto.is_empty():
		return
	if bote:
		bote.echar(not bote.echados)
		return
	if carro and not soltar_carro().is_empty():
		return
	if not agachado:
		agachado = true
	elif not tendido:
		tendido = true
	else:
		agachado = false
	if agachado:
		corriendo = false


func ocupa_lugar() -> bool:
	return modelo.visible and not escondido() and bote == null and _salto.is_empty()


func cede_el_lugar() -> bool:
	return accion.is_empty()


func va_hacia(u: Unidad) -> bool:
	return u == objetivo or u == cargando


func perfil_nav() -> String:
	return "carro" if carro else perfil


func pose_tendida() -> bool:
	return bote == null and tendido and accion in ["", "acercarse", "esconderse"] and not escondido() and cargando == null and heridas > 0


# ------------------------------------------------------------------ cavar
## Cava en línea recta desde donde está hasta `destino` (celdas del subsuelo).
func ordenar_cavar(destino: Vector2i) -> String:
	if perfil != "pocero":
		return ""
	if cargando:
		return "Primero tiene que soltar el cuerpo (V)."
	var c := celda()
	if c.z != Mision.Capa.SUBSUELO:
		return "Bautista tiene que bajar al sótano por la trampilla para cavar."
	var m: Mision = juego.mision
	var linea := Geometria.linea_4(Vector2i(c.x, c.y), destino)
	var cola: Array[Vector2i] = []
	for p in linea:
		if m.sub(p.x, p.y) in "o_":
			continue
		if m.tiempo_cavar(p.x, p.y) <= 0.0:
			break
		cola.append(p)
	if cola.is_empty():
		return "Ahí no hay nada para cavar."
	cancelar_accion()
	cola_cavar = cola
	accion = "cavar"
	return ""


func ordenar_plantar() -> String:
	var c := celda()
	if perfil != "pocero":
		return ""
	if c.z == Mision.Capa.SUPERFICIE:
		return ordenar_mecha(juego.polvora_cerca(global_position))
	if juego.carga_lista:
		return "La pólvora ya está colocada."
	if juego.carro_con_polvora():
		return "La pólvora ya va en el carro de Benito."
	if c.z == Mision.Capa.AZOTEA:
		if not juego.mision.claraboya.grow(1).has_point(Vector2i(c.x, c.y)):
			return "Desde los techos, la pólvora se baja por la claraboya de la cuadra (está marcada)."
	elif not juego.mision.es_objetivo(c.x, c.y):
		return "La pólvora va justo debajo de la cuadra de los soldados (zona roja del subsuelo)."
	cancelar_accion()
	accion = "plantar"
	progreso = 0.0
	return ""


# ------------------------------------------------------------------ distraer
func silbar() -> String:
	if not puede("silbar"):
		return ""
	var en_escondite := escondido()
	cancelar_accion()
	enfriamiento["silbar"] = 3.0
	if not en_escondite:
		accion = "silbar"
	progreso = 0.0
	juego.sonido.efecto("silbido", global_position + Vector3(0, 1.6, 0), 0.0, 0.05)
	juego.emitir_ruido(global_position, RUIDO_SILBIDO, "silbido", false)
	return ""


# ------------------------------------------------------------------ faroles
## Benito va hasta el farol y lo apaga con un chorro del cántaro. Mientras lo hace no engaña a nadie.
func ordenar_apagar(i: int) -> String:
	if perfil != "aguatero":
		return "Para apagar un farol hace falta el agua de Benito."
	if i < 0:
		return "No hay ningún farol encendido cerca."
	if not juego.faroles[i].encendido:
		return "Ese farol ya está apagado."
	if capa() != Mision.Capa.SUPERFICIE:
		return "Los faroles están en la calle."
	if escondido():
		salir_del_escondite()
	cancelar_accion()
	farol_objetivo = i
	accion = "ir_farol"
	var f: Vector2i = juego.faroles[i].celda
	var c := celda()
	if maxi(absi(c.x - f.x), absi(c.y - f.y)) > 1:
		var junto: Variant = juego.celda_junto_a(f, c)
		var puntos: PackedVector3Array = juego.nav.camino(perfil, c, junto) if junto != null else PackedVector3Array()
		if puntos.is_empty():
			cancelar_accion()
			return "Benito no puede llegar hasta ese farol."
		ir_por(puntos)
	return ""


func _procesar_ir_farol(delta: float) -> bool:
	if not moviendose():
		var f: Dictionary = juego.faroles[farol_objetivo]
		if not f.encendido:
			cancelar_accion()
			return false
		mirar_hacia(Vector3(f.celda.x + 0.5, 0, f.celda.y + 0.5) - global_position, 1.0, 100.0)
		accion = "apagar"
		progreso = 0.0
		return false
	var movio := mover(delta)
	animacion_de_movimiento(movio)
	return movio


func _procesar_apagar(delta: float) -> void:
	progreso += delta
	animar("Alcanzar")
	if progreso >= TIEMPO_APAGAR:
		accion = ""
		progreso = 0.0
		juego.apagar_farol(farol_objetivo, false)


# ------------------------------------------------------------------ inventario y señuelos
func tiene(objeto: String) -> int:
	return int(inventario.get(objeto, 0))


func sumar(objeto: String, n := 1) -> void:
	inventario[objeto] = tiene(objeto) + n
	if inventario[objeto] <= 0:
		inventario.erase(objeto)


func texto_inventario() -> String:
	var partes: Array[String] = []
	for o in ["ginebra", "tabaco", "orden"]:
		if tiene(o) > 0:
			partes.append(OBJETOS[o][0] + (" ×%d" % tiene(o) if tiene(o) > 1 else ""))
	return ", ".join(partes) if not partes.is_empty() else "nada"


## Revisarle los bolsillos a un soldado desmayado o atado.
func ordenar_revisar(g: Guardia) -> String:
	if g == null or g.activo():
		return "Solo se le revisan los bolsillos a un soldado desmayado o atado."
	if g.revisado:
		return "A ese ya le vaciaron los bolsillos."
	if g.escondido_en.x >= 0:
		return "Está escondido: primero hay que sacarlo."
	if g.cargado_por and g.cargado_por != self:
		return "Lo lleva %s: que lo suelte primero." % g.cargado_por.nombre
	if g.cargado_por == self:
		soltar()
	return _acercarse(g, "revisar")


func _procesar_revisar(delta: float) -> void:
	animar("Revisar_Loop")
	progreso += delta
	if objetivo == null or objetivo.activo() or objetivo.cargado_por:
		cancelar_accion()
		return
	if progreso >= TIEMPO_REVISAR:
		var botin: Array = objetivo.vaciar_bolsillos()
		juego.stats.revisados += 1
		if botin.is_empty():
			juego.hud.aviso("No tenía nada encima.", 2.5)
		else:
			var nombres: Array[String] = []
			for o in botin:
				sumar(o)
				nombres.append(OBJETOS[o][0])
			juego.hud.aviso("%s encontró: %s." % [nombre, ", ".join(nombres)], 3.5)
			juego.sonido.efecto("papel", global_position, -6.0)
			if "orden" in botin:
				juego.leer_orden()
		accion = ""
		objetivo = null


## Deja (tira a pocos metros) tabaco o ginebra: el primer soldado que lo vea irá a buscarlo.
func dejar_senuelo(objeto: String, destino: Vector3) -> String:
	if tiene(objeto) <= 0:
		return "%s no tiene %s." % [nombre, OBJETOS[objeto][0]]
	if capa() != Mision.Capa.SUPERFICIE:
		return "Los señuelos se dejan en la calle o en los patios."
	var cel := Mision.mundo_a_celda(destino)
	if cel.z != Mision.Capa.SUPERFICIE or not juego.mision.transitable(Mision.Capa.SUPERFICIE, cel.x, cel.y):
		return "Ahí no se puede dejar."
	var d := Vector2(destino.x - global_position.x, destino.z - global_position.z).length()
	if d > ALCANCE_SENUELO:
		return "Muy lejos: se puede tirar hasta %d metros." % int(ALCANCE_SENUELO)
	var en_escondite := escondido()
	cancelar_accion()
	if en_escondite:
		salir_del_escondite()
	sumar(objeto, -1)
	mirar_hacia(destino - global_position, 1.0, 100.0)
	_arrojar(juego.lanzar_senuelo.bind(objeto, global_position + Vector3(0, 1.3, 0), destino))
	return ""


## El gesto de tirar: lo que lleva en la mano sale cuando el brazo llega adelante.
func _arrojar(que: Callable) -> void:
	_tiro = que
	accion = "tirar"
	progreso = 0.0


func _soltar_tiro() -> void:
	if _tiro.is_valid():
		var f := _tiro
		_tiro = Callable()
		f.call()


func _procesar_tirar(delta: float) -> void:
	animar("Tirar")
	progreso += delta
	if progreso >= 0.38 and _tiro.is_valid():
		_soltar_tiro()
	if progreso >= 0.75:
		accion = ""


## Vuelve a levantar del piso una botella o un paquete de tabaco que nadie se llevó.
func ordenar_levantar(s: Dictionary) -> String:
	if s.is_empty() or s.tomado:
		return "Ya no hay nada ahí."
	if cargando:
		return "Primero tiene que soltar el cuerpo (V)."
	if capa() != Mision.Capa.SUPERFICIE:
		return "Eso quedó en la calle."
	cancelar_accion()
	if escondido():
		salir_del_escondite()
	var hasta: Vector3 = s.pos
	var d := Vector2(hasta.x - global_position.x, hasta.z - global_position.z).length()
	if d > 0.75:
		var puntos: PackedVector3Array = juego.nav.camino(perfil_nav(), celda(), Mision.mundo_a_celda(hasta))
		if puntos.is_empty() and d > 1.5:
			return "%s no puede llegar hasta ahí." % nombre
		# se para un paso antes: la mano llega sin pisarla
		var previo: Vector3 = puntos[-2] if puntos.size() > 1 else global_position
		var atras := previo - hasta
		atras.y = 0.0
		var cerca: Vector3 = juego.nav.acomodar(perfil_nav(), Vector3(hasta.x, 0.0, hasta.z) + atras.normalized() * 0.48)
		if puntos.is_empty():
			puntos.append(cerca)
		else:
			puntos[puntos.size() - 1] = cerca
		ir_por(puntos)
	cosa = s.nodo
	_senuelo = s
	_que_hara = "levantar"
	accion = "ir_cosa"
	return ""


func _procesar_levantar(delta: float) -> void:
	animar("Agarrar")
	progreso += delta
	if progreso >= 0.50 and not _senuelo.is_empty():
		var s := _senuelo
		_senuelo = {}
		if s.tomado:
			cancelar_accion()
			juego.hud.aviso("Un soldado se %s llevó antes." % ("la" if s.tipo == "ginebra" else "lo"), 2.5)
			return
		juego.tomar_senuelo(s)
		sumar(s.tipo)
		juego.sonido.efecto("papel", global_position, -8.0, 0.1)
		juego.hud.aviso("%s volvió a guardar %s en el morral." % [nombre, "la ginebra" if s.tipo == "ginebra" else "el tabaco"], 2.5)
		juego.hud.refrescar_habilidades(self)
	if progreso >= 1.1:
		accion = ""
		cosa = null


## Benito le ofrece agua al soldado más cercano: lo entretiene unos segundos.
func ofrecer_agua() -> String:
	if not puede("agua"):
		return "Benito tiene que volver a llenar el cántaro (%d s)." % ceili(enfriamiento["agua"])
	if not juego.disfrazado_para_soldados(self):
		return "Solo en la calle, caminando tranquilo, Benito pasa por aguatero."
	var mejor: Guardia = null
	var dist := ALCANCE_AGUA
	for g in juego.guardias:
		if g.capa_guardia != Mision.Capa.SUPERFICIE or not g.activo():
			continue
		var d: float = g.global_position.distance_to(global_position)
		if d < dist:
			dist = d
			mejor = g
	if mejor == null:
		return "Tiene que acercarse a un soldado (a menos de %.1f m) para ofrecerle agua." % ALCANCE_AGUA
	if mejor.oficial:
		return "Al oficial no lo engaña un cántaro de agua."
	if not mejor.distraer(self):
		return "Ese soldado no está para charlas."
	cancelar_accion()
	enfriamiento["agua"] = 30.0
	accion = "agua"
	progreso = 0.0
	mirar_hacia(mejor.global_position - global_position, 1.0, 100.0)
	juego.sonido.voz("n_agua", "benito", global_position + Vector3(0, 1.6, 0))
	juego.sonido.efecto("agua", global_position + Vector3(0, 1.0, 0), -2.0)
	return ""


# ------------------------------------------------------------------ la pulpera
## El soldado que tiene a mano para lo suyo: de a pie, solo, sin sospechas.
func _parroquiano(alcance: float, estados: Array, comunes := false) -> Guardia:
	var mejor: Guardia = null
	for g: Guardia in juego.guardias:
		if g.capa_guardia != Mision.Capa.SUPERFICIE or not g.activo() or not g.estado in estados:
			continue
		if comunes and (g.oficial or g.a_caballo()):
			continue
		var d := g.global_position.distance_to(global_position)
		if d < alcance:
			alcance = d
			mejor = g
	return mejor


## Llama a un soldado con la mano: si nada lo alarma, deja lo que hace y la sigue hasta donde vaya.
func llamar() -> String:
	if not puede("llamar"):
		return "Que no se note: esperá un poco antes de llamar a otro (%d s)." % ceili(enfriamiento["llamar"])
	if not juego.disfrazado_para_soldados(self):
		return "Solo caminando tranquila, en la calle o en su casa, Rufina pasa por vecina."
	var detras := invitado()
	if detras:
		detras.dejar_de_seguir()
		return ""
	var libres := [Guardia.Estado.RUTINA, Guardia.Estado.VOLVER, Guardia.Estado.INVESTIGAR]
	var g := _parroquiano(ALCANCE_LLAMAR, libres, true)
	if g == null:
		g = _parroquiano(ALCANCE_LLAMAR, libres)
	if g == null:
		return "No hay ningún soldado a menos de %d metros." % int(ALCANCE_LLAMAR)
	if g.oficial:
		return "El oficial está de servicio: ese no la sigue. Pero se le puede escuchar lo que dice (H)."
	if g.a_caballo():
		return "El dragón no se va a bajar del caballo."
	if not g.seguir_a(self):
		return "Ese soldado no está para convites."
	cancelar_accion()
	enfriamiento["llamar"] = 12.0
	accion = "llamar"
	mirar_hacia(g.global_position - global_position, 1.0, 100.0)
	juego.sonido.voz("r_llamar_%d" % randi_range(1, 2), id, global_position + Vector3(0, 1.6, 0))
	juego.stats.llamados += 1
	return ""


## El que la viene siguiendo, si hay.
func invitado() -> Guardia:
	for g: Guardia in juego.guardias:
		if g.estado == Guardia.Estado.SIGUE and g.anfitriona == self:
			return g
	return null


## Le sirve caña con adormidera a quien la sigue o está distraído: se la toma y a los segundos se duerme.
func servir() -> String:
	if tragos <= 0:
		return "El porrón está vacío. Se llena de nuevo en la pulpería."
	if not juego.disfrazado_para_soldados(self):
		return "Así no le va a aceptar nada: tiene que estar tranquila, como una vecina."
	var g := _parroquiano(ALCANCE_SERVIR, [Guardia.Estado.SIGUE, Guardia.Estado.DISTRAIDO])
	if g == null:
		if _parroquiano(ALCANCE_SERVIR, [Guardia.Estado.RUTINA]):
			return "De servicio no toma. Llamalo primero (F) y que la siga a un lugar donde no lo vean."
		return "Tiene que tener al soldado al lado."
	if not g.tomar_cana(self):
		return "Ese ya tiene su vaso."
	cancelar_accion()
	tragos -= 1
	accion = "servir"
	mirar_hacia(g.global_position - global_position, 1.0, 100.0)
	juego.sonido.voz("r_cana_%d" % randi_range(1, 2), id, global_position + Vector3(0, 1.6, 0))
	juego.sonido.efecto("agua", global_position + Vector3(0, 1.0, 0), -2.0)
	juego.hud.refrescar_habilidades(self)
	return ""


## Se queda cerca, haciéndose la distraída: del soldado saca su ronda; del oficial, todas.
func escuchar() -> String:
	if not juego.disfrazado_para_soldados(self):
		return "Delante de quien desconfía, nadie habla: tiene que estar tranquila, como una vecina."
	var g := _parroquiano(ALCANCE_ESCUCHAR, [Guardia.Estado.RUTINA, Guardia.Estado.VOLVER, Guardia.Estado.DISTRAIDO, Guardia.Estado.SIGUE])
	if g == null:
		return "Tiene que acercarse más a un soldado (a menos de %.1f m)." % ALCANCE_ESCUCHAR
	if g.escuchado or juego.orden_leida:
		return "De ese ya sabe todo lo que hay que saber."
	cancelar_accion()
	accion = "escuchar"
	objetivo = g
	return ""


func _procesar_escuchar(delta: float) -> void:
	animar("Idle_Talking_Loop" if progreso > 0.4 else "Idle_Loop")
	if objetivo == null or not objetivo.activo() or objetivo.estado in [Guardia.Estado.ALARMA, Guardia.Estado.BUSCAR] \
			or objetivo.global_position.distance_to(global_position) > ALCANCE_ESCUCHAR + 1.6:
		juego.hud.aviso("Se le fue antes de terminar de oír. Hay que tenerlo cerca %d segundos." % int(TIEMPO_ESCUCHAR), 3.0)
		cancelar_accion()
		return
	mirar_hacia(objetivo.global_position - global_position, delta, 3.0)
	progreso += delta
	if progreso >= TIEMPO_ESCUCHAR:
		var g := objetivo
		cancelar_accion()
		g.escuchado = true
		juego.stats.escuchados += 1
		juego.sonido.voz("r_escucha", id, global_position + Vector3(0, 1.6, 0))
		if g.oficial:
			juego.leer_orden("El oficial repasó la guardia delante de Rufina: horarios y recorridos. Ahora ves todas las rondas.")
		else:
			juego.hud.aviso("Rufina ya sabe la ronda de ese soldado: queda dibujada en el piso y en el plano.", 4.5)


## En la pulpería el porrón se llena solo.
func _reponer() -> void:
	if perfil == "pulpera" and tragos < TRAGOS and accion.is_empty() and juego.guion.en_casa(self):
		tragos = TRAGOS
		juego.sonido.efecto("agua", global_position + Vector3(0, 1.0, 0), -4.0)
		juego.hud.aviso("Rufina llenó el porrón en el mostrador.", 2.5)
		juego.hud.refrescar_habilidades(juego.seleccionado)


func tirar_piedra(destino: Vector3) -> String:
	if not puede("piedra"):
		return "Todavía no encontró otra piedra."
	var d := Vector2(destino.x - global_position.x, destino.z - global_position.z).length()
	if d > ALCANCE_PIEDRA:
		return "Muy lejos: la piedra llega hasta %d metros." % int(ALCANCE_PIEDRA)
	cancelar_accion()
	enfriamiento["piedra"] = 5.0
	mirar_hacia(destino - global_position, 1.0, 100.0)
	_arrojar(juego.lanzar_piedra.bind(global_position + Vector3(0, 1.4, 0), destino))
	return ""


# ------------------------------------------------------------------ al acecho
## Se queda quieto en la sombra, junto a una puerta o adentro de un barril: al primer soldado
## que pase a mano le da el palazo sin que haya que ordenárselo.
func acechar() -> String:
	if perfil != "pocero":
		return "Al acecho se pone Bautista."
	if accion == "acechar":
		cancelar_accion()
		return ""
	if cargando:
		return "Con un cuerpo a cuestas no puede. Soltalo (V)."
	if capa() == Mision.Capa.SUBSUELO:
		return "En el sótano no pasa ningún soldado."
	cancelar_accion()
	if not escondido():
		agachado = true
		tendido = false
	corriendo = false
	accion = "acechar"
	juego.efectos.anillo(global_position, ALCANCE_ACECHO, Color(1.0, 0.62, 0.3))
	return ""


func _procesar_acechar() -> void:
	if not escondido():
		animar("Crouch_Idle_Loop")
	var presa := _presa()
	if presa == null:
		return
	if escondido():
		salir_del_escondite()
	agachado = false
	corriendo = true
	objetivo = presa
	_que_hara = "golpe"
	_desde_acecho = true
	_t_repath = 0.0
	accion = "acercarse"


## El soldado más cercano a mano, sin pared de por medio y que no lo tenga ya visto.
func _presa() -> Guardia:
	var mejor: Guardia = null
	var dist := ALCANCE_ACECHO
	var yo := Vector2(global_position.x, global_position.z)
	for g: Guardia in juego.guardias:
		if not g.activo() or g.estado == Guardia.Estado.ALARMA or absf(g.global_position.y - global_position.y) > 1.0:
			continue
		var p := Vector2(g.global_position.x, g.global_position.z)
		var d := yo.distance_to(p)
		if d < dist and Geometria.visible(juego.mision, Mision.Capa.SUPERFICIE, yo, p, false):
			dist = d
			mejor = g
	return mejor


# ------------------------------------------------------------------ el carro
## Benito va hasta su carro y agarra las varas; si ya lo lleva, lo apoya donde está.
func ordenar_carro() -> String:
	if perfil != "aguatero":
		return "Del carro tira Benito."
	if carro:
		return soltar_carro()
	if capa() != Mision.Capa.SUPERFICIE:
		return "El carro está en la calle."
	var c: Carro = juego.carro_cerca(global_position)
	if c == null:
		return "El carro está lejos: acercá a Benito."
	if c.pasajero() == self:
		salir_del_escondite()
	return _ir_a_cosa(c, c.celda, "carro")


func soltar_carro() -> String:
	if carro == null:
		return ""
	if not carro.apoyar():
		return "Ahí no se puede dejar el carro."
	if juego.mision.cuartel.has_point(carro.celda) and juego.nav.camino(perfil, celda(), juego.salida_del_cuartel()).is_empty():
		carro.tomar(self)
		return "Acá el carro te tapa la salida: dejalo donde haya más lugar."
	if carro.polvora and juego.mision.en_cuadra(carro.celda) and not juego.carga_lista:
		juego.plantar_carga(carro.position, "carro")
	carro = null
	detener()
	juego.hud.refrescar_habilidades(self)
	return ""


## Bautista esconde el barril en el carro: por la puerta entra solo.
func ordenar_cargar_carro(c: Carro) -> String:
	if perfil != "pocero":
		return "De la pólvora se ocupa Bautista."
	if cargando:
		return "Primero tiene que soltar el cuerpo (V)."
	if c.pasajero() != null:
		return "El carro va ocupado: que salga primero quien está adentro."
	return _ir_a_cosa(c, c.celda, "polvora_carro")


func _procesar_cargar_carro(delta: float) -> void:
	animar("PickUp_Table", 0.9)
	if progreso == 0.0:
		juego.sonido.efecto("polvora", global_position, -3.0, 0.0)
	progreso += delta
	if progreso >= TIEMPO_CARGAR_CARRO:
		var c := cosa as Carro
		cancelar_accion()
		c.cargar_polvora()
		juego.hud.aviso("La pólvora va tapada en el carro. Ahora Benito: que lo tome (N), entre por el portón y lo suelte en la cuadra.", 6.0)


# ------------------------------------------------------------------ pólvora y cañón de la calle
func ordenar_mecha(p: Polvora) -> String:
	if perfil != "pocero":
		return "De la pólvora se ocupa Bautista."
	if p == null:
		if juego.mision.objetivo.is_empty():
			return "No hay ningún cañón cargado ni barriles de pólvora cerca."
		return "La pólvora va en el sótano, justo debajo de la cuadra. En la calle, solo si hay barriles del regimiento cerca."
	if cargando:
		return "Primero tiene que soltar el cuerpo (V)."
	return _ir_a_cosa(p, p.celda, "mecha")


var _en_la_culata := false


func ordenar_canon(c: Canon, blanco: Vector3) -> String:
	if perfil != "pocero":
		return "El cañón lo maneja Bautista."
	if c == null or c.gastado:
		return "No hay ningún cañón cargado cerca."
	if c.espera > 0.0:
		return "El cañón se está cargando (%d s)." % ceili(c.espera)
	if cargando:
		return "Primero tiene que soltar el cuerpo (V)."
	var d := Vector2(blanco.x - c.position.x, blanco.z - c.position.z).length()
	if d < 4.0:
		return "Demasiado cerca del cañón."
	if d > Canon.ALCANCE:
		return "La bala llega hasta %d metros." % int(Canon.ALCANCE)
	_en_la_culata = false
	var e := _ir_a_cosa(c, c.celda, "canon")
	_blanco = blanco
	return e


## Camina hasta quedar al lado de algo de la calle y ahí empieza `que`.
func _ir_a_cosa(que_cosa: Node3D, donde: Vector2i, que: String, parados: Array = []) -> String:
	cancelar_accion()
	if escondido():
		salir_del_escondite()
	var c := celda()
	if not parados.is_empty():
		var va: Variant = _mejor_parado(c, parados)
		if va == null:
			return "%s no puede llegar hasta ahí." % nombre
		if va != c:
			ir_por(juego.nav.camino(perfil, c, va))
	elif maxi(absi(c.x - donde.x), absi(c.y - donde.y)) > 1:
		var junto: Variant = juego.celda_junto_a(donde, c)
		var puntos: PackedVector3Array = juego.nav.camino(perfil, c, junto) if junto != null else PackedVector3Array()
		if puntos.is_empty():
			return "%s no puede llegar hasta ahí." % nombre
		ir_por(puntos)
	cosa = que_cosa
	_que_hara = que
	accion = "ir_cosa"
	return ""


## El primer lugar libre al que llega: donde ya hay otro trabajando no se amontona.
func _mejor_parado(desde: Vector3i, parados: Array) -> Variant:
	for vuelta in 2:
		var mejor: Variant = null
		var largo := INF
		for p: Vector3i in parados:
			if vuelta == 0 and juego.comandos.any(func(o): return o != self and (o.celda() == p or (not o.camino_actual.is_empty() and Mision.mundo_a_celda(o.camino_actual[-1]) == p))):
				continue
			if p == desde:
				return p
			var puntos: PackedVector3Array = juego.nav.camino(perfil, desde, p)
			var l := 0.0
			for i in range(1, puntos.size()):
				l += puntos[i].distance_to(puntos[i - 1])
			if not puntos.is_empty() and l < largo:
				largo = l
				mejor = p
		if mejor != null:
			return mejor
	return null


## Algo propio de la misión: {nodo, celda, texto, anim, dura, puede: Callable -> String, hacer: Callable}.
func ordenar_usar(u: Dictionary) -> String:
	var e: String = u.puede.call(self)
	if not e.is_empty():
		return e
	if cargando:
		return "Primero tiene que soltar el cuerpo (V)."
	e = _ir_a_cosa(u.nodo, u.celda, "usar", u.get("parados", []))
	if e.is_empty():
		_uso = u
	return e


func _procesar_usar(delta: float) -> void:
	agachado = false
	animar(_uso.anim)
	progreso += delta
	if _uso.has("avanza"):             # un trabajo que queda por la mitad y se retoma, solo o de a dos
		mirar_hacia((_uso.nodo as Node3D).global_position - global_position, delta)
	if (_uso.avanza as Callable).call(self, delta) if _uso.has("avanza") else progreso >= _uso.dura:
		var u := _uso
		accion = ""
		_uso = {}
		cosa = null
		u.hacer.call(self)


# ------------------------------------------------------------------ el bote
func _ir_en_bote(destino: Vector3i, correr: bool) -> bool:
	accion = ""
	if destino.z == Mision.Capa.SUPERFICIE and (juego.mision.es_agua(destino.x, destino.y) or not juego.nav.transitable_para(perfil, destino)):
		bote.desembarcan.clear()
		return bote.ir(destino, correr)
	# a tierra: el bote arrima en el lugar más cómodo y desde ahí sigue a pie
	var orilla: Variant = bote.orilla_para(destino, perfil)
	if orilla == null:
		return false
	var cerca: Variant = bote.tierra(perfil)
	if cerca != null and Vector2(cerca.x - destino.x, cerca.y - destino.y).length() < Vector2(orilla.x - destino.x, orilla.y - destino.y).length() + 2.5:
		return saltar_a_tierra(destino, correr).is_empty()
	if not bote.ir(orilla, correr):
		return false
	bote.desembarcan[self] = [destino, correr]
	return true


func ordenar_embarcar(b: Bote) -> String:
	if bote == b:
		return ""
	if b == null:
		return "No hay ningún bote cerca."
	if cargando:
		return "Con un cuerpo a cuestas no se sube al bote. Soltalo (V)."
	if capa() != Mision.Capa.SUPERFICIE:
		return "El bote está en el río."
	var donde: Variant = b.tierra(perfil)
	if donde == null:
		return "El bote está lejos de la orilla: que lo arrimen."
	cancelar_accion()
	if escondido():
		salir_del_escondite()
	if celda() != donde and global_position.distance_to(b.cerca_del_casco(global_position)) > 1.6:
		var puntos: PackedVector3Array = juego.nav.camino(perfil, celda(), donde)
		if puntos.is_empty():
			return "%s no puede llegar hasta el bote." % nombre
		ir_por(puntos)
	cosa = b
	_que_hara = "embarcar"
	accion = "ir_cosa"
	return ""


## Baja a la arena de un salto y sigue hasta `destino` (o se queda ahí si es null).
func saltar_a_tierra(destino: Variant, correr: bool) -> String:
	if bote == null:
		return ""
	var c: Variant = bote.tierra(perfil)
	if c == null:
		return "La orilla queda lejos para saltar: hay que arrimar el bote."
	var b := bote
	var desde := global_position
	b.bajar(self)
	agachado = false
	detener()
	accion = ""
	_salto = {"desde": desde, "medio": b.cerca_del_casco(juego.lugar_en(c)), "fin": juego.lugar_en(c), "sube": false, "bote": b, "destino": destino, "correr": correr, "t": 0.0}
	return ""


func _saltar_al_bote(b: Bote) -> void:
	accion = ""
	tendido = false                 # si venía agachado, sube agachado
	_ver_aro(false)
	_salto = {"desde": global_position, "medio": Vector3.ZERO, "fin": Vector3.ZERO, "sube": true, "bote": b, "destino": null, "correr": false, "t": 0.0}


## El salto y los dos pasos por adentro del bote hasta la bancada (o al revés).
func _saltar(delta: float) -> void:
	var s := _salto
	var b: Bote = s.bote
	s.t += delta
	if s.sube:
		s.medio = b.cerca_del_casco(s.desde)
		s.fin = b.asiento(self)
	const SALTA := 0.55
	var adentro: float = maxf(0.25, Vector2(s.fin.x - s.medio.x, s.fin.z - s.medio.z).length() / 1.9) if s.sube else maxf(0.2, Vector2(s.desde.x - s.medio.x, s.desde.z - s.medio.z).length() / 1.9)
	var antes: float = 0.0 if s.sube else adentro
	var pos: Vector3
	var hacia: Vector3
	if s.t < antes:                                   # camina por el bote
		pos = (s.desde as Vector3).lerp(s.medio, s.t / antes)
		hacia = s.medio - s.desde
		animar("Crouch_Fwd_Loop", 1.6)
	elif s.t < antes + SALTA:
		var k: float = (s.t - antes) / SALTA
		var a: Vector3 = s.desde if s.sube else s.medio
		var z: Vector3 = s.medio if s.sube else s.fin
		pos = a.lerp(z, k) + Vector3(0, sin(k * PI) * 0.42, 0)
		hacia = z - a
		animar("Jog_Fwd_Loop", 0.9)
	else:
		if s.sube and not s.has("toco"):
			s["toco"] = true
			juego.sonido.efecto("trampilla", global_position, -9.0, 0.2)
			b.casco.gira += 0.10
		var k: float = (s.t - antes - SALTA) / (adentro if s.sube else 0.01)
		if k >= 1.0:
			_salto = {}
			_anim_actual = ""
			if s.sube:
				b.subir(self)
				sentar(delta)
			else:
				global_position = Vector3(s.fin.x, 0, s.fin.z)
				_ver_aro(true)
				if Vector2(s.fin.x - s.medio.x, s.fin.z - s.medio.z).length() > 0.9:
					juego.efectos.salpicar(global_position, 1.4)
				juego.sonido.efecto("paso_barro", global_position, -6.0, 0.1)
				if s.destino != null:
					ordenar_ir(s.destino, s.correr)
			return
		pos = (s.medio as Vector3).lerp(s.fin, k)
		hacia = s.fin - s.medio
		animar("Crouch_Fwd_Loop", 1.6)
	global_position = pos
	mirar_hacia(Vector3(hacia.x, 0, hacia.z), delta, 12.0)


## Lo llama el bote cada cuadro, ya movido: así no se despega de la bancada.
func sentar(delta: float) -> void:
	global_position = bote.asiento(self)
	_ver_aro(false)
	if heridas <= 0:
		animar("Death01")
		return
	if accion == "tirar":
		_procesar_tirar(delta)
		return
	var rumbo := bote.casco.rumbo
	if bote.echados:
		modelo.rotation = Vector3(0, rumbo + PI * (0.5 if perfil == "pocero" else -0.5), 0)
		animar("Arrastrar_Quieto_Loop")
		return
	# Bautista rema de espaldas a la proa; Benito, a popa, mira para adelante
	modelo.rotation = Vector3(bote.casco.rotation.x, rumbo + PI * (-0.5 if perfil == "pocero" else 0.5), 0)
	if perfil == "pocero":
		if bote.moviendose() or absf(bote.casco.gira) > 0.15:
			animar("Remar", 1.45 if bote.corriendo else 0.85)
		else:
			animar("Remar_Quieto")
	else:
		animar("Popa")


func _procesar_ir_cosa(delta: float) -> bool:
	if moviendose():
		var movio := mover(delta)
		animacion_de_movimiento(movio)
		return movio
	if not is_instance_valid(cosa) or cosa.is_queued_for_deletion():
		cancelar_accion()
		juego.hud.aviso("Un soldado se lo llevó antes.", 2.5)
		return false
	mirar_hacia(cosa.global_position - global_position, 1.0, 100.0)
	progreso = 0.0
	match _que_hara:
		"embarcar":
			var b := cosa as Bote
			cancelar_accion()
			if global_position.distance_to(b.cerca_del_casco(global_position)) > Bote.SALTO:
				juego.hud.aviso("El bote ya se alejó de la orilla.", 2.5)
			else:
				_saltar_al_bote(b)
		"carro":
			var c := cosa as Carro
			cancelar_accion()
			if c.lleva == null:
				agachado = false
				corriendo = false
				carro = c
				c.tomar(self)
				juego.hud.refrescar_habilidades(self)
				juego.tomo_el_carro(c)
		_:
			accion = _que_hara
	return false


func _procesar_mecha(delta: float) -> void:
	animar("Fixing_Kneeling", 1.6)
	progreso += delta
	if progreso >= TIEMPO_MECHA:
		var p := cosa as Polvora
		cancelar_accion()
		p.encender()
		juego.hud.aviso("¡La mecha arde! %d segundos: aléjense." % int(Polvora.MECHA), 3.5)


func _procesar_canon(delta: float) -> void:
	var c := cosa as Canon
	if progreso == 0.0:
		# primero rodea la cureña hasta quedar atrás de la culata
		if moviendose():
			animacion_de_movimiento(mover(delta))
			return
		var culata: Vector3 = juego.nav.acomodar(perfil, c.puesto_artillero())
		if not _en_la_culata and global_position.distance_to(culata) > 0.3:
			_en_la_culata = true
			ir_por(juego.nav.rodear(perfil, global_position, culata))
			return
	animar("Fixing_Kneeling", 1.4)
	if progreso == 0.0:
		juego.sonido.efecto("polvora", global_position, -2.0, 0.0)
	progreso += delta
	var listo := c.apuntar(_blanco, delta)
	# acompaña la culata mientras el cañón gira
	var sitio := c.puesto_artillero()
	global_position = global_position.move_toward(Vector3(sitio.x, global_position.y, sitio.z), delta * 2.4)
	mirar_hacia(c.position - global_position, delta, 9.0)
	if progreso >= TIEMPO_CANON and listo:
		var b := _blanco
		cancelar_accion()
		c.disparar(b)


## De reojo, siempre al soldado más cercano.
func que_mira() -> Variant:
	if not accion.is_empty() or tendido or escondido() or capa() == Mision.Capa.SUBSUELO:
		return null
	var mejor: Variant = null
	var cerca := 7.5
	for g: Guardia in juego.guardias:
		if not g.activo() or absf(g.global_position.y - global_position.y) > 5.0:
			continue
		var d := g.global_position.distance_to(global_position)
		if d < cerca:
			cerca = d
			mejor = g.global_position + Vector3(0, 1.6, 0)
	return mejor


# ------------------------------------------------------------------ neutralizar
## Va hasta el soldado y le da un palazo (solo si no está con la alarma encima).
func ordenar_golpear(g: Guardia) -> String:
	if perfil != "pocero":
		return "Benito es chico para pelear: que lo haga Bautista." if perfil == "aguatero" else "Rufina no pega: lo llama (F) y le sirve caña (G)."
	if g == null or not g.activo():
		return "Ese ya no molesta."
	if g.en_el_agua():
		return "A la lancha no se llega a los golpes: con una piedra en el agua (Benito, G) se la lleva para otro lado, y el cañón de la playa la hunde."
	if g.a_caballo():
		return "Montado no lo alcanza. Que Benito le tire una piedra al caballo (G): se espanta y lo tira."
	if cargando:
		return "Con un cuerpo a cuestas no puede pelear. Soltalo (V)."
	if g.capa_guardia != capa() and not (escondido() and g.capa_guardia == Mision.Capa.SUPERFICIE):
		return "No llega: está en otra altura."
	return _acercarse(g, "golpe")


func ordenar_atar(g: Guardia) -> String:
	if perfil == "pocero":
		return "La soga la llevan Benito y Rufina." if juego.comandos.size() > 2 else "La soga la lleva Benito."
	if g == null or g.activo():
		return "Primero hay que dejarlo fuera de combate (Bautista: Golpear)."
	if g.estado == Guardia.Estado.ATADO:
		return "Ya está atado."
	if g.cargado_por:
		return "Que Bautista lo suelte primero."
	return _acercarse(g, "atar")


func ordenar_cargar(g: Guardia) -> String:
	if perfil != "pocero":
		return "%s no puede con un soldado: lo carga Bautista." % nombre
	if cargando:
		soltar()
		return ""
	if g == null or g.activo():
		return "Solo puede cargar a un soldado desmayado o atado."
	if g.cargado_por:
		return ""
	return _acercarse(g, "alzar")


func _acercarse(g: Guardia, que: String) -> String:
	var en_escondite := escondido()
	cancelar_accion()
	if en_escondite:
		salir_del_escondite()
	objetivo = g
	_que_hara = que
	accion = "acercarse"
	_t_repath = 0.0
	return ""


func _procesar_acercarse(delta: float) -> bool:
	if objetivo == null or not is_instance_valid(objetivo):
		cancelar_accion()
		return false
	if _que_hara == "golpe" and not objetivo.activo():
		cancelar_accion()
		return false
	var d := Vector2(objetivo.global_position.x - global_position.x, objetivo.global_position.z - global_position.z).length()
	if _desde_acecho and d > ALCANCE_ACECHO + 1.6:
		acechar()              # se le escapó: vuelve a esperar
		return false
	var misma_capa := absf(objetivo.global_position.y - global_position.y) < 1.0
	if d <= ALCANCE_MANO and misma_capa:
		detener()
		mirar_hacia(objetivo.global_position - global_position, 1.0, 100.0)
		_empezar(_que_hara)
		return false
	_t_repath -= delta
	if _t_repath <= 0.0 or not moviendose():
		_t_repath = 0.35
		var destino := objetivo.celda()
		if objetivo.escondido_en.x >= 0:
			var junto: Variant = juego.celda_junto_a(objetivo.escondido_en, celda())
			if junto == null:
				cancelar_accion()
				return false
			destino = junto
		var puntos: PackedVector3Array = juego.nav.camino(perfil, celda(), destino)
		if puntos.is_empty() and celda() != destino:
			juego.hud.aviso("%s no puede llegar hasta ahí." % nombre, 2.0)
			cancelar_accion()
			return false
		if not puntos.is_empty():
			# el último tramo: no pisarle la celda, frenar al lado
			ir_por(puntos)
	var movio := mover(delta)
	animacion_de_movimiento(movio)
	return movio


func _empezar(que: String) -> void:
	accion = que
	progreso = 0.0
	match que:
		"golpe":
			if objetivo.estado == Guardia.Estado.ALARMA:
				juego.hud.aviso("Te vio venir: con la alarma encima no se deja.", 2.5)
				cancelar_accion()
				return
			reproducir("Palazo", 0.08)
		"atar":
			juego.sonido.efecto("soga", global_position, -2.0, 0.05)
		"alzar":
			reproducir("Alzar", 0.15)


func _procesar_golpe(delta: float) -> void:
	progreso += delta
	if progreso >= GOLPE_TOCA and objetivo and objetivo.activo():
		juego.sonido.efecto("golpe", objetivo.global_position + Vector3(0, 1.5, 0), 0.0, 0.08)
		juego.emitir_ruido(global_position, RUIDO_GOLPE, "golpe", false)
		objetivo.noquear()
		juego.stats.noqueados += 1
		juego.efectos.polvo(objetivo.global_position + Vector3(0, 0.2, 0), false)
		juego.sonido.voz("b_golpe_%d" % randi_range(1, 2), id, global_position + Vector3(0, 1.6, 0))
		if not _dijo.has("consejo_atar"):
			_dijo["consejo_atar"] = true
			juego.hud.aviso("Está desmayado, pero se va a despertar. Que Benito lo ate (X) y escondelo (Bautista: Cargar, V).", 6.0)
	if progreso >= 0.95:
		accion = ""
		objetivo = null
		if _desde_acecho:
			acechar()


func _procesar_atar(delta: float) -> void:
	animar("Atar_Loop")
	progreso += delta
	if objetivo == null or objetivo.activo() or objetivo.cargado_por:
		cancelar_accion()
		return
	if progreso >= TIEMPO_ATAR:
		objetivo.atar()
		juego.stats.atados += 1
		juego.sonido.voz("r_atar_1" if perfil == "pulpera" else "n_atar_%d" % randi_range(1, 2), id, global_position + Vector3(0, 1.6, 0))
		accion = ""
		objetivo = null


func _procesar_alzar(delta: float) -> void:
	progreso += delta
	if cargando:
		if progreso >= TIEMPO_ALZAR:
			accion = ""
			objetivo = null
		return
	if objetivo == null or objetivo.activo():
		cancelar_accion()
		return
	if progreso >= ALZAR_TOMA:
		cargando = objetivo
		_alza_desde = cargando.global_position
		_alza_giro = cargando.modelo.rotation.y
		if cargando.escondido_en.x >= 0:
			juego.liberar_escondite(cargando.escondido_en)
			cargando.escondido_en = Vector2i(-1, -1)
		cargando.cargado_por = self
		cargando.visible = true
		cargando.descubierto = false
		agachado = false
		corriendo = false
		_decir_una_vez("cargar", "b_cargar")
		juego.hud.refrescar_habilidades(self)
		if not _dijo.has("consejo_soltar"):
			_dijo["consejo_soltar"] = true
			juego.hud.aviso("Llevalo junto a un barril o una carreta y soltalo (V): queda escondido.", 5.0)


## Suelta el cuerpo: si hay un escondite libre al lado, lo mete ahí.
func soltar() -> void:
	if cargando == null:
		return
	var g := cargando
	cargando = null
	if accion == "alzar":            # lo soltó a medio levantar
		accion = ""
		objetivo = null
	g.cargado_por = null
	g.modelo.rotation = Vector3(0, g.modelo.rotation.y, 0)
	g.modelo.position = Vector3.ZERO
	var e: Variant = juego.escondite_libre_junto_a(celda())
	if e != null:
		var esc: Vector2i = e
		g.escondido_en = esc
		g.global_position = Mision.celda_a_mundo(Vector3i(esc.x, esc.y, Mision.Capa.SUPERFICIE))
		g.visible = false
		juego.ocupar_escondite(esc, g)
		juego.stats.cuerpos_escondidos += 1
		juego.sonido.efecto("trampilla", g.global_position, -8.0, 0.1)
		juego.hud.aviso("Cuerpo escondido. Nadie lo va a encontrar ahí.", 2.5)
	else:
		g.global_position = juego.nav.acomodar(perfil, global_position + _frente() * 0.55)
		juego.sonido.efecto("cuerpo", g.global_position, -4.0, 0.08)
	if g.anim:
		g.reproducir("Caida", 0.0)
		g.anim.seek(g.anim.current_animation_length, true)
	juego.hud.refrescar_habilidades(self)


func _frente() -> Vector3:
	var a := modelo.rotation.y
	return Vector3(sin(a), 0, cos(a))


func _llevar_cuerpo() -> void:
	if cargando == null:
		return
	# el soldado, doblado sobre el hombro de Bautista: la pose ya viene en el espacio de quien lo lleva
	var y := modelo.rotation.y
	cargando.animar("Colgado_Loop")
	cargando.modelo.position = Vector3.ZERO
	cargando.mirada = -y
	if accion == "alzar":
		var k := clampf((progreso - ALZAR_TOMA) / (TIEMPO_ALZAR - ALZAR_TOMA), 0.0, 1.0)
		var va := smoothstep(0.0, 0.55, k)
		var alto := Vector3(0, lerpf(-0.95, 0.0, smoothstep(0.1, 1.0, k)), 0)
		cargando.global_position = _alza_desde.lerp(global_position + alto, va)
		cargando.modelo.rotation = Vector3(0, lerp_angle(_alza_giro, y, va), 0)
	else:
		cargando.global_position = global_position
		cargando.modelo.rotation = Vector3(0, y, 0)


# ------------------------------------------------------------------ esconderse
## Se mete en el barril o la carreta libre más cercana (si ya está escondido, sale).
func alternar_escondite() -> String:
	if escondido():
		salir_del_escondite()
		return ""
	if cargando:
		return "Con un cuerpo a cuestas no entra. Soltalo junto al escondite (V)."
	if capa() != Mision.Capa.SUPERFICIE:
		return "Los escondites están en la calle y en los patios."
	var e: Variant = juego.escondite_libre_cerca(celda(), 7)
	if e == null:
		return "No hay barriles ni carretas libres cerca."
	cancelar_accion()
	objetivo_escondite = e
	accion = "esconderse"
	return ""


func ordenar_esconderse_en(e: Vector2i) -> String:
	if cargando:
		return "Con un cuerpo a cuestas no entra. Soltalo junto al escondite (V)."
	if escondido():
		salir_del_escondite()
	cancelar_accion()
	objetivo_escondite = e
	accion = "esconderse"
	return ""


func _procesar_esconderse(delta: float) -> bool:
	var junto: Variant = juego.celda_junto_a(objetivo_escondite, celda())
	if junto == null:
		cancelar_accion()
		return false
	var c := celda()
	if Vector2i(c.x, c.y) == Vector2i(junto.x, junto.y):
		_entrar(objetivo_escondite)
		return false
	if not moviendose():
		var puntos: PackedVector3Array = juego.nav.camino(perfil, c, junto)
		if puntos.is_empty():
			cancelar_accion()
			return false
		ir_por(puntos)
	var movio := mover(delta)
	animacion_de_movimiento(movio)
	return movio


func _entrar(e: Vector2i) -> void:
	if not juego.escondite_libre(e):
		cancelar_accion()
		juego.hud.aviso("Ese escondite ya está ocupado.", 2.0)
		return
	accion = ""
	objetivo_escondite = Vector2i(-1, -1)
	escondite = e
	agachado = true
	corriendo = false
	juego.ocupar_escondite(e, self)
	global_position = Mision.celda_a_mundo(Vector3i(e.x, e.y, Mision.Capa.SUPERFICIE))
	modelo.visible = false
	juego.sonido.efecto("trampilla", global_position, -8.0, 0.15)
	juego.sonido.voz("b_esconder" if perfil == "pocero" else "n_esconder", id, global_position + Vector3(0, 1.0, 0))
	juego.hud.refrescar_habilidades(self)


func salir_del_escondite() -> void:
	if not escondido():
		return
	var e := escondite
	var junto: Variant = juego.celda_junto_a(e, celda())
	juego.liberar_escondite(e)
	escondite = Vector2i(-1, -1)
	modelo.visible = true
	agachado = true
	if junto != null:
		global_position = juego.lugar_en(junto)
	juego.hud.refrescar_habilidades(self)


# ------------------------------------------------------------------ heridas
func recibir_herida() -> void:
	heridas -= 1
	t_gracia = GRACIA_HERIDA
	juego.stats.heridas += 1
	juego.sonido.efecto("herido", global_position + Vector3(0, 1.2, 0), 0.0, 0.05)
	if anim and anim.has_animation("Hit_Chest"):
		reproducir("Hit_Chest", 0.05)
		_anim_actual = "Hit_Chest"
	if heridas > 0:
		juego.sonido.voz("b_herido" if perfil == "pocero" else "n_herido", id, null, true)


# ------------------------------------------------------------------ ciclo
func _process(delta: float) -> void:
	t_gracia = maxf(0.0, t_gracia - delta)
	for k in enfriamiento.keys():
		enfriamiento[k] = maxf(0.0, enfriamiento[k] - delta)
	var cap := capa()
	if _vela:
		_vela.visible = cap == Mision.Capa.SUBSUELO
		_vela.light_energy = (2.2 + sin(Time.get_ticks_msec() * 0.011) * 0.15) * (1.0 if Entorno.moderno() else 0.5)
	_capa_antes = cap
	if juego.mision.cuartel.has_point(Vector2i(floori(global_position.x), floori(global_position.z))) and cap == Mision.Capa.SUPERFICIE:
		trae_agua = trae_agua or carro != null
	else:
		trae_agua = false
	if heridas <= 0:
		if not _trepa.is_empty():
			global_position = _trepa.pie       # se suelta y cae al pie de la escalera
			_ver_aro(true)
			_trepa = {}
		animar("Death01")
		return
	if accion != "" or not _trepa.is_empty():
		_dejar_la_pared()
	if not _salto.is_empty():
		_saltar(delta)
		_pos_antes = global_position
		return
	if bote:
		_pos_antes = global_position
		return
	if not _trepa.is_empty():
		_trepar(delta)
		_llevar_cuerpo()
		_pos_antes = global_position
		return
	var se_movio := false
	var ocupado_anim := _anim_actual == "Hit_Chest" and anim.is_playing()
	match accion:
		"cavar":
			se_movio = _procesar_cavar(delta)
		"plantar":
			_procesar_plantar(delta)
		"silbar":
			progreso += delta
			animar("Silbar")
			if progreso > 1.0:
				accion = ""
		"agua":
			progreso += delta
			animar("Ofrecer")
			if progreso > 2.5:
				accion = ""
		"llamar":
			progreso += delta
			animar("Llamar")
			if progreso > 1.8:
				accion = ""
		"servir":
			progreso += delta
			animar("Ofrecer")
			if progreso > 2.5:
				accion = ""
		"escuchar":
			_procesar_escuchar(delta)
		"acercarse":
			se_movio = _procesar_acercarse(delta)
		"golpe":
			_procesar_golpe(delta)
		"atar":
			_procesar_atar(delta)
		"alzar":
			_procesar_alzar(delta)
		"revisar":
			_procesar_revisar(delta)
		"ir_farol":
			se_movio = _procesar_ir_farol(delta)
		"apagar":
			_procesar_apagar(delta)
		"esconderse":
			se_movio = _procesar_esconderse(delta)
		"acechar":
			_procesar_acechar()
		"ir_cosa":
			se_movio = _procesar_ir_cosa(delta)
		"mecha":
			_procesar_mecha(delta)
		"polvora_carro":
			_procesar_cargar_carro(delta)
		"canon":
			_procesar_canon(delta)
		"tirar":
			_procesar_tirar(delta)
		"levantar":
			_procesar_levantar(delta)
		"usar":
			_procesar_usar(delta)
		_:
			if escondido():
				pass
			else:
				se_movio = mover(delta)
				if not ocupado_anim or se_movio:
					animacion_de_movimiento(se_movio)
	_reponer()
	_llevar_cuerpo()
	_pasos(delta, se_movio)
	_huellas(se_movio)


# ------------------------------------------------------------------ escaleras de mano
const PELDANO := 0.34                 # separación de peldaños: la misma de la animación y de las escaleras del nivel
const PIE_ESC := 0.20                 # el cuerpo sube a esta distancia del centro de la celda
const CAIDA_ESC := 0.059              # cuánto se recuesta la escalera por metro


func moviendose() -> bool:
	return not _trepa.is_empty() or super.moviendose() or (bote != null and bote.moviendose())


func trepando() -> bool:
	return not _trepa.is_empty()


## En la escalera ya cuenta como si estuviera del otro lado: las órdenes nuevas salen desde ahí.
func celda() -> Vector3i:
	return _trepa.hasta if not _trepa.is_empty() else super.celda()


func capa() -> int:
	return Mision.mundo_a_celda(global_position).z


func mover(delta: float) -> bool:
	if not _trepa.is_empty():
		return _trepar(delta)
	if not camino_actual.is_empty() and global_position.y > 1.0 and not juego.mision.sogas.is_empty():
		var otra := Mision.mundo_a_celda(camino_actual[0])
		var i: int = juego.mision.soga_entre(Mision.mundo_a_celda(global_position), otra)
		if i >= 0:
			if cargando or not juego.puede_colgarse(self, i):
				if cargando:
					juego.hud.aviso("Con un cuerpo a cuestas no se cruza la soga: soltalo (V).", 3.0)
				detener()
				return false
			camino_actual.remove_at(0)
			_empezar_a_cruzar(i, otra)
			return true
	if not camino_actual.is_empty() and absf(camino_actual[0].y - global_position.y) > 0.5:
		var hasta := Mision.mundo_a_celda(camino_actual[0])
		var s: Array = juego.mision.subida_entre(Mision.mundo_a_celda(global_position), hasta)
		if not s.is_empty():
			for otro: Comando in juego.comandos:
				if otro != self and otro.trepando() and otro._trepa.tope == Mision.celda_a_mundo(s[1]):
					animar("Cargar_Quieto_Loop" if cargando else "Idle_Loop")      # de a uno: espera que se libere la escalera
					return true
			camino_actual.remove_at(0)
			_empezar_a_trepar(s, hasta)
			return true
	return super.mover(delta)


func _empezar_a_trepar(s: Array, hasta: Vector3i) -> void:
	var base := Mision.celda_a_mundo(s[0])
	var tope := Mision.celda_a_mundo(s[1])
	var d := Vector3(tope.x - base.x, 0, tope.z - base.z).normalized()
	var trampa: Trampilla = juego.trampas.get(Vector2i(s[0].x, s[0].y)) if s[0].z == Mision.Capa.SUBSUELO else null
	var alto := tope.y - base.y
	var h1 := alto - (1.0 if trampa else 0.68)        # hasta acá por los peldaños; el resto es pasar el borde
	var sube: bool = hasta == s[1]
	tendido = false
	_trepa = {"pie": base, "tope": tope, "d": d, "sube": sube, "hasta": hasta, "h1": h1, "h": 0.0 if sube else h1, "t": 0.0,
			"fase": "llegar" if sube else ("abrir" if trampa else "pasar"), "trampa": trampa,
			"corrida": 0.0 if s[0].z == Mision.Capa.SUBSUELO else 0.5 - Mision.MEDIO_MURO, "desde": global_position, "peldano": -1}


func _en_escalera(h: float) -> Vector3:
	return _trepa.pie + _trepa.d * (CAIDA_ESC * h - PIE_ESC + _trepa.corrida) + Vector3(0, h, 0)


## La soga de techo a techo: la primera vez Bautista tira el gancho; después se cruza colgado, mano sobre mano.
func _empezar_a_cruzar(i: int, hasta: Vector3i) -> void:
	var a := Vector3(floorf(global_position.x) + 0.5, Mision.ALTURA[Mision.Capa.AZOTEA], floorf(global_position.z) + 0.5)
	var b := Mision.celda_a_mundo(hasta)
	var d := (b - a).normalized()
	tendido = false
	agachado = false
	_trepa = {"soga": i, "pie": Vector3((a.x + b.x) * 0.5, 0.0, (a.z + b.z) * 0.5), "tope": b, "d": d, "sube": true, "hasta": hasta, "a": a, "b": b,
			"largo": a.distance_to(b), "h": 0.82, "t": 0.0, "fase": "colgarse" if juego.sogas[i].tendida else "tirar", "trampa": null, "desde": global_position, "solto": false}


func colgado() -> bool:
	return not _trepa.is_empty() and _trepa.has("soga") and _trepa.fase in ["colgarse", "cruzar", "subir"]


## Los pies de quien cuelga, a `h` metros del punto de partida.
func _en_soga(h: float) -> Vector3:
	var p: Vector3 = _trepa.a + _trepa.d * h
	p.y = juego.alto_de_soga(h / _trepa.largo, true) - ALTO_SOGA * escala_cuerpo()
	return p


func escala_cuerpo() -> float:
	return modelo.scale.y if modelo else 1.0


func _cruzar(delta: float) -> bool:
	var e := _trepa
	e.t += delta
	var prisa := 1.3 if corriendo else 1.0
	mirar_hacia(e.d, delta, 14.0)
	match e.fase:
		"tirar":
			global_position = global_position.move_toward(e.a, delta * 1.5)
			if e.t < TIEMPO_SOGA - 0.95:
				animar("Fixing_Kneeling", 1.5)
			elif not e.solto:
				e.solto = true
				reproducir("Tirar", 0.15)
				_anim_actual = "Tirar"
				juego.sonido.efecto("soga", global_position, 0.0, 0.05)
			if e.t >= TIEMPO_SOGA:
				juego.tender_soga(e.soga)
				e.desde = global_position
				_fase_trepa("colgarse")
		"colgarse", "subir":
			var k := clampf(e.t / 0.85 * prisa, 0.0, 1.0)
			var baja: bool = e.fase == "colgarse"
			var borde := _en_soga(e.h)
			var firme: Vector3 = e.desde if baja else e.b
			var q := k if baja else 1.0 - k
			var p := firme.lerp(borde, smoothstep(0.0, 0.7, q))
			p.y = lerpf(firme.y, borde.y, smoothstep(0.35, 1.0, q))
			global_position = p
			animar("Crouch_Fwd_Loop" if q < 0.45 else "Soga_Loop", 0.9)
			if k >= 1.0:
				if not baja:
					_terminar_de_trepar(e.b)
					return true
				_fase_trepa("cruzar")
		"cruzar":
			var antes: float = e.h
			e.h = minf(e.h + VEL_SOGA * prisa * (0.8 if heridas == 1 and heridas_max > 1 else 1.0) * delta, e.largo - 0.82)
			global_position = _en_soga(e.h)
			if anim and anim.has_animation("Soga"):
				if _anim_actual != "Soga":
					anim.play("Soga", 0.16)
					_anim_actual = "Soga"
				anim.speed_scale = (e.h - antes) / maxf(delta, 0.0001) / AVANCE_SOGA * anim.get_animation("Soga").length
			if int(antes / 0.4) != int(e.h / 0.4):
				juego.sonido.efecto("soga", global_position + Vector3(0, 2, 0), -16.0, 0.2)
			if e.h >= e.largo - 0.83:
				_fase_trepa("subir")
	return true


func _trepar(delta: float) -> bool:
	if _trepa.has("soga"):
		_ver_aro(false)
		return _cruzar(delta)
	var e := _trepa
	_ver_aro(false)          # colgado de la escalera, el aro del piso no va
	e.t += delta
	if e.trampa:
		e.trampa.abrir()
	var prisa := 1.35 if corriendo else 1.0
	match e.fase:
		"llegar":            # del centro de la celda al pie de la escalera
			var k := clampf(e.t / 0.22 * prisa, 0.0, 1.0)
			global_position = (e.desde as Vector3).lerp(_en_escalera(0.0), k)
			mirar_hacia(e.d, delta, 18.0)
			animar("Cargar_Loop" if cargando else "Walk_Loop", 0.8)
			if k >= 1.0:
				_fase_trepa("peldanos")
		"abrir":             # se agacha y levanta la tapa
			mirar_hacia(-e.d, delta, 14.0)
			animar("Cargar_Quieto_Loop" if cargando else "Crouch_Idle_Loop")
			if e.t > 0.42 / prisa:
				_fase_trepa("pasar")
		"peldanos":
			var v := (0.85 if cargando else (1.25 if perfil == "aguatero" else 1.0)) * prisa * (0.8 if heridas == 1 and heridas_max > 1 else 1.0)
			mirar_hacia(e.d, delta, 18.0)
			e.h = clampf(e.h + v * delta * (1.0 if e.sube else -1.0), 0.0, e.h1)
			global_position = _en_escalera(e.h)
			var cual := "Trepar_Carga" if cargando else "Trepar"
			if anim and anim.has_animation(cual):
				var ciclo: float = anim.get_animation(cual).length
				if _anim_actual != cual:
					anim.play(cual, 0.16, 1.0 if e.sube else -1.0)
					anim.seek(fposmod(e.h / (PELDANO * 2.0), 1.0) * ciclo)
					_anim_actual = cual
				anim.speed_scale = v / (PELDANO * 2.0) * ciclo
			var p := int(e.h / PELDANO)
			if p != e.peldano:
				e.peldano = p
				juego.sonido.efecto("paso_%d" % randi_range(1, 4), global_position, -13.0, 0.18)
			if (e.sube and e.h >= e.h1) or (not e.sube and e.h <= 0.0):
				_fase_trepa("pasar" if e.sube else "alejarse")
		"pasar":             # el último envión sobre el borde (o el primero, de espaldas)
			var dur := (0.72 if e.sube else 0.85) / prisa
			var k := clampf(e.t / dur, 0.0, 1.0)
			var q := k if e.sube else 1.0 - k
			if not e.sube:
				q = 1.0 - clampf((k - 0.28) / 0.72, 0.0, 1.0)      # primero se da vuelta
			var a := _en_escalera(e.h1)
			var b: Vector3 = e.tope if e.sube else e.desde
			var p := a.lerp(b, smoothstep(0.22, 1.0, q))
			p.y = lerpf(a.y, e.tope.y, smoothstep(0.0, 0.62, q))
			global_position = p
			mirar_hacia(e.d, delta, 16.0)
			animar("Cargar_Loop" if cargando else "Crouch_Fwd_Loop", 1.1)
			if k >= 1.0:
				if e.sube:
					_terminar_de_trepar(e.tope)
					return true
				_fase_trepa("peldanos")
		"alejarse":
			var k := clampf(e.t / 0.2 * prisa, 0.0, 1.0)
			global_position = _en_escalera(0.0).lerp(e.pie, k)
			animar("Cargar_Loop" if cargando else "Walk_Loop", 0.8)
			if k >= 1.0:
				_terminar_de_trepar(e.pie)
	return true


func _ver_aro(si: bool) -> void:
	var aro := get_node_or_null("Seleccion") as MeshInstance3D
	if aro:
		aro.layers = 1 if si else 0


func _fase_trepa(f: String) -> void:
	_trepa.fase = f
	_trepa.t = 0.0


func _terminar_de_trepar(donde: Vector3) -> void:
	global_position = donde
	_trepa = {}
	_ver_aro(true)
	vel_real = 0.6
	if camino_actual.is_empty():
		llego.emit()


func animacion_de_movimiento(se_movio: bool) -> void:
	if cargando:
		animar("Cargar_Loop" if se_movio else "Cargar_Quieto_Loop", ritmo("Walk") if se_movio else 1.0)
		return
	if carro:
		animar("Carro_Loop" if se_movio else "Carro_Quieto_Loop", ritmo("Walk") if se_movio else 1.0)
		return
	if se_movio or accion != "" or agachado or tendido or juego.alarma_activa or capa() != Mision.Capa.SUPERFICIE:
		_t_quieto = 0.0
	else:
		_t_quieto += get_process_delta_time()
	if _t_quieto > ESPERA_APOYO and _apoyo.is_empty():
		_apoyo = _pared_cerca()
		if _apoyo.is_empty():
			_t_quieto = -20.0
	elif _t_quieto <= 0.0:
		_dejar_la_pared()
	if not _apoyo.is_empty():
		# de espaldas a la pared, un pie contra el muro y los brazos cruzados
		var k := clampf(get_process_delta_time() * 3.5, 0.0, 1.0)
		modelo.position = modelo.position.lerp(_apoyo.corre, k)
		modelo.rotation.y = lerp_angle(modelo.rotation.y, _apoyo.giro, k)
		animar("Apoyado_Loop")
		return
	super.animacion_de_movimiento(se_movio)


func _dejar_la_pared() -> void:
	if not _apoyo.is_empty():
		_apoyo = {}
		create_tween().tween_property(modelo, "position", Vector3.ZERO, 0.22)


## Un muro liso a espaldas de quien espera: {giro, corre} o vacío.
func _pared_cerca() -> Dictionary:
	var p := Vector2(global_position.x, global_position.z)
	var cc := celda()
	var mejor := {}
	var cerca := 1.05
	for d: Vector2i in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
		var m := Vector2i(cc.x, cc.y) + d
		if juego.mision.sup(m.x, m.y) != "#":
			continue
		for r: Rect2 in juego.mision.partes_de_muro(m.x, m.y):
			var q := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
			var hacia := q - p
			if absf(hacia.x * d.y) + absf(hacia.y * d.x) > 0.05 or hacia.length() > cerca:
				continue
			cerca = hacia.length()
			mejor = {"giro": atan2(-float(d.x), -float(d.y)), "corre": Vector3(d.x, 0, d.y) * (cerca - ESPALDA)}
	return mejor


func _pasos(delta: float, se_movio: bool) -> void:
	if not se_movio:
		_t_paso = 0.1
		return
	_t_paso -= delta
	if _t_paso > 0.0:
		return
	_t_paso = 0.95 if tendido else (0.62 if agachado else (0.3 if corriendo else 0.45))
	var db := -24.0 if tendido else (-16.0 if agachado else (-2.0 if corriendo else -8.0))
	var charco := corriendo and capa() == Mision.Capa.SUPERFICIE and randf() < 0.35
	juego.sonido.efecto("lluvia_charco" if charco else "paso_%d" % randi_range(1, 4), global_position, db, 0.12)
	if not juego.clima.escampa and not tendido and capa() == Mision.Capa.SUPERFICIE and not juego.mision.techada(celda().x, celda().y):
		juego.efectos.salpicar(global_position, 1.5 if corriendo else (0.5 if agachado else 0.8))


## En el barro de la calle quedan huellas (las de un aguatero no llaman la atención).
func _huellas(se_movio: bool) -> void:
	var p := global_position
	var paso := Vector2(p.x - _pos_antes.x, p.z - _pos_antes.z).length()
	_pos_antes = p
	if not se_movio or paso > 1.0:
		return
	var c := celda()
	if c.z != Mision.Capa.SUPERFICIE or not juego.mision.es_calle(c.x, c.y) or juego.disfrazado_para_soldados(self):
		return
	_dist_huella += paso
	if _dist_huella < PASO_HUELLA:
		return
	_dist_huella = 0.0
	_pie = 1 - _pie
	var lado := Vector3(cos(modelo.rotation.y), 0, -sin(modelo.rotation.y)) * (0.12 if _pie == 0 else -0.12)
	juego.dejar_huella(p + lado, modelo.rotation.y, corriendo or cargando != null)


func _procesar_cavar(delta: float) -> bool:
	if cola_cavar.is_empty():
		accion = ""
		return false
	var m: Mision = juego.mision
	var siguiente := cola_cavar[0]
	var c := celda()
	var adyacente := absi(siguiente.x - c.x) + absi(siguiente.y - c.y) == 1
	if not adyacente or moviendose():
		if not moviendose():
			# ir a la celda abierta vecina más cercana a la que hay que cavar
			var mejor: Variant = null
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = siguiente + d
				if m.sub(n.x, n.y) in "o_":
					if mejor == null or Vector2(n - Vector2i(c.x, c.y)).length() < Vector2(mejor - Vector2i(c.x, c.y)).length():
						mejor = n
			if mejor == null:
				cancelar_accion()
				return false
			var puntos: PackedVector3Array = juego.nav.camino(perfil, c, Vector3i(mejor.x, mejor.y, Mision.Capa.SUBSUELO))
			if puntos.is_empty() and Vector2i(c.x, c.y) != mejor:
				cancelar_accion()
				return false
			ir_por(puntos)
		var movio := mover(delta)
		animacion_de_movimiento(movio)
		return movio
	# cavando
	celda_cavando = siguiente
	mirar_hacia(Mision.celda_a_mundo(Vector3i(siguiente.x, siguiente.y, -1)) - global_position, delta)
	animar("Palear_Loop")
	var va := anim.current_animation_position / maxf(anim.current_animation_length, 0.01) if anim else 0.0
	if _pala_antes < 0.45 and va >= 0.45 and va < 0.8:
		_paletada(siguiente)
	_pala_antes = va
	var total := m.tiempo_cavar(siguiente.x, siguiente.y)
	progreso += delta
	_tic_ruido -= delta
	if _tic_ruido <= 0.0:
		_tic_ruido = 0.45
		var piedra := m.sub(siguiente.x, siguiente.y) == "#"
		var radio := RUIDO_CIMIENTO if piedra else RUIDO_CAVAR
		juego.emitir_ruido(Vector3(siguiente.x + 0.5, 0.0, siguiente.y + 0.5), radio, "cavar", true)
	if progreso >= total:
		progreso = 0.0
		juego.celda_cavada(siguiente)
		cola_cavar.remove_at(0)
		celda_cavando = Vector2i(-1, -1)
		if cola_cavar.is_empty():
			accion = ""
	return false


## La hoja entra en el frente: suena y salta la tierra en ese momento, no antes.
func _paletada(donde: Vector2i) -> void:
	var piedra: bool = juego.mision.sub(donde.x, donde.y) == "#"
	var frente := Mision.celda_a_mundo(Vector3i(donde.x, donde.y, Mision.Capa.SUBSUELO))
	juego.sonido.efecto("pico" if piedra else "pala", frente, 0.0, 0.1)
	juego.efectos.polvo(frente.lerp(global_position, 0.4) + Vector3(0, 0.3, 0), piedra)


func _procesar_plantar(delta: float) -> void:
	animar("PickUp_Table", 0.8)
	if progreso == 0.0:
		juego.sonido.efecto("polvora", global_position, 0.0, 0.0)
	progreso += delta
	_tic_ruido -= delta
	if _tic_ruido <= 0.0:
		_tic_ruido = 0.45
		var p := global_position
		if capa() == Mision.Capa.AZOTEA:
			juego.emitir_ruido(p, RUIDO_PLANTAR * 0.5, "plantar", false)
		else:
			juego.emitir_ruido(Vector3(p.x, 0.0, p.z), RUIDO_PLANTAR, "plantar", true)
	if progreso >= TIEMPO_PLANTAR:
		accion = ""
		progreso = 0.0
		juego.plantar_carga(global_position, "techo" if capa() == Mision.Capa.AZOTEA else "mina")


func progreso_accion() -> float:
	if accion == "cavar" and celda_cavando.x >= 0:
		return progreso / juego.mision.tiempo_cavar(celda_cavando.x, celda_cavando.y)
	if accion == "plantar":
		return progreso / TIEMPO_PLANTAR
	if accion == "polvora_carro":
		return progreso / TIEMPO_CARGAR_CARRO
	if accion == "atar":
		return progreso / TIEMPO_ATAR
	if accion == "escuchar":
		return progreso / TIEMPO_ESCUCHAR
	if accion == "mecha":
		return progreso / TIEMPO_MECHA
	if accion == "canon":
		return minf(progreso / TIEMPO_CANON, 1.0)
	if accion == "revisar":
		return progreso / TIEMPO_REVISAR
	if accion == "apagar":
		return progreso / TIEMPO_APAGAR
	if accion == "usar":
		return progreso / float(_uso.dura)
	return -1.0


func texto_estado() -> String:
	var hace := ""
	match accion:
		"cavar":
			hace = "cavando"
		"plantar":
			hace = "bajando la pólvora por la claraboya" if capa() == Mision.Capa.AZOTEA else "colocando pólvora"
		"polvora_carro":
			hace = "escondiendo la pólvora en el carro"
		"agua":
			hace = "convidando agua"
		"llamar":
			hace = "llama a un soldado"
		"servir":
			hace = "sirve caña"
		"escuchar":
			hace = "escucha la ronda"
		"atar":
			hace = "atando"
		"revisar":
			hace = "revisando bolsillos"
		"acercarse":
			hace = {"golpe": "va a golpear", "atar": "va a atar", "alzar": "va a cargar", "revisar": "va a revisar"}.get(_que_hara, "")
		"esconderse":
			hace = "va a esconderse"
		"ir_farol":
			hace = "va al farol"
		"apagar":
			hace = "apagando el farol"
		"acechar":
			hace = "al acecho"
		"ir_cosa":
			hace = {"embarcar": "va al bote", "carro": "va al carro", "mecha": "va a prender la mecha", "canon": "va al cañón", "levantar": "va a buscar lo que dejó", "polvora_carro": "va al carro con la pólvora"}.get(_que_hara, "")
		"mecha":
			hace = "prendiendo la mecha"
		"canon":
			hace = "cargando y apuntando el cañón"
		"levantar":
			hace = "levantando algo del piso"
	if bote:
		if bote.en_juncal():
			return "echado entre los juncos: no se lo ve" if bote.echados else "entre los juncos"
		if bote.echados:
			return "echado en el fondo del bote"
		return ("remando fuerte" if bote.corriendo else "remando en silencio") if perfil == "pocero" and bote.moviendose() else "en el bote"
	if accion == "usar" or (accion == "ir_cosa" and _que_hara == "usar"):
		return String(_uso.get("haciendo", ""))
	if escondido():
		return "al acecho, escondido" if accion == "acechar" else "escondido"
	if carro:
		hace = "tira del carro"
	if colgado():
		return "colgado de la soga"
	if trepando():
		return "sube por la escalera" if _trepa.sube else "baja por la escalera"
	var partes: Array[String] = []
	if not hace.is_empty():
		partes.append(hace)
	if cargando:
		partes.append("cargando un cuerpo")
	if tendido and accion == "":
		partes.append("cuerpo a tierra")
	elif agachado and accion == "":
		partes.append("agachado")
	var lugar: String = ["en el subsuelo", "en la calle", "en las azoteas"][capa() + 1]
	if perfil == "pulpera" and hace.is_empty() and invitado():
		hace = "un soldado la sigue"
	if juego.guion.en_casa(self):
		lugar = "en su pulpería" if perfil == "pulpera" else juego.guion.lugar_refugio()
	elif juego.disfrazado_para_soldados(self):
		lugar = "pasa por vecina" if perfil == "pulpera" else "pasa por aguatero"
	partes.append(lugar)
	return " · ".join(partes)


# ------------------------------------------------------------------ guardado
func estado_guardado() -> Dictionary:
	var aca := Mision.celda_a_mundo(celda()) if trepando() else global_position
	if not _salto.is_empty():
		var c: Variant = (_salto.bote as Bote).tierra(perfil)
		aca = juego.lugar_en(c) if c != null else aca
	return {"id": id, "pos": [aca.x, aca.y, aca.z], "agachado": agachado,
			"tendido": tendido,
			"heridas": heridas, "escondite": [escondite.x, escondite.y], "quemado": quemado,
			"cargando": cargando.id if cargando else "", "enfriamiento": enfriamiento.duplicate(),
			"rot": modelo.rotation.y, "inventario": inventario.duplicate(), "tragos": tragos}


func restaurar(e: Dictionary) -> void:
	_trepa = {}
	_salto = {}
	_ver_aro(true)
	_ver_aro(true)
	cancelar_accion()
	global_position = Vector3(e.pos[0], e.pos[1], e.pos[2])
	_pos_antes = global_position
	_capa_antes = capa()
	agachado = e.agachado
	tendido = e.get("tendido", false)
	heridas = int(e.heridas)
	quemado = e.quemado
	tragos = int(e.get("tragos", TRAGOS))
	modelo.rotation.y = e.rot
	enfriamiento = e.enfriamiento.duplicate()
	if e.has("inventario"):
		inventario = {}
		for k in e.inventario:
			inventario[k] = int(e.inventario[k])
	var esc := Vector2i(int(e.escondite[0]), int(e.escondite[1]))
	if esc.x >= 0:
		escondite = esc
		juego.ocupar_escondite(esc, self)
		modelo.visible = false
