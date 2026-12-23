extends SceneTree
## La misión de la defensa. Variable PRUEBA: preparar, guardar, usar, rufina, perder o ganar (sin ella, todas).
##   RECONQUISTA_SIN_INTRO=1 godot --headless --path . --fixed-fps 30 --script res://tests/test_defensa.gd

var juego: Node
var fallas := 0
var bau: Comando
var ben: Comando
var ruf: Comando
var gd: GuionDefensa


func comprobar(cond: bool, texto: String) -> void:
	print("  ok   " if cond else "  FALLA ", texto)
	if not cond:
		fallas += 1


func _initialize() -> void:
	Engine.time_scale = 4.0
	_correr()


func _crear() -> void:
	if juego:
		juego.queue_free()
		await process_frame
	load("res://scripts/juego.gd").cual = "la_defensa"
	juego = load("res://escenas/principal.tscn").instantiate()
	root.add_child(juego)
	await _hasta(func(): return juego.empezado, 10.0)
	bau = juego.comandos[0]
	ben = juego.comandos[1]
	ruf = juego.comandos[2]
	gd = juego.guion


func _hasta(cond: Callable, max_s: float) -> bool:
	var t := 0.0
	while t < max_s:
		if cond.call():
			return true
		await process_frame
		t += 1.0 / 30.0
	return cond.call()


func _correr() -> void:
	var p := OS.get_environment("PRUEBA")
	for n in ["preparar", "guardar", "usar", "rufina", "perder", "ganar"]:
		if p.is_empty() or p == n:
			print("— ", n)
			await call("_" + n)
	print("RESULTADO: %d fallas" % fallas)
	quit(1 if fallas else 0)


func _preparar() -> void:
	await _crear()
	comprobar(gd.fase == "preparar" and gd.vista != null, "Se empieza preparando la calle, con su panel")
	var mal: Array = []
	for o in gd.obras:
		for c: Comando in juego.comandos:
			if c._mejor_parado(c.celda(), o._parados()) == null:
				mal.append([o.id, c.nombre])
	comprobar(mal.is_empty(), "Los tres llegan a las %d obras %s" % [gd.obras.size(), mal])
	comprobar(ben.ordenar_usar(gd.obra("m1").cosa) != "", "La mina solo la entierra Bautista")
	var z := gd.obra("z2")
	bau.ordenar_usar(z.cosa)
	await _hasta(func(): return z.avance > 0.1, 15.0)
	var antes := z.avance
	await create_timer(3.0).timeout
	var solo := z.avance - antes
	ben.ordenar_usar(z.cosa)
	await _hasta(func(): return ben.accion == "usar", 15.0)
	antes = z.avance
	await create_timer(3.0).timeout
	comprobar(z.lista() or z.avance - antes > solo * 1.3, "De a dos se cava más rápido (%.2f contra %.2f)" % [z.avance - antes, solo])
	await _hasta(z.lista, 30.0)
	comprobar(z.lista(), "La zanja queda hecha")
	var m: int = gd.materiales["madera"]
	ben.ordenar_usar(gd.obra("b2").cosa)
	await _hasta(gd.obra("b2").lista, 40.0)
	comprobar(gd.obra("b2").lista() and gd.materiales["madera"] == m - 2, "La barricada cuesta dos tablones")
	ruf.ordenar_usar(gd.obra("v5").cosa)
	await _hasta(gd.obra("v5").lista, 40.0)
	comprobar(gd.obra("v5").gente.size() == 2, "Rufina hace subir a dos vecinos")
	ben.ordenar_usar(gd.obra("c3").cosa)
	await _hasta(gd.obra("c3").lista, 60.0)
	comprobar(gd.obra("c3").lista() and gd.obra("c3").gente.size() == 1, "El caldero queda en la azotea con quien lo atienda")
	comprobar(not gd.obra("v5").orden().is_empty(), "Antes de la batalla no hay a quién tirarle")
	comprobar(not juego.nav.camino("pocero", Vector3i(20, 13, 0), Vector3i(44, 13, 0)).is_empty(), "Con zanja y barricada, por la vereda todavía se pasa")
	juego.seleccionar(bau)
	var ev := InputEventKey.new()
	ev.keycode = KEY_ENTER
	ev.physical_keycode = KEY_ENTER
	ev.pressed = true
	juego._unhandled_input(ev)
	comprobar(gd.fase == "combate", "Enter adelanta la batalla")


