class_name Sonido
extends Node
## Todo el audio del juego: efectos posicionales, voces con subtítulos, ambiente
## que cambia entre superficie y subsuelo, y música con fundidos.
## Los archivos salen de ElevenLabs (audio/generar_audio.py) normalizados a OGG.

signal subtitulo(quien: String, texto: String, duracion: float)

const BUSES := ["Musica", "Efectos", "Voces", "Ambiente"]
const NOMBRES := {
	"narrador": "", "bautista": "Bautista", "benito": "Benito", "rufina": "Rufina", "sereno": "El sereno",
	"ingles": "Soldado inglés",
}
## Texto de cada voz (para subtítulos). Las de los guardias llevan traducción.
const TEXTOS := {
	"intro_1": "Buenos Aires, julio de 1806. Hace tres semanas que la bandera inglesa flamea sobre el Fuerte.",
	"intro_2": "El virrey huyó a Córdoba. Mil seiscientos casacas rojas duermen en la ciudad.",
	"intro_3": "Pero no todos juraron obediencia al rey Jorge. Con la plata de don Martín de Álzaga, unos pocos vecinos alquilan casas frente a los cuarteles… y cavan.",
	"intro_4": "Esta noche, frente a la Ranchería, Bautista el pocero baja al sótano con su pala. Benito, el aguatero, le cuida la calle.",
	"intro_5": "Que no los vean. Que no los oigan. Y cuando suenen las campanas… a cavar.",
	"final_1": "Esa noche nadie oyó nada. La pólvora quedó esperando bajo el muro de la Ranchería.",
	"final_1_techo": "Esa noche nadie miró para arriba. La pólvora bajó por la claraboya, despacio, entre los ronquidos.",
	"final_1_carro": "Esa noche el agua llegó como siempre. Nadie preguntó por qué el carro pesaba tanto.",
	"n_carro": "Agua fresca para los señores… Que les aproveche.",
	"final_2": "Al alba del 12 de agosto, cuando las tropas de Liniers entraron a la ciudad, las campanas tocaron a rebato. Era la señal.",
	"derrota": "Sonaron los tambores en la Ranchería. Esa noche, la ciudad perdió una mina… y dos valientes.",
	"b_inicio": "Treinta varas hasta la cuadra de los ingleses. Si me oyen, estamos fritos.",
	"b_cavar": "Vamos, despacito…",
	"b_ok_1": "Voy.", "b_ok_2": "Ahí voy.", "b_ok_3": "Bueno.",
	"b_campanas": "¡Las campanas! Ahora, que no se oye nada.",
	"b_objetivo": "Estoy debajo. Se los oye roncar.",
	"b_polvora": "Listo el barril. Nos vamos.",
	"b_quieto": "Shh… arriba hay uno.",
	"n_inicio": "Yo te cuido la calle. Un aguatero no le llama la atención a nadie.",
	"n_ok_1": "Ya voy.", "n_ok_2": "Dale.", "n_ok_3": "Vamos.",
	"n_aviso": "¡Pará, Bautista! Viene uno.",
	"n_agua": "¿Agüita fresca, mister? Del río, recién sacada.",
	"s_hora_1": "¡Las once han dado… y garuando!",
	"s_hora_2": "¡Ave María Purísima! ¡Las doce han dado… y sereno!",
	"s_hora_3": "¡La una ha dado… y nublado!",
	"s_quien": "¿Quién anda ahí? ¡Guardia! ¡Guardia!",
	"oye_1": "What was that? · ¿Qué fue eso?", "oye_2": "Did you hear that? · ¿Oíste eso?",
	"oye_3": "Hm? Who's there? · ¿Hm? ¿Quién anda?",
	"nada_1": "Must've been rats. · Habrán sido ratas.", "nada_2": "Bloody dogs. · Malditos perros.",
	"nada_3": "Nothing. Just this cursed town. · Nada. Este pueblo maldito.",
	"sospecha_1": "Who goes there? · ¿Quién vive?", "sospecha_2": "Halt! Show yourself! · ¡Alto! ¡Muéstrese!",
	"alarma_1": "Alarm! Alarm! · ¡Alarma!", "alarma_2": "Spies! To arms! · ¡Espías! ¡A las armas!",
	"mina_1": "Someone's digging under here! Alarm! · ¡Alguien cava acá abajo! ¡Alarma!",
	"cuerpo_1": "Man down! Sound the alarm! · ¡Un hombre caído! ¡Den la alarma!",
	"cuerpo_2": "Wake up, man! Who did this to you? · ¡Despertá! ¿Quién te hizo esto?",
	"fuego_1": "There he is! Fire! · ¡Ahí está! ¡Fuego!", "fuego_2": "Halt, or I shoot! · ¡Alto, o disparo!",
	"buscar_1": "Search every doorway! · ¡Revisen cada portal!", "buscar_2": "They can't have gone far. · No pueden haber ido lejos.",
	"despierta_1": "Ugh... my head... Intruders! Alarm! · Ay... mi cabeza... ¡Intrusos! ¡Alarma!",
	"calma_1": "Stand down, lads. But keep your eyes open. · Descansen, muchachos. Pero ojos abiertos.",
	"aguatero_1": "You there, water boy! Stop right there! · ¡Vos, aguatero! ¡Quieto ahí!",
	"capturado": "Los soldados los rodearon. La casa alquilada quedó expuesta, y con ella, el plan de las minas.",
	"b_golpe_1": "A dormir, inglés.", "b_golpe_2": "Shh... tranquilo.", "b_cargar": "Pesa como un ternero.",
	"b_herido": "¡Me dieron! ¡Sigo de pie!", "b_esconder": "Acá no me ve nadie.",
	"intro_6": "En la esquina, Rufina atiende su pulpería. Los ingleses le toman la caña… y le cuentan todo.",
	"r_inicio": "De la puerta para acá mando yo. Los ingleses vienen solos: les gusta la caña.",
	"r_ok_1": "Voy.",
	"r_ok_2": "Ya salgo.",
	"r_ok_3": "Bueno, bueno.",
	"r_llamar_1": "¡Eh, soldado! Venga, que la casa convida.",
	"r_llamar_2": "Psst… Míster. ¿No tiene sed?",
	"r_cana_1": "Tome, tome. Es de la buena.",
	"r_cana_2": "Un traguito, para el frío.",
	"r_escucha": "Hablan delante mío como si fuera un mueble.",
	"r_atar_1": "Y de acá no se me mueve.",
	"n_atar_1": "Bien atadito, y calladito.", "n_atar_2": "Quieto, que es por tu bien.",
	"n_herido": "¡Ay! ¡Me rozó!", "n_sena": "Cuando des la seña, vamos.", "n_esconder": "Me meto acá.",
	"def_1": "5 de julio de 1807. Los ingleses volvieron, y son más de ocho mil. Avanzan en columnas, por calles paralelas, con los mosquetes descargados.",
	"def_2": "Una de esas calles pasa por la puerta de Rufina. Dos cuadras más allá está la plaza.",
	"def_3": "Esta vez nadie los espera en la oscuridad. Los esperan en las azoteas, con tejas, con cascotes y con agua hirviendo.",
	"def_4": "Falta poco para que amanezca. Lo que no esté hecho para entonces, no se hace más.",
	"dr_inicio": "Los vecinos suben si se los pide alguien que conocen. Dejámelos a mí.",
	"db_inicio": "Yo abro la calle. Que alguien me dé una mano con la tierra.",
	"dn_inicio": "Y yo pongo el agua. Pero esta vez no es para tomar.",
	"db_zanja": "Listo el pozo. El que entra, sale en cuatro patas.",
	"db_mina": "Queda enterrada. Cuando estén arriba, avisen.",
	"dn_caldero": "Va a hervir. No se arrimen al borde.",
	"dr_vecinos": "Ya suben. Dicen que hace un año que juntan cascotes.",
	"dn_vienen": "¡Ahí vienen! ¡Todos arriba!",
	"dn_norte": "¡Por el norte! ¡Vienen por el norte!",
	"dr_dos": "¡Vienen por los dos lados! ¡No aflojen!",
	"dr_adentro_1": "¡Por acá, muchachos! ¡Adentro, que los matan!",
	"dr_adentro_2": "¡Míster, míster! ¡Entre, que acá no tiran!",
	"db_barricada": "¡Pasaron la barricada!",
	"dn_viva": "¡Se rinden! ¡Se rinden todos! ¡Viva Buenos Aires!",
	"di_adelante": "Column, forward! Do not stop to fire!",
	"di_cargar": "They're on the rooftops! Load! Load!",
	"di_oficial": "The captain's down! The captain's down!",
	"di_rendicion": "Enough! Quarter! We surrender!",
	"di_atras": "Fall back! Back to the Retiro!",
	"def_final_1": "Por esa calle no pasó nadie. Los que venían a tomar la plaza terminaron sentados en el cordón de la vereda.",
	"def_final_1b": "Algunos llegaron a la plaza. No les alcanzó. Al mediodía estaban rodeados.",
	"def_final_2": "Dos días después, el general Whitelocke firmó la capitulación. En San Telmo, cuentan, una pulpera entregó once prisioneros. El número doce se casó con su hija.",
	"def_final_3": "Buenos Aires se había defendido sola. Y ya no se iba a olvidar.",
	"def_derrota": "La columna llegó a la plaza. Detrás de ella, entraron las demás.",
	"rio_1": "Agosto de 1806. La escuadra inglesa cierra el Río de la Plata. Del otro lado, en Colonia, Liniers junta gente y barcos.",
	"rio_2": "Los ingleses se hablan con banderas. En la casilla de la playa guardan el libro que dice qué significa cada una.",
	"rio_3": "Una sumaca espera fondeada, con las velas bajas. Si el libro llega a bordo, la flotilla cruza como si fuera inglesa.",
	"rio_4": "Bautista nunca vio el río tan cerca. Benito lo conoce desde chico: todas las mañanas le saca el agua.",
	"rio_final_sena": "Las banderas inglesas les abrieron el paso. El bote cruzó entre las lanchas, y nadie preguntó nada.",
	"rio_final_juncos": "Lo que se vio desde la playa fue un juncal moviéndose con el viento. Nada más.",
	"rio_final_abierto": "Cruzaron por el medio del río, a remo limpio. A veces, lo que está a la vista es lo que nadie mira.",
	"rio_final_2": "El 4 de agosto, con sudestada, la flotilla de Liniers pasó frente a los ingleses y desembarcó en Las Conchas. Buenos Aires ya no estaba sola.",
	"capturado_rio": "Los rodearon en la arena, con el bote a la vista. El libro volvió a su mesa, y la flotilla siguió esperando.",
	"rn_inicio": "El río está planchado. Vos remá, que yo te digo por dónde.", "rb_inicio": "Prefiero abajo de la tierra… pero vamos.",
	"rn_libro": "Acá está. Pesa como un ladrillo.", "rb_libro": "Tiene plomo en las tapas. Por si hay que tirarlo.",
	"rn_sena": "Volvé a tu barco, inglés… que te llaman.", "rb_sena": "A tu barco, inglés, que te están llamando.",
	"agua_1": "Water? Aye, go on then. · ¿Agua? Bueno, dale.", "agua_2": "Cheers, lad. · Gracias, muchacho.",
}

