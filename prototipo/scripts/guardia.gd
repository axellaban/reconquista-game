class_name Guardia
extends Unidad
## Soldado británico: patrulla o centinela que ve con un cono y oye ruidos.
## Regla de la ciudad: desde la calle nadie mira para arriba; las azoteas solo las
## vigilan los centinelas apostados en los techos.
##
## Estados: rutina → sospecha → investigar → volver. Con la alarma: alarma (apunta y
## dispara a quien ve) y buscar (recorre la zona donde los vio). Neutralizado:
## inconsciente (se despierta y da la alarma) o atado (para siempre).

enum Estado { RUTINA, SOSPECHA, INVESTIGAR, VOLVER, ALARMA, DISTRAIDO, BUSCAR, INCONSCIENTE, ATADO, SENUELO, SIGUE }

const FOV := deg_to_rad(70.0)
const ALCANCE := 9.5
const CERCA := 4.5
const RADIO_DESCUBRE_MINA := 1.7
const ALCANCE_TIRO := 11.0
const RECARGA := 6.0
const DURA_RECARGA := 5.0         # la animación: cartucho, pólvora y baqueta
const TIEMPO_DISTRAIDO := 9.0
const VEL_BUSCAR := 2.6
## Señuelos: el soldado que ve un paquete de tabaco o una botella de ginebra va a buscarlo.
const VE_SENUELO := 8.5
const TIEMPO_FUMAR := 12.0
const TIEMPO_TOMAR := 5.0
const TIEMPO_BORRACHO := 45.0
const TIEMPO_SEGUIR := 40.0        # si Rufina no lo atiende antes, se aburre y vuelve
const TIEMPO_CANA := 3.4           # lo que tarda en hacerle efecto la adormidera
## Cuántas variantes grabadas hay de cada frase (audio/voces/ga_<tipo>_<n>.ogg).
const FRASES := {"oye": 3, "nada": 3, "sospecha": 2, "alarma": 2, "mina": 1, "agua": 2, "cuerpo": 2,
		"fuego": 2, "buscar": 2, "despierta": 1, "calma": 1, "aguatero": 1}

var datos := {}
var id := ""
var oficial := false
var refuerzo := false
var perfil := "guardia_superficie"
var capa_guardia := Mision.Capa.SUPERFICIE
var mirada := 0.0
var alerta := 0.0
var estado := Estado.RUTINA
var punto := 0
var espera := 0.0
var foco := Vector3.ZERO
var t_estado := 0.0
var t_total := 0.0
var puesto := Vector3.ZERO
var mirada_base := 0.0
var barrido := 0.0
var visto: Comando = null
var indicador: Label3D
var dialogo: Label3D
## neutralizado
var t_inconsciente := 0.0
var cargado_por: Comando = null
var escondido_en := Vector2i(-1, -1)
var descubierto := false
var t_ausente := 0.0                # hace cuánto que nadie lo ve en su puesto
var extrañado := false
var _revisa: Variant = null         # el escondite que va a abrir
## alarma
var t_apuntar := 0.0
var t_recarga := 0.0
var t_sin_ver := 0.0
var busquedas := 0
var _t_dialogo := 0.0
var _semilla := 0
var _voz := "ga"
var _distractor: Node3D = null
var _t_paso := 0.0
var _t_repath := 0.0
var _huellas_vistas := {}
var _faroles_vistos := {}
var bolsillo: Array = []            # lo que encuentra quien lo revisa
var revisado := false
var borracho := 0.0                 # segundos que le quedan de ginebra: ve y oye menos
var _senuelo: Dictionary = {}
var _consumiendo := false
var anfitriona: Comando = null       # Rufina, mientras la sigue
var _t_cana := -1.0                  # segundos que faltan para que se duerma
var dormido := false                 # lo durmió la caña: tarda más en despertar y no hubo golpe
var escuchado := false               # Rufina ya le sacó la ronda


func configurar(d: Dictionary) -> void:
	datos = d
	id = d.id
	oficial = d.get("oficial", false)
	refuerzo = d.get("refuerzo", false)
	_semilla = hash(id)
	_voz = "ga" if _semilla % 2 == 0 else "gb"
	capa_guardia = d.capa
	perfil = "guardia_azotea" if capa_guardia == Mision.Capa.AZOTEA else "guardia_superficie"
	velocidad_base = 1.3 if oficial else 1.5
	# los bolsillos: el oficial lleva la orden de guardia; la tropa, tabaco o un frasco de ginebra
	if oficial:
		bolsillo = ["orden", "tabaco"]
	else:
		bolsillo = [["tabaco"], ["ginebra"], ["tabaco", "ginebra"], []][absi(_semilla) % 4]
	if d.tipo == "patrulla":
		var p0: Vector2i = d.puntos[0].celda
		global_position = juego.nav.acomodar(perfil, Mision.celda_a_mundo(Vector3i(p0.x, p0.y, capa_guardia)))
		punto = 0
	else:
		var c: Vector2i = d.centro
		puesto = juego.nav.acomodar(perfil, Mision.celda_a_mundo(Vector3i(c.x, c.y, capa_guardia)))
		global_position = puesto
		mirada_base = deg_to_rad(d.angulo)
		barrido = deg_to_rad(d.barrido)
		mirada = mirada_base
	indicador = _etiqueta(2.55, 64, Color(1, 0.85, 0.2))
	dialogo = _etiqueta(2.95, 30, Color(1, 0.97, 0.9))
	dialogo.font_size = 30
	dialogo.pixel_size = 0.00088
	dialogo.outline_size = 10


func _etiqueta(altura: float, tam: int, color: Color) -> Label3D:
	var l := Label3D.new()
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.00062
	l.font_size = tam
	l.outline_size = 14
	l.outline_modulate = Color(0.12, 0.08, 0.06)
	l.modulate = color
	l.position = Vector3(0, altura, 0)
	add_child(l)
	return l


func nombre_visible() -> String:
	if oficial:
		return "Oficial británico"
	if refuerzo:
		return "Soldado de refuerzo"
	return "Centinela" if datos.tipo == "centinela" else "Soldado de ronda"