func _guardar() -> void:
	await _crear()
	gd.obra("z2").terminar()
	gd.obra("b1").avance = 0.5
	gd.obra("b1").pagada = true
	gd.obra("v3").terminar()
	gd.materiales["madera"] = 2
	gd.t_prep = 77.0
	var d: Dictionary = JSON.parse_string(JSON.stringify(gd.guardado()))
	comprobar(gd.puede_guardar().is_empty(), "Se puede guardar mientras se prepara")
	await _crear()
	gd.restaurar(d)
	comprobar(gd.obra("z2").lista() and gd.obra("v3").gente.size() == 2 and absf(gd.obra("b1").avance - 0.5) < 0.01, "Al cargar, las obras están como quedaron")
	comprobar(gd.materiales["madera"] == 2 and gd.t_prep > 70.0 and gd.t_prep < 78.0, "También los materiales y el tiempo")
	gd.que_vengan()
	comprobar(not gd.puede_guardar().is_empty(), "En plena batalla no se guarda")


func _usar() -> void:
	await _crear()
	for id: String in ["z2", "b2", "v5", "c3", "m1"]:
		gd.obra(id).terminar()
	for c: Comando in juego.comandos:
		_poner(c, Vector3(31.5, 0, 18.0))
	gd.que_vengan()
	await _hasta(func(): return gd.oleada == 0, 10.0)
	var col := gd.columnas[0]
	comprobar(col.en_pie().size() == 14, "Entra la primera columna con catorce")
	await _hasta(func(): return col.s > 24.5, 40.0)
	var n := col.en_pie().size()
	gd.obra("m1").orden()
	await create_timer(3.0).timeout
	comprobar(col.en_pie().size() < n, "La mina voltea a varios (%d de %d en pie)" % [col.en_pie().size(), n])
	comprobar(gd.obra("m1").estado == Obra.PERDIDA, "La mina se usa una sola vez")
	if not col.rota:
		await _hasta(func(): return col.rota or col.hombres.any(func(f): return f.en_zanja), 25.0)
		comprobar(col.rota or col.hombres.any(func(f): return f.en_zanja), "Cruzan por adentro de la zanja")
		var m := col.moral
		gd.obra("v5").espera = 0.0
		comprobar(gd.obra("v5").orden().is_empty(), "Un clic y los vecinos tiran")
		await create_timer(2.5).timeout
		comprobar(col.moral < m, "Las tejas les bajan el ánimo (%.0f a %.0f)" % [m, col.moral])
		comprobar(gd.obra("v5").espera > 0.0, "Y hay que juntar tejas otra vez")
	col.moral = 0.0
	col._revisar()
	await create_timer(1.0).timeout
	comprobar(col.rota and gd.rendidos > 0, "Sin ánimo, la columna se rinde (%d)" % gd.rendidos)


func _poner(c: Comando, p: Vector3) -> void:
	c.cancelar_accion()
	c.detener()
	c.global_position = p


func _rufina() -> void:
	await _crear()
	_poner(ruf, Vector3(29.5, 0, 17.6))
	_poner(bau, Vector3(33.5, 0, 18.0))
	_poner(ben, Vector3(33.0, 0, 18.0))
	comprobar(not gd._llamar(ruf).is_empty(), "Antes de la batalla no hay a quién llamar")
	gd.que_vengan()
	await _hasta(func(): return gd.oleada == 0, 10.0)
	var col := gd.columnas[0]
	col.s = 31.0
	col.colocar()
	for i in 2:
		col.hombres.filter(func(f): return not f.oficial and f.rol == Fusilero.Rol.FILA)[0].cubrirse()
	comprobar(gd._llamar(ruf).is_empty(), "Rufina llama a los que se cubren")
	await _hasta(func(): return gd.presos == 2, 20.0)
	comprobar(gd.presos == 2, "Entran y quedan encerrados (%d)" % gd.presos)
	comprobar(col.hombres.filter(func(f): return f.rol == Fusilero.Rol.PRESO).all(func(f): return juego.mision.techada(int(f.global_position.x), int(f.global_position.z))), "Están adentro de la casa")


func _perder() -> void:
	await _crear()
	for c: Comando in juego.comandos:
		_poner(c, Vector3(31.5 + randf(), 0, 18.0))
	gd.que_vengan()
	await _hasta(func(): return juego.terminado, 90.0)
	comprobar(juego.terminado and not juego.victoria and gd.pasaron >= 8, "Sin preparar nada, la columna toma la plaza (%d)" % gd.pasaron)


func _ganar() -> void:
	await _crear()
	for c: Comando in juego.comandos:
		_poner(c, Vector3(31.5, 0, 18.0))
	gd.que_vengan()
	gd.presos = 12
	await _hasta(func():
		for col in gd.columnas:
			if not col.rota and col.s > 5.0:
				col.moral = 0.0
				col._revisar()
		return juego.terminado, 150.0)
	comprobar(juego.terminado and juego.victoria, "Rotas todas las columnas, la calle queda en manos de los vecinos")
	comprobar(gd.estrellas() == 3, "Sin que pase nadie ni heridos, tres estrellas")
	comprobar(gd.desafios()[1][2] and gd.desafios()[3][2], "Se anotan los desafíos cumplidos")
