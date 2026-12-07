extends Control
## Il foglio di rotta del comandante: la mappa "stimata" che ogni Ufficiale puo'
## ricostruire dalle rotte che ha dichiarato e dagli avvistamenti ricevuti.
## Non e' la Tabula Spatii vera (quella la vede solo lo Spazio Computer):
## reti magneto-gravitazionali e distorsioni la fanno sbagliare, come sulla carta.
## Si sposta trascinando (mouse o un dito) e si ingrandisce con rotella o due dita.

const GIALLO := Color("f2c21a")
const CHIARO := Color("e9e6df")

var font: Font
var partita: Partita
var giocatore := 0
var livello_rel := 0          # livello mostrato, relativo a quello del pianeta base
var scala := 18.0
var centro := Vector2.ZERO    # parsec al centro della vista
var _tocchi := {}
var _trascina := false
var _stima := {}
## Dove ciascun comandante ha lasciato la carta (centro, scala, livello): resta tra un turno e
## l'altro, anche quando la schermata si ricostruisce. Chiave: partita e giocatore.
static var _memoria := {}


func imposta(p: Partita, g: int, ricentra := false) -> void:
	partita = p
	giocatore = g
	_stima = calcola_stima(p.gioc(g))
	var k := _chiave()
	if not ricentra and _memoria.has(k):
		centro = _memoria[k][0]
		scala = _memoria[k][1]
		livello_rel = _memoria[k][2]
	else:
		livello_rel = _stima.pos.z
		centro = Vector2(_stima.pos.x, _stima.pos.y)
	queue_redraw()


func _chiave() -> String:
	return "%d:%d" % [partita.get_instance_id(), giocatore] if partita else ""


func aggiorna() -> void:
	if partita == null:
		return
	_stima = calcola_stima(partita.gioc(giocatore))
	queue_redraw()


## Ricostruisce posizione, tratte e pianeti dal foglio di rotta del giocatore.
static func calcola_stima(p: Dictionary) -> Dictionary:
	var pos := Vector3i.ZERO
	var tratte: Array = []
	var pianeti := {}
	var bordi := {}      # "x+1" -> coordinata del bordo est trovato, ecc.
	var rischi: Array = []  # rischi dello spazio esterno scoperti: {"t": "bn"/"rete"/"dist", "c": Vector3i}
	for voce in p.foglio:
		if voce.has("reset"):
			pos = Vector3i.ZERO
			continue
		var limite: int = voce.noti if int(voce.noti) >= 0 else 99999
		var fatti := 0
		var a_parsec := {0: pos}
		var punti: Array = [pos]
		var fermo := false
		for s in voce.seg:
			for _i in int(s.n):
				var costo := 4 if s.dir in ["ALTO", "BASSO"] else 1
				if fatti + costo > limite:
					fermo = true
					break
				if s.dir == "ALTO":
					pos.z -= 1
				elif s.dir == "BASSO":
					pos.z += 1
				else:
					var d: Vector2i = Settore.DIREZIONI[s.dir]
					pos.x += d.x
					pos.y += d.y
				fatti += costo
				a_parsec[fatti] = pos
				punti.append(pos)
			if fermo:
				break
		tratte.append(punti)
		if voce.get("nota", "") in ["rete", "distorsione"] and int(voce.noti) >= 0:
			rischi.append({"t": "rete" if voce.nota == "rete" else "dist", "c": a_parsec.get(int(voce.noti), pos)})
		if voce.has("bn"):
			rischi.append({"t": "bn", "c": a_parsec.get(int(voce.bn), pos)})
		for a in voce.avv:
			var da: Vector3i = a_parsec.get(int(a.i), pos)
			pianeti[int(a.pid)] = Vector3i(da.x + int(a.dx), da.y + int(a.dy), da.z)
		if voce.has("att") and pianeti.has(int(voce.att)):
			pos = pianeti[int(voce.att)]
		if voce.has("limite"):
			# il bordo della zona da esplorare sta mezzo parsec oltre il punto in cui ci si e' fermati
			var lim: Dictionary = voce.limite
			if int(lim.get("dx", 0)) != 0:
				bordi["x%+d" % int(lim.dx)] = pos.x + 0.5 * int(lim.dx)
			if int(lim.get("dy", 0)) != 0:
				bordi["y%+d" % int(lim.dy)] = pos.y + 0.5 * int(lim.dy)
			if int(lim.get("dz", 0)) != 0:
				bordi["z%+d" % int(lim.dz)] = pos.z + int(lim.dz)
	return {"pos": pos, "tratte": tratte, "pianeti": pianeti, "bordi": bordi, "rischi": rischi}