var volumen := {"Musica": 0.8, "Efectos": 1.0, "Voces": 1.0, "Ambiente": 0.9}
var juego_ambiente := "ambiente_noche"
var _cache := {}
var _musica: AudioStreamPlayer
var _musica_sale: AudioStreamPlayer
var _amb_sup: AudioStreamPlayer
var _amb_sub: AudioStreamPlayer
var _voz: AudioStreamPlayer
var _cola_voces: Array = []
var _t_voz := 0.0
var subsuelo := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b in BUSES:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
	# el subsuelo suena apagado: un filtro pasa-bajos en Efectos cuando se mira abajo
	var filtro := AudioEffectLowPassFilter.new()
	filtro.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Efectos"), filtro)
	_musica = _jugador("Musica")
	_musica_sale = _jugador("Musica")
	_amb_sup = _jugador("Ambiente")
	_amb_sub = _jugador("Ambiente")
	_voz = _jugador("Voces")
	_aplicar_volumenes()


func _jugador(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


func cargar(ruta: String, bucle := false) -> AudioStream:
	if _cache.has(ruta):
		return _cache[ruta]
	var s: AudioStream = load(ruta) if ResourceLoader.exists(ruta) else null
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = bucle
	_cache[ruta] = s
	return s


func fijar_volumen(bus: String, v: float) -> void:
	volumen[bus] = v
	_aplicar_volumenes()


func _aplicar_volumenes() -> void:
	for b in volumen:
		var i := AudioServer.get_bus_index(b)
		if i >= 0:
			AudioServer.set_bus_volume_db(i, linear_to_db(maxf(volumen[b], 0.0001)))


# ------------------------------------------------------------------ efectos
## Efecto en el mundo (con posición) o de interfaz (pos = null).
func efecto(nombre: String, pos: Variant = null, db := 0.0, tono := 0.08, padre: Node = null) -> void:
	var s := cargar("res://assets/audio/sfx/%s.ogg" % nombre)
	if s == null:
		return
	var p: Node
	if pos == null:
		var p2 := AudioStreamPlayer.new()
		p2.stream = s
		p2.volume_db = db
		p2.pitch_scale = 1.0 + randf_range(-tono, tono)
		p2.bus = "Efectos"
		p = p2
	else:
		var p3 := AudioStreamPlayer3D.new()
		p3.stream = s
		p3.volume_db = db
		p3.pitch_scale = 1.0 + randf_range(-tono, tono)
		p3.bus = "Efectos"
		p3.unit_size = 9.0
		p3.max_distance = 48.0
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p3.position = pos
		p = p3
	(padre if padre else self).add_child(p)
	p.finished.connect(p.queue_free)
	p.call("play")


# ------------------------------------------------------------------ voces
## Encola una voz con su subtítulo. Devuelve la duración aproximada.
func voz(clave: String, quien: String, pos: Variant = null, urgente := false) -> float:
	var s := cargar("res://assets/audio/voces/%s.ogg" % clave)
	var texto: String = TEXTOS.get(clave.substr(3) if clave.begins_with("ga_") or clave.begins_with("gb_") else clave, "")
	var dur := s.get_length() if s else maxf(2.0, texto.length() * 0.062)          # sin grabar: el tiempo de leerlo
	if urgente:
		_cola_voces.clear()
		_voz.stop()
		_t_voz = 0.0
	if pos != null and s:
		# voz en el mundo (guardias, sereno): suena desde donde está
		var p := AudioStreamPlayer3D.new()
		p.stream = s
		p.bus = "Voces"
		p.unit_size = 12.0
		p.max_distance = 60.0
		p.position = pos
		add_child(p)
		p.finished.connect(p.queue_free)
		p.play()
		subtitulo.emit(NOMBRES.get(quien, quien), texto, dur + 0.6)
		return dur
	_cola_voces.append([s, NOMBRES.get(quien, quien), texto, dur])
	return dur + (_t_voz if not urgente else 0.0)


func hablando() -> bool:
	return _t_voz > 0.0 or not _cola_voces.is_empty()


func callar() -> void:
	_cola_voces.clear()
	_voz.stop()
	_t_voz = 0.0


# ------------------------------------------------------------------ música y ambiente
func musica(nombre: String, fundido := 2.0, db := 0.0) -> void:
	var s := cargar("res://assets/audio/musica/%s.ogg" % nombre, nombre != "victoria")
	if s == null or (_musica.stream == s and _musica.playing):
		return
	var viejo := _musica
	_musica = _musica_sale
	_musica_sale = viejo
	var tw := create_tween().set_parallel()
	if viejo.playing:
		tw.tween_property(viejo, "volume_db", -60.0, fundido)
	_musica.stream = s
	_musica.volume_db = -40.0
	_musica.play()
	tw.tween_property(_musica, "volume_db", db, fundido)
	tw.chain().tween_callback(viejo.stop)


func parar_musica(fundido := 2.0) -> void:
	var tw := create_tween()
	tw.tween_property(_musica, "volume_db", -60.0, fundido)
	tw.tween_callback(_musica.stop)


func ambiente() -> void:
	_amb_sup.stream = cargar("res://assets/audio/sfx/%s.ogg" % juego_ambiente, true)
	_amb_sub.stream = cargar("res://assets/audio/sfx/ambiente_subsuelo.ogg", true)
	_amb_sub.volume_db = -60.0
	_amb_sup.play()
	_amb_sub.play()


func _process(delta: float) -> void:
	# fundido entre el ambiente de la calle y el del túnel
	_amb_sup.volume_db = lerpf(0.0, -30.0, subsuelo)
	_amb_sub.volume_db = lerpf(-40.0, 2.0, subsuelo)
	var i := AudioServer.get_bus_index("Efectos")
	var f := AudioServer.get_bus_effect(i, 0) as AudioEffectLowPassFilter
	if f:
		f.cutoff_hz = lerpf(20000.0, 1600.0, subsuelo * 0.6)
	# cola de voces sin posición (diálogos y narración)
	_t_voz -= delta
	if _t_voz <= 0.0 and not _cola_voces.is_empty():
		var v: Array = _cola_voces.pop_front()
		if v[0]:
			_voz.stream = v[0]
			_voz.play()
		subtitulo.emit(v[1], v[2], v[3] + 0.5)
		_t_voz = v[3] + 0.35
