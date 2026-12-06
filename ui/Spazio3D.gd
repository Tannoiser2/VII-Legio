extends "res://ui/Vista3D.gd"
## Il foglio di rotta in 3D: i livelli dello spazio uno sopra l'altro, i pianeti avvistati come
## globi che ruotano (modelli di Triplanetary), la nave del comandante, la base e le rotte.
## E' sempre la mappa "stimata" del comandante (Carta.calcola_stima), non la Tabula Spatii vera.

const CartaScript := preload("res://ui/Carta.gd")
const DY := 7.0                      # distanza fra un livello e l'altro
const MODELLO_TIPO := {"A": "terra", "B": "callisto", "C": "mercury", "D": "mars", "E": "io",
	"F": "venus", "G": "jupiter", "H": "saturn"}
const MODELLO_NAVE := {"Frombola": "corvette", "Gladium": "frigate", "Spatha": "corsair", "Hasta": "dreadnought"}

var partita: Partita
var giocatore := 0
var livello_rel := 0


func imposta(p: Partita, g: int, livello: int) -> void:
	partita = p
	giocatore = g
	livello_rel = livello
	var st: Dictionary = CartaScript.calcola_stima(p.gioc(g))
	_bersaglio = Vector3(st.pos.x, -st.pos.z * DY, st.pos.y)
	ricostruisci()


func cambia_livello(livello: int) -> void:
	livello_rel = livello
	_bersaglio.y = -livello * DY
	ricostruisci()


func centra() -> void:
	var st: Dictionary = CartaScript.calcola_stima(partita.gioc(giocatore))
	livello_rel = st.pos.z
	_bersaglio = Vector3(st.pos.x, -st.pos.z * DY, st.pos.y)
	ricostruisci()


func ricostruisci() -> void:
	if _mondo == null or partita == null:
		return
	for c in _mondo.get_children():
		c.queue_free()
	_rotanti.clear()
	var p: Dictionary = partita.gioc(giocatore)
	var st: Dictionary = CartaScript.calcola_stima(p)
	# estensione dei livelli e dell'area da disegnare
	var zmin := mini(0, mini(st.pos.z, livello_rel))
	var zmax := maxi(0, maxi(st.pos.z, livello_rel))
	var xmin := mini(0, st.pos.x) - 4
	var xmax := maxi(0, st.pos.x) + 4
	var ymin := mini(0, st.pos.y) - 4
	var ymax := maxi(0, st.pos.y) + 4
	var tutti: Array = [Vector3i(0, 0, 0), st.pos]
	for t in st.tratte:
		tutti.append_array(t)
	for pid in st.pianeti:
		tutti.append(st.pianeti[pid])
	for v in tutti:
		zmin = mini(zmin, v.z)
		zmax = maxi(zmax, v.z)
		xmin = mini(xmin, v.x - 3)
		xmax = maxi(xmax, v.x + 3)
		ymin = mini(ymin, v.y - 3)
		ymax = maxi(ymax, v.y + 3)
	for z in range(zmin, zmax + 1):
		_griglia(z, xmin, xmax, ymin, ymax, z == livello_rel)
	# bordi della zona da esplorare gia' toccati: pareti rosse velate su tutti i livelli
	var bordi: Dictionary = st.get("bordi", {})
	for k in bordi:
		if k.begins_with("z"):
			continue
		var val: float = bordi[k]
		var muro := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var alto := (zmax - zmin) * DY + 3.0
		if k.begins_with("x"):
			bm.size = Vector3(0.06, alto, ymax - ymin + 1)
			muro.position = Vector3(val, -(zmin + zmax) * DY / 2.0, (ymin + ymax) / 2.0)
		else:
			bm.size = Vector3(xmax - xmin + 1, alto, 0.06)
			muro.position = Vector3((xmin + xmax) / 2.0, -(zmin + zmax) * DY / 2.0, val)
		muro.mesh = bm
		muro.material_override = _piatto(Color(0.9, 0.25, 0.15, 0.28))
		_mondo.add_child(muro)
		for z in range(zmin, zmax + 1):
			var h := -z * DY + 0.03
			if k.begins_with("x"):
				_tubo(Vector3(val, h, ymin - 0.5), Vector3(val, h, ymax + 0.5), Color("e0452f"))
			else:
				_tubo(Vector3(xmin - 0.5, h, val), Vector3(xmax + 0.5, h, val), Color("e0452f"))
	# rotte
	for punti in st.tratte:
		for k in range(1, punti.size()):
			var a: Vector3i = punti[k - 1]
			var b: Vector3i = punti[k]
			if a != b:
				_tubo(_pos(a) + Vector3.UP * 0.06, _pos(b) + Vector3.UP * 0.06, GIALLO)
	# base
	var base := _istanza("navi/orbital_base", 2.0)
	base.position = _pos(Vector3i.ZERO) + Vector3.UP * 0.6
	_mondo.add_child(base)
	_rotanti.append([base, 0.15])
	_etichetta("BASE", _pos(Vector3i.ZERO) + Vector3(0, 0.02, 1.3), GIALLO)
	# pianeti avvistati
	for pid in st.pianeti:
		var c: Vector3i = st.pianeti[pid]
		var pi: Dictionary = partita.settore.pianeti[pid]
		if pi.base:
			continue
		var tipo: String = str(pi.info.tipo) if int(pi.info.liv) >= 1 and not pi.base else ""
		var globo: Node3D
		if tipo != "":
			globo = _istanza("pianeti/" + MODELLO_TIPO[tipo], 2.0 if tipo == "H" else (1.5 if tipo == "G" else 1.05))
		else:
			globo = _ignoto()
		globo.position = _pos(c) + Vector3.UP * 0.75
		globo.rotation.z = deg_to_rad(18)
		_mondo.add_child(globo)
		_rotanti.append([globo, 0.35 + (pid % 5) * 0.08])
		# asta che lega il globo alla sua casella del livello
		_linee(PackedVector3Array([_pos(c), _pos(c) + Vector3.UP * 0.2]), Color(1, 1, 1, 0.5), 0)
		var nome := "%d" % (pid + 1)
		if tipo != "":
			nome += " " + tipo
		_etichetta(nome, _pos(c) + Vector3(0, 0.02, 1.15), Color.WHITE if c.z == livello_rel else Color(1, 1, 1, 0.5))
	# la nave del comandante, girata nella direzione dell'ultimo tratto
	var scafo: String = partita.scafo(giocatore).nome
	var nave := _istanza("navi/" + MODELLO_NAVE.get(scafo, "corvette"), 1.4)
	nave.position = _pos(st.pos) + Vector3.UP * 0.55
	if p.stato == "pianeta" or st.pos == Vector3i.ZERO:
		nave.position += Vector3(1.15, 0.35, 0.6)  # atterrata o alla base: accanto al globo
	var dir := Vector3.ZERO
	for t in st.tratte:
		if t.size() >= 2:
			var a: Vector3i = t[t.size() - 2]
			var b: Vector3i = t[t.size() - 1]
			if a.z == b.z and a != b:
				dir = Vector3(b.x - a.x, 0, b.y - a.y)
	if dir != Vector3.ZERO:
		nave.rotation.y = atan2(dir.z, -dir.x)  # i modelli hanno il muso lungo -X
	_mondo.add_child(nave)
	var anello := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.75
	tm.outer_radius = 0.85
	tm.rings = 40
	tm.ring_segments = 6
	anello.mesh = tm
	anello.material_override = _piatto(GIALLO)
	anello.scale = Vector3(1, 0.2, 1)
	anello.position = _pos(st.pos) + Vector3.UP * 0.05
	_mondo.add_child(anello)
	_aggiorna_camera()


