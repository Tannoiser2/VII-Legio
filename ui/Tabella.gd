extends Control
## Una delle Tabelle Operazioni, disegnata come sul foglio del gioco, con la riga del dado e la
## colonna usate evidenziate e la casella del risultato in giallo. Si adatta al riquadro.

const GIALLO := Color("f2c21a")
const CHIARO := Color("e9e6df")
const SCURO := Color("232326")
const LINEA := Color("4a4a50")

const COL7 := ["..-4", "-3", "-2 -1", "0", "+1 +2", "+3 +5", "+6.."]
const COL8 := ["..-4", "-3", "-2 -1", "0", "+1 +2", "+3 +5", "+6 +8", "+9.."]
const D6 := ["1", "2", "3", "4", "5", "6"]
const INFO := {
	"A": ["ATTACCO LEGIO (U.C.)", "F.C. Att. Legio - F.C. Dif. Alieno"],
	"B": ["ATTACCO ALIENI (S.C.)", "F.C. Att. Alieno - F.C. Dif. Legio"],
	"C": ["DANNI NAVE (U.C.)", ""],
	"D": ["CATTURA (U.C.)", "F.C. Att. Legio - F.C. Alieno"],
	"E": ["ALLEANZE (U.C.)", "Fattore alleanza alieno"],
	"F": ["INTIMIDAZIONE (U.C.)", "F.C. Att. Legio - F.C. Alieno"],
	"G": ["PUNTI VENERAZIONE (S.C.)", ""],
	"H": ["MERCANTILE (U.C.)", ""],
	"I": ["MERCANTILE (U.C.)", "Punti personalità (U.C.)"],
	"L": ["LANCIO DI TOT 100% (U.C.)", "Punti personalità (U.C.)"],
	"M": ["ATTACCO CONTRO NAVI ALIENE (U.C.)", "Punti Laser Legio - F.C. Dif. Alieno"],
	"N": ["ATTACCO CONTRO NAVI LEGIO (S.C.)", "F.C. Att. Alieno - Punti scudo Legio"],
	"O": ["RISCHIO ATTERRAGGIO", "danni se il dado è uguale alla massa del pianeta"],
	"P": ["ZONE ATTERRAGGIO (S.C.)", ""],
	"Q": ["COSTITUZIONE NAVI ALIENE (S.C.)", "F.C. Att. - F.C. Dif. - Movimento"],
	"R": ["INGRESSI NAVI ALIENE (S.C.)", ""],
	"TAV": ["TAVERNE (TABLIN)", "Dado (6) + esperienza - personalità U.C."],
	"AUT": ["AUTOPROCLAMAZIONE (TABLIN)", "Dado (6) - personalità U.C."],
	"POL": ["CORRUZIONE / DIPLOMAZIA (TABLIN)", "Dado (6) + esperienza - fattore corruzione o valore diplomatico"],
	"EL": ["RICERCA TECNOLOGICA ELETTRONICI", "Dado (10) + programmi elettronici - centro studi"],
}
const PERS := ["0/1", "2", "3", "4", "5"]

var font: Font
var font_b: Font
var R: Dictionary
var tiro := {}        # {t, r, c, d, n} dalla lista Partita.tiri
var _tex := {}
var geo := {}         # griglie delle tabelle originali (dati/tabelle_originali.json)
var _anim := -1.0     # secondi dall'inizio dell'animazione del dado (-1 = ferma sul risultato)
const DURATA := 1.7   # quanto scorre la riga del dado prima di fermarsi
signal finita         # l'animazione si e' fermata sul tiro uscito


func mostra(t: Dictionary, anima := false) -> void:
	tiro = t
	_anim = 0.0 if anima and _originale(str(t.get("t", ""))) != null else -1.0
	set_process(_anim >= 0.0)
	queue_redraw()
	if _anim < 0.0 and anima:
		finita.emit.call_deferred()


func _process(delta: float) -> void:
	if _anim < 0.0:
		set_process(false)
		return
	_anim += delta
	if _anim >= DURATA:
		_anim = -1.0
		set_process(false)
		finita.emit()
	queue_redraw()


func _originale(lettera: String) -> Texture2D:
	if lettera.length() != 1 or not ResourceLoader.exists("res://grafica/tabelle/%s.webp" % lettera):
		return null
	if geo.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://dati/tabelle_originali.json"))
		geo = d if d is Dictionary else {"_": 1}
	if not geo.has(lettera):
		return null
	if not _tex.has(lettera):
		_tex[lettera] = load("res://grafica/tabelle/%s.webp" % lettera)  # tenuta in vita: il disegno avviene dopo
	return _tex[lettera]


