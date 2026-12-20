class_name Geometria
extends RefCounted
## Utilidades de grilla: líneas y línea de visión.


## Línea 4-conexa (sin diagonales) de `a` a `b`, incluyendo ambos extremos.
static func linea_4(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	# "walk grid" de Red Blob Games: avanza un solo eje por paso, sin diagonales
	var puntos: Array[Vector2i] = [a]
	var nx := absi(b.x - a.x)
	var ny := absi(b.y - a.y)
	var sx := 1 if b.x > a.x else -1
	var sy := 1 if b.y > a.y else -1
	var p := a
	var ix := 0
	var iy := 0
	while ix < nx or iy < ny:
		var fx := (0.5 + ix) / nx if nx > 0 else INF
		var fy := (0.5 + iy) / ny if ny > 0 else INF
		if fx < fy:
			p.x += sx
			ix += 1
		else:
			p.y += sy
			iy += 1
		puntos.append(p)
	return puntos


## Línea de visión en una capa de la misión entre dos puntos del plano XZ.
## `baja` indica si cuenta la cobertura baja (carretas, barriles) porque el blanco va agachado.
static func visible(m: Mision, capa: int, desde: Vector2, hasta: Vector2, baja: bool) -> bool:
	var dist := desde.distance_to(hasta)
	var pasos := int(ceil(dist / 0.25))
	var celda_destino := Vector2i(floori(hasta.x), floori(hasta.y))
	var celda_origen := Vector2i(floori(desde.x), floori(desde.y))
	for i in range(1, pasos):
		var p := desde.lerp(hasta, float(i) / pasos)
		var c := Vector2i(floori(p.x), floori(p.y))
		if c == celda_destino or c == celda_origen:
			continue
		if m.bloquea_vision(capa, c.x, c.y):
			return false
		if baja and capa == Mision.Capa.SUPERFICIE and m.cobertura_baja(c.x, c.y):
			return false
	return true
