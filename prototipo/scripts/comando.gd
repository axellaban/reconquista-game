class_name Comando
extends Unidad
## Personaje del jugador: Bautista (pocero) o Benito (aguatero).
## Bautista cava, coloca la pólvora, noquea de un palazo y carga cuerpos.
## Benito pasa por aguatero en la calle, distrae (silbido, piedra, agua) y ata.
## Los dos se esconden en barriles y carretas.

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
const TIEMPO_ATAR := 2.2
const TIEMPO_ALZAR := 1.1
const ALZAR_TOMA := 0.5           # cuándo se lo echa al hombro
const GOLPE_TOCA := 0.36          # cuándo cae la pala
const ALCANCE_AGUA := 2.6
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
var _t_paso := 0.0
var _capa_antes := 0
var _pala_antes := 0.0
var _alza_desde := Vector3.ZERO
var _alza_giro := 0.0
var _dist_huella := 0.0
var _pie := 0
var _pos_antes := Vector3.ZERO
var _dijo := {}
var inventario := {}                  # objeto -> cantidad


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
	# lo que traen de la casa: Bautista un atado de tabaco negro, Benito un frasco de ginebra
	inventario = {"tabaco": 1} if perfil == "pocero" else {"ginebra": 1}
	if perfil == "pocero":
		_vela = OmniLight3D.new()
		_vela.light_color = Color(1.0, 0.78, 0.52)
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
	if perfil == "pocero":
		return [["cavar", "Cavar", "F"], ["plantar", "Pólvora", "G"], ["golpear", "Golpear", "X"],
				["cargar", "Soltar" if cargando else "Cargar", "V"], ["acechar", "Al acecho", "N"], ["esconder", "Salir" if escondido() else "Esconderse", "Z"]]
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
	cancelar_accion()
	if escondido():
		salir_del_escondite()
	var puntos: PackedVector3Array = juego.nav.camino(perfil_nav(), celda(), destino)
	if puntos.is_empty():
		return false
	corriendo = correr and not agachado and cargando == null and carro == null
	ir_por(puntos)
	return true


func cancelar_accion() -> void:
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
	if cargando or escondido():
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


func perfil_nav() -> String:
	return "carro" if carro else perfil


func pose_tendida() -> bool:
	return tendido and accion in ["", "acercarse", "esconderse"] and not escondido() and cargando == null and heridas > 0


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
	if c.z != Mision.Capa.SUBSUELO or not juego.mision.es_objetivo(c.x, c.y):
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
	if d < 1.2:
		juego.poner_senuelo(objeto, destino)
	else:
		juego.lanzar_senuelo(objeto, global_position + Vector3(0, 1.2, 0), destino)
	return ""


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


func tirar_piedra(destino: Vector3) -> String:
	if not puede("piedra"):
		return "Todavía no encontró otra piedra."
	var d := Vector2(destino.x - global_position.x, destino.z - global_position.z).length()
	if d > ALCANCE_PIEDRA:
		return "Muy lejos: la piedra llega hasta %d metros." % int(ALCANCE_PIEDRA)
	cancelar_accion()
	enfriamiento["piedra"] = 5.0
	mirar_hacia(destino - global_position, 1.0, 100.0)
	juego.lanzar_piedra(global_position + Vector3(0, 1.5, 0), destino)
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
	carro = null
	detener()
	juego.hud.refrescar_habilidades(self)
	return ""


# ------------------------------------------------------------------ pólvora y cañón de la calle
func ordenar_mecha(p: Polvora) -> String:
	if perfil != "pocero":
		return "De la pólvora se ocupa Bautista."
	if p == null:
		return "La pólvora va en el sótano, justo debajo de la cuadra. En la calle, solo si hay barriles del regimiento cerca."
	if cargando:
		return "Primero tiene que soltar el cuerpo (V)."
	return _ir_a_cosa(p, p.celda, "mecha")


func ordenar_canon(c: Canon, blanco: Vector3) -> String:
	if perfil != "pocero":
		return "El cañón lo maneja Bautista."
	if c == null or c.gastado:
		return "No hay ningún cañón cargado cerca."
	if cargando:
		return "Primero tiene que soltar el cuerpo (V)."
	var d := Vector2(blanco.x - c.position.x, blanco.z - c.position.z).length()
	if d < 4.0:
		return "Demasiado cerca del cañón."
	if d > Canon.ALCANCE:
		return "La bala llega hasta %d metros." % int(Canon.ALCANCE)
	var e := _ir_a_cosa(c, c.celda, "canon")
	_blanco = blanco
	return e


## Camina hasta quedar al lado de algo de la calle y ahí empieza `que`.
func _ir_a_cosa(que_cosa: Node3D, donde: Vector2i, que: String) -> String:
	cancelar_accion()
	if escondido():
		salir_del_escondite()
	var c := celda()
	if maxi(absi(c.x - donde.x), absi(c.y - donde.y)) > 1:
		var junto: Variant = juego.celda_junto_a(donde, c)
		var puntos: PackedVector3Array = juego.nav.camino(perfil, c, junto) if junto != null else PackedVector3Array()
		if puntos.is_empty():
			return "%s no puede llegar hasta ahí." % nombre
		ir_por(puntos)
	cosa = que_cosa
	_que_hara = que
	accion = "ir_cosa"
	return ""