func dir_mirada() -> Vector3:
	return Vector3(cos(mirada), 0.0, sin(mirada))


## Despierto y en pie (puede ver, oír y moverse).
func activo() -> bool:
	return estado != Estado.INCONSCIENTE and estado != Estado.ATADO


## ¿Va embarcado? (las lanchas)
func en_el_agua() -> bool:
	return false


## ¿Está montado? (solo los dragones): no lo alcanza un palazo.
func a_caballo() -> bool:
	return false


func neutralizado() -> bool:
	return not activo()


## Un cuerpo que cualquiera puede ver: tirado a la vista, ni cargado ni escondido.
func cuerpo_a_la_vista() -> bool:
	return neutralizado() and cargado_por == null and escondido_en.x < 0


func decir(tipo: String) -> void:
	var n: int = FRASES[tipo]
	var clave := "%s_%d" % [tipo, (absi(_semilla) + int(t_total * 7.0)) % n + 1]
	dialogo.text = String(Sonido.TEXTOS.get(clave, "")).get_slice(" · ", 0)
	_t_dialogo = 2.6
	juego.sonido.voz("%s_%s" % [_voz, clave], "ingles", global_position + Vector3(0, 1.7, 0))


## Benito le ofrece agua: se queda charlando y no mira a ningún lado.
func distraer(quien: Node3D) -> bool:
	if oficial or estado != Estado.RUTINA and estado != Estado.VOLVER and estado != Estado.INVESTIGAR:
		return false
	if juego.alarma_activa:
		return false
	estado = Estado.DISTRAIDO
	t_estado = 0.0
	alerta = 0.0
	_distractor = quien
	detener()
	juego.stats.distracciones += 1
	get_tree().create_timer(2.6).timeout.connect(_agradecer)
	return true


## Rufina lo llama: la sigue de cerca, con la cabeza en otra cosa.
func seguir_a(quien: Comando) -> bool:
	if oficial or a_caballo() or en_el_agua() or capa_guardia != Mision.Capa.SUPERFICIE or juego.alarma_activa:
		return false
	if not estado in [Estado.RUTINA, Estado.VOLVER, Estado.INVESTIGAR]:
		return false
	estado = Estado.SIGUE
	t_estado = 0.0
	alerta = 0.0
	anfitriona = quien
	_t_repath = 0.9          # termina de mirarla antes de arrancar
	detener()
	juego.stats.distracciones += 1
	_mostrar(["A drink? Don't mind if I do.", "For me, ma'am? Lead the way.", "Just the one, mind."][absi(_semilla) % 3], 2.6)
	return true


func dejar_de_seguir() -> void:
	anfitriona = null
	if estado == Estado.SIGUE:
		_mostrar("Back to it, then.", 2.0)
		_volver()


func _seguir(delta: float) -> bool:
	var c := anfitriona
	if c == null or not is_instance_valid(c) or c.heridas <= 0 or c.escondido() or juego.alarma_activa or t_estado > TIEMPO_SEGUIR \
			or c.global_position.distance_to(global_position) > 13.0 or c.capa() != Mision.Capa.SUPERFICIE:
		dejar_de_seguir()
		return false
	if c.corriendo or c.agachado:          # ¿una vecina que corre? algo raro pasa
		anfitriona = null
		_investigar(c.global_position, true)
		return false
	var d := c.global_position.distance_to(global_position)
	_t_repath -= delta
	if d < 1.7:
		detener()
		_girar_hacia(c.global_position, delta, 5.0)
		return false
	if _t_repath <= 0.0:
		_t_repath = 0.5
		_ir_a(c.global_position)
		if not moviendose() and d > 3.0:      # entró a donde él no puede: la espera un poco y vuelve
			t_estado += 4.0
	return mover(delta)


## Acepta el vaso: se queda quieto tomando y a los pocos segundos se le aflojan las piernas.
func tomar_cana(quien: Comando) -> bool:
	if _t_cana >= 0.0 or not estado in [Estado.SIGUE, Estado.DISTRAIDO]:
		return false
	estado = Estado.DISTRAIDO
	t_estado = 0.0
	_distractor = quien
	anfitriona = null
	_t_cana = TIEMPO_CANA
	detener()
	_mostrar("To your health, ma'am.", 2.2)
	return true


func _agradecer() -> void:
	if estado == Estado.DISTRAIDO and _t_cana < 0.0:
		decir("agua")


# ------------------------------------------------------------------ neutralizar
## Bautista lo noquea: queda tendido y, si nadie lo ata, se despierta.
func noquear() -> void:
	if _consumiendo and not _senuelo.is_empty():
		bolsillo.append(_senuelo.tipo)         # lo que tenía en la mano se puede recuperar
		revisado = false
	estado = Estado.INCONSCIENTE
	dormido = false
	anfitriona = null
	_t_cana = -1.0
	t_estado = 0.0
	t_ausente = 0.0
	extrañado = false
	t_inconsciente = juego.dif("inconsciente")
	alerta = 0.0
	visto = null
	descubierto = false
	detener()
	_t_dialogo = 0.0
	indicador.text = ""
	if anim:
		reproducir("Caida", 0.12)
	juego.sonido.efecto("cuerpo", global_position, -2.0, 0.08)


## La caña hizo efecto: se va al piso sin un ruido y duerme el doble que de un golpe.
func dormir() -> void:
	noquear()
	dormido = true
	t_inconsciente *= 2.2
	juego.stats.dormidos += 1


## En el final: deja la guardia y corre hacia el fuego.
var _corre_final := false


func correr_a(p: Vector3) -> void:
	_corre_final = true
	_ir_a(p)


func atar() -> void:
	estado = Estado.ATADO
	t_estado = 0.0
	_poner_soga(true)
	descubierto = false
	_anim_actual = ""


## Tres vueltas de soga alrededor del pecho y los brazos, y una en los tobillos.
var _soga: Array[Node3D] = []