## Dove sta il risultato del tiro sulla griglia della tabella originale: {asse, n, i, col, riga}.
## asse "righe": il dado scorre le righe (n righe), "colonne": le colonne, "": niente dado da far scorrere.
func _cella(lettera: String) -> Dictionary:
	var r := int(tiro.get("r", 0))
	var c := int(tiro.get("c", -1))
	var d := int(tiro.get("d", r + 1))
	match lettera:
		"A", "B", "D", "E", "F", "I", "L", "M", "N":
			return {"asse": "righe", "n": 6, "i": r, "col": c, "riga": r}
		"C":
			return {"asse": "righe", "n": 6, "i": r, "col": 0, "riga": r}
		"P":
			var rp := mini(r, 7)
			return {"asse": "righe", "n": 8, "i": rp, "col": 0, "riga": rp}
		"Q":
			var rq: int = [0, 1, 1, 2, 3, 3][clampi(r, 0, 5)]
			return {"asse": "righe", "n": 4, "i": rq, "col": 0, "riga": rq}
		"G", "H":
			var cg := clampi(d - 1, 0, 5) if c < 0 else c
			return {"asse": "colonne", "n": 6, "i": cg, "col": cg, "riga": 1}
		"R":
			return {"asse": "colonne", "n": 5, "i": c, "col": c, "riga": 1}
		"O":
			return {"asse": "", "n": 0, "i": 0, "col": c, "riga": 1}
	return {"asse": "", "n": 0, "i": 0, "col": c, "riga": r}


func _disegna_originale(tex: Texture2D) -> void:
	var lettera: String = tiro.t
	var g: Dictionary = geo[lettera]
	var piede := clampf(size.y * 0.16, 44, 84) if int(tiro.get("r", -1)) >= 0 else 0.0
	var area := Rect2(Vector2(8, 8), size - Vector2(16, 16 + piede))
	var k := minf(area.size.x / tex.get_width(), area.size.y / tex.get_height())
	var dim := Vector2(tex.get_width(), tex.get_height()) * k
	var o := area.position + (area.size - dim) / 2.0
	draw_texture_rect(tex, Rect2(o, dim), false)
	if int(tiro.get("r", -1)) < 0:
		return
	var X: Array = g.x
	var Y: Array = g.y
	var px := func(f: float) -> float: return o.x + f * dim.x
	var py := func(f: float) -> float: return o.y + f * dim.y
	var cel := _cella(lettera)
	var col := int(cel.col)
	var riga := int(cel.riga)
	# la colonna data dalla differenza (o dal tipo di pianeta) resta evidenziata
	if cel.asse == "righe" and col >= 0 and col < X.size() - 1:
		var rc := Rect2(px.call(X[col]), py.call(Y[0]), px.call(X[col + 1]) - px.call(X[col]), py.call(Y[Y.size() - 1]) - py.call(Y[0]))
		draw_rect(rc, Color(0.95, 0.76, 0.1, 0.16))
		draw_rect(rc, Color(0.95, 0.76, 0.1, 0.9), false, 3.0)
	# la riga (o colonna) del dado che scorre finche' non si ferma sul tiro uscito
	var corrente := int(cel.i)
	var fermo := _anim < 0.0
	if not fermo and int(cel.n) > 0:
		var p := clampf(_anim / DURATA, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - p, 3.0)
		var passi := 2 * int(cel.n) + int(cel.i)
		corrente = int(floor(e * passi)) % int(cel.n)
	if cel.asse == "righe" and corrente + 1 < Y.size():
		var rr := Rect2(px.call(X[0]) - (px.call(X[0]) - o.x) * 0.98, py.call(Y[corrente]), 0, py.call(Y[corrente + 1]) - py.call(Y[corrente]))
		rr.size.x = px.call(X[X.size() - 1]) - rr.position.x
		draw_rect(rr, Color(0.95, 0.76, 0.1, 0.28 if fermo else 0.4))
		draw_rect(rr, Color(0.95, 0.76, 0.1), false, 3.0)
	elif cel.asse == "colonne" and corrente + 1 < X.size():
		var rc2 := Rect2(px.call(X[corrente]), py.call(Y[0]) - (py.call(Y[0]) - o.y) * 0.0, px.call(X[corrente + 1]) - px.call(X[corrente]), py.call(Y[Y.size() - 1]) - py.call(Y[0]))
		draw_rect(rc2, Color(0.95, 0.76, 0.1, 0.28 if fermo else 0.4))
		draw_rect(rc2, Color(0.95, 0.76, 0.1), false, 3.0)
	if not fermo:
		return
	# la casella del risultato
	if col >= 0 and col + 1 < X.size() and riga + 1 < Y.size():
		var rx := Rect2(px.call(X[col]), py.call(Y[riga]), px.call(X[col + 1]) - px.call(X[col]), py.call(Y[riga + 1]) - py.call(Y[riga]))
		draw_rect(rx.grow(2), Color("d8553f"), false, 5.0)
	# l'effetto, scritto sotto la tabella
	var fs := int(clampf(piede * 0.34, 13, 26))
	var testo := testo_esito(tiro)
	var nota := "Dado %d%s" % [int(tiro.d), ("  -  " + str(tiro.n)) if str(tiro.get("n", "")) != "" else ""]
	draw_string(font_b, Vector2(12, size.y - piede + fs + 4), testo, HORIZONTAL_ALIGNMENT_LEFT, size.x - 24, fs, GIALLO)
	draw_string(font, Vector2(12, size.y - piede + fs * 2 + 12), nota, HORIZONTAL_ALIGNMENT_LEFT, size.x - 24, int(fs * 0.7), Color("b9b6af"))