## A partita finita la Tabula Spatii si svela: dove stavano davvero buco nero, reti e distorsioni,
## in coordinate relative alla base come la mappa stimata.
static func rischi_veri(partita) -> Array:
	var out: Array = []
	if partita == null or not partita.finita or not partita.settore.esterno:
		return out
	var s = partita.settore
	var b: Dictionary = s.pianeti[0]
	for pi in s.pianeti:
		if pi.base:
			b = pi
	var rel := func(x: int, y: int, l: int) -> Vector3i:
		return Vector3i(x - int(b.x), y - int(b.y), l - int(b.l))
	if s.buco_nero != null:
		for l in Settore.LIVELLI:
			out.append({"t": "bn_vero", "c": rel.call(s.buco_nero.x, s.buco_nero.y, l)})
	for l in s.reti.size():
		for c in s.reti[l]:
			out.append({"t": "rete_vera", "c": rel.call(c.x, c.y, l)})
	for l in s.distorsioni.size():
		for c in s.distorsioni[l]:
			out.append({"t": "dist_vera", "c": rel.call(c.x, c.y, l)})
	return out


func _a_schermo(x: float, y: float) -> Vector2:
	return size / 2.0 + (Vector2(x, y) - centro) * scala


func _draw() -> void:
	if partita:
		_memoria[_chiave()] = [centro, scala, livello_rel]
	draw_rect(Rect2(Vector2.ZERO, size), Color("131316"))
	if partita == null or font == null:
		return
	# griglia di parsec
	var meta := size / 2.0 / scala
	var x0 := int(floor(centro.x - meta.x)) - 1
	var x1 := int(ceil(centro.x + meta.x)) + 1
	var y0 := int(floor(centro.y - meta.y)) - 1
	var y1 := int(ceil(centro.y + meta.y)) + 1
	if scala >= 7.0:
		for x in range(x0, x1 + 1):
			var forte := x % 5 == 0
			draw_line(_a_schermo(x - 0.5, y0), _a_schermo(x - 0.5, y1), Color(1, 1, 1, 0.10 if forte else 0.04), 1.0)
		for y in range(y0, y1 + 1):
			var forte2 := y % 5 == 0
			draw_line(_a_schermo(x0, y - 0.5), _a_schermo(x1, y - 0.5), Color(1, 1, 1, 0.10 if forte2 else 0.04), 1.0)
	# rotte dichiarate
	for punti in _stima.tratte:
		for i in range(1, punti.size()):
			var a: Vector3i = punti[i - 1]
			var b: Vector3i = punti[i]
			if a.z != b.z:
				continue
			var col := GIALLO if a.z == livello_rel else Color(1, 1, 1, 0.13)
			draw_line(_a_schermo(a.x, a.y), _a_schermo(b.x, b.y), col, 2.0 if a.z == livello_rel else 1.0, true)
	# base
	if livello_rel == 0:
		var pb := _a_schermo(0, 0)
		draw_rect(Rect2(pb - Vector2(9, 9), Vector2(18, 18)), GIALLO, false, 2.0)
		draw_string(font, pb + Vector2(-5, 6), "B", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, GIALLO)
	# bordi della zona da esplorare gia' toccati: un lato rosso, con la zona proibita velata
	var ROSSO_B := Color("e0452f")
	for k in _stima.get("bordi", {}):
		var val: float = _stima.bordi[k]
		var segno := 1 if k.ends_with("+1") else -1
		if k.begins_with("x"):
			var px := _a_schermo(val, 0).x
			var fuori := Rect2(Vector2(px, 0), Vector2(size.x - px, size.y)) if segno > 0 else Rect2(Vector2.ZERO, Vector2(px, size.y))
			draw_rect(fuori, Color(0.88, 0.27, 0.18, 0.10))
			draw_line(Vector2(px, 0), Vector2(px, size.y), ROSSO_B, 3.0)
		elif k.begins_with("y"):
			var py := _a_schermo(0, val).y
			var fuori2 := Rect2(Vector2(0, py), Vector2(size.x, size.y - py)) if segno > 0 else Rect2(Vector2.ZERO, Vector2(size.x, py))
			draw_rect(fuori2, Color(0.88, 0.27, 0.18, 0.10))
			draw_line(Vector2(0, py), Vector2(size.x, py), ROSSO_B, 3.0)
	for k in _stima.get("bordi", {}):
		if k.begins_with("z") and int(_stima.bordi[k]) == livello_rel + (1 if k.ends_with("+1") else -1):
			draw_string(font, Vector2(10, 22), "Limite: nessun livello %s" % ("sotto" if k.ends_with("+1") else "sopra"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ROSSO_B)
	# rischi dello spazio esterno: quelli scoperti lungo le rotte e, a partita finita, quelli veri
	for r in _stima.get("rischi", []) + rischi_veri(partita):
		var c: Vector3i = r.c
		if c.z != livello_rel:
			continue
		_disegna_rischio(r.t, _a_schermo(c.x, c.y))
	# pianeti avvistati
	for pid in _stima.pianeti:
		var c: Vector3i = _stima.pianeti[pid]
		if c.z != livello_rel:
			continue
		var pi: Dictionary = partita.settore.pianeti[pid]
		if pi.base:
			continue
		var ps := _a_schermo(c.x, c.y)
		var colore := Color("7d7d82") if pi.noto or pi.eliminato else CHIARO
		draw_circle(ps, 7.0, colore)
		draw_circle(ps, 4.5, Color("131316"))
		var etichetta := str(pid + 1)
		if pi.info.tipo != "":
			etichetta += " " + pi.info.tipo
		if pi.noto:
			etichetta += " noto"
		draw_string(font, ps + Vector2(10, 5), etichetta, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, colore)
	# nave
	var n: Vector3i = _stima.pos
	if n.z == livello_rel:
		var pn := _a_schermo(n.x, n.y)
		draw_colored_polygon(PackedVector2Array([pn + Vector2(0, -10), pn + Vector2(8, 8), pn + Vector2(-8, 8)]), Color.WHITE)
	draw_string(font, Vector2(10, size.y - 10), "Livello stimato %+d rispetto alla base" % -livello_rel if livello_rel != 0 else "Livello della base", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.55))