func _poner_soga(si: bool) -> void:
	for n in _soga:
		n.queue_free()
	_soga.clear()
	var esq: Skeleton3D = modelo.find_child("Skeleton3D", true, false) if si else null
	if esq == null:
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.62, 0.50, 0.32)
	mat.roughness = 1.0
	for v in [["DEF-spine.002", [-0.05, 0.0, 0.05], 0.235, Vector3(1.0, 1.0, 0.78)], ["DEF-shin.L", [0.33, 0.36], 0.105, Vector3(1.0, 1.0, 0.72)]]:
		var hueso: String = v[0]
		var pega := BoneAttachment3D.new()
		pega.bone_name = hueso
		esq.add_child(pega)
		for y: float in v[1]:
			var aro := MeshInstance3D.new()
			var t := TorusMesh.new()
			t.inner_radius = float(v[2]) - 0.011
			t.outer_radius = float(v[2]) + 0.011
			t.rings = 20
			t.ring_segments = 6
			aro.mesh = t
			aro.material_override = mat
			aro.scale = v[3]
			aro.position = Vector3(0.045 if hueso == "DEF-shin.L" else 0.0, y + (0.07 if hueso != "DEF-shin.L" else 0.0), 0.0)
			aro.rotation = Vector3(randf_range(-0.09, 0.09), 0.0, randf_range(-0.07, 0.07))
			pega.add_child(aro)
		_soga.append(pega)


## Lo encuentra un compañero: si estaba atado lo desatan; si dormía, lo despiertan.
func reanimar() -> void:
	if activo():
		return
	if cargado_por:
		cargado_por.cargando = null
		juego.hud.refrescar_habilidades(cargado_por)
		cargado_por = null
	if escondido_en.x >= 0:
		juego.liberar_escondite(escondido_en)
		var junto: Variant = juego.celda_junto_a(escondido_en, celda())
		if junto != null:
			global_position = juego.lugar_en(junto)
		escondido_en = Vector2i(-1, -1)
	modelo.rotation = Vector3(0, modelo.rotation.y, 0)
	modelo.position = Vector3.ZERO
	_poner_soga(false)
	indicador.visible = true
	visible = true
	estado = Estado.BUSCAR
	t_estado = 0.0
	alerta = 0.6
	foco = global_position
	_anim_actual = ""


func _despertar() -> void:
	reanimar()
	decir("despierta")
	juego.alarma(self, "desperto")


# ------------------------------------------------------------------ mirada y vuelo
var _t_saludo := 0.0


## Mira a quien sospecha; si no pasa nada, sigue con la vista al compañero que cruza y se cuadra ante el oficial.
func que_mira() -> Variant:
	if not activo():
		return null
	if visto and is_instance_valid(visto):
		return visto.global_position + Vector3(0, 1.3, 0)
	if estado in [Estado.INVESTIGAR, Estado.SOSPECHA]:
		return foco + Vector3(0, 0.4, 0)
	if estado == Estado.DISTRAIDO and _distractor:
		return _distractor.global_position + Vector3(0, 1.4, 0)
	if estado != Estado.RUTINA or juego.alarma_activa:
		return null
	var mejor: Guardia = null
	var cerca := 4.2
	for g: Guardia in juego.guardias:
		if g == self or not g.activo() or g.capa_guardia != capa_guardia or not g.moviendose():
			continue
		var d := g.global_position.distance_to(global_position)
		if d < cerca:
			cerca = d
			mejor = g
	if mejor == null:
		return null
	if mejor.oficial and not oficial and cerca < 2.8 and t_total > _t_saludo:
		_t_saludo = t_total + 45.0
		_mostrar("Sir.", 1.4)
	return mejor.global_position + Vector3(0, 2.6 if mejor.a_caballo() else 1.62, 0)


## La onda lo levanta del suelo y lo tira lejos del estallido.
func volar(desde: Vector3, fuerza: float) -> void:
	var d := Vector3(global_position.x - desde.x, 0, global_position.z - desde.z)
	d = d.normalized() if d.length() > 0.1 else Vector3(cos(mirada), 0, sin(mirada))
	var destino := global_position
	for paso in range(1, 6):
		var p := global_position + d * fuerza * paso / 5.0
		if not juego.nav.libre("guardia_azotea" if capa_guardia == Mision.Capa.AZOTEA else "guardia_superficie", capa_guardia, Vector2(p.x, p.z)):
			break
		destino = p
	var tw := create_tween()
	var ini := global_position
	var dur := 0.32 + 0.12 * fuerza
	tw.tween_method(func(k: float):
		if neutralizado() and cargado_por == null and escondido_en.x < 0:
			global_position = ini.lerp(destino, k) + Vector3(0, sin(k * PI) * 0.45 * fuerza, 0), 0.0, 1.0, dur)