## L'effetto del tiro in parole, letto sulla casella della tabella.
func testo_esito(t: Dictionary) -> String:
	var lettera: String = t.t
	var r := int(t.get("r", 0))
	var c := int(t.get("c", -1))
	var d := int(t.get("d", r + 1))
	var T = R.tab.get(lettera, null)
	match lettera:
		"A":
			return {"U": "UCCISI", "F": "FERITI: metà dei fattori eliminata", "": "NESSUN EFFETTO"}.get(str(T[r][c]), "")
		"M":
			return {"D": "NAVE ALIENA DISTRUTTA", "R": "NAVE ALIENA RIDOTTA DEL 50%", "": "NESSUN EFFETTO"}.get(str(T[r][c]), "")
		"B":
			return ("%d PERDITE" % int(T[r][c])) if int(T[r][c]) > 0 else "NESSUNA PERDITA"
		"N":
			return ("%d DANNI ALLA NAVE" % int(T[r][c])) if int(T[r][c]) > 0 else "NESSUN DANNO"
		"C":
			return "COLPITO: %s" % str(T[r]).to_upper()
		"D":
			return {"si": "CATTURA RIUSCITA", "no": "FALLITA: L'ALIENO SI RIVOLTA", "": "NULLA DI FATTO"}.get(str(T[r][c]), "")
		"E":
			return {"si": "ALLEANZA ACCETTATA", "no": "RESPINTA: GLI ALIENI ATTACCANO", "": "NESSUNA RISPOSTA"}.get(str(T[r][c]), "")
		"F":
			return {"si": "INTIMIDAZIONE RIUSCITA", "no": "FALLITA: GLI ALIENI CONTRATTACCANO", "": "NESSUN EFFETTO"}.get(str(T[r][c]), "")
		"G":
			return "%d PUNTI VENERAZIONE" % int(T[clampi(c, 0, 5)])
		"H":
			var h = T[clampi(c, 0, 5)]
			return ("%+d PUNTI" % int(h)) if h != null and int(h) != 0 else "NESSUN AFFARE"
		"I":
			var v = T[r][c]
			return ("%+d PUNTI" % int(v)) if v != null and int(v) != 0 else "NESSUN AFFARE"
		"L":
			return "LANCIO AUTORIZZATO" if T[r][c] else "GLI SCRUPOLI IMPEDISCONO IL LANCIO"
		"O":
			var massa := int(T["ABCDEFGH"[clampi(c, 0, 7)]])
			return ("MASSA %d: DADO %d, %s" % [massa, d, "DANNI ALL'ATTERRAGGIO" if massa > 0 and d == massa else "NESSUN DANNO"]) if massa > 0 else "NESSUN RISCHIO"
		"P":
			var z := str(T[clampi(r, 0, 9)])
			return "ZONA DI ATTERRAGGIO: %s" % ("A SCELTA U.C." if z == "scelta" else z.to_upper())
		"Q":
			var q: Dictionary = T[clampi(r, 0, 5)]
			return "NAVE ALIENA %s: ATTACCO %d, DIFESA %d" % [str(q.nome).to_upper(), int(q.att), int(q.dif)]
		"R":
			var lato := str(T[clampi(d - 1, 0, 5)])
			return "INGRESSO DA %s" % lato.to_upper() if lato != "" else "NESSUN INGRESSO"
	return ""



static func _segno(v) -> String:
	if v == null:
		return "-"
	var n := int(v)
	return "+%d" % n if n > 0 else str(n)


