class_name Ajustes
extends RefCounted
## Lo que el juego recuerda entre una partida y otra: la guía ya vista, cómo salió cada misión y las preferencias.

const RUTA := "user://ajustes.cfg"
static var _c: ConfigFile


static func _archivo() -> ConfigFile:
	if _c == null:
		_c = ConfigFile.new()
		if not DisplayServer.get_name() == "headless":       # las pruebas arrancan siempre de cero
			_c.load(RUTA)
	return _c


static func leer(seccion: String, clave: String, si_no: Variant) -> Variant:
	return _archivo().get_value(seccion, clave, si_no)


static func guardar(seccion: String, clave: String, valor: Variant) -> void:
	_archivo().set_value(seccion, clave, valor)
	if DisplayServer.get_name() != "headless":
		_archivo().save(RUTA)


## {via, estrellas, alarmas} de una misión ganada, o vacío.
static func resultado(mision: String) -> Dictionary:
	return leer("campaña", mision, {})