# ------------------------------------------------------------------ ciclo
func _process(delta: float) -> void:
	t_total += delta
	t_estado += delta
	_t_dialogo -= delta
	dialogo.visible = _t_dialogo > 0.0
	t_recarga = maxf(0.0, t_recarga - delta)
	borracho = maxf(0.0, borracho - delta)
	if not _senuelo.is_empty() and estado != Estado.SENUELO:
		_soltar_senuelo()
	if neutralizado():
		_procesar_neutralizado(delta)
		return
	if _corre_final:
		if mover(delta):
			animar("Trote_Loop", ritmo("Trote"))
			modelo.rotation.y = lerp_angle(modelo.rotation.y, atan2(cos(mirada), sin(mirada)), clampf(delta * 8.0, 0.0, 1.0))
		else:
			animar("Listo_Loop")
		return
	if juego.terminado and estado != Estado.ALARMA:
		animar("Firme_Loop")
		return
	if juego.empezado:          # en el título y la intro hacen su ronda, pero todavía no ven a nadie
		_percibir(delta)
	var se_movio := false
	match estado:
		Estado.RUTINA:
			se_movio = _rutina(delta)
		Estado.SOSPECHA:
			if visto:
				_girar_hacia(visto.global_position, delta, 4.0)
			if alerta < 0.12:
				_investigar(foco, false)
		Estado.INVESTIGAR:
			se_movio = mover(delta)
			if not se_movio:
				if t_estado < 0.6:
					_girar_hacia(foco, delta, 4.0)
				else:
					mirada += sin(t_total * 1.6) * delta * 1.4
				if t_estado > 4.0:
					decir("nada")
					_volver()
		Estado.VOLVER:
			se_movio = mover(delta)
			if not se_movio:
				estado = Estado.RUTINA
				t_estado = 0.0
		Estado.DISTRAIDO:
			if _distractor:
				_girar_hacia(_distractor.global_position, delta, 3.0)
			if _t_cana >= 0.0:
				_t_cana -= delta
				if _t_cana < 0.0:
					dormir()
					return
			elif t_estado > TIEMPO_DISTRAIDO:
				_volver()
		Estado.SIGUE:
			se_movio = _seguir(delta)
		Estado.SENUELO:
			se_movio = _procesar_senuelo(delta)
		Estado.ALARMA:
			se_movio = _alarma(delta)
		Estado.BUSCAR:
			se_movio = _buscar(delta)
	if se_movio and camino_actual.size() > 0:
		var d := camino_actual[0] - global_position
		if Vector2(d.x, d.z).length() > 0.05:
			mirada = lerp_angle(mirada, atan2(d.z, d.x), clampf(delta * 8.0, 0.0, 1.0))
	modelo.rotation.y = atan2(cos(mirada), sin(mirada))
	_animar(se_movio)
	_pasos(delta, se_movio)
	_actualizar_indicador()


func _procesar_neutralizado(delta: float) -> void:
	_t_dialogo = 0.0
	if estado == Estado.ATADO:
		if cargado_por == null and escondido_en.x < 0:
			animar("Atado_Loop")
		indicador.text = ""
		return
	t_inconsciente -= delta
	indicador.visible = escondido_en.x < 0
	indicador.text = "" if juego.fase == "final" else ("z" if fmod(t_total, 1.6) < 0.8 else "zz")
	indicador.modulate = Color(0.8, 0.85, 1.0, 0.8)
	if t_inconsciente <= 0.0:
		_despertar()


func velocidad() -> float:
	if estado == Estado.BUSCAR or estado == Estado.ALARMA:
		return VEL_BUSCAR
	if juego.alarma_activa:
		return velocidad_base * 1.25
	return velocidad_base * (0.7 if borracho > 0.0 else 1.0)


func _rutina(delta: float) -> bool:
	if datos.tipo == "patrulla":
		if moviendose():
			return mover(delta)
		if espera > 0.0:
			espera -= delta
			mirada += sin(t_total * 0.9 + _semilla) * delta * 0.9
			return false
		var puntos: Array = datos.puntos
		var actual: Dictionary = puntos[punto]
		var objetivo := Vector3i(actual.celda.x, actual.celda.y, capa_guardia)
		if celda() == objetivo or (not moviendose() and global_position.distance_to(Mision.celda_a_mundo(objetivo)) < 1.0):
			espera = actual.espera
			punto = (punto + 1) % puntos.size()
			return false
		var camino: PackedVector3Array = juego.nav.camino(perfil, celda(), objetivo)
		if camino.is_empty():
			punto = (punto + 1) % puntos.size()
			return false
		ir_por(camino)
		return mover(delta)
	# centinela
	if global_position.distance_to(puesto) > 0.2:
		if not moviendose():
			ir_por(juego.nav.camino(perfil, celda(), Mision.mundo_a_celda(puesto)))
			if not moviendose():
				global_position = puesto
		return mover(delta)
	var objetivo_mirada := mirada_base + sin(t_total * 0.45 + _semilla) * barrido * 0.5
	mirada = lerp_angle(mirada, objetivo_mirada, clampf(delta * 2.0, 0.0, 1.0))
	return false


## Ve a un comando con la alarma dada: apunta, dispara y recarga. Si lo pierde, lo busca.
func _alarma(delta: float) -> bool:
	if visto == null:
		_empezar_busqueda(foco)
		return false
	var ve := ve_a(visto, true)
	if ve:
		t_sin_ver = 0.0
		foco = visto.global_position
		juego.avistado(visto)
		_girar_hacia(visto.global_position, delta, 7.0)
		var d := Vector2(visto.global_position.x - global_position.x, visto.global_position.z - global_position.z).length()
		if d > ALCANCE_TIRO:
			# se acerca corriendo hasta tenerlo a tiro
			_t_repath -= delta
			if _t_repath <= 0.0 or not moviendose():
				_t_repath = 0.6
				ir_por(juego.nav.camino(perfil, celda(), Mision.mundo_a_celda(visto.global_position)))
			t_apuntar = 0.0
			return mover(delta)
		detener()
		if t_recarga > 0.0:
			t_apuntar = 0.0
			return false
		if t_apuntar == 0.0:
			juego.sonido.efecto("cebar", global_position + Vector3(0, 1.4, 0), -4.0, 0.05)
			if randf() < 0.5:
				decir("fuego")
		t_apuntar += delta
		juego.efectos.linea_tiro(self, visto, t_apuntar / juego.dif("apuntar"))
		if t_apuntar >= juego.dif("apuntar"):
			_disparar(visto)
		return false
	t_apuntar = 0.0
	t_sin_ver += delta
	if t_sin_ver > 1.2:
		_empezar_busqueda(foco)
	return false


func _disparar(c: Comando) -> void:
	t_apuntar = 0.0
	t_recarga = RECARGA
	var boca := global_position + Vector3(0, 1.45, 0) + dir_mirada() * (0.9 if oficial else 1.3)
	juego.sonido.efecto("mosquete", boca, 4.0, 0.06)
	juego.efectos.disparo(boca, c.global_position + Vector3(0, 1.0, 0))
	juego.emitir_ruido(global_position, 14.0, "disparo", false)
	reproducir("Disparo", 0.03)
	# a más distancia, más fácil errarle (un mosquete de 1806 no era preciso)
	var d := global_position.distance_to(c.global_position)
	var acierto := clampf(1.05 - d / 16.0, 0.35, 0.95) * (0.7 if c.corriendo and c.moviendose() else 1.0)
	if randf() < acierto:
		juego.herir(c, self)


