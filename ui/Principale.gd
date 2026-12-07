extends Control
## Interfaccia di VII Legio: il terminale dello Spazio Computer.
## Tutta la schermata e' costruita da codice e sta in un'unica pagina, senza barre di scorrimento.

const GIALLO := Color("f2c21a")
const CHIARO := Color("e9e6df")
const FONDO := Color("1b1b1d")
const PANNELLO := Color("3b3b3f")
const SCURO := Color("29292c")
const ROSSO := Color("d8553f")
const CartaScript := preload("res://ui/Carta.gd")
const EditorSettoriScript := preload("res://ui/Editor.gd")
const Spazio3DScript := preload("res://ui/Spazio3D.gd")
const TabellaScript := preload("res://ui/Tabella.gd")
const SchedaScript := preload("res://ui/Scheda.gd")
const DioramaScript := preload("res://ui/Diorama.gd")
const PlanciaScript := preload("res://ui/Plancia.gd")
var ultima_mappa := "rotta"  # la carta (2D) o lo spazio (3D): ci si torna dopo una rotta
const VISTE_SX := [["rotta", "ROTTA"], ["spazio", "3D"], ["nave", "NAVE"], ["sbarco", "SBARCO"], ["scheda", "SCHEDA"], ["tabelle", "TABELLE"]]

const DIR_GRIGLIA := ["NO", "N", "NE", "O", "", "E", "SO", "S", "SE"]
const ATTEGGIAMENTI := ["A - scudi attivati, senza fuoco", "B - scudi attivati, fuoco dei Laser di bordo",
	"C - sbarco di Equipaggi, senza fuoco", "D - sbarco di Equipaggi che fanno fuoco"]
const SPECIALISTI := ["nessuno", "psi", "robur", "geologo", "botanico", "biologo", "sociologo", "medico"]
const NOMI_US := ["Nessuno", "Princeps PSI", "Princeps Robur", "Geologo", "Botanico", "Biologo", "Sociologo", "Medico"]
const NOMI_MISSIONE := {"cattura": "Cattura", "alleanza": "Proposta di alleanza", "commercio": "Scambi commerciali",
	"ricerca": "Ricerca scientifica", "rotsa": "Cattura pietra Rotsa", "raccolta": "Raccolta",
	"ricerca_el": "Ricerca tecnologica elettronica"}

var font_t: Font = preload("res://fonts/ArchivoBlack-Regular.ttf")
var font_n: Font = preload("res://fonts/Poppins-Medium.ttf")
var font_b: Font = preload("res://fonts/Poppins-Bold.ttf")

var partita: Partita
var carta: Control
var spazio: Control           # foglio di rotta in 3D
var tabella: Control          # Tabelle Operazioni
var scheda: Control           # scheda informazioni dello Spazio Computer
var vista_sx := "rotta"
var pannello_sx: Control
var plancia: Control          # la nave con Equipaggi e impianti
var diorama: Control          # lo sbarco in 3D
var sbarco_box: Control
var mini_tabella: Control     # l'ultimo tiro sopra il diorama
var mini_box: Control
var sel_equip: Array = []     # Equipaggi scelti toccandoli nel diorama
var stato_visto := ""
var vista_bottoni := {}
var vista_righe := {}         # per ogni vista la sua riga di comandi
var tiro_i := -1              # quale tiro di partita.tiri si mostra
var tiri_visti := 0
var info_vista := 0
var scheda_pid := -1
var regole := {}
var corpo: Control            # contenitore della schermata corrente
var azioni: VBoxContainer     # pannello azioni (a destra in basso)
var diario_lbl: RichTextLabel
var barra_lbl: Label
var avviso_lbl: Label
var pagina := 0               # quanti messaggi indietro rispetto all'ultimo
var mostrati := 1             # messaggi entrati nell'ultima schermata del diario
var verticale := false        # schermo in piedi (iPad o telefono in verticale)
var passaggio := false        # schermata "passa il dispositivo"
# stato dei controlli
var seg: Array = []
var n_parsec := 5
var atterra := false
var atteggiamento := 0
var zona_pref := 0
var in_decollo := false
var iper := false              # C.A.A.: rotta in iperspazio
var lancia_fi := false         # C.A.A.: fuoco di bordo con il Furor Ignis
var lancia_po := false         # C.A.A.: fuoco di bordo con il Preciso Optima
var imago := false             # C.A.A.: Duplicatore Imago attivato
var n_sbarco := -1
var k_bersagli := 0
var cfg := {}
var menu_n := 1
var menu_esterno := false
var menu_tablin := false      # gioco combinato "Ai confini dei Tablin" (II Guida Incontri)
var menu_caa := false         # C.A.A. Tablin: Cohors Ausiliaria Astralis (Gladiator e Droide)
var menu_mosse := 0
var menu_nomi: Array = ["Notius", "Varro", "Livia", "Cassius", "Drusa", "Marcellus"]
var menu_settore := 0         # 0 = generato a caso, poi i settori pronti, poi quelli dell'editor
# rete, salvataggi e settori
var rete: Rete
var modo := "locale"          # "locale" = su questo schermo, "tavolo" = TV e telefoni
var salvata := ""             # partita interrotta (JSON) da riprendere
var settori_pronti: Array = []
var settori_utente: Array = []
# tavolo con i telefoni
var posti_g: Array = []       # per ogni comandante, il suo posto nella stanza
var sedie := {}               # posto -> {uid, nome}
var errori := {}              # comandante -> ultimo rifiuto dello Spazio Computer
var eid := 0
var ultimo_atto := ""
var qr_tex: Texture2D
# Guida Incontri illustrata
var guida: Array = []         # [{id, nome, rif, testo}] in ordine di pagina
var guida_i := 0
var guida_da := "menu"        # dove si torna: "menu" o "gioco"


func _ready() -> void:
	theme = _crea_tema()
	var sfondo := ColorRect.new()
	sfondo.color = FONDO
	sfondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(sfondo)
	corpo = MarginContainer.new()
	corpo.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lato in ["left", "right", "top", "bottom"]:
		corpo.add_theme_constant_override("margin_" + lato, 14)
	add_child(corpo)
	_crea_cassetto()
	_orientamento()
	get_window().size_changed.connect(_cambio_finestra)
	rete = Rete.new()
	add_child(rete)
	rete.evento.connect(_evento)
	var elenco = JSON.parse_string(FileAccess.get_file_as_string("res://dati/settori/elenco.json"))
	for voce in elenco:
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://dati/settori/" + voce.file))
		if d is Dictionary:
			settori_pronti.append(d)
	rete.carica("settori")
	rete.carica("partita")
	var gs := FileAccess.get_file_as_string("user://grafica.txt").strip_edges()
	if gs != "" and Grafica.serie_disponibili().has(gs):
		Grafica.serie = gs
	if OS.get_environment("VII_SCATTO") != "":
		_scatta.call_deferred(OS.get_environment("VII_SCATTO"))
	var seme_prova := OS.get_environment("VII_PROVA")
	if seme_prova != "":
		_avvia_prova(seme_prova)
	else:
		_mostra_menu()


