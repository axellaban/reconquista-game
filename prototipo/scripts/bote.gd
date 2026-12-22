class_name Bote
extends Unidad
## El bote que se maneja. Rema Bautista, de espaldas a la proa; Benito va a popa y tira las piedras. Sentados se los ve
## de lejos; echados en el fondo (C) parece un bote a la deriva, y entre los juncos no lo distingue nadie.

const REMANDO := 1.35
const APURADO := 2.65
const RUIDO_REMO := 6.0          # apurado, los remos golpean el agua
const ASIENTOS := {"pocero": Vector3(0.25, 0.08, 0), "aguatero": Vector3(-2.74, 0.08, 0)}
const SALTO := 4.3               # de la arena al bote

var id := ""
var casco: Casco
var gente_a_bordo: Array[Comando] = []
var desembarcan := {}            # Comando -> [celda, correr]
var echados := false
var _t_ruido := 0.0
var _golpes := 0


func configurar(j: Node, d: Dictionary) -> void:
	juego = j
	id = d.id
	velocidad_base = REMANDO
	casco = Casco.new()
	casco.process_mode = Node.PROCESS_MODE_PAUSABLE
	j.add_child(casco)
	casco.preparar(j, "bote_remo", 6.3, [[Vector3(-0.22, 0.80, 0.86), null]])
	casco.rumbo = d.angulo
	modelo = casco
	global_position = j.nav.acomodar("bote", Vector3(d.pos.x, 0, d.pos.z))
	casco.flotar(global_position, 1.0)


func perfil_nav() -> String:
	return "bote"


func ocupa_lugar() -> bool:
	return false


func velocidad() -> float:
	return (APURADO if corriendo else REMANDO) * (0.85 if remero() and remero().herido() else 1.0)


func remero() -> Comando:
	for c in gente_a_bordo:
		if c.perfil == "pocero":
			return c
	return null


func en_juncal() -> bool:
	var c := celda()
	return juego.mision.sup(c.x, c.y) == "j"


## Desde cuántos metros se dan cuenta de que ahí va alguien.
func alcance(limite: float) -> float:
	if en_juncal():
		return minf(limite, 1.8 if echados else 4.5)
	return minf(limite, Guardia.CERCA * 0.8) if echados else limite


func ir(destino: Vector3i, correr: bool) -> bool:
	if remero() == null:
		return false
	var puntos: PackedVector3Array = juego.nav.camino("bote", celda(), destino)
	if puntos.is_empty():
		return celda() == destino
	echar(false)
	corriendo = correr
	ir_por(puntos)
	return true


## Se acuestan en el fondo, o se vuelven a sentar. Es una orden para todos los que van.
func echar(si: bool) -> void:
	if si == echados:
		return
	echados = si
	if si:
		detener()
		desembarcan.clear()
	for c in gente_a_bordo:
		c.agachado = si


## La celda del agua donde conviene arrimar para bajar en `tierra`.
func orilla_para(tierra: Vector3i, perfil: String) -> Variant:
	var mejor: Variant = null
	var nota := INF
	var yo := celda()
	for y in range(tierra.y - 9, tierra.y + 10):
		for x in range(tierra.x - 3, tierra.x + 16):
			var c := Vector3i(x, y, 0)
			if not juego.nav.transitable_para("bote", c):
				continue
			var n := Vector2(x - tierra.x, y - tierra.y).length() + Vector2(x - yo.x, y - yo.y).length() * 0.25
			if n < nota and juego.nav.mas_cercana(perfil, c, 3) != null:
				nota = n
				mejor = c
	return mejor


## Dónde pisar para subir o bajar, o null si la orilla queda lejos.
func tierra(perfil: String) -> Variant:
	var c: Variant = juego.nav.mas_cercana(perfil, celda(), 4)
	if c == null or cerca_del_casco(Mision.celda_a_mundo(c)).distance_to(Mision.celda_a_mundo(c)) > SALTO:
		return null
	return c


## El punto del fondo del bote más cercano a `p`: por ahí se sube.
func cerca_del_casco(p: Vector3) -> Vector3:
	var l := casco.to_local(Vector3(p.x, casco.global_position.y, p.z))
	return casco.punto(Vector3(clampf(l.x, -2.3, 2.3), 0.08, clampf(l.z, -0.45, 0.45)))


func subir(c: Comando) -> void:
	gente_a_bordo.append(c)
	c.bote = self
	c.agachado = echados
	c.corriendo = false
	if c.perfil == "pocero":
		casco.poner_remero(0, c.modelo)
	juego.hud.refrescar_habilidades(juego.seleccionado)
	juego.aros_de_botes()


func bajar(c: Comando) -> void:
	gente_a_bordo.erase(c)
	desembarcan.erase(c)
	c.bote = null
	if c.perfil == "pocero":
		detener()
		casco.poner_remero(0, null)
	if gente_a_bordo.is_empty():
		echados = false
	juego.hud.refrescar_habilidades(juego.seleccionado)
	juego.aros_de_botes()


func asiento(c: Comando) -> Vector3:
	return casco.punto(ASIENTOS[c.perfil])


func _process(delta: float) -> void:
	var movio := false
	if remero() == null:
		detener()
	movio = casco.avanzar(self, velocidad(), delta)
	if movio or casco.vel > 0.05:
		casco.apartarse(self, delta)
	casco.flotar(global_position, delta)
	var r := remero()
	if r and r.anim and r._anim_actual == "Remar":
		var antes := casco.palada
		casco.palada = r.anim.current_animation_position / maxf(r.anim.current_animation_length, 0.01)
		if casco.palada < antes and corriendo and casco.vel > 1.2:
			_golpes += 1
			juego.emitir_ruido(Vector3(global_position.x, 0, global_position.z), RUIDO_REMO, "remo", false)
	for c in gente_a_bordo:
		c.sentar(delta)
	if not movio and casco.vel < 0.25 and not desembarcan.is_empty():
		for c: Comando in desembarcan.keys():
			var d: Array = desembarcan[c]
			desembarcan.erase(c)
			var e := c.saltar_a_tierra(d[0], d[1])
			if not e.is_empty():
				juego.hud.aviso(e, 3.0)


func estado_guardado() -> Dictionary:
	return {"id": id, "pos": [global_position.x, global_position.z], "rumbo": casco.rumbo, "echados": echados,
			"gente": gente_a_bordo.map(func(c): return c.id)}


func restaurar(e: Dictionary) -> void:
	detener()
	desembarcan.clear()
	for c in gente_a_bordo.duplicate():
		bajar(c)
	global_position = Vector3(e.pos[0], 0, e.pos[1])
	casco.rumbo = e.rumbo
	casco.vel = 0.0
	echados = e.echados
	for quien in e.gente:
		subir(juego._comando(String(quien)))
	casco.flotar(global_position, 1.0)
	for c in gente_a_bordo:
		c.sentar(1.0)