func _empezar_busqueda(p: Vector3) -> void:
	estado = Estado.BUSCAR
	t_estado = 0.0
	foco = p
	busquedas = 0
	visto = null
	_revisa = null
	_ir_a(p)


## Con la alarma dada recorre los alrededores del último lugar donde los vieron.
func _buscar(delta: float) -> bool:
	if moviendose():
		return mover(delta)
	if _revisa != null:
		return _abrir_escondite(delta)
	mirada += sin(t_total * 1.8 + _semilla) * delta * 2.0
	if t_estado < 2.2:
		return false
	juego.cuadrilla.revisado(self)
	if not (juego.alarma_activa or juego.t_aturdidos > 0.0) or busquedas >= 5:
		if not juego.alarma_activa:
			decir("calma")
		_volver()
		return false
	busquedas += 1
	t_estado = 0.0
	if busquedas == 1 and randf() < 0.6:
		decir("buscar")
	var s: Dictionary = juego.cuadrilla.siguiente(self, foco)
	if not s.is_empty():
		_revisa = s.escondite
		_ir_a(s.p)
		if _revisa != null:
			_mostrar("Check in there!", 1.8)
			for c: Comando in juego.comandos:
				if c.escondido() and c.escondite == _revisa:
					juego.hud.aviso("¡Van a revisar el escondite de %s! Que salga ya." % c.nombre, 3.5)
	return false


## Mete la mano en el escondite: si hay alguien, lo saca.
func _abrir_escondite(delta: float) -> bool:
	var e: Vector2i = _revisa
	var centro := Vector3(e.x + 0.5, 0, e.y + 0.5)
	_girar_hacia(centro, delta, 6.0)
	if t_estado < 1.3:
		return false
	_revisa = null
	t_estado = 0.0
	if global_position.distance_to(centro) > 2.0:
		return false
	juego.sonido.efecto("puerta_abre", centro, -8.0, 0.2)
	var quien: Variant = juego.escondites.get(e)
	if quien is Comando:
		(quien as Comando).salir_del_escondite()
		_mostrar("Got you!", 2.0)
		juego.avistado(quien)
		entrar_en_alarma(quien, quien.global_position)
	elif quien is Guardia and (quien as Guardia).neutralizado():
		(quien as Guardia).reanimar()
	return false


func _ir_a(p: Vector3) -> void:
	var objetivo := Vector3i(floori(p.x), floori(p.z), capa_guardia)
	if not juego.nav.transitable_para(perfil, objetivo):
		var cerca: Variant = juego.nav.mas_cercana(perfil, objetivo, 4)
		if cerca == null:
			return
		objetivo = cerca
	ir_por(juego.nav.camino(perfil, celda(), objetivo))


func _girar_hacia(p: Vector3, delta: float, rapidez: float) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() > 0.1:
		mirada = lerp_angle(mirada, atan2(d.z, d.x), clampf(delta * rapidez, 0.0, 1.0))


func _volver() -> void:
	estado = Estado.VOLVER
	t_estado = 0.0
	var destino: Vector3i
	if datos.tipo == "patrulla":
		var pt: Vector2i = datos.puntos[punto].celda
		destino = Vector3i(pt.x, pt.y, capa_guardia)
	else:
		destino = Mision.mundo_a_celda(puesto)
	ir_por(juego.nav.camino(perfil, celda(), destino))


func _investigar(p: Vector3, hablar: bool) -> void:
	foco = p
	estado = Estado.INVESTIGAR
	t_estado = 0.0
	espera = 0.0
	if hablar:
		decir("oye")
	_ir_a(p)


## Un ruido dentro de su radio de audición.
func oir(pos: Vector3, tipo: String) -> void:
	if not activo() or estado in [Estado.ALARMA, Estado.SOSPECHA, Estado.DISTRAIDO]:
		return
	if estado == Estado.SENUELO and _consumiendo:
		return
	if (borracho > 0.0 or estado == Estado.SIGUE) and pos.distance_to(global_position) > 3.5 and not tipo in ["disparo", "explosion"]:
		return
	if tipo == "explosion":
		_mostrar("!", 2.0)
		_empezar_busqueda(pos)
		return
	if estado == Estado.BUSCAR:
		foco = pos
		busquedas = 0
		_ir_a(pos)
		return
	if tipo == "disparo":
		return
	var nuevo := estado != Estado.INVESTIGAR or foco.distance_to(pos) > 2.0
	if nuevo:
		juego.registrar_oido(self, tipo)
		_investigar(pos, estado != Estado.INVESTIGAR)
		juego.cuadrilla.oyo(self, pos)
	else:
		t_estado = minf(t_estado, 0.7)


## Pasa a alarma persiguiendo a `c` (o buscando en `p` si no ve a nadie).
func entrar_en_alarma(c: Comando, p: Vector3) -> void:
	if not activo():
		return
	if c and ve_a(c, true):
		estado = Estado.ALARMA
		visto = c
		foco = c.global_position
		t_estado = 0.0
		t_sin_ver = 0.0
		detener()
	elif estado != Estado.ALARMA:
		_empezar_busqueda(p)


func dar_alarma(motivo: String) -> void:
	if estado == Estado.ALARMA:
		return
	alerta = 1.0
	if motivo == "mina":
		estado = Estado.ALARMA
		detener()
		decir("mina")
	elif motivo == "cuerpo":
		decir("cuerpo")
	elif motivo == "visto" or motivo == "sereno":
		if visto:
			estado = Estado.ALARMA
			detener()
		decir("alarma")
	juego.alarma(self, motivo)