func _procesar_ir_cosa(delta: float) -> bool:
	if moviendose():
		var movio := mover(delta)
		animacion_de_movimiento(movio)
		return movio
	mirar_hacia(cosa.global_position - global_position, 1.0, 100.0)
	progreso = 0.0
	match _que_hara:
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
	animar("Fixing_Kneeling", 1.4)
	if progreso == 0.0:
		juego.sonido.efecto("polvora", global_position, -2.0, 0.0)
	progreso += delta
	var listo := c.apuntar(_blanco, delta)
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
		return "Benito es chico para pelear: que lo haga Bautista."
	if g == null or not g.activo():
		return "Ese ya no molesta."
	if g.a_caballo():
		return "Montado no lo alcanza. Que Benito le tire una piedra al caballo (G): se espanta y lo tira."
	if cargando:
		return "Con un cuerpo a cuestas no puede pelear. Soltalo (V)."
	if g.capa_guardia != capa() and not (escondido() and g.capa_guardia == Mision.Capa.SUPERFICIE):
		return "No llega: está en otra altura."
	return _acercarse(g, "golpe")


func ordenar_atar(g: Guardia) -> String:
	if perfil != "aguatero":
		return "La soga la lleva Benito."
	if g == null or g.activo():
		return "Primero hay que dejarlo fuera de combate (Bautista: Golpear)."
	if g.estado == Guardia.Estado.ATADO:
		return "Ya está atado."
	if g.cargado_por:
		return "Que Bautista lo suelte primero."
	return _acercarse(g, "atar")


func ordenar_cargar(g: Guardia) -> String:
	if perfil != "pocero":
		return "Benito no puede con un soldado: lo carga Bautista."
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
		juego.sonido.voz("n_atar_%d" % randi_range(1, 2), id, global_position + Vector3(0, 1.6, 0))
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
		g.global_position = Vector3(global_position.x, global_position.y, global_position.z) + _frente() * 0.55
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
		global_position = Mision.celda_a_mundo(junto)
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
		_vela.light_energy = 2.2 + sin(Time.get_ticks_msec() * 0.011) * 0.15
	if cap != _capa_antes:
		var subio_o_bajo := cap == Mision.Capa.SUBSUELO or _capa_antes == Mision.Capa.SUBSUELO
		juego.sonido.efecto("trampilla" if subio_o_bajo else "escalera", global_position, -2.0)
		_capa_antes = cap
	if heridas <= 0:
		animar("Death01")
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
		"canon":
			_procesar_canon(delta)
		_:
			if escondido():
				pass
			else:
				se_movio = mover(delta)
				if not ocupado_anim or se_movio:
					animacion_de_movimiento(se_movio)
	_llevar_cuerpo()
	_pasos(delta, se_movio)
	_huellas(se_movio)


func animacion_de_movimiento(se_movio: bool) -> void:
	if cargando:
		animar("Cargar_Loop" if se_movio else "Cargar_Quieto_Loop", ritmo("Walk") if se_movio else 1.0)
		return
	if carro:
		animar("Carro_Loop" if se_movio else "Carro_Quieto_Loop", ritmo("Walk") if se_movio else 1.0)
		return
	super.animacion_de_movimiento(se_movio)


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
		juego.emitir_ruido(Vector3(p.x, 0.0, p.z), RUIDO_PLANTAR, "plantar", true)
	if progreso >= TIEMPO_PLANTAR:
		accion = ""
		progreso = 0.0
		juego.plantar_carga(global_position)


func progreso_accion() -> float:
	if accion == "cavar" and celda_cavando.x >= 0:
		return progreso / juego.mision.tiempo_cavar(celda_cavando.x, celda_cavando.y)
	if accion == "plantar":
		return progreso / TIEMPO_PLANTAR
	if accion == "atar":
		return progreso / TIEMPO_ATAR
	if accion == "mecha":
		return progreso / TIEMPO_MECHA
	if accion == "canon":
		return minf(progreso / TIEMPO_CANON, 1.0)
	if accion == "revisar":
		return progreso / TIEMPO_REVISAR
	if accion == "apagar":
		return progreso / TIEMPO_APAGAR
	return -1.0


func texto_estado() -> String:
	var hace := ""
	match accion:
		"cavar":
			hace = "cavando"
		"plantar":
			hace = "colocando pólvora"
		"agua":
			hace = "convidando agua"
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
			hace = {"carro": "va al carro", "mecha": "va a prender la mecha", "canon": "va al cañón"}.get(_que_hara, "")
		"mecha":
			hace = "prendiendo la mecha"
		"canon":
			hace = "cargando y apuntando el cañón"
	if escondido():
		return "al acecho, escondido" if accion == "acechar" else "escondido"
	if carro:
		hace = "tira del carro"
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
	if juego.mision.en_inicio(celda()):
		lugar = "en la casa"
	elif juego.disfrazado_para_soldados(self):
		lugar = "pasa por aguatero"
	partes.append(lugar)
	return " · ".join(partes)


# ------------------------------------------------------------------ guardado
func estado_guardado() -> Dictionary:
	return {"id": id, "pos": [global_position.x, global_position.y, global_position.z], "agachado": agachado,
			"tendido": tendido,
			"heridas": heridas, "escondite": [escondite.x, escondite.y], "quemado": quemado,
			"cargando": cargando.id if cargando else "", "enfriamiento": enfriamiento.duplicate(),
			"rot": modelo.rotation.y, "inventario": inventario.duplicate()}


func restaurar(e: Dictionary) -> void:
	cancelar_accion()
	global_position = Vector3(e.pos[0], e.pos[1], e.pos[2])
	_pos_antes = global_position
	_capa_antes = capa()
	agachado = e.agachado
	tendido = e.get("tendido", false)
	heridas = int(e.heridas)
	quemado = e.quemado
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