func _pos(v: Vector3i) -> Vector3:
	return Vector3(v.x, -v.z * DY, v.y)


func _griglia(z: int, x0: int, x1: int, y0: int, y1: int, attivo: bool) -> void:
	var h := -z * DY
	var lin := PackedVector3Array()
	for x in range(x0, x1 + 2):
		lin.append(Vector3(x - 0.5, h, y0 - 0.5))
		lin.append(Vector3(x - 0.5, h, y1 + 0.5))
	for y in range(y0, y1 + 2):
		lin.append(Vector3(x0 - 0.5, h, y - 0.5))
		lin.append(Vector3(x1 + 0.5, h, y - 0.5))
	_linee(lin, Color(0.95, 0.76, 0.1, 0.28) if attivo else Color(0.7, 0.75, 0.9, 0.10), 0)
	# piano velato, piu' visibile per il livello scelto
	var piano := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(x1 - x0 + 1, y1 - y0 + 1)
	piano.mesh = pm
	piano.material_override = _piatto(Color(0.3, 0.28, 0.12, 0.22) if attivo else Color(0.25, 0.3, 0.45, 0.07))
	piano.position = Vector3((x0 + x1) / 2.0, h - 0.01, (y0 + y1) / 2.0)
	_mondo.add_child(piano)
	var nome := "livello della base" if z == 0 else ("%d sopra la base" % -z if z < 0 else "%d sotto la base" % z)
	_etichetta(nome.to_upper(), Vector3(x0 - 0.3, h + 0.02, y1 + 1.2), GIALLO if attivo else Color(0.8, 0.82, 0.9, 0.55), 64, true)


func _ignoto() -> Node3D:
	# pianeta avvistato di cui non si sa ancora nulla: un globo scuro e opaco
	var s := Node3D.new()
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.45
	sm.height = 0.9
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("5b5d66")
	m.roughness = 0.95
	mi.material_override = m
	s.add_child(mi)
	return s
