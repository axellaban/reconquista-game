extends SceneTree
## Mira solo el estallido final:  godot --path . --write-movie /tmp/f/f.png --fixed-fps 5 --script res://tests/final.gd
var juego: Node
var t := 0.0
var paso := 0


func _initialize() -> void:
	juego = load("res://escenas/principal.tscn").instantiate()
	root.add_child(juego)
	juego.cursor_activo = false


func _process(d: float) -> bool:
	t += d
	if paso == 0 and t > 0.5:
		paso = 1
		juego.hud.modo_cine(true)
		juego.terminado = true
		juego.fase = "final"
		juego.camara.bloqueada = true
		juego._amanecer()
		juego.camara.plano(Vector3(10.6, 0, 7.6), 18.0, 55.0, 0.0)
	if paso == 1 and t > 2.9:
		paso = 2
		juego._volar_la_cuadra()
	return t > 8.6
