class_name Letra
extends RefCounted
## Las letras del juego: Archivo (Omnibus-Type, Buenos Aires; licencia OFL), una sola familia variable.
## Ancha y negra para títulos, normal para todo lo que se lee jugando, cursiva para la narración.

const _RECTA := preload("res://assets/fuentes/Archivo.ttf")
const _CURSIVA := preload("res://assets/fuentes/Archivo-Italic.ttf")
static var _hechas := {}


## Números alineados y del mismo ancho: los relojes y contadores no bailan.
static func _variante(f: Font, peso: int, ancho := 100, espacio := 0) -> Font:
	var clave := "%d|%d|%d|%d" % [f.get_instance_id(), peso, ancho, espacio]
	if not _hechas.has(clave):
		var v := FontVariation.new()
		v.base_font = f
		var ts := TextServerManager.get_primary_interface()
		v.opentype_features = {ts.name_to_tag("lnum"): 1, ts.name_to_tag("tnum"): 1, ts.name_to_tag("kern"): 1}
		v.variation_opentype = {ts.name_to_tag("wght"): peso, ts.name_to_tag("wdth"): ancho}
		v.spacing_glyph = espacio
		v.spacing_space = 1 + espacio      # con el interletrado parejo, las palabras chicas se pegaban
		_hechas[clave] = v
	return _hechas[clave]


static func titulo(espacio := 0) -> Font:
	return _variante(_RECTA, 780, 116, espacio)


## Rótulos chicos en mayúsculas, bien separados.
static func rotulo() -> Font:
	return _variante(_RECTA, 680, 108, 2)


static func texto() -> Font:
	return _variante(_RECTA, 450)


static func negrita() -> Font:
	return _variante(_RECTA, 660)


static func cursiva() -> Font:
	return _variante(_CURSIVA, 430)


## Narración y citas.
static func libro() -> Font:
	return _variante(_CURSIVA, 480, 104)