# ------------------------------------------------------------------ percepción
func _percibir(delta: float) -> void:
	if estado == Estado.ALARMA:
		_mina()
		return
	if estado == Estado.DISTRAIDO or (estado == Estado.SENUELO and _consumiendo):
		visto = null
		alerta = 0.0
		return
	var mejor: Comando = null
	var mejor_f := 0.0
	for c in juego.comandos:
		var f := factor_vision(c)
		if f > mejor_f:
			mejor_f = f
			mejor = c
	if mejor:
		visto = mejor
		foco = mejor.global_position
		var ganancia: float = (0.45 if estado == Estado.SIGUE else 1.0) * 0.8 * juego.dif("vision") * (1.6 if juego.alarma_activa else (1.3 if juego.cuadrilla.recelo > 0.0 else 1.0)) * (0.5 if borracho > 0.0 else 1.0)
		alerta += delta * mejor_f * ganancia
		if mejor.perfil == "aguatero" and oficial and juego.disfrazado_para_soldados(mejor) and alerta > 0.25 and _t_dialogo < -3.0:
			decir("aguatero")
		if alerta >= 1.0:
			juego.avistado(mejor)
			dar_alarma("visto")
			return
		if alerta > 0.3 and estado != Estado.SOSPECHA:
			estado = Estado.SOSPECHA
			t_estado = 0.0
			detener()
			decir("sospecha")
	else:
		visto = null
		alerta = maxf(0.0, alerta - delta * 0.22)
	_cuerpos()
	_huellas()
	_senuelos()
	_faroles()
	_mina()


# ------------------------------------------------------------------ señuelos y bolsillos
## ¿Ve un señuelo libre? Va a buscarlo (el oficial no se distrae con vicios).
func _senuelos() -> void:
	if oficial or juego.alarma_activa or capa_guardia != Mision.Capa.SUPERFICIE:
		return
	if not estado in [Estado.RUTINA, Estado.VOLVER, Estado.INVESTIGAR]:
		return
	for s in juego.senuelos:
		if s.tomado or s.reservado != null:
			continue
		if not _ve_punto(s.pos, true, VE_SENUELO):
			continue
		s.reservado = self
		_senuelo = s
		_consumiendo = false
		estado = Estado.SENUELO
		t_estado = 0.0
		alerta = 0.0
		_mostrar("Well, well… what have we here?" if s.tipo == "tabaco" else "Gin! Bless me…", 2.6)
		juego.hud.aviso("Un soldado vio %s y va a buscarlo." % ("el tabaco" if s.tipo == "tabaco" else "la ginebra"), 3.0)
		_ir_a(s.pos)
		return


func _procesar_senuelo(delta: float) -> bool:
	if _senuelo.is_empty() or juego.alarma_activa:
		_volver()
		return false
	if not _consumiendo:
		if _senuelo.tomado:                    # se la sacaron de adelante de las narices
			_mostrar("Eh? Where's it gone?", 2.4)
			_volver()
			return false
		var d := Vector2(_senuelo.pos.x - global_position.x, _senuelo.pos.z - global_position.z).length()
		if d > 0.9:
			var movio := mover(delta)
			if not movio:
				if t_estado > 1.0 and d > 1.5:
					_ir_a(_senuelo.pos)   # se le cruzó algo: vuelve a calcular el camino
				if t_estado > 20.0:
					_volver()
			return movio
		detener()
		_consumiendo = true
		t_estado = 0.0
		juego.tomar_senuelo(_senuelo)
		return false
	if _senuelo.tipo == "tabaco":
		# fuma mirando el piso: no ve ni oye a nadie
		mirada += sin(t_total * 0.5) * delta * 0.3
		if fmod(t_estado, 2.4) < delta:
			juego.efectos.humo_pitada(global_position + Vector3(0, 1.75, 0))
		if t_estado > TIEMPO_FUMAR:
			_mostrar("Back to it, then.", 2.0)
			_volver()
	else:
		if t_estado > TIEMPO_TOMAR:
			borracho = TIEMPO_BORRACHO
			_mostrar("*hic*", 2.0)
			_volver()
	return false


func _soltar_senuelo() -> void:
	if not _senuelo.is_empty() and not _senuelo.tomado and _senuelo.reservado == self:
		_senuelo.reservado = null
	_senuelo = {}
	_consumiendo = false


func _mostrar(texto: String, dur: float) -> void:
	dialogo.text = texto
	_t_dialogo = dur


## Quien lo revisa se lleva lo que tiene encima (una sola vez).
func vaciar_bolsillos() -> Array:
	revisado = true
	var b := bolsillo.duplicate()
	bolsillo.clear()
	return b


func _mina() -> void:
	if capa_guardia != Mision.Capa.SUPERFICIE:
		return
	for r in juego.ruidos_subterraneos_activos():
		var p: Vector3 = r
		if Vector2(p.x - global_position.x, p.z - global_position.z).length() < RADIO_DESCUBRE_MINA:
			dar_alarma("mina")
			return


## Pasa al lado de un farol apagado: lo comenta y mira alrededor (no sabe encenderlo: es cosa del sereno).
func _faroles() -> void:
	if estado != Estado.RUTINA or capa_guardia != Mision.Capa.SUPERFICIE:
		return
	for i in juego.faroles.size():
		var f: Dictionary = juego.faroles[i]
		if f.encendido:
			_faroles_vistos.erase(i)
			continue
		if _faroles_vistos.has(i):
			continue
		var p := Vector3(f.celda.x + 0.5, 0.0, f.celda.y + 0.5)
		if global_position.distance_to(p) < 5.0:
			_faroles_vistos[i] = true
			_mostrar("Smashed! Who did this?" if f.roto else "Lamp's out again…", 2.6)
			if f.roto:
				_investigar(p, false)
			return


## Un compañero tirado o atado a la vista: alarma, y va a levantarlo.
func _cuerpos() -> void:
	for g in juego.guardias:
		if g == self or not g.cuerpo_a_la_vista() or g.descubierto:
			continue
		if _a_oscuras(g.celda()):
			continue
		if not _ve_punto(g.global_position, true, ALCANCE * 0.9):
			continue
		g.descubierto = true
		juego.stats.cuerpos_descubiertos += 1
		dar_alarma("cuerpo")
		estado = Estado.BUSCAR
		t_estado = 0.0
		busquedas = 0
		foco = g.global_position
		_ir_a(g.global_position)
		get_tree().create_timer(4.0).timeout.connect(_levantar.bind(g))
		return


