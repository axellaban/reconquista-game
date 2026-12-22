class_name Guion
extends RefCounted
## Lo propio de cada misión: qué se pide, cómo se presenta, qué enseña la guía, cuándo se gana y cómo termina.
## juego.gd pone el mundo y las reglas; el guion cuenta esta historia.

var juego: Node


static func de(mision: String) -> Guion:
	var g: Guion = GuionRio.new() if mision == "el_rio" else GuionMinas.new()
	return g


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