const COL_BN := Color("e8913a")
const COL_RETE := Color("4fc3c9")
const COL_DIST := Color("b07be0")


func _disegna_rischio(t: String, p: Vector2) -> void:
	var r := clampf(scala * 0.45, 5.0, 22.0)
	var vero := t.ends_with("_vera") or t.ends_with("_vero")
	match t.trim_suffix("_vero").trim_suffix("_vera"):
		"bn":
			# buco nero: nucleo nero col disco d'accrescimento; quello vero anche con il raggio d'influenza
			if vero:
				draw_arc(p, scala * 4.0, 0, TAU, 64, Color(COL_BN, 0.35), 1.5, true)
			draw_circle(p, r * 1.1, Color(COL_BN, 0.25))
			draw_arc(p, r * 0.95, 0, TAU, 32, COL_BN, 2.0, true)
			draw_circle(p, r * 0.6, Color("050506"))
			_scritta(p, r, "B.N." if vero else "B.N.?", COL_BN)
		"rete":
			# rete magneto-gravitazionale: una maglia sul parsec
			var q := Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0)
			draw_rect(q, Color(COL_RETE, 0.18))
			for k in 4:
				var f := q.position.x + q.size.x * (k + 0.5) / 4.0
				draw_line(Vector2(f, q.position.y), Vector2(f, q.end.y), COL_RETE, 1.2)
				var h := q.position.y + q.size.y * (k + 0.5) / 4.0
				draw_line(Vector2(q.position.x, h), Vector2(q.end.x, h), COL_RETE, 1.2)
			draw_rect(q, COL_RETE, false, 2.0)
			_scritta(p, r, "R.M.G.", COL_RETE)
		"dist":
			# distorsione Nullius: una spirale violetta
			var pts := PackedVector2Array()
			for k in 40:
				var a := k * 0.42
				pts.append(p + Vector2(cos(a), sin(a)) * r * (0.15 + 0.85 * k / 39.0))
			draw_circle(p, r, Color(COL_DIST, 0.18))
			draw_polyline(pts, COL_DIST, 2.0, true)
			_scritta(p, r, "D.N.", COL_DIST)


func _scritta(p: Vector2, r: float, t: String, col: Color) -> void:
	if scala >= 7.0:
		draw_string(font, p + Vector2(r + 4, -r * 0.4), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		if ev.pressed:
			_tocchi[ev.index] = ev.position
		else:
			_tocchi.erase(ev.index)
	elif ev is InputEventScreenDrag:
		if _tocchi.size() >= 2 and _tocchi.has(ev.index):
			# due dita: pizzico per ingrandire
			var altro: Vector2 = ev.position
			for k in _tocchi:
				if k != ev.index:
					altro = _tocchi[k]
			var prima: float = (_tocchi[ev.index] - altro).length()
			var dopo: float = (ev.position - altro).length()
			if prima > 1.0:
				scala = clampf(scala * dopo / prima, 5.0, 48.0)
			_tocchi[ev.index] = ev.position
			queue_redraw()
		elif _tocchi.has(ev.index):
			_tocchi[ev.index] = ev.position
	elif ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			_trascina = ev.pressed
		elif ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			scala = clampf(scala * 1.12, 5.0, 48.0)
			queue_redraw()
		elif ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			scala = clampf(scala / 1.12, 5.0, 48.0)
			queue_redraw()
	elif ev is InputEventMouseMotion and _trascina and _tocchi.size() < 2:
		centro -= ev.relative / scala
		queue_redraw()
