extends Control
## Editor di settori: si disegna la propria Tabula Spatii, livello per livello, come lo Spazio Computer
## faceva a matita prima della partita. I settori si salvano (Firebase e browser) e si giocano dal menu.

const GIALLO := Color("f2c21a")
const CHIARO := Color("e9e6df")
const ROSSO := Color("d8553f")
const STRUMENTI := ["pianeta", "base", "rete", "distorsione", "buco", "gomma"]
const NOMI_STRUMENTI := ["Pianeta", "Base", "Rete", "Distorsione", "Buco nero", "Gomma"]
const NOMI_LIVELLI := ["1 (il più alto)", "2", "3", "4 (il più basso)"]

var ui                      # la schermata principale (stile, bottoni, salvataggi)
var sett: Dictionary = {}
var livello := 0
var strumento := "pianeta"
var griglia: Control
var nome_edit: LineEdit
var stato_lbl: Label
var conta_lbl: Label


func _ready() -> void:
	if sett.is_empty():
		sett = vuoto()
	_costruisci()


static func vuoto() -> Dictionary:
	return {"nome": "Nuovo settore", "larg": Settore.LARGH, "alt": Settore.ALT, "pianeti": [], "bn": [],
		"reti": [[], [], [], []], "dist": [[], [], [], []], "esterno": true}