## Un cuerpo dentro de una casa no se ve desde la calle: los interiores están a oscuras.
func _a_oscuras(c: Vector3i) -> bool:
	if c.z != Mision.Capa.SUPERFICIE or juego.mision.sup(c.x, c.y) != "_":
		return false
	var yo := celda()
	return juego.mision.sup(yo.x, yo.y) != "_"


func _levantar(g: Guardia) -> void:
	if not is_instance_valid(g) or not activo() or g.activo():
		return
	if global_position.distance_to(g.global_position) < 2.5:
		g.reanimar()
	else:
		g.descubierto = false


## Huellas frescas en el barro: las sigue para ver de quién son.
func _huellas() -> void:
	if estado != Estado.RUTINA or capa_guardia != Mision.Capa.SUPERFICIE:
		return
	for h in juego.huellas:
		if h.id in _huellas_vistas or h.edad > 18.0:
			continue
		var alcance := 6.5 if h.hondas else 4.5
		if not _ve_punto(h.pos, true, alcance):
			continue
		_huellas_vistas[h.id] = true
		juego.hud.aviso("Un soldado vio huellas en el barro y las sigue.", 3.0)
		_investigar(h.pos, true)
		return


## ¿Ve el punto p (en el suelo de su capa)? Cono, alcance y muros.
func _ve_punto(p: Vector3, bajo: bool, alcance: float) -> bool:
	var a := Vector2(global_position.x, global_position.z)
	var b := Vector2(p.x, p.z)
	var d := a.distance_to(b)
	if d > alcance:
		return false
	if d > 0.7 and absf(angle_difference(mirada, atan2(b.y - a.y, b.x - a.x))) > FOV * 0.5:
		return false
	var celda_p := Mision.mundo_a_celda(p)
	if capa_guardia == Mision.Capa.AZOTEA:
		return celda_p.z == Mision.Capa.AZOTEA or not juego.mision.techada(celda_p.x, celda_p.y)
	if celda_p.z != Mision.Capa.SUPERFICIE:
		return false
	return Geometria.visible(juego.mision, Mision.Capa.SUPERFICIE, a, b, bajo)


## Con la alarma dada: ¿sigue viendo a `c`? (sin el disfraz si ya lo "quemaron").
func ve_a(c: Comando, en_alarma := false) -> bool:
	if c.escondido() or c.capa() == Mision.Capa.SUBSUELO:
		return false
	if capa_guardia == Mision.Capa.SUPERFICIE and c.capa() == Mision.Capa.AZOTEA:
		return false
	var alcance := (ALCANCE * 1.25) if en_alarma else ALCANCE
	if c.agachado and not en_alarma:
		alcance = CERCA
	if c.tendido:
		alcance = CERCA * (0.8 if en_alarma else 0.55)
	if c.bote:
		alcance = c.bote.alcance(alcance)
	return _ve_punto(c.global_position, c.agachado or c.bote != null, alcance)


## 0 si no lo ve; si lo ve, qué tan rápido se alarma (más cerca, más rápido).
func factor_vision(c: Comando) -> float:
	var cc := c.celda()
	if cc.z == Mision.Capa.SUBSUELO or c.escondido():
		return 0.0
	if capa_guardia == Mision.Capa.SUPERFICIE and cc.z == Mision.Capa.AZOTEA and not c.colgado():
		return 0.0
	if juego.disfrazado(c, self) and c.accion != "apagar":
		return 0.0
	var a := Vector2(global_position.x, global_position.z)
	var b := Vector2(c.global_position.x, c.global_position.z)
	var d := a.distance_to(b)
	var limite := CERCA if c.agachado else ALCANCE
	if c.tendido:
		limite = CERCA * 0.55   # cuerpo a tierra solo lo descubren casi encima
	if c.colgado() and capa_guardia == Mision.Capa.SUPERFICIE:
		limite = CERCA          # nadie mira para arriba, salvo que lo tenga casi encima
	if c.bote:
		limite = c.bote.alcance(limite)
	# la luz manda: en la oscuridad ven menos lejos y dudan más
	var luz: float = juego.luz_en(c.global_position)
	limite *= Luces.alcance(luz) * juego.clima.tapa_vista()
	if juego.alarma_activa:
		limite *= 1.2
	if borracho > 0.0:
		limite *= 0.55
	if d > limite:
		return 0.0
	if d > 0.7:
		var dif := angle_difference(mirada, atan2(b.y - a.y, b.x - a.x))
		if absf(dif) > FOV * 0.5:
			return 0.0
	var m: Mision = juego.mision
	if capa_guardia == Mision.Capa.AZOTEA:
		if cc.z == Mision.Capa.SUPERFICIE and m.techada(cc.x, cc.y):
			return 0.0
	elif not Geometria.visible(m, Mision.Capa.SUPERFICIE, a, b, c.agachado or c.bote != null):
		return 0.0
	var f := (2.4 if d < CERCA else 1.1) * Luces.rapidez(luz)
	if (c.corriendo or (c.bote and c.bote.corriendo)) and c.moviendose():
		f *= 1.4
	if c.cargando:
		f *= 1.5
	if c.tendido:
		f *= 0.6
	if c.accion == "apagar" and juego.disfrazado(c, self):
		f *= 0.5   # un aguatero en un farol: raro, pero primero dudan
	return f


func _pasos(delta: float, se_movio: bool) -> void:
	if not se_movio:
		return
	_t_paso -= delta
	if _t_paso <= 0.0:
		_t_paso = 0.4 if estado == Estado.BUSCAR or estado == Estado.ALARMA else 0.62
		juego.sonido.efecto("paso_%d" % randi_range(1, 4), global_position, -9.0, 0.12)
		if not juego.clima.escampa and capa_guardia == Mision.Capa.SUPERFICIE and not juego.mision.techada(celda().x, celda().y):
			juego.efectos.salpicar(global_position, 0.8)


func ocupa_lugar() -> bool:
	return visible and activo()


func perfil_nav() -> String:
	return perfil


