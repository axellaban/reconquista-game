class_name Guion
extends RefCounted
## Lo propio de cada misión: qué se pide, cómo se presenta, qué enseña la guía, cuándo se gana y cómo termina.
## juego.gd pone el mundo y las reglas; el guion cuenta esta historia.

var juego: Node


static func de(mision: String) -> Guion:
	match mision:
		"el_rio":
			return GuionRio.new()
		"la_defensa":
			return GuionDefensa.new()
	return GuionMinas.new()


func nombre() -> String:
	return ""


## Lugar y momento, para el encabezado.
func bajada() -> String:
	return ""


## [[texto, función que dice si está cumplido]]
func objetivos() -> Array:
	return []


## [voz, centro, tamaño, giro, subsuelo, inclinación]
func planos_intro() -> Array:
	return []


## Lo que se ve de fondo en el título: [desde, hasta], cada uno [centro, tamaño, giro, inclinación].
func planos_titulo() -> Array:
	return [[Vector3(18, 0, 13), 8.8, 87.0, -12.5], [Vector3(12, 0, 13), 7.6, 85.0, -10.0]]


func de_dia() -> bool:
	return false


## Lo que rodea al nivel y es propio de esta misión (el río, los barcos, las banderas).
func armar_mundo() -> void:
	pass


## Hasta dónde se puede llevar la vista y dónde arranca.
func limites() -> Rect2:
	return Rect2(-4, -14, juego.mision.ancho + 20, juego.mision.alto + 16)


func centro_inicio() -> Vector3:
	return Vector3(15, 0, 15)


## Qué suena mientras se juega.
func musica() -> String:
	return "noche"


func ambiente() -> String:
	return "ambiente_noche"


func voz_derrota(motivo: String) -> String:
	return "derrota" if motivo == "mina" else "capturado"


func titulo_derrota(_motivo: String) -> String:
	return "¡Los atraparon!"


func voces_inicio() -> Array:
	return []


## Los soldados que hay esta vez: la misión anterior puede sumar o sacar alguno.
func dotacion(guardias: Array) -> Array:
	return guardias


## Lo que se puede tocar y es propio de la misión: {nodo, celda, texto, anim, dura, haciendo, puede, hacer}.
func cosas() -> Array:
	return []


## ¿Le creen el disfraz a esa distancia? (null: cualquiera)
func disfraz_sirve(_g: Guardia, _c: Comando) -> bool:
	return true


## ¿Está en su refugio? La casa alquilada es de todos; Rufina además tiene la suya.
func en_casa(c: Comando) -> bool:
	return juego.mision.en_inicio(c.celda())


## A cuánto está la orilla de `p`: positivo en el agua.
func a_la_orilla(_p: Vector3) -> float:
	return 8.0


## ¿Se anda por las azoteas y el sótano?
func hay_pisos() -> bool:
	return true


func hay_campanas() -> bool:
	return true


## ¿Hay varias cuadras a los dos lados de una calle? (cada vereda se corta entera)
func manzanas_en_fila() -> bool:
	return false


## ¿Hay soldados que buscan, conos y alarma? En la defensa manda la batalla.
func hay_sigilo() -> bool:
	return true


## Qué nivel conviene mirar con ese comando elegido.
func nivel_para(c: Comando) -> int:
	return c.capa()


## El giro de la cámara cuando se empieza sin pasar por el plan.
func giro_inicio() -> float:
	return 45.0


## Botones propios de la misión para ese comando (vacío: los de siempre).
func habilidades(_c: Comando) -> Array:
	return []


## Una habilidad que en esta misión hace otra cosa: el motivo por el que no se puede (o vacío); null si es la de siempre.
func usar_habilidad(_nombre: String, _c: Comando) -> Variant:
	return null


## Cada plano de la presentación, al entrar (y con "" cuando termina): para poner en escena lo que cuenta la voz.
func entra_plano(_clave: String) -> void:
	pass


## Una tecla propia de la misión. Devuelve true si la usó.
func tecla(_k: int) -> bool:
	return false


## Lo que hay bajo el cursor y es de esta misión, antes que cualquier otra cosa.
func cosa_en(_pos: Vector2) -> Dictionary:
	return {}


## Estalló algo en la calle. Devuelve true si el guion ya resolvió a quién le pega.
func estallo(_pos: Vector3, _radio: float) -> bool:
	return false


func piedra_cayo(_donde: Vector3) -> void:
	pass


func hay_lluvia() -> bool:
	return true


## Lo que se cuenta en la pantalla final: [[nombre, valor]] (vacío: la tabla de siempre).
func balance() -> Array:
	return []


func mencion() -> String:
	return ""


## Vacío si se puede guardar ahora; si no, por qué.
func puede_guardar() -> String:
	return ""


## El cartel del refugio en el piso.
func rotulo_refugio() -> String:
	return "casa alquilada"


## Cómo se dice que alguien está ahí.
func lugar_refugio() -> String:
	return "en la casa"


## La luz de la que hay que cuidarse, para la ayuda del plano.
func consejo_plano() -> String:
	return "A la luz de un farol te ven de lejos. A oscuras, la mitad. Benito los apaga (L), una piedra los rompe y el sereno los vuelve a encender."


## Adónde hay que ir ahora, para el mapita (coordenadas del mapa).
func meta() -> Rect2:
	return Rect2()


## Nombres sobre el plano: [texto, x, y, tamaño, fuerza]
func rotulos_plano() -> Array:
	return []


func titulo_plano() -> String:
	return ""


## Lo que hay que saber del plan, dibujado sobre el plano.
func dibujar_plano(_p: Plano) -> void:
	pass


func plano_briefing() -> Array:
	return [Vector3(13, 0, 16), 22.0, 45.0]


func resumen() -> String:
	return ""


## [[ícono, texto]]
func consignas() -> Array:
	return []


## Pasos de la guía: {titulo, texto, marca: Callable -> Vector3 o null, listo: Callable -> bool, quien}
func pasos_guia() -> Array:
	return []


func al_empezar() -> void:
	pass


## Una vez por cuadro mientras se juega. Devuelve true cuando se ganó.
func cumplida(_delta: float) -> bool:
	return false


## {salidas: [celda, celda], rondas: [[{celda, espera}…], …], aviso}
func refuerzos() -> Dictionary:
	return {}


## [nombre, qué pide, cumplido]
func desafios() -> Array:
	return []


func estrellas() -> int:
	var s: Dictionary = juego.stats
	var e := 3
	if s.alarmas > 0:
		e -= 1
	if juego.veces_oido > 3 or s.heridas > 0 or juego.t_juego > 480.0:
		e -= 1
	return maxi(e, 1)


func rangos() -> Array:
	return ["", "Vecino con agallas", "Vecino con agallas", "Vecino con agallas"]


func titulo_victoria() -> String:
	return "Misión cumplida"


func texto_final() -> String:
	return ""


func texto_derrota(_motivo: String) -> String:
	return ""


## La cinemática del final (la llama juego con la cámara ya bloqueada).
func final() -> void:
	pass


## Lo que esta partida le deja a la que sigue.
func consecuencias() -> Dictionary:
	return {}


func guardado() -> Dictionary:
	return {}


func restaurar(_d: Dictionary) -> void:
	pass
