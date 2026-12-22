class_name Estrellas
extends Control
## Las tres estrellas del final, dibujadas: ninguna letra las trae y en el navegador no hay fuente de respaldo.

var ganadas := 0


static func crear(n: int) -> Estrellas:
	var e := Estrellas.new()
	e.ganadas = n
	e.custom_minimum_size = Vector2(174, 56)
	e.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return e


func _draw() -> void:
	for i in 3:
		var grande := 27.0 if i == 1 else 23.0
		var c := Vector2(29 + i * 58, 32 if i != 1 else 28)
		var pts := PackedVector2Array()
		for k in 10:
			var a := -PI * 0.5 + TAU * k / 10.0
			pts.append(c + Vector2(cos(a), sin(a)) * grande * (1.0 if k % 2 == 0 else 0.44))
		var tiene := i < ganadas
		if tiene:
			var sombra := pts.duplicate()
			for k in 10:
				sombra[k] += Vector2(0, 3)
			draw_colored_polygon(sombra, Color(0, 0, 0, 0.35))
		draw_colored_polygon(pts, Ui.ACENTO if tiene else Color(1, 1, 1, 0.10))