func _animar(se_movio: bool) -> void:
	if _anim_actual == "Disparo" and anim.is_playing() and not se_movio:
		return
	if se_movio:
		if estado == Estado.BUSCAR or estado == Estado.ALARMA:
			animar("Trote_Loop", ritmo("Trote"))
		else:
			animar("Marcha_Loop", ritmo("Marcha"))
	elif estado == Estado.ALARMA:
		var va := DURA_RECARGA + 0.25 - t_recarga      # cuánto hace que empezó a cargar
		if t_apuntar > 0.0:
			animar("Apuntar_Loop")
		elif t_recarga > 0.3 and va >= 0.0:
			if _anim_actual != "Recargar":
				reproducir("Recargar", 0.2)
				anim.seek(va)
		elif _anim_actual != "Recargar" or not anim.is_playing():
			animar("Listo_Loop")
	elif estado == Estado.BUSCAR or estado == Estado.SOSPECHA:
		animar("Listo_Loop")
	elif estado == Estado.DISTRAIDO:
		animar("Beber_Loop" if _t_cana >= 0.0 else "Charla_Loop")
	elif estado == Estado.SENUELO and _consumiendo:
		animar("Beber_Loop" if _senuelo.get("tipo", "") == "ginebra" else "Charla_Loop", 0.9)
	else:
		animar("Firme_Loop")


func _actualizar_indicador() -> void:
	match estado:
		Estado.ALARMA:
			indicador.text = "!"
			indicador.modulate = Color(1, 0.2, 0.15)
		Estado.BUSCAR:
			indicador.text = "!?"
			indicador.modulate = Color(1, 0.45, 0.2)
		Estado.SOSPECHA:
			indicador.text = "?" if alerta < 0.7 else "?!"
			indicador.modulate = Color(1, 0.85 - alerta * 0.6, 0.2)
		Estado.INVESTIGAR:
			indicador.text = "?"
			indicador.modulate = Color(1, 0.85, 0.2)
		Estado.DISTRAIDO, Estado.SENUELO, Estado.SIGUE:
			indicador.text = "~"
			indicador.modulate = Color(0.6, 0.75, 1.0)
		_:
			indicador.text = "?" if alerta > 0.05 else ""
			indicador.modulate = Color(1, 0.9, 0.4, clampf(alerta * 3.0, 0.0, 1.0))


func color_cono() -> Color:
	match estado:
		Estado.ALARMA:
			return Color(0.85, 0.15, 0.12)
		Estado.BUSCAR:
			return Color(0.92, 0.42, 0.18)
		Estado.SOSPECHA, Estado.INVESTIGAR:
			return Color(0.95, 0.72, 0.2)
		Estado.DISTRAIDO, Estado.SENUELO, Estado.SIGUE:
			return Color(0.55, 0.7, 0.95)
	var base := Color(0.62, 0.5, 0.86) if oficial else Color(0.52, 0.86, 0.42)
	return base.lerp(Color(0.95, 0.72, 0.2), clampf(alerta * 2.0, 0.0, 1.0))


func texto_estado() -> String:
	match estado:
		Estado.INCONSCIENTE:
			return ("Dormido por la caña · despierta en %d s" if dormido else "Inconsciente · despierta en %d s") % ceili(t_inconsciente)
		Estado.ATADO:
			return "Atado y amordazado"
		Estado.ALARMA:
			return "¡Alarma! Apunta a quien ve"
		Estado.BUSCAR:
			return "Buscando"
		Estado.SOSPECHA:
			return "Sospecha"
		Estado.INVESTIGAR:
			return "Fue a ver un ruido"
		Estado.DISTRAIDO:
			return "Tomando caña" if _t_cana >= 0.0 else "Distraído"
		Estado.SIGUE:
			return "Sigue a Rufina · se cansa en %d s" % ceili(TIEMPO_SEGUIR - t_estado)
		Estado.SENUELO:
			if not _consumiendo:
				return "Va a buscar %s" % ("el tabaco" if _senuelo.get("tipo", "") == "tabaco" else "la ginebra")
			return "Fumando · no ve nada" if _senuelo.get("tipo", "") == "tabaco" else "Tomando ginebra"
	var base_txt := "De ronda" if datos.tipo == "patrulla" else "De guardia"
	if borracho > 0.0:
		return base_txt + " · borracho, ve y oye poco (%d s)" % ceili(borracho)
	return base_txt


# ------------------------------------------------------------------ guardado
func estado_guardado() -> Dictionary:
	return {"id": id, "pos": [global_position.x, global_position.y, global_position.z], "estado": estado,
			"mirada": mirada, "punto": punto, "alerta": alerta, "t_inc": t_inconsciente,
			"escondido": [escondido_en.x, escondido_en.y], "foco": [foco.x, foco.y, foco.z],
			"bolsillo": bolsillo.duplicate(), "revisado": revisado, "borracho": borracho,
			"ausente": t_ausente, "extrañado": extrañado, "dormido": dormido, "escuchado": escuchado}


func restaurar(e: Dictionary) -> void:
	global_position = Vector3(e.pos[0], e.pos[1], e.pos[2])
	mirada = e.mirada
	punto = int(e.punto)
	alerta = e.alerta
	foco = Vector3(e.foco[0], e.foco[1], e.foco[2])
	escondido_en = Vector2i(int(e.escondido[0]), int(e.escondido[1]))
	bolsillo = e.get("bolsillo", bolsillo).duplicate()
	revisado = e.get("revisado", false)
	borracho = e.get("borracho", 0.0)
	escuchado = e.get("escuchado", false)
	_senuelo = {}
	_consumiendo = false
	var est := int(e.estado)
	detener()
	match est:
		Estado.INCONSCIENTE:
			noquear()
			dormido = e.get("dormido", false)
			t_inconsciente = e.t_inc
		Estado.ATADO:
			noquear()
			atar()
		Estado.ALARMA, Estado.BUSCAR:
			_empezar_busqueda(foco)
		_:
			estado = Estado.RUTINA
	if escondido_en.x >= 0:
		visible = false
	t_ausente = e.get("ausente", 0.0)
	extrañado = e.get("extrañado", false)