func _costruisci() -> void:
	for c in get_children():
		c.queue_free()
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.add_theme_constant_override("separation", 10)
	add_child(vb)
	var barra := HBoxContainer.new()
	barra.add_theme_constant_override("separation", 14)
	barra.add_child(ui._etichetta("EDITOR DI SETTORI", 28, GIALLO, true))
	var spazio := Control.new()
	spazio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barra.add_child(spazio)
	barra.add_child(ui._bottone("Torna al menu", ui._mostra_menu, 160))
	vb.add_child(barra)
	var hb := BoxContainer.new()
	hb.vertical = ui.verticale
	hb.add_theme_constant_override("separation", 12)
	hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(hb)
	var sx: Array = ui._pannello("TABULA SPATII - LIVELLO " + NOMI_LIVELLI[livello].to_upper())
	sx[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sx[0].size_flags_vertical = Control.SIZE_EXPAND_FILL
	sx[0].size_flags_stretch_ratio = 2.0
	hb.add_child(sx[0])
	griglia = Griglia.new()
	griglia.editor = self
	griglia.font = ui.font_n
	griglia.size_flags_vertical = Control.SIZE_EXPAND_FILL
	griglia.custom_minimum_size = Vector2(300, 200)
	sx[1].add_child(griglia)
	var liv := HBoxContainer.new()
	for l in 4:
		var b: Button = ui._bottone("Livello %d" % (l + 1), _cambia_livello.bind(l))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if l == livello:
			b.add_theme_stylebox_override("normal", ui._scatola(Color("4a4a4f"), GIALLO, 2))
		liv.add_child(b)
	sx[1].add_child(liv)
	var dx: Array = ui._pannello("STRUMENTI")
	dx[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dx[0].size_flags_vertical = Control.SIZE_EXPAND_FILL
	hb.add_child(dx[0])
	var box: VBoxContainer = dx[1]
	var st := GridContainer.new()
	st.columns = 3
	st.add_theme_constant_override("h_separation", 6)
	st.add_theme_constant_override("v_separation", 6)
	for i in STRUMENTI.size():
		var b2: Button = ui._bottone(NOMI_STRUMENTI[i], _scegli.bind(STRUMENTI[i]))
		b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b2.custom_minimum_size.x = 110
		if STRUMENTI[i] == strumento:
			b2.add_theme_stylebox_override("normal", ui._scatola(Color("4a4a4f"), GIALLO, 2))
		st.add_child(b2)
	box.add_child(st)
	box.add_child(ui._etichetta("Nome del settore", 15, GIALLO, true))
	nome_edit = LineEdit.new()
	nome_edit.text = sett.nome
	nome_edit.max_length = 30
	nome_edit.custom_minimum_size = Vector2(220, 40)
	nome_edit.text_changed.connect(_rinomina)
	box.add_child(nome_edit)
	conta_lbl = ui._a_capo(ui._etichetta("", 15), 240)
	box.add_child(conta_lbl)
	stato_lbl = ui._a_capo(ui._etichetta("", 15, ROSSO), 240)
	box.add_child(stato_lbl)
	var r1 := HBoxContainer.new()
	r1.add_child(ui._bottone("Nuovo vuoto", _nuovo, 140))
	r1.add_child(ui._bottone("Riempi a caso", _casuale, 150))
	box.add_child(r1)
	var apri := OptionButton.new()
	apri.add_item("Apri un settore...")
	for s in ui.settori_utente:
		apri.add_item("Mio: " + str(s.nome))
	for s in ui.settori_pronti:
		apri.add_item("Pronto (copia): " + str(s.nome))
	apri.custom_minimum_size.y = 40
	apri.item_selected.connect(_apri)
	box.add_child(apri)
	var r2 := HBoxContainer.new()
	r2.add_child(ui._bottone("SALVA", _salva, 110))
	r2.add_child(ui._bottone("GIOCA CON QUESTO", _gioca, 210))
	box.add_child(r2)
	var r3 := HBoxContainer.new()
	r3.add_child(ui._bottone("Elimina", _elimina, 110))
	if ui.rete.telefoni_possibili():
		r3.add_child(ui._bottone("Scarica il file", _esporta, 170))
	box.add_child(r3)
	box.add_child(ui._a_capo(ui._etichetta("Regolamento: 9 pianeti per livello, una sola base. Nello spazio esterno un buco nero (lo stesso parsec su tutti i livelli, a non meno di 5 parsec dai pianeti), una rete di 3 caselle adiacenti e 3 distorsioni per livello, a non meno di 4 parsec dai pianeti.", 13, Color("9a978f")), 240))
	_aggiorna()


func _rinomina(t: String) -> void:
	sett.nome = t


func _cambia_livello(l: int) -> void:
	livello = l
	_costruisci()


func _scegli(s: String) -> void:
	strumento = s
	_costruisci()


func _nuovo() -> void:
	sett = vuoto()
	_costruisci()


func _casuale() -> void:
	var s := Settore.new()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	s.genera(rng, true)
	var d: Dictionary = s.in_dizionario()
	var pianeti: Array = []
	for p in d.pianeti:
		pianeti.append({"x": p.x, "y": p.y, "l": p.l, "base": p.base})
	sett.pianeti = pianeti
	sett.bn = d.bn
	sett.reti = d.reti
	sett.dist = d.dist
	sett.larg = Settore.LARGH
	sett.alt = Settore.ALT
	_costruisci()


func _apri(i: int) -> void:
	if i <= 0:
		return
	var n: int = ui.settori_utente.size()
	if i - 1 < n:
		sett = ui.settori_utente[i - 1].duplicate(true)
	else:
		sett = ui.settori_pronti[i - 1 - n].duplicate(true)
		sett.nome = str(sett.nome) + " (copia)"
	for k in ["reti", "dist"]:
		while sett[k].size() < 4:
			sett[k].append([])
	_costruisci()


## Problemi che impediscono di giocare il settore ("" se va bene) e avvisi sul regolamento.
func controlla() -> Array:
	var basi := 0
	var per_liv := [0, 0, 0, 0]
	for p in sett.pianeti:
		if p.base:
			basi += 1
		per_liv[int(p.l)] += 1
	var errore := ""
	if basi != 1:
		errore = "Serve una sola base (ora %d)." % basi
	elif sett.pianeti.size() < 2:
		errore = "Metti almeno un pianeta oltre alla base."
	var avvisi: Array = []
	for l in 4:
		if per_liv[l] != 9:
			avvisi.append("livello %d: %d pianeti" % [l + 1, per_liv[l]])
	return [errore, avvisi, per_liv]


func _aggiorna() -> void:
	var c := controlla()
	var per_liv: Array = c[2]
	conta_lbl.text = "Pianeti per livello: %d, %d, %d, %d.  Reti: %d caselle, distorsioni: %d, buco nero: %s." % [
		per_liv[0], per_liv[1], per_liv[2], per_liv[3], _quanti("reti"), _quanti("dist"), "sì" if sett.bn.size() == 2 else "no"]
	stato_lbl.text = c[0] if c[0] != "" else ("Fuori regolamento (si può giocare lo stesso): " + ", ".join(c[1]) if not c[1].is_empty() else "Pronto da giocare.")
	stato_lbl.add_theme_color_override("font_color", ROSSO if c[0] != "" else (Color("e0b54a") if not c[1].is_empty() else Color("8fcf7a")))
	griglia.queue_redraw()


func _quanti(k: String) -> int:
	var n := 0
	for a in sett[k]:
		n += a.size()
	return n


func clic(x: int, y: int) -> void:
	if x < 0 or y < 0 or x >= int(sett.larg) or y >= int(sett.alt):
		return
	var cella := [x, y]
	var qui := -1
	for i in sett.pianeti.size():
		var p: Dictionary = sett.pianeti[i]
		if int(p.x) == x and int(p.y) == y and int(p.l) == livello:
			qui = i
	match strumento:
		"pianeta", "base":
			if qui >= 0 and (strumento == "pianeta" or sett.pianeti[qui].base):
				sett.pianeti.remove_at(qui)
			else:
				_togli_rischi(x, y)
				if strumento == "base":
					for p in sett.pianeti:
						p.base = false
				if qui >= 0:
					sett.pianeti[qui].base = strumento == "base"
				else:
					sett.pianeti.append({"x": x, "y": y, "l": livello, "base": strumento == "base"})
		"rete", "distorsione":
			var k := "reti" if strumento == "rete" else "dist"
			var a: Array = sett[k][livello]
			var trovata := _indice(a, x, y)
			if trovata >= 0:
				a.remove_at(trovata)
			elif qui < 0:
				if a.size() >= 3:
					stato_lbl.text = "Al massimo 3 caselle per livello."
					return
				_togli_rischi(x, y)
				a.append(cella)
		"buco":
			if sett.bn.size() == 2 and int(sett.bn[0]) == x and int(sett.bn[1]) == y:
				sett.bn = []
			elif qui < 0:
				sett.bn = cella
		"gomma":
			if qui >= 0:
				sett.pianeti.remove_at(qui)
			_togli_rischi(x, y)
			if sett.bn.size() == 2 and int(sett.bn[0]) == x and int(sett.bn[1]) == y:
				sett.bn = []
	_aggiorna()


func _indice(a: Array, x: int, y: int) -> int:
	for i in a.size():
		if int(a[i][0]) == x and int(a[i][1]) == y:
			return i
	return -1


func _togli_rischi(x: int, y: int) -> void:
	for k in ["reti", "dist"]:
		var i := _indice(sett[k][livello], x, y)
		if i >= 0:
			sett[k][livello].remove_at(i)


func _salva() -> void:
	var c := controlla()
	if c[0] != "":
		stato_lbl.text = c[0]
		return
	sett.nome = nome_edit.text.strip_edges() if nome_edit.text.strip_edges() != "" else "Settore senza nome"
	ui.salva_settore(sett.duplicate(true))
	stato_lbl.text = "Salvato: %s." % sett.nome
	stato_lbl.add_theme_color_override("font_color", Color("8fcf7a"))


func _gioca() -> void:
	var c := controlla()
	if c[0] != "":
		stato_lbl.text = c[0]
		return
	_salva()
	ui.gioca_settore(sett.nome)


func _elimina() -> void:
	ui.elimina_settore(str(sett.nome))
	sett = vuoto()
	_costruisci()


func _esporta() -> void:
	ui.rete.scarica("%s.json" % str(sett.nome).replace(" ", "_"), JSON.stringify(sett))


class Griglia:
	extends Control
	var editor
	var font: Font

	func _geom() -> Array:
		var larg: int = editor.sett.larg
		var alt: int = editor.sett.alt
		var lato: float = floor(minf((size.x - 30.0) / larg, (size.y - 24.0) / alt))
		var orig := Vector2(26, 4) + (size - Vector2(26, 24) - Vector2(larg, alt) * lato) / 2.0
		return [lato, orig, larg, alt]

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("131316"))
		var g := _geom()
		var lato: float = g[0]
		var o: Vector2 = g[1]
		var larg: int = g[2]
		var alt: int = g[3]
		if lato < 3:
			return
		for x in larg + 1:
			draw_line(o + Vector2(x * lato, 0), o + Vector2(x * lato, alt * lato), Color(1, 1, 1, 0.16 if x % 5 == 0 else 0.06))
		for y in alt + 1:
			draw_line(o + Vector2(0, y * lato), o + Vector2(larg * lato, y * lato), Color(1, 1, 1, 0.16 if y % 5 == 0 else 0.06))
		var fs := int(clampf(lato * 0.55, 9, 14))
		for y in alt:
			draw_string(font, o + Vector2(-20, y * lato + lato * 0.75), char(65 + y), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.45))
		for x in range(0, larg, 5):
			draw_string(font, o + Vector2(x * lato + 2, alt * lato + 15), str(x + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.45))
		var l: int = editor.livello
		var centro := func(x, y): return o + Vector2((int(x) + 0.5) * lato, (int(y) + 0.5) * lato)
		var bn: Array = editor.sett.bn
		if bn.size() == 2:
			var c: Vector2 = centro.call(bn[0], bn[1])
			draw_circle(c, lato * 4.5, Color(0.55, 0.3, 0.8, 0.10))
			draw_circle(c, lato * 0.42, Color("8b4fd0"))
		for c2 in editor.sett.reti[l]:
			draw_rect(Rect2(o + Vector2(int(c2[0]), int(c2[1])) * lato, Vector2(lato, lato)).grow(-1), Color("3f8fd8"), false, 2.0)
			draw_line(o + Vector2(int(c2[0]), int(c2[1])) * lato, o + Vector2(int(c2[0]) + 1, int(c2[1]) + 1) * lato, Color("3f8fd8"), 1.0)
		for c3 in editor.sett.dist[l]:
			draw_rect(Rect2(o + Vector2(int(c3[0]), int(c3[1])) * lato, Vector2(lato, lato)).grow(-1), Color("d8553f"), false, 2.0)
			draw_line(o + Vector2(int(c3[0]) + 1, int(c3[1])) * lato, o + Vector2(int(c3[0]), int(c3[1]) + 1) * lato, Color("d8553f"), 1.0)
		var n := 0
		for p in editor.sett.pianeti:
			if int(p.l) != l:
				continue
			var c4: Vector2 = centro.call(p.x, p.y)
			if p.base:
				draw_rect(Rect2(c4 - Vector2(lato, lato) * 0.42, Vector2(lato, lato) * 0.84), Color("f2c21a"), false, 2.0)
				draw_string(font, c4 + Vector2(-lato * 0.22, lato * 0.25), "B", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("f2c21a"))
			else:
				n += 1
				draw_circle(c4, lato * 0.36, Color("e9e6df"))
				draw_string(font, c4 + Vector2(-lato * 0.2, lato * 0.22), str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs * 0.85), Color("131316"))

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			var g := _geom()
			var p: Vector2 = (ev.position - g[1]) / g[0]
			editor.clic(int(floor(p.x)), int(floor(p.y)))