# ------------------------------------------------------------------- tema
func _scatola(colore: Color, bordo := Color.TRANSPARENT, spessore := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = colore
	s.border_color = bordo
	s.set_border_width_all(spessore)
	s.set_content_margin_all(8)
	s.content_margin_left = 12
	s.content_margin_right = 12
	return s


func _crea_tema() -> Theme:
	var t := Theme.new()
	t.default_font = font_n
	t.default_font_size = 17
	t.set_color("font_color", "Label", CHIARO)
	t.set_stylebox("normal", "Button", _scatola(PANNELLO, Color("5a5a5f"), 1))
	t.set_stylebox("hover", "Button", _scatola(Color("4a4a4f"), GIALLO, 1))
	t.set_stylebox("pressed", "Button", _scatola(GIALLO))
	t.set_stylebox("disabled", "Button", _scatola(SCURO, Color("3a3a3d"), 1))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", CHIARO)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color.BLACK)
	t.set_color("font_disabled_color", "Button", Color("77777c"))
	for tipo in ["OptionButton", "CheckButton"]:
		for stato in ["normal", "hover", "pressed", "disabled", "focus"]:
			t.set_stylebox(stato, tipo, t.get_stylebox(stato, "Button"))
		t.set_color("font_color", tipo, CHIARO)
		t.set_color("font_pressed_color", tipo, CHIARO)
	t.set_stylebox("pressed", "OptionButton", _scatola(PANNELLO, GIALLO, 1))
	t.set_stylebox("pressed", "CheckButton", _scatola(PANNELLO, GIALLO, 1))
	t.set_stylebox("panel", "PanelContainer", _scatola(SCURO, Color("4a4a4f"), 1))
	t.set_stylebox("panel", "PopupMenu", _scatola(PANNELLO, GIALLO, 1))
	t.set_stylebox("normal", "LineEdit", _scatola(SCURO, Color("5a5a5f"), 1))
	t.set_stylebox("focus", "LineEdit", _scatola(SCURO, GIALLO, 1))
	t.set_color("default_color", "RichTextLabel", CHIARO)
	return t


func _etichetta(testo: String, dim := 17, colore := CHIARO, titolo := false) -> Label:
	var l := Label.new()
	l.text = testo
	l.add_theme_font_size_override("font_size", dim)
	l.add_theme_color_override("font_color", colore)
	if titolo:
		l.add_theme_font_override("font", font_t)
	return l


func _a_capo(l: Label, larghezza_min := 260) -> Label:
	# testo con a capo automatico: sempre con larghezza minima, mai colonne di una lettera
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = larghezza_min
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _bottone(testo: String, azione: Callable, largh := 0) -> Button:
	var b := Button.new()
	b.text = testo
	b.pressed.connect(azione)
	if largh > 0:
		b.custom_minimum_size.x = largh
	b.custom_minimum_size.y = 40
	return b


func _contatore(nome: String, valore: int, cambia: Callable, minimo := 0, massimo := 99) -> HBoxContainer:
	var riga := HBoxContainer.new()
	var l := _etichetta(nome, 16)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size.x = 150
	l.clip_text = true
	riga.add_child(l)
	var meno := _bottone("-", func(): cambia.call(maxi(minimo, valore - 1)), 40)
	meno.disabled = valore <= minimo
	riga.add_child(meno)
	var v := _etichetta(str(valore), 18, GIALLO)
	v.add_theme_font_override("font", font_b)
	v.custom_minimum_size.x = 34
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	riga.add_child(v)
	var piu := _bottone("+", func(): cambia.call(mini(massimo, valore + 1)), 40)
	piu.disabled = valore >= massimo
	riga.add_child(piu)
	return riga


func _svuota(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


func _pannello(titolo: String) -> Array:
	var pc := PanelContainer.new()
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	pc.add_child(vb)
	if titolo != "":
		vb.add_child(_etichetta(titolo, 15, GIALLO, true))
	return [pc, vb]


# ------------------------------------------------------------------- menu
func _mostra_menu() -> void:
	partita = null
	modo = "locale"
	_svuota(corpo)
	var centro := CenterContainer.new()
	corpo.add_child(centro)
	var pan := _pannello("")
	pan[0].custom_minimum_size = Vector2(minf(760, get_viewport_rect().size.x - 40), 0)
	centro.add_child(pan[0])
	var vb: VBoxContainer = pan[1]
	vb.add_theme_constant_override("separation", 10)
	var t := _etichetta("VII LEGIO", 60, GIALLO, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var st := _etichetta("ARMA DELLO SPAZIO DELLA REPUBBLICA SOLARE", 17, CHIARO, true)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(st)
	vb.add_child(_a_capo(_etichetta("Lo Spazio Computer è l'applicazione: prepara la galassia in segreto, segue le rotte, legge la Guida Incontri e tira i dadi. Voi siete gli Ufficiali Comandanti.", 15, Color("b9b6af")), 560))
	if salvata != "":
		var rip := _bottone("RIPRENDI LA PARTITA INTERROTTA", _riprendi)
		rip.add_theme_font_override("font", font_t)
		rip.custom_minimum_size.y = 48
		vb.add_child(rip)
	var est := CheckButton.new()
	est.text = "Spazio esterno (gioco avanzato: rischi spaziali, navi aliene, specialisti)"
	est.button_pressed = menu_esterno
	est.custom_minimum_size.y = 40
	est.toggled.connect(_poni.bind("menu_esterno", func(): pass))
	vb.add_child(est)
	var gioco := OptionButton.new()
	gioco.add_item("Gioco: VII Legio")
	gioco.add_item("Gioco: Ai confini dei Tablin (II Guida Incontri, nuove razze)")
	gioco.add_item("Gioco: C.A.A. Tablin (Cohors Ausiliaria Astralis, Gladiator e Droide)")
	gioco.selected = 2 if menu_caa else (1 if menu_tablin else 0)
	gioco.custom_minimum_size = Vector2(300, 40)
	gioco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gioco.item_selected.connect(func(i): menu_tablin = i == 1; menu_caa = i == 2)
	vb.add_child(gioco)
	vb.add_child(_contatore("Partita a tempo: mosse (0 = fino a Fabius)", menu_mosse, _poni.bind("menu_mosse", _mostra_menu), 0, 200))
	var os := OptionButton.new()
	os.add_item("Settore: generato dallo Spazio Computer")
	for d in settori_pronti:
		os.add_item("Settore pronto: %s" % d.nome)
	for d in settori_utente:
		os.add_item("Il mio settore: %s" % d.nome)
	menu_settore = clampi(menu_settore, 0, os.item_count - 1)
	os.selected = menu_settore
	os.custom_minimum_size.y = 40
	os.item_selected.connect(_poni.bind("menu_settore", func(): pass))
	os.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	os.custom_minimum_size.x = 300
	var riga_os := HBoxContainer.new()
	riga_os.add_theme_constant_override("separation", 8)
	riga_os.add_child(os)
	riga_os.add_child(_scelta_serie())
	vb.add_child(riga_os)
	# su questo schermo
	var loc := _pannello("SU QUESTO SCHERMO")
	vb.add_child(loc[0])
	loc[1].add_child(_contatore("Ufficiali Comandanti (ci si passa lo schermo)", menu_n, _poni.bind("menu_n", _mostra_menu), 1, 6))
	var nomi := GridContainer.new()
	nomi.columns = 3
	for i in menu_n:
		var le := LineEdit.new()
		le.text = menu_nomi[i]
		le.max_length = 14
		le.custom_minimum_size = Vector2(170, 40)
		le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		le.text_changed.connect(_nome_menu.bind(i))
		nomi.add_child(le)
	loc[1].add_child(nomi)
	var via := _bottone("INIZIA L'ESPLORAZIONE", _nuova_partita)
	via.add_theme_font_override("font", font_t)
	via.custom_minimum_size.y = 50
	loc[1].add_child(via)
	# con i telefoni
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 8)
	if rete.telefoni_possibili():
		var tel := _bottone("TAVOLO CON I TELEFONI", _apri_tavolo)
		tel.add_theme_font_override("font", font_t)
		tel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tel.custom_minimum_size.y = 50
		riga.add_child(tel)
	var ed := _bottone("EDITOR DI SETTORI", _mostra_editor)
	ed.add_theme_font_override("font", font_t)
	ed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ed.custom_minimum_size.y = 50
	riga.add_child(ed)
	var gu := _bottone("GUIDA INCONTRI", _apri_guida.bind("", "menu"))
	gu.add_theme_font_override("font", font_t)
	gu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gu.custom_minimum_size.y = 50
	riga.add_child(gu)
	vb.add_child(riga)
	if rete.telefoni_possibili():
		vb.add_child(_a_capo(_etichetta("Tavolo con i telefoni: questo schermo (meglio una TV) mostra solo ciò che è pubblico; ogni comandante entra inquadrando il QR code e gioca dal telefono, anche da lontano.", 13, Color("9a978f")), 560))
	vb.add_child(_a_capo(_etichetta("VII Legio è un gioco di Marco Donadoni illustrato da Silvio Cadelo, International Team 1982. Versione digitale non ufficiale.", 12, Color("8d8a84")), 560))


# ---------------------------------------------------------- illustrazioni
func _scelta_serie() -> OptionButton:
	var o := OptionButton.new()
	var serie := Grafica.serie_disponibili()
	for s in serie:
		o.add_item("Illustrazioni: " + Grafica.nome_serie(s))
	o.selected = maxi(0, serie.find(Grafica.serie))
	o.custom_minimum_size = Vector2(260, 40)
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.tooltip_text = "Le immagini che mancano nella serie scelta vengono prese dall'originale."
	o.item_selected.connect(_cambia_serie)
	return o


func _cambia_serie(i: int) -> void:
	Grafica.serie = Grafica.serie_disponibili()[i]
	var f := FileAccess.open("user://grafica.txt", FileAccess.WRITE)
	if f:
		f.store_string(Grafica.serie)
	if modo == "tavolo" and partita != null:
		_pubblica()
		_mostra_tavolo()


## Un'illustrazione della serie scelta in una cornice color carta; null se non c'e'.
func _illustrazione(cat: String, id: String, minimo: Vector2) -> Control:
	var tex := Grafica.texture(cat, id) if id != "" else null
	if tex == null:
		return null
	var cornice := PanelContainer.new()
	var sb := _scatola(Color("f3f0e8"))
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	cornice.add_theme_stylebox_override("panel", sb)
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = minimo
	tr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cornice.add_child(tr)
	return cornice


func _carica_guida() -> void:
	if not guida.is_empty():
		return
	var R := Partita.carica_regole()
	for cid in R.creature:
		var c: Dictionary = R.creature[cid]
		guida.append({"id": cid, "nome": c.nome + (" (II Guida, Tablin)" if int(c.get("guida", 1)) == 2 else ""), "rif": str(c.rif), "testo": c.testo})
	guida.append({"id": "oz", "nome": "Minerali di Oz", "rif": "1/9", "testo": R.speciali.oz.testo})
	guida.append({"id": "secor", "nome": "Piante Secor", "rif": "2/13", "testo": R.speciali.secor.testo})
	# le tavole tecniche della Legio (parte 00 della Guida Incontri)
	var tec = JSON.parse_string(FileAccess.get_file_as_string("res://dati/tecnica.json"))
	var tecniche: Array = []
	if tec is Array:
		for t in tec:
			tecniche.append({"id": t.id, "nome": "%s - %s" % [t.nome, t.sotto], "rif": t.rif if t.rif != "" else "00", "testo": t.testo, "cat": "tecnica"})
	guida.sort_custom(func(a, b): return _ordine_rif(a.rif) < _ordine_rif(b.rif))
	guida = tecniche + guida


## Ordine delle pagine: prima la I Guida (1/1 ... 3/18), poi la II (T/, ST/, A/, E/).
static func _ordine_rif(rif: String) -> int:
	var pz := rif.split("/")
	if pz.size() < 2:
		return 0
	var parti := {"T": 10, "ST": 11, "A": 12, "E": 13}
	var capo: int = parti.get(pz[0], int(pz[0]))
	return capo * 100 + int(pz[1])


func _apri_guida(id: String, da: String) -> void:
	_carica_guida()
	guida_da = da
	for i in guida.size():
		if guida[i].id == id:
			guida_i = i
	_mostra_guida()


func _mostra_guida() -> void:
	_svuota(corpo)
	var voce: Dictionary = guida[guida_i]
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	corpo.add_child(vb)
	var barra := HBoxContainer.new()
	barra.add_theme_constant_override("separation", 10)
	var titolo := _etichetta("GUIDA INCONTRI", 30, GIALLO, true)
	if verticale:
		vb.add_child(titolo)  # in piedi il titolo sta sopra, altrimenti la barra non entra
	else:
		barra.add_child(titolo)
	var elenco := OptionButton.new()
	for v in guida:
		elenco.add_item("%s  %s" % [v.rif, v.nome])
	elenco.selected = guida_i
	elenco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	elenco.custom_minimum_size = Vector2(220, 40)
	elenco.item_selected.connect(func(i): guida_i = i; _mostra_guida())
	barra.add_child(elenco)
	barra.add_child(_bottone("Precedente", func(): guida_i = posmod(guida_i - 1, guida.size()); _mostra_guida(), 120))
	barra.add_child(_bottone("Seguente", func(): guida_i = posmod(guida_i + 1, guida.size()); _mostra_guida(), 110))
	barra.add_child(_bottone("Torna al gioco" if guida_da == "gioco" else "Menu", _chiudi_guida, 140 if guida_da == "gioco" else 90))
	vb.add_child(barra)
	var hb := BoxContainer.new()
	hb.vertical = verticale
	hb.add_theme_constant_override("separation", 12)
	hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(hb)
	var img := _illustrazione(voce.get("cat", "creature"), voce.id, Vector2(260, 260))
	if img:
		img.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		img.size_flags_vertical = Control.SIZE_EXPAND_FILL
		img.size_flags_stretch_ratio = 1.4
		hb.add_child(img)
	var pan := _pannello("%s  -  %s" % [voce.rif, voce.nome.to_upper()])
	pan[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pan[0].size_flags_vertical = Control.SIZE_EXPAND_FILL
	hb.add_child(pan[0])
	var rl := RichTextLabel.new()
	rl.bbcode_enabled = false
	rl.scroll_active = false
	rl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rl.custom_minimum_size = Vector2(300, 160)
	pan[1].add_child(rl)
	rl.resized.connect(_adatta_testo.bind(rl, voce.testo, 21, 11))
	var credito := "Tavole originali di Silvio Cadelo (International Team 1982 / Studio Supernova)."
	if voce.get("cat", "") == "tecnica":
		credito = "Tavole tecniche della Guida Incontri, parte 00: l'equipaggiamento della VII Legio."
	elif Grafica.serie != "originale" and Grafica.ha("creature", voce.id):
		credito = "Illustrazioni: %s, dalle tavole originali di Silvio Cadelo." % Grafica.nome_serie(Grafica.serie)
	vb.add_child(_a_capo(_etichetta(credito, 13, Color("8d8a84")), 400))


func _chiudi_guida() -> void:
	if guida_da == "gioco" and partita != null:
		_mostra_gioco()
	else:
		_mostra_menu()


## Il testo intero nel riquadro: il carattere scende finche' non ci sta (niente barre di scorrimento).
func _adatta_testo(rl: RichTextLabel, testo: String, massimo: int, minimo: int) -> void:
	if not is_instance_valid(rl) or rl.size.y < 20:
		return
	rl.text = testo
	for dim in range(massimo, minimo - 1, -1):
		rl.add_theme_font_size_override("normal_font_size", dim)
		if rl.get_content_height() <= rl.size.y:
			return


func _nome_menu(nuovo: String, i: int) -> void:
	menu_nomi[i] = nuovo


func _settore_scelto():
	if menu_settore <= 0:
		return null
	if menu_settore - 1 < settori_pronti.size():
		return settori_pronti[menu_settore - 1]
	var i := menu_settore - 1 - settori_pronti.size()
	return settori_utente[i] if i < settori_utente.size() else null


func _nuova_partita() -> void:
	var nomi: Array = []
	for i in menu_n:
		var n: String = menu_nomi[i].strip_edges()
		nomi.append(n if n != "" else "Comandante %d" % (i + 1))
	modo = "locale"
	partita = Partita.new()
	partita.inizia(nomi, {"esterno": menu_esterno, "mosse_max": menu_mosse, "tablin": menu_tablin, "caa": menu_caa}, int(Time.get_unix_time_from_system()), _settore_scelto())
	_reimposta_controlli()
	_salva_partita()
	_mostra_gioco()


# ------------------------------------------------------------ salvataggi
func _salva_partita() -> void:
	if partita == null:
		return
	if partita.finita:
		salvata = ""
		rete.salva("partita", "")
		return
	salvata = JSON.stringify({"modo": modo, "partita": partita.in_dizionario(), "posti": posti_g,
		"sedie": sedie, "codice": rete.codice, "ultimo": ultimo_atto})
	rete.salva("partita", salvata)


func _riprendi() -> void:
	var d = JSON.parse_string(salvata)
	if not d is Dictionary:
		salvata = ""
		_mostra_menu()
		return
	partita = Partita.new()
	partita.da_dizionario(d.partita)
	modo = d.get("modo", "locale")
	_reimposta_controlli()
	if modo == "tavolo":
		posti_g = []
		for x in d.get("posti", []):
			posti_g.append(int(x))
		sedie = {}
		for k in d.get("sedie", {}):
			sedie[int(k)] = d.sedie[k]
		ultimo_atto = str(d.get("ultimo", ""))
		rete.avvia(str(d.get("codice", "")))
		_mostra_tavolo()
	else:
		_mostra_gioco()


func _evento(e: Dictionary) -> void:
	match e.get("e", ""):
		"caricato":
			if e.chiave == "partita":
				salvata = str(e.j)
			elif e.chiave == "settori":
				var l = JSON.parse_string(str(e.j)) if str(e.j) != "" else []
				settori_utente = l if l is Array else []
			if _in_menu():
				_mostra_menu()
		"stanza":
			var bits := rete.qr(rete.url)
			qr_tex = _texture_qr(bits)
			_pubblica()
			_mostra_tavolo()
		"posto":
			sedie[int(e.i)] = {"uid": e.uid, "nome": e.nome}
			_pubblica()
			if partita == null or modo == "tavolo":
				_mostra_tavolo()
		"via":
			sedie.erase(int(e.i))
			if modo == "tavolo":
				_mostra_tavolo()
		"azione":
			_azione_telefono(e)
		"errore":
			if modo == "tavolo":
				_mostra_tavolo(str(e.msg))


func _in_menu() -> bool:
	return modo == "locale" and partita == null and corpo.get_child_count() > 0 and corpo.get_child(0) is CenterContainer


# ------------------------------------------------------------ settori dell'editor
func _mostra_editor() -> void:
	partita = null
	_svuota(corpo)
	var ed := EditorSettoriScript.new()
	ed.ui = self
	ed.set_anchors_preset(Control.PRESET_FULL_RECT)
	corpo.add_child(ed)


func salva_settore(d: Dictionary) -> void:
	for i in settori_utente.size():
		if str(settori_utente[i].nome) == str(d.nome):
			settori_utente[i] = d
			rete.salva("settori", JSON.stringify(settori_utente))
			return
	settori_utente.append(d)
	rete.salva("settori", JSON.stringify(settori_utente))


func elimina_settore(nome: String) -> void:
	for i in settori_utente.size():
		if str(settori_utente[i].nome) == nome:
			settori_utente.remove_at(i)
			rete.salva("settori", JSON.stringify(settori_utente))
			return


func gioca_settore(nome: String) -> void:
	for i in settori_utente.size():
		if str(settori_utente[i].nome) == nome:
			menu_settore = 1 + settori_pronti.size() + i
			if settori_utente[i].get("reti", []).any(func(a): return not a.is_empty()) or settori_utente[i].get("bn", []).size() == 2:
				menu_esterno = true
	_mostra_menu()


# ------------------------------------------------------------ tavolo con i telefoni
func _apri_tavolo() -> void:
	modo = "tavolo"
	partita = null
	sedie = {}
	posti_g = []
	errori = {}
	ultimo_atto = ""
	rete.avvia("")
	_mostra_tavolo()


func _texture_qr(bits: String) -> Texture2D:
	var n := int(round(sqrt(bits.length())))
	if n < 10:
		return null
	var bordo := 3
	var img := Image.create(n + bordo * 2, n + bordo * 2, false, Image.FORMAT_RGB8)
	img.fill(Color.WHITE)
	for y in n:
		for x in n:
			if bits[y * n + x] == "1":
				img.set_pixel(x + bordo, y + bordo, Color.BLACK)
	img.resize((n + bordo * 2) * 8, (n + bordo * 2) * 8, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)


func _qr_box(lato: int) -> Control:
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	if qr_tex != null:
		var tr := TextureRect.new()
		tr.texture = qr_tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(lato, lato)
		vb.add_child(tr)
	var c := _etichetta("CODICE %s" % rete.codice if rete.codice != "" else "Apro il tavolo...", 22 if lato > 150 else 16, GIALLO, true)
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(c)
	return vb


func _mostra_tavolo(errore := "") -> void:
	_svuota(corpo)
	if partita == null:
		_mostra_sala(errore)
		return
	var pub: Dictionary = Viste.pubblica(partita, posti_g)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	corpo.add_child(vb)
	var barra := HBoxContainer.new()
	barra.add_theme_constant_override("separation", 18)
	barra.add_child(_etichetta("VII LEGIO", 34, GIALLO, true))
	var chi: Dictionary = pub.g[pub.turno]
	var stato := _etichetta("PARTITA FINITA - vince %s" % pub.g[pub.vinc].n if pub.finita else "Mossa %d   -   tocca a %s %s" % [pub.mossa, chi.grado, chi.n], 22)
	stato.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stato.clip_text = true
	stato.custom_minimum_size.x = 300
	barra.add_child(stato)
	barra.add_child(_bottone("Schermo intero", rete.schermo_intero, 170))
	barra.add_child(_bottone("Menu", _mostra_menu, 90))
	vb.add_child(barra)
	var hb := BoxContainer.new()
	hb.vertical = verticale
	hb.add_theme_constant_override("separation", 12)
	hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(hb)
	var sx := VBoxContainer.new()
	sx.add_theme_constant_override("separation", 12)
	sx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sx.size_flags_stretch_ratio = 0.8
	hb.add_child(sx)
	var com := _pannello("UFFICIALI COMANDANTI")
	com[0].size_flags_vertical = Control.SIZE_EXPAND_FILL
	sx.add_child(com[0])
	var stati := {"base": "al pianeta base", "spazio": "in volo", "pianeta": "atterrato", "agganciato": "agganciato da una nave aliena"}
	for i in pub.g.size():
		var q: Dictionary = pub.g[i]
		var riga := HBoxContainer.new()
		var segno := _etichetta(">" if i == pub.turno and not pub.finita else " ", 22, GIALLO, true)
		segno.custom_minimum_size.x = 22
		riga.add_child(segno)
		var sag := _illustrazione("navi", str(q.nave).to_lower(), Vector2(96, 34))
		if sag:
			sag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			sag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			riga.add_child(sag)
		var nome := _etichetta("%s %s" % [q.grado, q.n], 21, GIALLO if i == pub.turno else CHIARO)
		nome.add_theme_font_override("font", font_b)
		nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nome.clip_text = true
		nome.custom_minimum_size.x = 160
		riga.add_child(nome)
		var info := _etichetta("%s, %s   punti %d/%d" % [q.nave, stati.get(q.stato, q.stato), q.punti, q.promo], 17)
		info.custom_minimum_size.x = 250
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		riga.add_child(info)
		com[1].add_child(riga)
	# l'ultimo tiro sulle Tabelle Operazioni e la scheda informazioni dell'ultimo pianeta
	var tiro: Dictionary = pub.get("tiro", {})
	var inf: Dictionary = pub.get("info", {})
	if not tiro.is_empty() or not inf.is_empty():
		com[0].size_flags_vertical = Control.SIZE_FILL
		var mezzo := HBoxContainer.new()
		mezzo.add_theme_constant_override("separation", 12)
		mezzo.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sx.add_child(mezzo)
		if regole.is_empty():
			regole = Partita.carica_regole()
		if not tiro.is_empty():
			var pt := _pannello("ULTIMO TIRO - TABELLE OPERAZIONI")
			pt[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pt[0].size_flags_vertical = Control.SIZE_EXPAND_FILL
			mezzo.add_child(pt[0])
			var tb = TabellaScript.new()
			tb.font = font_n
			tb.font_b = font_b
			tb.R = regole
			tb.size_flags_vertical = Control.SIZE_EXPAND_FILL
			tb.custom_minimum_size = Vector2(260, 180)
			pt[1].add_child(tb)
			tb.mostra(tiro)
		if not inf.is_empty():
			var ps := _pannello("SCHEDA INFORMAZIONI - PIANETA %d" % (int(inf.pid) + 1))
			ps[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ps[0].size_flags_vertical = Control.SIZE_EXPAND_FILL
			ps[0].size_flags_stretch_ratio = 1.6
			mezzo.add_child(ps[0])
			var sk = SchedaScript.new()
			sk.font = font_n
			sk.font_b = font_b
			sk.R = regole
			sk.size_flags_vertical = Control.SIZE_EXPAND_FILL
			sk.custom_minimum_size = Vector2(360, 180)
			ps[1].add_child(sk)
			sk.mostra({"id": int(inf.pid), "info": inf.info, "base": false}, inf.ultima)
	var basso := HBoxContainer.new()
	basso.add_theme_constant_override("separation", 12)
	sx.add_child(basso)
	var qr := _pannello("ENTRA O RIENTRA")
	basso.add_child(qr[0])
	qr[1].add_child(_qr_box(150))
	var inc: Dictionary = pub.get("inc", {})
	if not inc.is_empty():
		var ui := _pannello("ULTIMO INCONTRO")
		ui[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		basso.add_child(ui[0])
		var riga_i := HBoxContainer.new()
		riga_i.add_theme_constant_override("separation", 10)
		riga_i.size_flags_vertical = Control.SIZE_EXPAND_FILL
		ui[1].add_child(riga_i)
		var im := _illustrazione("creature", inc.id, Vector2(170, 170))
		if im:
			riga_i.add_child(im)
		var testo_i := VBoxContainer.new()
		testo_i.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		testo_i.add_child(_a_capo(_etichetta(str(inc.nome).to_upper(), 20, GIALLO, true), 140))
		testo_i.add_child(_a_capo(_etichetta("Guida Incontri %s" % inc.rif, 15), 140))
		if str(inc.get("chi", "")) != "":
			testo_i.add_child(_a_capo(_etichetta("incontrati da %s" % inc.chi, 15, Color("b9b6af")), 140))
		riga_i.add_child(testo_i)
	var dx := _pannello("SPAZIO COMPUTER - COMUNICAZIONI PUBBLICHE")
	dx[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dx[0].size_flags_vertical = Control.SIZE_EXPAND_FILL
	dx[0].size_flags_stretch_ratio = 1.2
	hb.add_child(dx[0])
	var rl := RichTextLabel.new()
	rl.bbcode_enabled = true
	rl.scroll_active = false
	rl.scroll_following = true
	rl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rl.custom_minimum_size = Vector2(380, 200)
	rl.add_theme_font_size_override("normal_font_size", 19)
	rl.add_theme_font_size_override("bold_font_size", 19)
	rl.add_theme_font_override("bold_font", font_b)
	dx[1].add_child(rl)
	rl.resized.connect(_riempi_diario_tv.bind(rl, pub.diario))
	if errore != "":
		dx[1].add_child(_a_capo(_etichetta(errore, 15, ROSSO), 300))


func _riempi_diario_tv(rl: RichTextLabel, voci: Array) -> void:
	var righe: Array = []
	for v in voci:
		righe.append([int(v.m), str(v.t)])
	riempi_testo(rl, righe)


## Riempie un riquadro di testo dal messaggio piu' recente all'indietro, finche' c'e' posto davvero
## (misurando l'altezza del testo, senza barre di scorrimento). Restituisce quanti messaggi sono entrati.
func riempi_testo(rl: RichTextLabel, righe: Array, salta := 0) -> int:
	if not is_instance_valid(rl) or rl.size.y < 20:
		return 1
	var blocchi: Array = []
	var fine := righe.size() - salta
	for i in range(fine - 1, -1, -1):
		var t: String = str(righe[i][1]).replace("[", "(").replace("]", ")")
		var blocco := "[color=#f2c21a][b]M%d[/b][/color]  %s" % [righe[i][0], t]
		blocchi.push_front(blocco)
		rl.text = "\n".join(blocchi)
		if rl.get_content_height() > rl.size.y:
			# il messaggio piu' vecchio non entra intero: lo accorcio (per leggerlo tutto: Messaggi precedenti)
			var corto := t
			var entrato := false
			while corto.length() > 60:
				corto = corto.left(int(corto.length() * 0.85))
				blocchi[0] = "[color=#f2c21a][b]M%d[/b][/color]  %s..." % [righe[i][0], corto]
				rl.text = "\n".join(blocchi)
				if rl.get_content_height() <= rl.size.y:
					entrato = true
					break
			if not entrato and blocchi.size() > 1:
				blocchi.pop_front()
			break
	rl.text = "\n".join(blocchi)
	return maxi(1, blocchi.size())


func _mostra_sala(errore: String) -> void:
	var hb := BoxContainer.new()
	hb.vertical = verticale
	hb.add_theme_constant_override("separation", 16)
	corpo.add_child(hb)
	var sx := _pannello("")
	sx[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sx[0].size_flags_vertical = Control.SIZE_EXPAND_FILL
	hb.add_child(sx[0])
	sx[1].add_child(_etichetta("VII LEGIO", 56, GIALLO, true))
	sx[1].add_child(_a_capo(_etichetta("Inquadra il codice con il telefono, oppure apri la pagina qui sotto e scrivi il codice.", 18), 320))
	var centro := CenterContainer.new()
	centro.size_flags_vertical = Control.SIZE_EXPAND_FILL
	centro.add_child(_qr_box(300))
	sx[1].add_child(centro)
	if rete.url != "":
		sx[1].add_child(_a_capo(_etichetta(rete.url, 15, Color("9a978f")), 320))
	if errore != "":
		sx[1].add_child(_a_capo(_etichetta("Problema con il collegamento: " + errore, 15, ROSSO), 320))
	var dx := _pannello("A BORDO")
	dx[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dx[0].size_flags_vertical = Control.SIZE_EXPAND_FILL
	hb.add_child(dx[0])
	var chiavi := sedie.keys()
	chiavi.sort()
	if chiavi.is_empty():
		dx[1].add_child(_etichetta("Nessun comandante ancora.", 18, Color("9a978f")))
	for k in chiavi:
		dx[1].add_child(_etichetta("Ufficiale Comandante %s" % sedie[k].nome, 21))
	var spazio := Control.new()
	spazio.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dx[1].add_child(spazio)
	var est := CheckButton.new()
	est.text = "Spazio esterno (gioco avanzato)"
	est.button_pressed = menu_esterno
	est.custom_minimum_size.y = 40
	est.toggled.connect(_poni.bind("menu_esterno", func(): pass))
	dx[1].add_child(est)
	menu_caa = false  # [la C.A.A. per ora si gioca su un solo schermo]
	var tab := CheckButton.new()
	tab.text = "Ai confini dei Tablin"
	tab.button_pressed = menu_tablin
	tab.custom_minimum_size.y = 40
	tab.toggled.connect(_poni.bind("menu_tablin", func(): pass))
	dx[1].add_child(tab)
	dx[1].add_child(_contatore("Mosse (0 = fino a Fabius)", menu_mosse, _poni.bind("menu_mosse", _mostra_tavolo.bind("")), 0, 200))
	var os := OptionButton.new()
	os.add_item("Settore: generato dallo Spazio Computer")
	for d in settori_pronti:
		os.add_item("Settore pronto: %s" % d.nome)
	for d in settori_utente:
		os.add_item("Il mio settore: %s" % d.nome)
	os.selected = clampi(menu_settore, 0, os.item_count - 1)
	os.custom_minimum_size.y = 40
	os.item_selected.connect(_poni.bind("menu_settore", func(): pass))
	dx[1].add_child(os)
	var via := _bottone("INIZIA L'ESPLORAZIONE", _avvia_tavolo)
	via.add_theme_font_override("font", font_t)
	via.custom_minimum_size.y = 56
	via.disabled = chiavi.is_empty()
	dx[1].add_child(via)
	dx[1].add_child(_bottone("Torna al menu", _mostra_menu))


func _avvia_tavolo() -> void:
	var chiavi := sedie.keys()
	chiavi.sort()
	if chiavi.is_empty() or partita != null:
		return
	var nomi: Array = []
	posti_g = []
	for k in chiavi:
		nomi.append(str(sedie[k].nome))
		posti_g.append(int(k))
	partita = Partita.new()
	partita.inizia(nomi, {"esterno": menu_esterno, "mosse_max": menu_mosse, "tablin": menu_tablin}, int(Time.get_unix_time_from_system()), _settore_scelto())
	rete.fase("gioco")
	_pubblica()
	_salva_partita()
	_mostra_tavolo()


func _azione_telefono(e: Dictionary) -> void:
	var id := str(e.get("id", ""))
	if id != "" and ultimo_atto != "" and id <= ultimo_atto:
		return  # gia' eseguita prima di un'interruzione
	if id != "":
		ultimo_atto = id
	if modo != "tavolo":
		return
	if partita == null:
		if e.k == "via":
			_avvia_tavolo()
		return
	var g := posti_g.find(int(e.s))
	if g < 0:
		return
	var v = JSON.parse_string(str(e.v)) if str(e.v) != "" else ""
	var err := partita.comando(g, str(e.k), v)
	if err != "":
		errori[g] = err
		eid += 1
	else:
		errori.erase(g)
	_pubblica()
	_salva_partita()
	_mostra_tavolo()


func _pubblica() -> void:
	if modo != "tavolo":
		return
	if partita == null:
		rete.stato({"fase": "attesa"})
		return
	var seg_vel := {}
	for g in partita.giocatori.size():
		var s: int = posti_g[g]
		if not sedie.has(s):
			continue
		var v := Viste.privata(partita, g, errori.get(g, ""), eid if errori.has(g) else 0)
		seg_vel[str(s)] = Rete.vela(JSON.stringify(v), str(sedie[s].uid) + ":" + rete.codice)
	var pub := Viste.pubblica(partita, posti_g)
	pub["gr"] = Grafica.serie  # i telefoni mostrano la stessa serie di illustrazioni
	rete.stato({"fase": "fine" if partita.finita else "gioco", "pub": pub, "seg": seg_vel})
	if partita.finita:
		rete.fase("fine")


func _avvia_prova(spec: String) -> void:
	# usato dalle verifiche automatiche: VII_PROVA="seme,esterno,passi" oppure "editor" o "sala"
	if spec.begins_with("guida"):
		_apri_guida(spec.get_slice(",", 1), "menu")
		return
	if spec == "editor":
		_mostra_editor()
		corpo.get_child(corpo.get_child_count() - 1)._casuale()
		return
	if spec == "sala" or spec == "tavolo":
		modo = "tavolo"
		sedie = {0: {"uid": "a", "nome": "Notius"}, 1: {"uid": "b", "nome": "Varro"}, 2: {"uid": "c", "nome": "Livia"}}
		if spec == "tavolo":
			menu_esterno = true
			_avvia_tavolo()
			for _i in 6:
				for g in 3:
					partita.comando(g, "allestisci", {"e": 2, "radar": 2, "computer": 1, "serbatoi": 2, "laser": 1, "scudi": 1})
					partita.comando(g, "rotta", {"seg": [{"n": 4, "dir": ["N", "E", "SO"][g]}]})
					partita.comando(g, "fine", "")
			partita._dici(1, "GUIDA INCONTRI 3/15 - HYDRA. Prova.")
			_mostra_tavolo()
		else:
			_mostra_tavolo()
		return
	if spec.begins_with("vista"):
		# scrive le viste per provare il telefono senza rete: VII_PROVA="vista,seme,esterno,passi,file"
		var pz := spec.split(",")
		_avvia_prova("%s,%s,%s" % [pz[1], pz[2], pz[3]])
		var pub := Viste.pubblica(partita, [0, 1])
		pub.g[0].s = 0
		var f := FileAccess.open(pz[4], FileAccess.WRITE)
		f.store_string(JSON.stringify({"pub": pub, "v": Viste.privata(partita, 0)}))
		f.close()
		get_tree().quit()
		return
	var pezzi := spec.split(",")
	partita = Partita.new()
	partita.inizia(["Notius", "Varro"], {"esterno": pezzi.size() > 1 and pezzi[1] == "1", "mosse_max": 0,
		"tablin": OS.get_environment("VII_TABLIN") == "1", "caa": OS.get_environment("VII_CAA") == "1"}, int(pezzi[0]))
	_reimposta_controlli()
	_mostra_gioco()
	var passi := int(pezzi[2]) if pezzi.size() > 2 else 0
	if passi >= 1:
		_conferma_allestimento()
	if passi >= 2:
		seg = [{"n": 5, "dir": "N"}, {"n": 4, "dir": "NE"}]
		# VII_ROTTA="S6,SO3" per provare rotte particolari (es. fino al limite)
		if OS.get_environment("VII_ROTTA") != "":
			seg = []
			for t in OS.get_environment("VII_ROTTA").split(","):
				var dir := t.rstrip("0123456789")
				seg.append({"n": int(t.substr(dir.length())), "dir": dir})
		if OS.get_environment("VII_PAN") != "":  # prova: la carta spostata prima della rotta
			var v := OS.get_environment("VII_PAN").split_floats(",")
			carta.centro += Vector2(v[0], v[1])
			carta.scala = v[2]
			CartaScript._memoria["%d:%d" % [partita.get_instance_id(), partita.di_turno]] = [carta.centro, carta.scala, carta.livello_rel]
		_esegui_rotta()
	if OS.get_environment("VII_RISCHI") == "1":
		# prova: rischi incontrati lungo tre rotte fittizie, e la partita chiusa per svelare quelli veri
		var fg: Array = partita.gioc(0).foglio
		fg.append({"m": 90, "seg": [{"n": 3, "dir": "E"}], "noti": 3, "avv": [], "nota": "rete"})
		fg.append({"m": 91, "seg": [{"n": 3, "dir": "S"}], "noti": 3, "avv": [], "nota": "distorsione"})
		fg.append({"m": 92, "seg": [{"n": 3, "dir": "O"}], "noti": -1, "avv": [], "nota": "", "bn": 2})
		if OS.get_environment("VII_FINITA") == "1":
			partita.finita = true
		_aggiorna()
	if passi == 3:
		for _t in maxi(0, int(OS.get_environment("VII_TURNI")) - 1):
			_fine_turno()
			passaggio = false
		_fine_turno()
		passaggio = false
		_mostra_gioco()
	if passi >= 4:
		# vola verso il pianeta piu' vicino e ci atterra sbarcando gli Equipaggi
		for _giro in 30:
			var q: Dictionary = partita.gioc(0)
			if q.stato == "pianeta":
				break
			var meta: Dictionary = {}
			for pi in partita.settore.pianeti:
				if pi.base or pi.l != q.l or pi.noto:
					continue
				if meta.is_empty() or Settore.dist(pi.x, pi.y, q.x, q.y) < Settore.dist(meta.x, meta.y, q.x, q.y):
					meta = pi
			var dx: int = meta.x - q.x
			var dy: int = meta.y - q.y
			var tratti: Array = []
			var diag := mini(absi(dx), absi(dy))
			var resto := partita.parsec_massimi(0)
			var ns := "S" if dy > 0 else "N"
			var eo := "E" if dx > 0 else "O"
			if diag > 0:
				tratti.append({"n": mini(diag, resto), "dir": ns + eo})
				resto -= mini(diag, resto)
			if absi(dx) > diag and resto > 0:
				tratti.append({"n": mini(absi(dx) - diag, resto), "dir": eo})
			elif absi(dy) > diag and resto > 0:
				tratti.append({"n": mini(absi(dy) - diag, resto), "dir": ns})
			var arriva := partita.costo_rotta(tratti) == maxi(absi(dx), absi(dy))
			if q.stato == "spazio" or q.stato == "base":
				partita.rotta(0, tratti, arriva, {"tipo": "sbarca", "equipaggi": [0]} if arriva else {})
			if q.stato != "pianeta":
				partita.fine_turno()
				partita.fine_turno()
			if q.da_allestire:
				cfg = {}
				_conferma_allestimento()
		if passi >= 5:
			partita.fine_turno()
			partita.fine_turno()
		_mostra_gioco()
	if OS.get_environment("VII_CITTA") != "" and partita != null and partita.gioc(0).stato == "pianeta":
		# C.A.A.: si forza una visita alle citta' Tablin (VII_CITTA = cerca | citta | quartiere)
		var q0: Dictionary = partita.gioc(0)
		var v0: Dictionary = partita.visita_di(0)
		var pi0: Dictionary = partita.settore.pianeti[q0.pid]
		pi0.info.vita = "BIO"
		v0.punti = 3
		v0.a_terra = []
		v0.erase("deve_partire")
		v0.erase("tablin")
		q0.esp = 6
		q0.azione_fatta = false
		q0.ha_mosso = false
		partita.di_turno = 0
		if OS.get_environment("VII_CITTA") != "cerca":
			for _k in 20:
				partita.azione_pianeta(0, {"tipo": "tablin", "passo": "cerca"})
				if v0.has("tablin") and v0.tablin.razza != "":
					break
				v0.erase("tablin")
				v0.erase("deve_partire")
				q0.azione_fatta = false
			if OS.get_environment("VII_CITTA") == "quartiere":
				partita.azione_pianeta(0, {"tipo": "tablin", "passo": "citta", "citta": "grande"})
				if OS.get_environment("VII_QUARTIERE") != "" and v0.has("tablin"):  # prova di un quartiere
					v0.tablin.quartiere = OS.get_environment("VII_QUARTIERE")
					if OS.get_environment("VII_RAZZA") != "":
						v0.tablin.razza = OS.get_environment("VII_RAZZA")
					if v0.tablin.quartiere == "guarnigione" and v0.tablin.guardie.is_empty():
						v0.tablin.guardie = [{"fc": 5.0, "ferito": false}, {"fc": 5.0, "ferito": true}, {"fc": 5.0, "ferito": false}]
		passaggio = false
		_mostra_gioco()
	if OS.get_environment("VII_CASSETTO") != "" and partita != null and not partita.tiri.is_empty():
		for t in partita.tiri.slice(-int(OS.get_environment("VII_CASSETTO"))):
			coda_tiri.append(t)
		_cassetto_prossimo()
	if OS.get_environment("VII_US") != "" and partita != null:
		partita.gioc(0).us = {"tipo": OS.get_environment("VII_US"), "val": 1}
		_mostra_gioco()
	if OS.get_environment("VII_EQ") != "" and partita != null and partita.gioc(0).stato == "pianeta":
		partita.gioc(0).nave.e = [3, 3, 3, 3, 2]
		partita.gioc(0).nave.moduli = ["zip3", "ho12", "sil4"]
		partita.visita_di(0).a_terra = [1, 3]
		_mostra_gioco()
		if OS.get_environment("VII_FUOCO") != "":  # prova dello scontro: fuoco dopo qualche secondo
			get_tree().create_timer(float(OS.get_environment("VII_FUOCO"))).timeout.connect(
				func(): _fai_azione(0, {"tipo": "fuoco", "con": "equipaggi", "equipaggi": [1, 3], "k": 0}))
	if OS.get_environment("VII_VISTA") != "" and partita != null:
		_vista(OS.get_environment("VII_VISTA"))


# ------------------------------------------------------------ schermata gioco
func _reimposta_controlli() -> void:
	seg = []
	atterra = false
	in_decollo = false
	n_sbarco = -1
	k_bersagli = 0
	pagina = 0
	cfg = {}


func _mostra_gioco() -> void:
	_svuota(corpo)
	if passaggio and not partita.finita:
		_mostra_passaggio()
		return
	var g := partita.di_turno
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	corpo.add_child(vb)
	# barra in alto
	var barra := HBoxContainer.new()
	barra.add_theme_constant_override("separation", 18)
	barra.add_child(_etichetta("C.A.A. TABLIN" if partita.caa() else "VII LEGIO", 30, GIALLO, true))
	barra_lbl = _etichetta("", 17)
	barra_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barra_lbl.clip_text = true
	barra_lbl.custom_minimum_size.x = 300
	barra.add_child(barra_lbl)
	barra.add_child(_bottone("Menu", _mostra_menu, 90))
	vb.add_child(barra)
	var hb := BoxContainer.new()
	hb.vertical = verticale
	hb.add_theme_constant_override("separation", 12)
	hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(hb)
	# sinistra: foglio di rotta (2D o 3D), scheda informazioni e Tabelle Operazioni
	var sx := _pannello("")
	pannello_sx = sx[0]
	sx[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sx[0].size_flags_vertical = Control.SIZE_EXPAND_FILL
	sx[0].size_flags_stretch_ratio = 0.55 if verticale else 1.0
	hb.add_child(sx[0])
	var schede := HBoxContainer.new()
	schede.add_theme_constant_override("separation", 4)
	vista_bottoni.clear()
	for v in VISTE_SX:
		var b := _bottone(v[1], _vista.bind(v[0]))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.x = 64
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_font_override("font", font_b)
		vista_bottoni[v[0]] = b
		schede.add_child(b)
	sx[1].add_child(schede)
	if regole.is_empty():
		regole = Partita.carica_regole()
	carta = CartaScript.new()
	carta.font = font_n
	spazio = Spazio3DScript.new()
	spazio.font = font_b
	scheda = SchedaScript.new()
	scheda.font = font_n
	scheda.font_b = font_b
	scheda.R = regole
	tabella = TabellaScript.new()
	tabella.font = font_n
	tabella.font_b = font_b
	tabella.R = regole
	plancia = PlanciaScript.new()
	plancia.font = font_n
	plancia.font_b = font_b
	# sbarco: il diorama con, sopra, l'ultimo tiro sulle Tabelle Operazioni
	sbarco_box = Control.new()
	diorama = DioramaScript.new()
	diorama.font = font_b
	diorama.set_anchors_preset(Control.PRESET_FULL_RECT)
	diorama.equipaggio_toccato.connect(_tocca_equipaggio)
	diorama.alieno_toccato.connect(_tocca_alieno)
	sbarco_box.add_child(diorama)
	mini_box = PanelContainer.new()
	mini_box.add_theme_stylebox_override("panel", _scatola(Color(0.07, 0.07, 0.08, 0.92), GIALLO, 1))
	mini_box.anchor_left = 0.5
	mini_box.anchor_top = 0.52
	mini_box.anchor_right = 1.0
	mini_box.anchor_bottom = 1.0
	mini_box.offset_left = -10
	mini_box.offset_right = -8
	mini_box.offset_bottom = -8
	mini_box.mouse_filter = Control.MOUSE_FILTER_STOP
	var mv := VBoxContainer.new()
	mini_box.add_child(mv)
	mini_tabella = TabellaScript.new()
	mini_tabella.font = font_n
	mini_tabella.font_b = font_b
	mini_tabella.R = regole
	mini_tabella.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mini_tabella.custom_minimum_size = Vector2(200, 120)
	mv.add_child(mini_tabella)
	var chiudi := _bottone("Chiudi la tabella", func(): mini_box.visible = false)
	chiudi.custom_minimum_size.y = 32
	mv.add_child(chiudi)
	mini_box.visible = false
	sbarco_box.add_child(mini_box)
	for c in [carta, spazio, plancia, sbarco_box, scheda, tabella]:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
		c.custom_minimum_size = Vector2(300, 200)
		c.clip_contents = true
		sx[1].add_child(c)
	vista_righe.clear()
	var liv := HBoxContainer.new()
	liv.add_child(_bottone("Livello sopra", _livello.bind(-1), 150))
	liv.add_child(_bottone("Livello sotto", _livello.bind(1), 150))
	liv.add_child(_bottone("Centra sulla nave", _centra, 180))
	sx[1].add_child(liv)
	vista_righe["rotta"] = liv
	vista_righe["spazio"] = liv
	var rs := HBoxContainer.new()
	rs.add_child(_bottone("Pianeta precedente", _scheda_pianeta.bind(-1), 200))
	rs.add_child(_bottone("Pianeta seguente", _scheda_pianeta.bind(1), 190))
	sx[1].add_child(rs)
	vista_righe["scheda"] = rs
	var rn := HBoxContainer.new()
	rn.add_child(_bottone("Centra sulla nave", _centra, 180))
	sx[1].add_child(rn)
	vista_righe["nave"] = rn
	var rb := HBoxContainer.new()
	var spiega := _etichetta("Tocca un alieno per la sua scheda. Trascina per girare il campo." if partita.caa() else "Tocca un Equipaggio a bordo per sceglierlo, un alieno per la sua scheda. Trascina per girare il campo.", 13, Color("b9b6af"))
	spiega.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	spiega.custom_minimum_size.x = 260
	spiega.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rb.add_child(spiega)
	rb.add_child(_bottone("Ultimo tiro", _mostra_mini_tiro, 130))
	sx[1].add_child(rb)
	vista_righe["sbarco"] = rb
	var rt := HBoxContainer.new()
	rt.add_child(_bottone("Tiro precedente", _scorri_tiro.bind(-1), 170))
	rt.add_child(_bottone("Tiro seguente", _scorri_tiro.bind(1), 160))
	var cons := OptionButton.new()
	cons.add_item("Consulta una tabella")
	for k in TabellaScript.INFO:
		cons.add_item("%s  %s" % [k, TabellaScript.INFO[k][0]])
	cons.custom_minimum_size = Vector2(200, 40)
	cons.fit_to_longest_item = false
	cons.clip_text = true
	cons.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cons.item_selected.connect(_consulta)
	rt.add_child(cons)
	sx[1].add_child(rt)
	vista_righe["tabelle"] = rt
	# destra: Spazio Computer e azioni
	var dx := VBoxContainer.new()
	dx.add_theme_constant_override("separation", 10)
	dx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dx.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dx.size_flags_stretch_ratio = 1.25
	hb.add_child(dx)
	var sc := _pannello("SPAZIO COMPUTER")
	sc[0].size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc[0].size_flags_stretch_ratio = 1.0
	dx.add_child(sc[0])
	diario_lbl = RichTextLabel.new()
	diario_lbl.bbcode_enabled = true
	diario_lbl.scroll_active = false
	diario_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	diario_lbl.custom_minimum_size = Vector2(380, 120)
	diario_lbl.add_theme_font_size_override("normal_font_size", 15)
	diario_lbl.add_theme_font_size_override("bold_font_size", 15)
	diario_lbl.add_theme_font_override("bold_font", font_b)
	diario_lbl.resized.connect(_aggiorna_diario)
	sc[1].add_child(diario_lbl)
	var pag := HBoxContainer.new()
	pag.add_child(_bottone("Messaggi precedenti", _pagina.bind(1), 220))
	pag.add_child(_bottone("Ultimi messaggi", _pagina.bind(0), 180))
	sc[1].add_child(pag)
	var az := _pannello("")
	az[0].size_flags_vertical = Control.SIZE_EXPAND_FILL
	az[0].size_flags_stretch_ratio = 1.15
	dx.add_child(az[0])
	azioni = az[1]
	carta.imposta(partita, g)
	tiri_visti = partita.tiri_n
	info_vista = partita.info_ev
	stato_visto = partita.gioc(g).stato
	if stato_visto == "pianeta":
		vista_sx = "sbarco"
	elif stato_visto == "base" and partita.gioc(g).da_allestire:
		vista_sx = "nave"
	elif vista_sx == "sbarco":
		vista_sx = ultima_mappa
	_mostra_vista()
	_aggiorna()


func _mostra_passaggio() -> void:
	var centro := CenterContainer.new()
	corpo.add_child(centro)
	var pan := _pannello("")
	pan[0].custom_minimum_size = Vector2(620, 0)
	centro.add_child(pan[0])
	var g := partita.di_turno
	var t := _etichetta("TOCCA A %s" % partita.gioc(g).nome.to_upper(), 40, GIALLO, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pan[1].add_child(t)
	pan[1].add_child(_a_capo(_etichetta("Mossa %d. Il foglio di rotta è personale: passa il dispositivo al %s." % [partita.mossa, partita._nome(g)], 17), 520))
	pan[1].add_child(_bottone("SONO PRONTO", _pronto))


func _aggiorna() -> void:
	var g := partita.di_turno
	var p: Dictionary = partita.gioc(g)
	var s: Dictionary = partita.scafo(g)
	var nave := "nave da allestire"
	if not p.nave.is_empty():
		var n: Dictionary = p.nave
		var uomini := 0
		for e in n.e:
			uomini += int(e)
		nave = "%s: %d uomini, scudi %d, Laser %d, radar %d, computer %d, serbatoi %d" % [s.nome, uomini, n.scudi, n.laser, n.radar, n.computer, n.serbatoi]
	barra_lbl.text = "Mossa %d   %s %s   Punti %d su %d   %s" % [partita.mossa, Partita.GRADI[p.grado], p.nome, p.punti, int(s.promozione), nave]
	if partita.caa():
		var stato_n := "Gladiator da allestire"
		if not p.nave.is_empty():
			stato_n = "Gladiator: laser %d, scudi %d, radar %d, J.NA %d%s" % [p.nave.laser, p.nave.scudi, p.nave.radar, p.nave.serbatoi, "" if int(p.nave.e[0]) > 0 else ", Droide distrutto"]
		barra_lbl.text = "Mossa %d di %d   %s   Missione %d  Esperienza %d  Politici %d   %s" % [partita.mossa, int(partita.opz.mosse_max), partita._nome(g), p.punti, int(p.esp), int(p.pol), stato_n]
	carta.aggiorna()
	# appena atterrati si va allo sbarco; dopo un tiro sulle Tabelle Operazioni o una nuova
	# informazione, si mostra da se' la tabella o la scheda (durante lo sbarco, la tabella sta
	# sopra il diorama)
	var stato_ora: String = partita.gioc(partita.di_turno).stato
	if stato_ora != stato_visto:
		if stato_ora == "pianeta":
			vista_sx = "sbarco"
			sel_equip.clear()
		elif vista_sx == "sbarco":
			vista_sx = ultima_mappa
		stato_visto = stato_ora
		tiri_visti = partita.tiri_n
		info_vista = partita.info_ev
	if partita.tiri_n != tiri_visti and not partita.tiri.is_empty():
		# i tiri nuovi salgono dal basso, uno dopo l'altro, sulle tabelle originali
		for t in partita.tiri:
			if int(t.k) > tiri_visti and (int(t.g) == partita.di_turno or int(t.g) < 0):
				coda_tiri.append(t)
		tiri_visti = partita.tiri_n
		tiro_i = partita.tiri.size() - 1
		if vista_sx == "sbarco" and coda_tiri.any(func(t): return t.t in ["A", "B"]):
			# sullo sbarco prima salgono le tabelle col tiro, poi si vedono colpi, cariche, ferite e morti
			diorama.attesa_scontro = 0.35 + coda_tiri.size() * (1.7 + 1.6) + 0.45
		_cassetto_prossimo()
	if vista_sx == "sbarco":
		info_vista = partita.info_ev
	elif partita.info_ev != info_vista:
		info_vista = partita.info_ev
		scheda_pid = int(partita.info_ultima.get("pid", -1))
		vista_sx = "scheda"
	_mostra_vista()
	_aggiorna_diario()
	_aggiorna_azioni()


func _aggiorna_diario() -> void:
	if diario_lbl == null or not is_instance_valid(diario_lbl):
		return
	var g := partita.di_turno
	var righe: Array = []
	for v in partita.diario:
		if partita.finita or v.pub or (v.g == g and not v.t.begins_with("[segreto]")):
			righe.append([int(v.m), str(v.t).replace("[segreto] ", "")])
	pagina = clampi(pagina, 0, maxi(0, righe.size() - 1))
	mostrati = riempi_testo(diario_lbl, righe, pagina)


func _errore(msg: String) -> void:
	if msg != "" and avviso_lbl != null and is_instance_valid(avviso_lbl):
		avviso_lbl.text = msg
	elif msg == "":
		_salva_partita()
		_aggiorna()


# ---------------------------------------------------------------- azioni
func _aggiorna_azioni() -> void:
	_svuota(azioni)
	var g := partita.di_turno
	var p: Dictionary = partita.gioc(g)
	avviso_lbl = _a_capo(_etichetta("", 15, ROSSO), 300)
	if partita.finita:
		azioni.add_child(_etichetta("PARTITA FINITA", 26, GIALLO, true))
		azioni.add_child(_a_capo(_etichetta("Vince %s. Nel diario ora compaiono anche i messaggi segreti dello Spazio Computer." % partita.gioc(partita.vincitore).nome, 17), 300))
		azioni.add_child(_bottone("Torna al menu", _mostra_menu))
		return
	if p.stato == "base" and p.da_allestire:
		_azioni_allestimento(g)
	elif p.stato == "agganciato":
		_azioni_agganciato(g)
	elif p.stato == "pianeta":
		_azioni_pianeta(g)
	else:
		_azioni_volo(g)
	azioni.add_child(avviso_lbl)


func _riga_fine_turno(g: int) -> HBoxContainer:
	var riga := HBoxContainer.new()
	riga.add_child(_bottone("FINE TURNO", _fine_turno, 170))
	if partita.gioc(g).stato != "base":
		riga.add_child(_bottone("Ritorno di salvataggio", func(): _errore(partita.salvataggio(g)), 230))
	return riga


func _fine_turno() -> void:
	partita.fine_turno()
	_salva_partita()
	_reimposta_controlli()
	passaggio = partita.giocatori.size() > 1
	_mostra_gioco()


# -- allestimento
func _cfg_base(g: int) -> void:
	if not cfg.is_empty():
		return
	var s: Dictionary = partita.scafo(g)
	cfg = {"e": int(s.min_e), "scudi": 1, "laser": 1, "radar": 2, "computer": 1, "serbatoi": 2, "tot": 0,
		"zip3": 0, "ho12": 0, "sil4": 0, "pers": int(partita.gioc(g).pers), "us": 0, "us_val": 1}


func _cfg_per_motore() -> Dictionary:
	var moduli: Array = []
	for arma in ["zip3", "ho12", "sil4"]:
		for _i in int(cfg[arma]):
			moduli.append(arma)
	var out := {"e": cfg.e, "scudi": cfg.scudi, "laser": cfg.laser, "radar": cfg.radar, "computer": cfg.computer,
		"serbatoi": cfg.serbatoi, "tot": cfg.tot, "moduli": moduli, "pers": cfg.pers}
	if cfg.us > 0:
		out["us"] = {"tipo": SPECIALISTI[cfg.us], "val": cfg.us_val}
	return out


func _azioni_allestimento(g: int) -> void:
	if partita.caa():
		_allestimento_caa(g)
		return
	_cfg_base(g)
	var s: Dictionary = partita.scafo(g)
	var p: Dictionary = partita.gioc(g)
	var usati: int = cfg.e + cfg.scudi + cfg.laser + cfg.radar + cfg.computer + cfg.serbatoi + cfg.tot + cfg.zip3 + cfg.ho12 + cfg.sil4
	var testa := HBoxContainer.new()
	testa.add_theme_constant_override("separation", 12)
	testa.add_child(_etichetta("ALLESTIMENTO NAVE TIPO %s" % s.nome.to_upper(), 20, GIALLO, true))
	var sag := _illustrazione("navi", str(s.nome).to_lower(), Vector2(150, 48))
	if sag:
		sag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		testa.add_child(sag)
	azioni.add_child(testa)
	azioni.add_child(_a_capo(_etichetta("Spazi usati %d su %d.  Minimo %d Equipaggi, massimo %d radar, massimo %d serbatoi (%d parsec ciascuno)." % [usati, int(s.spazi), int(s.min_e), int(s.max_radar), int(s.max_serb), int(s.spinta)], 15), 300))
	var griglia := GridContainer.new()
	griglia.columns = 2
	griglia.add_theme_constant_override("h_separation", 22)
	griglia.add_theme_constant_override("v_separation", 4)
	azioni.add_child(griglia)
	var voci := [["Equipaggi (F.C. 3)", "e"], ["Scudi SOK 9 (dif. 5)", "scudi"], ["Laser ZIP 11 (att. 6)", "laser"],
		["Radar VISUS", "radar"], ["Computer MATER", "computer"], ["Serbatoi J.NA", "serbatoi"],
		["Modulo Laser ZIP 3", "zip3"], ["Modulo aria HO 12", "ho12"], ["Modulo siliconi SIL 4", "sil4"]]
	if s.tot:
		voci.append(["Tot 100%", "tot"])
	for voce in voci:
		var chiave: String = voce[1]
		var riga := _contatore(voce[0], cfg[chiave], _poni_cfg.bind(chiave))
		riga.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		griglia.add_child(riga)
	if partita.opz.esterno:
		if not p.pers_scelta:
			var rp := _contatore("Personalità (0 - 5)", cfg.pers, _poni_cfg.bind("pers"), 0, 5)
			rp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			griglia.add_child(rp)
		var us := OptionButton.new()
		for nome in NOMI_US:
			us.add_item("Specialista: " + nome)
		us.selected = cfg.us
		us.custom_minimum_size.y = 40
		us.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		us.item_selected.connect(_poni_cfg.bind("us"))
		griglia.add_child(us)
		if cfg.us >= 3 and cfg.us <= 6:
			var rv := _contatore("Valore dello specialista", cfg.us_val, _poni_cfg.bind("us_val"), 1, 4)
			rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			griglia.add_child(rv)
	var riga_fine := HBoxContainer.new()
	riga_fine.add_child(_bottone("CONFERMA ALLESTIMENTO", _conferma_allestimento, 280))
	azioni.add_child(riga_fine)
	avviso_lbl.text = partita.controlla_allestimento(g, _cfg_per_motore())
	if plancia != null and is_instance_valid(plancia) and vista_sx == "nave":
		plancia.mostra(partita, g, cfg.duplicate())  # la planimetria si compone mentre si sceglie


## C.A.A.: sei container del Gladiator e dieci spazi del Droide, scelti dagli elenchi della scheda nave.
func _cfg_caa(g: int) -> void:
	if cfg.has("cont"):
		return
	var n: Dictionary = partita.gioc(g).nave
	if not n.is_empty() and n.get("caa", false):
		cfg = {"cont": n.cont.duplicate(), "dmv": n.dmv.duplicate(), "pers": int(partita.gioc(g).pers)}
	else:
		cfg = {"cont": ["jna", "z11", "sok", "vss", "m2", "msl"], "dmv": ["bal", "bal", "bs", "bma", "trd", "bio", "geo", "bot", "el", "mec"],
			"pers": int(partita.gioc(g).pers)}


func _scegli_caa(i: int, chiave: String, scelta: int) -> void:
	var elenco: Array = (Partita.COMP_CAA if chiave == "cont" else Partita.DROIDE_CAA).keys()
	cfg[chiave][scelta] = "" if i == 0 else elenco[i - 1]
	_aggiorna_azioni()


func _allestimento_caa(g: int) -> void:
	_cfg_caa(g)
	var p: Dictionary = partita.gioc(g)
	azioni.add_child(_etichetta("ALLESTIMENTO DEL GLADIATOR", 20, GIALLO, true))
	var costo := partita.costo_caa(g, {"cont": cfg.cont, "dmv": cfg.dmv})
	var spiega := "Prima dotazione a carico della Legio." if not p.get("caa_partito", false) else "Costo in punti missione: %d (ora ne hai %d; il debito si può fare, ma a fine partita azzera la vittoria)." % [costo, p.punti]
	azioni.add_child(_a_capo(_etichetta("Container 1-6 (un J.NA corazzato è già a bordo; al massimo 3 J.NA in tutto). %s" % spiega, 14), 300))
	var gc := GridContainer.new()
	gc.columns = 3
	gc.add_theme_constant_override("h_separation", 6)
	gc.add_theme_constant_override("v_separation", 4)
	azioni.add_child(gc)
	for i in 6:
		gc.add_child(_scelta_caa("cont", i, "%d " % (i + 1)))
	azioni.add_child(_etichetta("DROIDE MULTIUSO VELES (10 spazi, ogni modifica 3 punti)", 15, GIALLO, true))
	var gd := GridContainer.new()
	gd.columns = 5
	gd.add_theme_constant_override("h_separation", 4)
	gd.add_theme_constant_override("v_separation", 4)
	azioni.add_child(gd)
	for i in 10:
		gd.add_child(_scelta_caa("dmv", i, ""))
	var riga_fine := HBoxContainer.new()
	riga_fine.add_theme_constant_override("separation", 12)
	riga_fine.add_child(_bottone("CONFERMA ALLESTIMENTO", _conferma_allestimento, 260))
	if not p.pers_scelta:
		var rp := _contatore("Personalità", cfg.pers, _poni_cfg.bind("pers"), 0, 5)
		rp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		riga_fine.add_child(rp)
	azioni.add_child(riga_fine)
	avviso_lbl.text = partita.controlla_allestimento(g, {"cont": cfg.cont, "dmv": cfg.dmv})
	if plancia != null and is_instance_valid(plancia) and vista_sx == "nave":
		plancia.mostra(partita, g, {"cont": cfg.cont.duplicate(), "dmv": cfg.dmv.duplicate()})


func _scelta_caa(chiave: String, i: int, prefisso: String) -> OptionButton:
	var ob := OptionButton.new()
	var tabella_c: Dictionary = Partita.COMP_CAA if chiave == "cont" else Partita.DROIDE_CAA
	ob.add_item(prefisso + "vuoto")
	var k := 1
	for id in tabella_c:
		var voce: Dictionary = tabella_c[id]
		ob.add_item(prefisso + (("%s  %s, costo %d" % [voce.sigla, voce.nome, int(voce.costo)]) if chiave == "cont" else ("%s  %s" % [voce.sigla, voce.nome])))
		if cfg[chiave][i] == id:
			ob.selected = k
		k += 1
	if cfg[chiave][i] == "":
		ob.selected = 0
	# il testo mostrato e' solo la sigla: i nomi completi stanno nell'elenco
	var sel: String = cfg[chiave][i]
	ob.text = prefisso + (tabella_c[sel].sigla if sel != "" else "vuoto")
	ob.fit_to_longest_item = false
	ob.clip_text = true
	ob.custom_minimum_size = Vector2(110 if chiave == "cont" else 96, 36)
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ob.add_theme_font_size_override("font_size", 14)
	ob.item_selected.connect(_scegli_caa.bind(chiave, i))
	return ob


func _conferma_allestimento() -> void:
	if partita.caa():
		_cfg_caa(partita.di_turno)
		var err0 := partita.allestisci(partita.di_turno, {"cont": cfg.cont, "dmv": cfg.dmv, "pers": cfg.pers})
		if err0 == "":
			cfg = {}
		_errore(err0)
		return
	_cfg_base(partita.di_turno)
	var err := partita.allestisci(partita.di_turno, _cfg_per_motore())
	if err == "":
		cfg = {}
	_errore(err)


# -- volo
func _testo_rotta() -> String:
	if seg.is_empty():
		return "nessuna"
	var pezzi: Array = []
	for s in seg:
		pezzi.append("%d %s" % [s.n, Settore.NOMI_DIR[s.dir]])
	return " + ".join(pezzi)


func _aggiungi_segmento(dir: String) -> void:
	var n := 1 if dir in ["ALTO", "BASSO"] else n_parsec
	if not seg.is_empty() and seg[seg.size() - 1].dir == dir:
		seg[seg.size() - 1].n += n
	else:
		seg.append({"n": n, "dir": dir})
	_aggiorna_azioni()


func _costruttore_rotta(g: int) -> void:
	var massimi := partita.parsec_massimi(g)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	azioni.add_child(hb)
	var bussola := GridContainer.new()
	bussola.columns = 3
	for d in DIR_GRIGLIA:
		if d == "":
			var vuoto := _etichetta(str(n_parsec), 20, GIALLO)
			vuoto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			vuoto.add_theme_font_override("font", font_b)
			bussola.add_child(vuoto)
		else:
			bussola.add_child(_bottone(d, _aggiungi_segmento.bind(d), 52))
	hb.add_child(bussola)
	var lato := VBoxContainer.new()
	lato.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(lato)
	lato.add_child(_contatore("Parsec per tratto", n_parsec, _poni.bind("n_parsec", _aggiorna_azioni), 1, maxi(1, massimi)))
	var vert := HBoxContainer.new()
	vert.add_child(_bottone("ALTO (4 parsec)", _aggiungi_segmento.bind("ALTO"), 170))
	vert.add_child(_bottone("BASSO (4 parsec)", _aggiungi_segmento.bind("BASSO"), 170))
	lato.add_child(vert)
	var canc := HBoxContainer.new()
	canc.add_child(_bottone("Togli l'ultimo tratto", _togli_tratto, 210))
	canc.add_child(_bottone("Azzera", _azzera_rotta, 100))
	lato.add_child(canc)
	var costo := partita.costo_rotta(seg)
	if partita.caa() and partita.n_caa(g, "is") > 0:
		var ci := CheckButton.new()
		ci.text = "Iperspazio: rotta illimitata, un punto errore ogni 10 parsec"
		ci.button_pressed = iper
		ci.custom_minimum_size.y = 36
		ci.toggled.connect(_poni.bind("iper", _aggiorna_azioni))
		azioni.add_child(ci)
	else:
		iper = false
	if iper:
		azioni.add_child(_a_capo(_etichetta("Rotta in iperspazio: %s   (%d parsec, %d punti errore). Non uscire su pianeti, rischi o fuori dalla zona!" % [_testo_rotta(), costo, costo / 10], 16, GIALLO), 300))
		return
	azioni.add_child(_a_capo(_etichetta("Rotta: %s   (%d parsec su %d)" % [_testo_rotta(), costo, massimi], 16, ROSSO if costo > massimi else CHIARO), 300))
	var att := CheckButton.new()
	att.text = "Rotta di atterraggio (termina su un pianeta)"
	att.button_pressed = atterra
	att.custom_minimum_size.y = 40
	att.toggled.connect(_poni.bind("atterra", _aggiorna_azioni))
	azioni.add_child(att)
	if atterra:
		var riga := HBoxContainer.new()
		var ob := OptionButton.new()
		for a in ATTEGGIAMENTI:
			ob.add_item(a)
		ob.selected = atteggiamento
		ob.custom_minimum_size.y = 40
		ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ob.item_selected.connect(func(i): atteggiamento = i)
		riga.add_child(ob)
		if partita.opz.esterno:
			var oz := OptionButton.new()
			for z in Partita.ZONE:
				oz.add_item("Zona a scelta: " + z)
			oz.selected = zona_pref
			oz.custom_minimum_size.y = 40
			oz.item_selected.connect(func(i): zona_pref = i)
			riga.add_child(oz)
		azioni.add_child(riga)


func _atteggiamento_scelto(g: int) -> Dictionary:
	var completi: Array = []
	var n: Dictionary = partita.gioc(g).nave
	for i in n.e.size():
		if n.e[i] >= 3:
			completi.append(i)
	var az := {}
	match atteggiamento:
		0: az = {"tipo": "attendi", "scudi": true}
		1: az = {"tipo": "fuoco", "con": "nave", "k": 0, "scudi": true}
		2: az = {"tipo": "sbarca", "equipaggi": completi}
		3: az = {"tipo": "fuoco", "con": "equipaggi", "equipaggi": completi, "k": 0}
	az["zona"] = Partita.ZONE[zona_pref]
	return az


func _azioni_volo(g: int) -> void:
	var p: Dictionary = partita.gioc(g)
	azioni.add_child(_etichetta("IN VOLO" if p.stato == "spazio" else "AL PIANETA BASE", 20, GIALLO, true))
	if not p.ha_mosso and not p.azione_fatta:
		_costruttore_rotta(g)
	# informazioni dai computer di bordo
	if not p.visti.is_empty() and not p.nave.is_empty():
		var riga := HBoxContainer.new()
		if partita.caa():
			riga.add_child(_etichetta("Mater II: %s" % ("in tilt" if p.info_usate >= 99 else ("%d richieste" % p.info_usate)) if p.nave.computer > 0 else "Nessun Mater II", 15))
		else:
			riga.add_child(_etichetta("Computer %d su %d:" % [p.info_usate, p.nave.computer], 15))
		var quanti := 0
		for pid in p.visti:
			var pi: Dictionary = partita.settore.pianeti[pid]
			if partita.info_completa(pi) or quanti >= 4:
				continue
			quanti += 1
			var b := _bottone("Info pianeta %d" % (pid + 1), func(): _errore(partita.chiedi_info(g, pid)), 150)
			b.disabled = p.info_usate >= p.nave.computer if not partita.caa() else (p.nave.computer <= 0 or p.info_usate >= 99)
			riga.add_child(b)
		if quanti > 0:
			azioni.add_child(riga)
		if p.nave.get("tot", 0) > 0 and not p.ha_mosso and not p.azione_fatta:
			var rt := HBoxContainer.new()
			for pid in p.visti.slice(0, 3):
				if not partita.settore.pianeti[pid].base:
					rt.add_child(_bottone("Tot 100%% sul pianeta %d" % (pid + 1), func(): _errore(partita.lancia_tot(g, pid)), 240))
			azioni.add_child(rt)
	var fine := _riga_fine_turno(g)
	if not p.ha_mosso and not p.azione_fatta:
		var vai := _bottone("ESEGUI LA ROTTA", _esegui_rotta, 220)
		fine.add_child(vai)
		fine.move_child(vai, 0)
	azioni.add_child(fine)


func _esegui_rotta() -> void:
	var g := partita.di_turno
	if seg.is_empty():
		_errore("Dichiara almeno un tratto di rotta.")
		return
	var err := partita.rotta(g, seg, atterra and not iper, _atteggiamento_scelto(g) if atterra and not iper else {}, iper)
	if err == "":
		seg = []
		atterra = false
		iper = false
		pagina = 0
		# dopo la rotta si torna all'ultima mappa usata (2D o 3D), li' dove la si era lasciata
		if vista_sx != "sbarco":
			vista_sx = ultima_mappa
	_errore(err)


# -- agganciato
func _azioni_agganciato(g: int) -> void:
	var a: Dictionary = partita.alieno
	azioni.add_child(_etichetta("AGGANCIATO DA UNA NAVE %s" % a.nome.to_upper(), 20, ROSSO, true))
	azioni.add_child(_a_capo(_etichetta("Attacco %d, difesa %d. Finché sei agganciato non ricevi informazioni dallo Spazio Computer. Ti sganci con 5 o 6." % [int(a.att), int(a.dif)], 16), 300))
	if not partita.gioc(g).azione_fatta:
		var riga := HBoxContainer.new()
		riga.add_child(_bottone("Fuoco con i Laser", func(): _errore(partita.azione_agganciato(g, false)), 220))
		riga.add_child(_bottone("Fuoco e sganciamento", func(): _errore(partita.azione_agganciato(g, true)), 250))
		azioni.add_child(riga)
	azioni.add_child(_riga_fine_turno(g))


# -- pianeta
func _azione_bottone(g: int, pi: Dictionary, nome: String, az: Dictionary, contenitore: Node) -> void:
	var motivo: String = partita._controlla_azione(g, pi, az)
	var b := _bottone(nome, _fai_azione.bind(g, az))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	b.custom_minimum_size.x = 150
	if motivo != "":
		b.disabled = true
		b.tooltip_text = motivo
	contenitore.add_child(b)


func _azioni_pianeta(g: int) -> void:
	if partita.caa():
		_azioni_pianeta_caa(g)
		return
	var p: Dictionary = partita.gioc(g)
	var pi: Dictionary = partita.settore.pianeti[p.pid]
	var v: Dictionary = partita.visita_di(g)
	var inc: Dictionary = partita.incontro_di(g)
	var c: Dictionary = partita.creatura_di(pi)
	var cid := Viste.id_illustrazione(pi)
	var testa := HBoxContainer.new()
	testa.add_theme_constant_override("separation", 10)
	azioni.add_child(testa)
	var im := _illustrazione("creature", cid, Vector2(150, 150))
	if im:
		im.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		testa.add_child(im)
	var colonna := VBoxContainer.new()
	colonna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	testa.add_child(colonna)
	colonna.add_child(_etichetta("ATTERRATO SUL PIANETA %d" % (pi.id + 1), 20, GIALLO, true))
	var stato := "Nessun alieno presente."
	if not inc.is_empty() and not inc.alieni.is_empty():
		stato = "%d %s, %s." % [inc.alieni.size(), c.nome, "OSTILI" if inc.ostili else "non ostili"]
	var a_terra := 0
	for i in v.a_terra:
		a_terra += int(p.nave.e[i])
	stato += "  A terra: %d uomini.  Punti da riportare a bordo: %d." % [a_terra, v.punti]
	colonna.add_child(_a_capo(_etichetta(stato, 15), 240))
	if cid != "":
		colonna.add_child(_bottone("Leggi la Guida Incontri", _apri_guida.bind(cid, "gioco"), 240))
	if p.azione_fatta:
		azioni.add_child(_riga_fine_turno(g))
		return
	if in_decollo:
		_costruttore_rotta(g)
		var rd := HBoxContainer.new()
		rd.add_child(_bottone("ESEGUI IL DECOLLO", func(): _decolla(g), 240))
		rd.add_child(_bottone("Annulla", _decollo_modo.bind(false), 110))
		azioni.add_child(rd)
		return
	var completi: Array = []
	for i in p.nave.e.size():
		if p.nave.e[i] >= 3 and not v.a_terra.has(i):
			completi.append(i)
	if n_sbarco < 0 or n_sbarco > completi.size():
		n_sbarco = completi.size()
	var scelti: Array = _scelti_sbarco()
	var opz_riga := HBoxContainer.new()
	opz_riga.add_theme_constant_override("separation", 20)
	var c1 := _contatore("Equipaggi da sbarcare", scelti.size(), _cambia_n_sbarco, 0, completi.size())
	c1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opz_riga.add_child(c1)
	var n_alieni: int = inc.get("alieni", []).size()
	var c2 := _contatore("Bersagli (0 = tutti)", k_bersagli, _poni.bind("k_bersagli", _aggiorna_azioni), 0, n_alieni)
	c2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opz_riga.add_child(c2)
	azioni.add_child(opz_riga)
	var griglia := GridContainer.new()
	griglia.columns = 3
	griglia.add_theme_constant_override("h_separation", 6)
	griglia.add_theme_constant_override("v_separation", 6)
	azioni.add_child(griglia)
	_azione_bottone(g, pi, "Attendi a scudi attivati", {"tipo": "attendi", "scudi": true}, griglia)
	_azione_bottone(g, pi, "Sbarca gli Equipaggi", {"tipo": "sbarca", "equipaggi": scelti}, griglia)
	_azione_bottone(g, pi, "Reimbarca", {"tipo": "reimbarca"}, griglia)
	_azione_bottone(g, pi, "Fuoco Laser di bordo", {"tipo": "fuoco", "con": "nave", "k": k_bersagli, "scudi": true}, griglia)
	_azione_bottone(g, pi, "Fuoco degli Equipaggi", {"tipo": "fuoco", "con": "equipaggi", "equipaggi": scelti, "k": k_bersagli}, griglia)
	var missioni: Array = c.get("missioni", []).duplicate()
	if pi.info.extra != "" and pi.info.sap == "":
		missioni.append("raccolta")
	for m in missioni:
		if m == "eliminazione" or (m != "intimidazione" and not NOMI_MISSIONE.has(m)):
			continue  # duello, diplomazia e simili esistono solo nel gioco C.A.A.
		if m == "intimidazione":
			_azione_bottone(g, pi, "Intimidazione con i Laser", {"tipo": "missione", "missione": m, "con": "nave"}, griglia)
			_azione_bottone(g, pi, "Intimidazione con Equipaggi", {"tipo": "missione", "missione": m, "con": "equipaggi", "equipaggi": scelti}, griglia)
		else:
			_azione_bottone(g, pi, NOMI_MISSIONE[m], {"tipo": "missione", "missione": m, "equipaggi": scelti}, griglia)
	if partita.opz.esterno:
		_azione_bottone(g, pi, "Nuovo atterraggio", {"tipo": "riatterra", "zona": Partita.ZONE[zona_pref]}, griglia)
	var fine := _riga_fine_turno(g)
	var dec := _bottone("DECOLLO", _decollo_modo.bind(true), 140)
	fine.add_child(dec)
	fine.move_child(dec, 0)
	azioni.add_child(fine)


const NOMI_MISSIONE_CAA := {"cattura": "Cattura", "alleanza": "Alleanza", "commercio": "Commercio",
	"ricerca": "Ricerca scientifica", "ricerca_el": "Ricerca elettronica", "raccolta": "Raccolta",
	"duello": "Sfida a duello", "informazioni": "Chiedi notizie"}


func _azioni_pianeta_caa(g: int) -> void:
	var p: Dictionary = partita.gioc(g)
	var pi: Dictionary = partita.settore.pianeti[p.pid]
	var v: Dictionary = partita.visita_di(g)
	if v.has("tablin") and not v.tablin.fine:
		_azioni_citta(g, pi, v)
		return
	var inc: Dictionary = partita.incontro_di(g)
	var c: Dictionary = partita.creatura_di(pi)
	var cid := Viste.id_illustrazione(pi)
	var testa := HBoxContainer.new()
	testa.add_theme_constant_override("separation", 10)
	azioni.add_child(testa)
	var im := _illustrazione("creature", cid, Vector2(120, 120))
	if im:
		im.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		testa.add_child(im)
	var colonna := VBoxContainer.new()
	colonna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	testa.add_child(colonna)
	colonna.add_child(_etichetta("ATTERRATO SUL PIANETA %d" % (pi.id + 1), 20, GIALLO, true))
	var stato := "Nessun alieno presente."
	if not inc.is_empty() and not inc.alieni.is_empty():
		stato = "%d %s, %s." % [inc.alieni.size(), c.nome, "OSTILI" if inc.ostili else "non ostili"]
	var droide_txt := "distrutto" if int(p.nave.e[0]) <= 0 else ("a terra" if not v.a_terra.is_empty() else "a bordo")
	stato += "  Droide %s.  Punti da riportare a bordo: %d." % [droide_txt, v.punti]
	colonna.add_child(_a_capo(_etichetta(stato, 15), 240))
	if cid != "":
		colonna.add_child(_bottone("Leggi la Guida Incontri", _apri_guida.bind(cid, "gioco"), 240))
	if p.azione_fatta:
		azioni.add_child(_riga_fine_turno(g))
		return
	if in_decollo:
		_costruttore_rotta(g)
		var rd := HBoxContainer.new()
		rd.add_child(_bottone("ESEGUI IL DECOLLO", func(): _decolla(g), 240))
		rd.add_child(_bottone("Annulla", _decollo_modo.bind(false), 110))
		azioni.add_child(rd)
		return
	if v.get("deve_partire", false):
		azioni.add_child(_a_capo(_etichetta("L'U.C. è tornato a bordo: ora si riparte.", 16), 240))
		var fine0 := _riga_fine_turno(g)
		var dec0 := _bottone("DECOLLO", _decollo_modo.bind(true), 140)
		fine0.add_child(dec0)
		fine0.move_child(dec0, 0)
		azioni.add_child(fine0)
		return
	var scelti: Array = [0] if v.a_terra.is_empty() and int(p.nave.e[0]) > 0 else []
	var opzioni := HBoxContainer.new()
	opzioni.add_theme_constant_override("separation", 10)
	var n_alieni: int = inc.get("alieni", []).size()
	var c2 := _contatore("Bersagli (0 = tutti)", k_bersagli, _poni.bind("k_bersagli", _aggiorna_azioni), 0, n_alieni)
	c2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opzioni.add_child(c2)
	for spunta in [["F.I.", "lancia_fi", "fi"], ["P.O.", "lancia_po", "po"], ["Imago", "imago", "b22"]]:
		if partita.n_caa(g, spunta[2]) > 0:
			var cb := CheckButton.new()
			cb.text = spunta[0]
			cb.button_pressed = get(spunta[1])
			cb.toggled.connect(_poni.bind(spunta[1], _aggiorna_azioni))
			opzioni.add_child(cb)
	azioni.add_child(opzioni)
	var griglia := GridContainer.new()
	griglia.columns = 3
	griglia.add_theme_constant_override("h_separation", 6)
	griglia.add_theme_constant_override("v_separation", 6)
	azioni.add_child(griglia)
	_azione_bottone(g, pi, "Attendi (scudi)", {"tipo": "attendi", "scudi": true, "imago": imago}, griglia)
	_azione_bottone(g, pi, "Sbarca il Droide", {"tipo": "sbarca", "equipaggi": scelti}, griglia)
	_azione_bottone(g, pi, "Reimbarca", {"tipo": "reimbarca"}, griglia)
	_azione_bottone(g, pi, "Fuoco di bordo", {"tipo": "fuoco", "con": "nave", "k": k_bersagli, "scudi": true, "fi": lancia_fi, "po": lancia_po, "imago": imago}, griglia)
	_azione_bottone(g, pi, "Fuoco del Droide", {"tipo": "fuoco", "con": "equipaggi", "equipaggi": scelti, "k": k_bersagli}, griglia)
	var missioni: Array = c.get("missioni", []).duplicate()
	if pi.info.extra != "" and pi.info.sap == "":
		missioni.append("raccolta")
	missioni.append("informazioni")
	for m in missioni:
		if m == "intimidazione":
			_azione_bottone(g, pi, "Intimidisci (nave)", {"tipo": "missione", "missione": m, "con": "nave"}, griglia)
			_azione_bottone(g, pi, "Intimidisci (Droide)", {"tipo": "missione", "missione": m, "con": "equipaggi", "equipaggi": scelti}, griglia)
		elif NOMI_MISSIONE_CAA.has(m):
			_azione_bottone(g, pi, NOMI_MISSIONE_CAA[m], {"tipo": "missione", "missione": m, "equipaggi": scelti, "resa": true}, griglia)
	_azione_bottone(g, pi, "Nuovo atterraggio", {"tipo": "riatterra", "zona": Partita.ZONE[zona_pref]}, griglia)
	var bt := _bottone("Cerca i Tablin", _fai_azione.bind(g, {"tipo": "tablin", "passo": "cerca"}))
	bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bt.clip_text = true
	bt.custom_minimum_size.x = 150
	var motivo := partita.tablin_possibile(g)
	bt.disabled = motivo != ""
	bt.tooltip_text = motivo
	griglia.add_child(bt)
	var fine := _riga_fine_turno(g)
	var dec := _bottone("DECOLLO", _decollo_modo.bind(true), 140)
	fine.add_child(dec)
	fine.move_child(dec, 0)
	azioni.add_child(fine)


## C.A.A.: l'U.C. a piedi nelle pianure sotterranee dei Tablin, quartiere per quartiere.
func _azioni_citta(g: int, pi: Dictionary, v: Dictionary) -> void:
	var p: Dictionary = partita.gioc(g)
	var t: Dictionary = v.tablin
	var razza: Dictionary = regole.creature[t.razza]
	var testa := HBoxContainer.new()
	testa.add_theme_constant_override("separation", 10)
	azioni.add_child(testa)
	var im := _illustrazione("creature", t.razza, Vector2(120, 120))
	if im:
		im.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		testa.add_child(im)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	testa.add_child(col)
	var titolo := "PIANURE SOTTERRANEE DEI %s" % str(razza.nome).to_upper()
	if t.quartiere != "":
		titolo = "%s - %s" % [str(Partita.NOMI_CITTA[t.citta]).to_upper(), str(Partita.NOMI_QUARTIERE[t.quartiere]).to_upper()]
	col.add_child(_a_capo(_etichetta(titolo, 19, GIALLO, true), 240))
	var info := "Esperienza %d%s, ferite %d, punti politici %d." % [int(p.esp), (" (+%d qui)" % t.esp_extra) if int(t.esp_extra) > 0 else "", int(t.ferite), int(p.pol)]
	if t.quartiere == "guarnigione":
		info += "  Soldati rimasti: %d." % t.guardie.size()
	if t.quartiere != "" and t.quartiere != "palazzo":
		info += "  Quartieri ancora da scoprire: %d." % t.mazzo.size()
	col.add_child(_a_capo(_etichetta(info, 15), 240))
	col.add_child(_bottone("Leggi la Guida Incontri", _apri_guida.bind(t.razza, "gioco"), 240))
	var griglia := GridContainer.new()
	griglia.columns = 3
	griglia.add_theme_constant_override("h_separation", 6)
	griglia.add_theme_constant_override("v_separation", 6)
	azioni.add_child(griglia)
	var passi: Array = []
	if t.citta == "":
		passi = [["Villaggio", {"passo": "citta", "citta": "villaggio"}], ["Piccola città", {"passo": "citta", "citta": "piccola"}],
			["Grande città", {"passo": "citta", "citta": "grande"}]]
	else:
		match t.quartiere:
			"taverna":
				passi.append(["Bevi e chiacchiera", {"passo": "agisci", "cosa": "beve"}])
				if razza.get("toroks", false):
					passi.append(["Gioca a Toroks", {"passo": "agisci", "cosa": "toroks"}])
			"insulae":
				passi.append(["Autoproclamazione", {"passo": "agisci", "cosa": "autoproclamazione"}])
			"guarnigione":
				passi.append(["Combatti", {"passo": "agisci", "cosa": "combatti"}])
				passi.append(["Fuggi alla nave", {"passo": "agisci", "cosa": "fuggi"}])
			"palazzo":
				passi.append(["Proposta diplomatica", {"passo": "agisci", "cosa": "diplomazia"}])
				if not razza.get("incorruttibili", false):
					passi.append(["Corruzione", {"passo": "agisci", "cosa": "corruzione"}])
				if razza.missioni.has("duello"):
					passi.append(["Duello con la guardia", {"passo": "agisci", "cosa": "duello", "resa": true}])
		if t.ok and t.quartiere != "palazzo":
			passi.append(["Altro quartiere", {"passo": "prosegui"}])
		if t.quartiere != "guarnigione":
			passi.append(["Torna alla nave", {"passo": "esci"}])
	for ps in passi:
		var az: Dictionary = ps[1].duplicate()
		az["tipo"] = "tablin"
		var b := _bottone(ps[0], _fai_azione.bind(g, az))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.x = 150
		b.clip_text = true
		if az.get("cosa", "") != "" and t.fatte.has(az.cosa):
			b.disabled = true
			b.tooltip_text = "La stessa missione non si ripete nello stesso quartiere."
		griglia.add_child(b)


func _decolla(g: int) -> void:
	if seg.is_empty():
		_errore("Per decollare dichiara una rotta di almeno 1 parsec.")
		return
	var err := partita.azione_pianeta(g, {"tipo": "decolla", "segmenti": seg, "atterra": atterra and not iper, "atteggiamento": _atteggiamento_scelto(g) if atterra and not iper else {}, "is": iper})
	if err == "":
		seg = []
		atterra = false
		iper = false
		in_decollo = false
		pagina = 0
	_errore(err)


# ------------------------------------------------- piccoli aiuti per i comandi
func _poni(v, nome: String, rifai: Callable) -> void:
	set(nome, v)
	rifai.call()


func _poni_cfg(v, chiave: String) -> void:
	cfg[chiave] = v
	_aggiorna_azioni()


func _livello(delta: int) -> void:
	carta.livello_rel += delta
	carta.queue_redraw()
	if vista_sx == "spazio":
		spazio.cambia_livello(carta.livello_rel)


func _centra() -> void:
	carta.imposta(partita, partita.di_turno, true)
	if vista_sx == "spazio":
		spazio.centra()


func _vista(v: String) -> void:
	vista_sx = v
	if v == "scheda" and scheda_pid < 0:
		scheda_pid = _pianeta_scheda_predefinito()
	if v == "tabelle" and tiro_i < 0:
		tiro_i = partita.tiri.size() - 1
	_mostra_vista()


func _pianeta_scheda_predefinito() -> int:
	var p: Dictionary = partita.gioc(partita.di_turno)
	if p.stato == "pianeta":
		return int(p.pid)
	return int(partita.info_ultima.get("pid", -1))


func _mostra_vista() -> void:
	if carta == null or not is_instance_valid(carta):
		return
	# la scheda ha sei colonne: quando si guarda, il pannello si allarga
	if not verticale:
		pannello_sx.size_flags_stretch_ratio = {"scheda": 1.9, "tabelle": 1.25, "sbarco": 1.25}.get(vista_sx, 1.0)
	else:
		pannello_sx.size_flags_stretch_ratio = 0.55 if vista_sx == "rotta" else 1.0
	var atterrato: bool = partita.gioc(partita.di_turno).stato == "pianeta"
	vista_bottoni["sbarco"].disabled = not atterrato
	if vista_sx == "sbarco" and not atterrato:
		vista_sx = ultima_mappa
	if vista_sx == "rotta" or vista_sx == "spazio":
		ultima_mappa = vista_sx
	plancia.visible = vista_sx == "nave"
	sbarco_box.visible = vista_sx == "sbarco"
	carta.visible = vista_sx == "rotta"
	spazio.visible = vista_sx == "spazio"
	scheda.visible = vista_sx == "scheda"
	tabella.visible = vista_sx == "tabelle"
	for k in vista_righe:
		vista_righe[k].visible = false
	vista_righe[vista_sx].visible = true
	for k in vista_bottoni:
		var b: Button = vista_bottoni[k]
		b.add_theme_color_override("font_color", Color("1b1b1d") if k == vista_sx else CHIARO)
		b.add_theme_stylebox_override("normal", _scatola(GIALLO if k == vista_sx else SCURO, Color("55555b"), 1))
	match vista_sx:
		"nave":
			var qn: Dictionary = partita.gioc(partita.di_turno)
			plancia.mostra(partita, partita.di_turno, cfg.duplicate() if qn.stato == "base" and qn.da_allestire and not cfg.is_empty() else {})
		"sbarco":
			diorama.aggiorna(partita, partita.di_turno, _scelti_sbarco())
		"spazio":
			spazio.imposta(partita, partita.di_turno, carta.livello_rel)
		"scheda":
			var pi: Dictionary = partita.settore.pianeti[scheda_pid] if scheda_pid >= 0 and scheda_pid < partita.settore.pianeti.size() else {}
			scheda.mostra(pi, partita.info_ultima)
		"tabelle":
			if tiro_i >= 0 and tiro_i < partita.tiri.size():
				tabella.mostra(partita.tiri[tiro_i])
			elif tabella.tiro.is_empty():
				tabella.mostra({"t": "A", "r": -1, "c": -1, "d": 0, "n": ""})


func _completi() -> Array:
	var g := partita.di_turno
	var p: Dictionary = partita.gioc(g)
	var v: Dictionary = partita.visita_di(g)
	var out: Array = []
	for i in p.nave.e.size():
		if p.nave.e[i] >= 3 and not v.a_terra.has(i):
			out.append(i)
	return out


## Gli Equipaggi per lo sbarco e il fuoco: quelli toccati nel diorama, altrimenti i primi n_sbarco.
func _scelti_sbarco() -> Array:
	var completi := _completi()
	var sel: Array = sel_equip.filter(func(i): return completi.has(i))
	if not sel.is_empty():
		return sel
	if n_sbarco < 0 or n_sbarco > completi.size():
		n_sbarco = completi.size()
	return completi.slice(0, n_sbarco)


func _tocca_equipaggio(i: int) -> void:
	if not _completi().has(i):
		avviso_lbl.text = "E%d non può essere scelto: %s." % [i + 1, "è già a terra" if partita.visita_di(partita.di_turno).a_terra.has(i) else "ha meno di 3 uomini"]
		return
	if sel_equip.is_empty():
		sel_equip = _scelti_sbarco().duplicate() if n_sbarco < _completi().size() else []
	if sel_equip.has(i):
		sel_equip.erase(i)
	else:
		sel_equip.append(i)
	sel_equip.sort()
	n_sbarco = sel_equip.size()
	if sel_equip.is_empty():
		n_sbarco = 0
	_aggiorna_azioni()
	diorama.aggiorna(partita, partita.di_turno, _scelti_sbarco())


func _tocca_alieno() -> void:
	var pi: Dictionary = partita.settore.pianeti[partita.gioc(partita.di_turno).pid]
	var cid := Viste.id_illustrazione(pi)
	if cid != "":
		_apri_guida(cid, "gioco")


func _mostra_mini_tiro() -> void:
	if partita.tiri.is_empty():
		return
	coda_tiri.append(partita.tiri[-1])
	_cassetto_prossimo()


# ------------------------------------------------ il cassetto delle tabelle
## Le Tabelle Operazioni salgono dal basso dopo ogni tiro: la riga del dado scorre finche' non si
## ferma sul numero uscito, la casella si accende, l'effetto si scrive sotto; poi si richiudono.
var cassetto: PanelContainer
var cassetto_tab: Control
var coda_tiri: Array = []
var _cassetto_su := false
var _cassetto_occupato := false
var _cassetto_tw: Tween


func _crea_cassetto() -> void:
	cassetto = PanelContainer.new()
	cassetto.add_theme_stylebox_override("panel", _scatola(Color(0.07, 0.07, 0.08, 0.97), GIALLO, 2))
	cassetto.mouse_filter = Control.MOUSE_FILTER_STOP
	cassetto.visible = false
	cassetto.z_index = 50
	add_child(cassetto)
	if regole.is_empty():
		regole = Partita.carica_regole()
	cassetto_tab = TabellaScript.new()
	cassetto_tab.font = font_n
	cassetto_tab.font_b = font_b
	cassetto_tab.R = regole
	cassetto_tab.finita.connect(_cassetto_fermo)
	cassetto.add_child(cassetto_tab)
	cassetto.gui_input.connect(func(e):
		if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed:
			coda_tiri.clear()
			_cassetto_chiudi())


func _cassetto_rett(t := {}) -> Rect2:
	# il cassetto prende la forma della tabella: alto quanto basta, largo secondo le proporzioni
	var vp := get_viewport_rect().size
	var h := minf(vp.y * 0.62, 560.0)
	var aspetto := 1.3
	var tex: Texture2D = cassetto_tab._originale(str(t.get("t", ""))) if not t.is_empty() else null
	if tex != null:
		aspetto = float(tex.get_width()) / float(tex.get_height())
	var piede := clampf(h * 0.16, 44, 84)
	var w := clampf((h - piede - 16) * aspetto + 16, minf(520.0, vp.x - 28), vp.x - 28)
	return Rect2((vp.x - w) / 2.0, vp.y - h - 10, w, h)


func _cassetto_prossimo() -> void:
	if _cassetto_occupato or cassetto == null:
		return
	if coda_tiri.is_empty():
		_cassetto_chiudi()
		return
	_cassetto_occupato = true
	var t: Dictionary = coda_tiri.pop_front()
	var r := _cassetto_rett(t)
	cassetto.size = r.size
	cassetto.position.x = r.position.x
	if _cassetto_su:
		cassetto.position.y = r.position.y
	if not _cassetto_su:
		cassetto.position.y = get_viewport_rect().size.y + 10
		cassetto.visible = true
		_cassetto_su = true
		if _cassetto_tw:
			_cassetto_tw.kill()
		_cassetto_tw = create_tween()
		_cassetto_tw.tween_property(cassetto, "position:y", r.position.y, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_cassetto_tw.tween_callback(func(): cassetto_tab.mostra(t, true))
	else:
		cassetto_tab.mostra(t, true)


func _cassetto_fermo() -> void:
	# il risultato resta acceso un momento, poi il tiro seguente o la chiusura
	await get_tree().create_timer(1.6).timeout
	_cassetto_occupato = false
	_cassetto_prossimo()


func _cassetto_chiudi() -> void:
	_cassetto_occupato = false
	if not _cassetto_su or cassetto == null:
		return
	_cassetto_su = false
	if _cassetto_tw:
		_cassetto_tw.kill()
	_cassetto_tw = create_tween()
	_cassetto_tw.tween_property(cassetto, "position:y", get_viewport_rect().size.y + 10, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_cassetto_tw.tween_callback(func(): cassetto.visible = false)


func _scheda_pianeta(delta: int) -> void:
	# scorre i pianeti di cui si ha almeno un'informazione (o avvistati)
	var st: Dictionary = CartaScript.calcola_stima(partita.gioc(partita.di_turno))
	var elenco: Array = st.pianeti.keys()
	for pi in partita.settore.pianeti:
		if int(pi.info.liv) > 0 and not elenco.has(int(pi.id)):
			elenco.append(int(pi.id))
	elenco.sort()
	if elenco.is_empty():
		return
	var i := elenco.find(scheda_pid)
	scheda_pid = elenco[posmod(i + delta, elenco.size())] if i >= 0 else elenco[0]
	_mostra_vista()


func _cambia_n_sbarco(v) -> void:
	sel_equip.clear()
	n_sbarco = int(v)
	_aggiorna_azioni()
	if vista_sx == "sbarco":
		diorama.aggiorna(partita, partita.di_turno, _scelti_sbarco())


func _scorri_tiro(delta: int) -> void:
	if partita.tiri.is_empty():
		return
	tiro_i = clampi(tiro_i + delta, 0, partita.tiri.size() - 1)
	_mostra_vista()


func _consulta(i: int) -> void:
	if i <= 0:
		return
	tiro_i = -1
	tabella.mostra({"t": TabellaScript.INFO.keys()[i - 1], "r": -1, "c": -1, "d": 0, "n": ""})


func _pagina(delta: int) -> void:
	pagina = pagina + mostrati if delta > 0 else 0
	_aggiorna_diario()


func _pronto() -> void:
	passaggio = false
	_mostra_gioco()


func _togli_tratto() -> void:
	seg.pop_back()
	_aggiorna_azioni()


func _azzera_rotta() -> void:
	seg = []
	_aggiorna_azioni()


func _decollo_modo(attivo: bool) -> void:
	in_decollo = attivo
	seg = []
	_aggiorna_azioni()


func _fai_azione(g: int, az: Dictionary) -> void:
	pagina = 0
	_errore(partita.azione_pianeta(g, az))


func _scatta(percorso: String) -> void:
	# per le verifiche: salva una schermata e chiude
	await get_tree().create_timer(float(OS.get_environment("VII_ATTESA")) if OS.get_environment("VII_ATTESA") != "" else 0.8).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(percorso)
	get_tree().quit()


# ----------------------------------------------------- schermo in piedi o sdraiato
func _orientamento() -> bool:
	var fin := get_window().size
	var in_piedi := fin.y > fin.x
	get_window().content_scale_size = Vector2i(800, 1280) if in_piedi else Vector2i(1280, 800)
	var cambiato := in_piedi != verticale
	verticale = in_piedi
	return cambiato


func _cambio_finestra() -> void:
	if _orientamento() and partita != null:
		_mostra_gioco()