## Righe, colonne e caselle di una tabella, come stringhe da stampare.
func modello(lettera: String) -> Dictionary:
	var T = R.tab.get(lettera, [])
	var m := {"colonne": [], "righe": D6, "celle": [], "dado": "6"}
	match lettera:
		"TAV", "AUT":
			m.colonne = PERS
			m.righe = ["1", "2", "3", "4", "5", "6+"] if lettera == "TAV" else D6
			for riga in R.tab_tablin["taverne" if lettera == "TAV" else "autoproclamazione"]:
				m.celle.append(riga.map(func(x): return _segno(x) if int(x) != 0 else "-"))
		"POL":
			m.colonne = ["0/1", "2", "3", "4", "5", "6+"]
			m.righe = ["1", "2", "3", "4", "5", "6", "7", "8+"]
			for riga in R.tab_tablin.corruzione:
				m.celle.append(riga.map(func(x): return "%s/%s" % [_segno(x[0]), _segno(x[1])]))
		"EL":
			m.dado = "10"
			m.colonne = ["A1", "B2", "C3"]
			m.righe = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "10+"]
			for riga in R.tab_tablin.ric_el:
				m.celle.append(riga.map(func(x): return _segno(x)))
		"A", "M":
			m.colonne = COL7
			for riga in T:
				m.celle.append(riga.map(func(x): return "-" if x == "" else x))
		"B", "N":
			m.colonne = COL7 if lettera == "B" else COL8
			for riga in T:
				m.celle.append(riga.map(func(x): return "-" if int(x) == 0 else str(int(x))))
		"D", "E", "F":
			m.colonne = {"D": ["..-4", "-3", "-2 -1", "0", "+1.."], "E": ["4", "3", "2", "1"],
				"F": ["..-1", "0", "+1", "+2", "+3 +5", "+6.."]}[lettera]
			for riga in T:
				m.celle.append(riga.map(func(x): return "SÌ" if x == "si" else ("NO" if x == "no" else "-")))
		"I":
			m.colonne = ["0", "1", "2", "3", "4", "5"]
			for riga in T:
				m.celle.append(riga.map(func(x): return _segno(x)))
		"L":
			m.colonne = ["0", "1", "2", "3", "4", "5"]
			for riga in T:
				m.celle.append(riga.map(func(x): return "SÌ" if x else "NO"))
		"G", "H":
			m.colonne = D6
			m.righe = ["Punti"]
			m.celle = [T.map(func(x): return str(int(x)) if lettera == "G" else _segno(x))]
		"O":
			m.colonne = ["A", "B", "C", "D", "E", "F", "G", "H"]
			m.righe = ["Massa"]
			m.celle = [m.colonne.map(func(k): return "-" if int(T[k]) == 0 else str(int(T[k])))]
		"R":
			m.colonne = ["1", "2", "3", "4", "5 6"]
			m.righe = ["Direzione"]
			m.celle = [["NORD", "EST", "SUD", "OVEST", "NESSUNO"]]
		"C":
			m.colonne = []
			for x in T:
				m.celle.append([str(x).to_upper()])
		"P":
			m.dado = "10"
			m.righe = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]
			for x in T:
				m.celle.append(["A SCELTA U.C." if x == "scelta" else str(x).to_upper()])
		"Q":
			for x in T:
				m.celle.append(["%s   %d - %d - %d" % [str(x.nome).to_upper(), int(x.att), int(x.dif), int(x.mov)]])
	return m


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("131316"))
	if tiro.is_empty() or font == null or R.is_empty():
		return
	var tex_o := _originale(str(tiro.t))
	if tex_o != null:
		_disegna_originale(tex_o)
		return
	var lettera: String = tiro.t
	var m := modello(lettera)
	var info: Array = INFO[lettera]
	var marg := 10.0
	var w := size.x - 2 * marg
	# testata: lettera grande, titolo, sottotitolo
	var th := clampf(size.y * 0.1, 30, 46)
	draw_rect(Rect2(marg, marg, th, th), GIALLO)
	var fl := int(th * 0.75) if lettera.length() == 1 else int(th * 0.9 / lettera.length())
	_testo_centrato(lettera, Rect2(marg, marg, th, th), fl, Color("1b1b1d"), true)
	draw_string(font_b, Vector2(marg + th + 10, marg + th * 0.5), info[0], HORIZONTAL_ALIGNMENT_LEFT, w - th - 10, int(th * 0.42), CHIARO)
	if info[1] != "":
		draw_string(font, Vector2(marg + th + 10, marg + th * 0.92), info[1], HORIZONTAL_ALIGNMENT_LEFT, w - th - 10, int(th * 0.3), Color("b9b6af"))
	# esito in fondo
	var piede := clampf(size.y * 0.09, 24, 40)
	var y0 := marg + th + 12
	var h := size.y - y0 - piede - marg - 6
	var n_col := maxi(1, m.colonne.size()) if not m.colonne.is_empty() else 1
	var n_righe: int = m.righe.size() + (1 if not m.colonne.is_empty() else 0)
	if m.colonne.is_empty() or n_col <= 6:
		w = minf(w, 140.0 + 110.0 * n_col) if not m.colonne.is_empty() else minf(w, 620.0)
	var lw := clampf(w * 0.14, 46, 120) if m.righe.size() > 1 or m.righe[0].length() > 2 else 46.0
	var cw := (w - lw) / n_col
	var rh := minf(h / n_righe, 64.0)
	var fs := int(clampf(minf(rh * 0.46, cw * 0.32), 11, 30))
	if m.colonne.is_empty():
		fs = int(clampf(rh * 0.46, 11, 26))
	var r_sel := int(tiro.r)
	var c_sel := int(tiro.c) if not m.colonne.is_empty() else (0 if int(tiro.r) >= 0 else -1)
	var y := y0
	# intestazione colonne
	if not m.colonne.is_empty():
		var box := Rect2(marg, y, lw, rh)
		draw_rect(box.grow(-1), Color("f3f0e8"))
		_testo_centrato(m.dado, box, fs, Color("1b1b1d"), true)
		for c in n_col:
			var r := Rect2(marg + lw + c * cw, y, cw, rh)
			draw_rect(r.grow(-1), GIALLO.darkened(0.55) if c == c_sel else SCURO)
			_testo_centrato(str(m.colonne[c]), r, int(fs * 0.85), GIALLO if c == c_sel else CHIARO, true)
		y += rh
	for i in m.righe.size():
		var rr := Rect2(marg, y, lw, rh)
		draw_rect(rr.grow(-1), GIALLO.darkened(0.55) if i == r_sel else SCURO)
		_testo_centrato(str(m.righe[i]), rr, fs, GIALLO if i == r_sel else CHIARO, true)
		for c in n_col:
			var r := Rect2(marg + lw + c * cw, y, cw, rh)
			var fondo := Color("2c2c30")
			if i == r_sel or c == c_sel:
				fondo = Color("3c3a30")
			var col_t := CHIARO
			if i == r_sel and c == c_sel:
				fondo = GIALLO
				col_t = Color("1b1b1d")
			draw_rect(r.grow(-1), fondo)
			var testo: String = m.celle[i][c] if c < m.celle[i].size() else ""
			if m.colonne.is_empty():
				draw_string(font_b if i == r_sel else font, Vector2(r.position.x + 12, r.position.y + rh * 0.5 + fs * 0.35), testo, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 16, fs, col_t)
			else:
				_testo_centrato(testo, r, fs, col_t, i == r_sel and c == c_sel)
		y += rh
	# riga dell'esito
	if r_sel < 0:
		draw_string(font, Vector2(marg, size.y - marg - piede * 0.3), "Consultazione: nessun tiro.", HORIZONTAL_ALIGNMENT_LEFT, w, int(clampf(piede * 0.5, 12, 20)), Color("9a978f"))
		return
	var esito := "Dado %d" % int(tiro.d)
	if str(tiro.get("n", "")) != "":
		esito += "  -  " + str(tiro.n)
	var ris: String = m.celle[r_sel][c_sel] if r_sel < m.celle.size() and c_sel < m.celle[r_sel].size() else ""
	esito += "  -  risultato: " + _parola(lettera, ris)
	draw_string(font_b, Vector2(marg, size.y - marg - piede * 0.3), esito, HORIZONTAL_ALIGNMENT_LEFT, w, int(clampf(piede * 0.55, 12, 22)), GIALLO)


static func _parola(lettera: String, r: String) -> String:
	if r == "-":
		return "nessun effetto"
	if lettera in ["A"]:
		return {"F": "F, ferito", "U": "U, ucciso"}.get(r, r)
	if lettera in ["M"]:
		return {"R": "R, ridotta", "D": "D, distrutta"}.get(r, r)
	if lettera == "O":
		return "massa " + r
	return r


func _testo_centrato(t: String, r: Rect2, fs: int, col: Color, grassetto := false) -> void:
	var f: Font = font_b if grassetto else font
	var lar := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	while lar > r.size.x - 6 and fs > 9:
		fs -= 1
		lar = f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(f, Vector2(r.position.x + (r.size.x - lar) / 2.0, r.position.y + r.size.y / 2.0 + fs * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
