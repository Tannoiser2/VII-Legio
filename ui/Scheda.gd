extends Control
## La scheda informazioni dello Spazio Computer: sei livelli da sinistra a destra, come sul foglio.
## Per il pianeta scelto mostra il percorso delle informazioni ricevute finora (il nastro colorato
## della forma di vita che passa per le caselle uscite, con il dado) e, al livello successivo,
## le possibilita' ancora aperte. Un D.N.S. appena uscito viene segnato al suo livello.

const GIALLO := Color("f2c21a")
const CHIARO := Color("e9e6df")
const SCURO := Color("2c2c30")
const COLORI := {"A": Color("c8392f"), "M": Color("e0b11c"), "V": Color("2f8f43"), "SV": Color("d9d6cf"),
	"BIO": Color("8f7fd0"), "EL": Color("3fa7cf")}
const NOMI_VITA := {"A": "ANIMALES", "M": "MINERALES", "V": "VEGETALES", "SV": "SINE VITA"}
const LIVELLI := [["1°", "TIPO DI PIANETA", "10"], ["2°", "FORME DI VITA", "6"], ["3°", "TIPO DI ALIENI", "10"],
	["4°", "CARATTERISTICHE GENERALI", "6"], ["5°", "NATURA", "6 / 10"], ["6°", "PERSONAGGI", "10"]]
const LIVELLI_2 := [["1°", "TIPO DI PIANETA", "10"], ["2°", "FORME DI VITA", "10"], ["3°", "TIPO DI ALIENI", "6"],
	["4°", "CARATTERISTICHE GENERALI", "10"], ["5°", "NATURA", "6"], ["6°", "PERSONAGGI", "10"]]
const NOMI_2 := {"EL": "ELETTRO", "BIO": "BIO", "SV": "SINE VITA", "DNS": "D.N.S.", "bellici": "BELLICI",
	"scientifici": "SCIENTIFICI", "alia": "ALIA", "socii": "SOCII", "attivati": "ATTIVATI", "disattivati": "DISATTIVATI",
	"krets": "KRETS", "dalmon": "DALMON", "punii": "PUNII", "fenic": "FENIC", "DEP1": "DEPOSITO (1)", "DEP3": "DEPOSITO (3)",
	"foederati": "FOEDERATI", "subtablin": "SUB TABLIN"}
const NOMI_CLASSE := {"sub": "SUB CIVILES", "civ": "CIVILES", "super": "SUPER CIVILES", "monstra": "MONSTRA",
	"velenosi": "VELENOSI", "invisibili": "NON VISIBILES"}

var font: Font
var font_b: Font
var R: Dictionary
var pi := {}            # il pianeta (dal settore) di cui si mostra la scheda
var ultima := {}        # Partita.info_ultima, per segnare un D.N.S. appena uscito


func mostra(pianeta: Dictionary, ultimo_tentativo: Dictionary) -> void:
	pi = pianeta
	ultima = ultimo_tentativo
	queue_redraw()


## Raggruppa i risultati di una tabella per valore: [[valore, "1 2 3"], ...] nell'ordine del dado.
static func _gruppi(lista: Array) -> Array:
	var out: Array = []
	for k in lista.size():
		var v = lista[k]
		var faccia := "0" if k == 9 else str(k + 1)
		var trovato := false
		for g in out:
			if g[0] == v:
				g[1] += " " + faccia
				trovato = true
		if not trovato:
			out.append([v, faccia])
	return out


func _opzioni(liv: int, i: Dictionary) -> Array:
	# [[chiave, etichetta, dadi]] del livello liv (1..6), dati i livelli precedenti
	if int(i.get("guida", 1)) == 2:
		return _opzioni_2(liv, i)
	var I: Dictionary = R.info
	var out: Array = []
	match liv:
		1:
			for g in _gruppi(I.liv1):
				out.append([g[0], "D.N.S." if g[0] == "DNS" else "%s  %s" % [g[0], str(I.pianeti[g[0]].nome).to_upper()], g[1]])
		2:
			for g in _gruppi(I.pianeti[i.tipo].vita):
				out.append([g[0], "D.N.S." if g[0] == "DNS" else NOMI_VITA[g[0]], g[1]])
		3:
			for g in _gruppi(I.liv3[i.vita]):
				var et: String = {"S": "SAPIENS", "NS": "NON SAPIENS", "OZ": "MINERALI DI OZ", "SECOR": "PIANTE SECOR",
					"NS+": "NON SAPIENS + " + ("OZ" if i.vita == "M" else "SECOR"), "DNS": "D.N.S."}.get(g[0], g[0])
				out.append([g[0], et, g[1]])
		4:
			for g in _gruppi(I.liv4["%s_%s" % [i.vita, i.sap]]):
				out.append([g[0], NOMI_CLASSE.get(g[0], "D.N.S."), g[1]])
		5:
			for g in _gruppi(I.liv5[i.sap]):
				out.append([g[0], "D.N.S." if g[0] == "DNS" else str(g[0]).to_upper(), g[1]])
		6:
			for g in _gruppi(I.liv6["%s_%s_%s" % [i.vita, i.sap, i.classe]]):
				var nome := "D.N.S." if g[0] == "DNS" else str(R.creature[g[0]].nome).to_upper()
				out.append([g[0], nome, g[1]])
	return out


## Seconda scheda (Tablin): stessi sei livelli, altri rami.
func _opzioni_2(liv: int, i: Dictionary) -> Array:
	var I: Dictionary = R.info2
	var out: Array = []
	var lista: Array = []
	match liv:
		1: lista = I.liv1
		2: lista = I.pianeti[i.tipo].vita
		3: lista = I.liv3[i.vita]
		4: lista = I.liv4[i.sap]
		5:
			if i.vita == "EL":
				return []
			lista = I.liv5[i.sap]
		6: lista = I.liv6[i.sap if i.vita == "EL" else i.classe]
	for g in _gruppi(lista):
		var et: String = NOMI_2.get(g[0], str(g[0]).to_upper())
		if liv == 1 and g[0] != "DNS":
			et = "%s  %s" % [g[0], str(I.pianeti[g[0]].nome).to_upper()]
		elif liv == 6:
			et = str(R.creature[g[0]].nome).to_upper()
		out.append([g[0], et, g[1]])
	return out


## La chiave uscita al livello liv (1..6), o null se non ancora nota.
static func _uscita(liv: int, i: Dictionary):
	if int(i.get("guida", 1)) == 2:
		match liv:
			1: return i.tipo if int(i.liv) >= 1 else null
			2: return i.vita if int(i.liv) >= 2 else null
			3: return i.sap if int(i.liv) >= 3 else null
			4: return (i.extra if i.extra != "" else i.classe) if int(i.liv) >= 4 else null
			5: return i.natura if int(i.liv) >= 5 else null
			6: return i.creatura if int(i.liv) >= 6 else null
		return null
	match liv:
		1: return i.tipo if int(i.liv) >= 1 else null
		2: return i.vita if int(i.liv) >= 2 else null
		3:
			if int(i.liv) < 3:
				return null
			if i.sap == "":
				return i.extra
			return "NS+" if i.extra != "" else i.sap
		4: return i.classe if int(i.liv) >= 4 else null
		5: return i.natura if int(i.liv) >= 5 else null
		6: return i.creatura if int(i.liv) >= 6 else null
	return null


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("131316"))
	if font == null or R.is_empty():
		return
	var i: Dictionary = pi.get("info", {"liv": 0})
	var marg := 8.0
	var cw := (size.x - marg * 2) / 6.0
	var testa := clampf(size.y * 0.12, 40, 70)
	var fs_t := int(clampf(cw * 0.1, 10, 17))
	# intestazioni dei livelli
	var LIV: Array = LIVELLI_2 if int(i.get("guida", 1)) == 2 else LIVELLI
	if int(i.get("guida", 1)) == 2:
		draw_string(font_b, Vector2(size.x - marg - 220, size.y - marg - 4), "II SCHEDA - TABLIN", HORIZONTAL_ALIGNMENT_RIGHT, 220, 13, Color("9a978f"))
	for l in 6:
		var x := marg + l * cw
		draw_line(Vector2(x + cw - 1, marg), Vector2(x + cw - 1, size.y - marg), Color(1, 1, 1, 0.08), 3.0)
		draw_string(font_b, Vector2(x + 4, marg + fs_t * 1.9), LIV[l][0], HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs_t * 1.9), CHIARO)
		draw_string(font_b, Vector2(x + 4 + fs_t * 2.6, marg + fs_t * 1.0), "LIVELLO", HORIZONTAL_ALIGNMENT_LEFT, cw, int(fs_t * 0.85), Color("9a978f"))
		draw_string(font_b, Vector2(x + 4 + fs_t * 2.6, marg + fs_t * 2.0), "dado " + LIV[l][2], HORIZONTAL_ALIGNMENT_LEFT, cw, int(fs_t * 0.85), CHIARO)
		_multiriga(LIV[l][1], Vector2(x + 4, marg + fs_t * 3.2), cw - 8, fs_t, GIALLO)
	var top := marg + testa + 6
	var alto := size.y - top - marg
	if pi.is_empty():
		_multiriga("Nessun pianeta: chiedi informazioni su un pianeta nel raggio dei radar, o atterra.", Vector2(marg + cw + 6, top + 10), cw * 4, fs_t + 2, CHIARO)
	var colore: Color = COLORI.get(i.get("vita", ""), GIALLO)
	var punti: Array = []    # centri delle caselle uscite, per il nastro
	var dadi_q: Array = []   # i dadi si disegnano sopra il nastro
	var dadi_v: Array = []
	var dns_liv := int(ultima.liv) if not ultima.is_empty() and not ultima.ok and int(ultima.pid) == int(pi.get("id", -2)) else -1
	for l in range(1, 7):
		var aperto: bool = int(i.liv) >= l - 1 and not (i.get("fine", false) and int(i.liv) < l) and not pi.is_empty()
		if l == 1 and pi.is_empty():
			aperto = true
		if not aperto and l > 1:
			continue
		var opz: Array = _opzioni(l, i) if (l == 1 or int(i.liv) >= l - 1) else []
		if opz.is_empty():
			continue
		var uscita = _uscita(l, i)
		var bh := minf(alto / opz.size(), 54.0)
		var y0 := top + (alto - bh * opz.size()) / 2.0
		var gap := clampf(cw * 0.2, 18, 34)   # spazio fra le colonne: ci passa il nastro con il dado
		var x := marg + (l - 1) * cw + (gap if l > 1 else 4.0)
		var bw := cw - gap - 6 if l > 1 else cw - 10
		for k in opz.size():
			var o: Array = opz[k]
			var r := Rect2(x, y0 + k * bh + 2, bw, bh - 4)
			var e_uscita: bool = uscita != null and o[0] == uscita
			var fondo := SCURO
			var col_t := CHIARO
			if e_uscita:
				fondo = colore if l > 1 else GIALLO
				col_t = Color("1b1b1d") if fondo.get_luminance() > 0.45 else Color.WHITE
			elif uscita != null:
				col_t = Color("77746d")
			elif l == 2 and COLORI.has(o[0]):
				fondo = COLORI[o[0]].darkened(0.55)
			draw_rect(r, fondo)
			if l == dns_liv and o[0] == "DNS":
				draw_rect(r, ROSSO_DNS(), false, 3.0)
			var fs := int(clampf(minf(bh * 0.32, bw * 0.12), 9, 17))
			while fs > 8 and font_b.get_string_size(o[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > r.size.x - 8:
				fs -= 1
			draw_string(font_b if e_uscita else font, Vector2(r.position.x + 5, r.position.y + r.size.y * 0.45), o[1], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 8, fs, col_t)
			draw_string(font, Vector2(r.position.x + 5, r.position.y + r.size.y * 0.45 + fs * 1.1), "dado " + o[2], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 8, int(fs * 0.85), col_t if e_uscita else Color("9a978f"))
			if e_uscita:
				punti.append(Vector2(r.position.x, r.get_center().y))
				punti.append(Vector2(r.end.x, r.get_center().y))
				var dadi: Array = i.get("dadi", [])
				if l - 1 < dadi.size() and int(dadi[l - 1]) > 0:
					var d := int(dadi[l - 1]) % 10
					var lq := minf(gap - 4, bh * 0.6)
					var q := Rect2(r.position.x - lq - 2, r.get_center().y - lq / 2, lq, lq)
					if l == 1:
						q.position.x = r.end.x - lq - 3
					dadi_q.append(q)
					dadi_v.append(d)
		if l == dns_liv:
			var msg := "D.N.S. (dado %d): richiesta sprecata" % (int(ultima.dado) % 10)
			draw_string(font_b, Vector2(x, top + alto - 2), msg, HORIZONTAL_ALIGNMENT_LEFT, cw - 10, int(fs_t * 0.85), ROSSO_DNS())
	# il nastro del percorso, sotto le caselle (ridisegnato sopra le linee di separazione)
	if punti.size() >= 4:
		for k in range(1, punti.size() - 1, 2):
			var a: Vector2 = punti[k]
			var b: Vector2 = punti[k + 1]
			var m1 := Vector2(a.x + (b.x - a.x) * 0.5, a.y)
			var m2 := Vector2(a.x + (b.x - a.x) * 0.5, b.y)
			draw_polyline(PackedVector2Array([a, m1, m2, b]), colore, 6.0, true)
	for k in dadi_q.size():
		var q: Rect2 = dadi_q[k]
		draw_rect(q, Color("f3f0e8"))
		draw_rect(q, Color("1b1b1d"), false, 1.5)
		var fsd := int(q.size.y * 0.72)
		var ds := font_b.get_string_size(str(dadi_v[k]), HORIZONTAL_ALIGNMENT_LEFT, -1, fsd).x
		draw_string(font_b, Vector2(q.get_center().x - ds / 2, q.end.y - q.size.y * 0.2), str(dadi_v[k]), HORIZONTAL_ALIGNMENT_LEFT, -1, fsd, Color("1b1b1d"))
	if i.get("fine", false) and int(i.liv) < 6 and not pi.is_empty():
		draw_string(font_b, Vector2(marg + int(i.liv) * cw + 8, top + 14), "FINE INFORMAZIONI", HORIZONTAL_ALIGNMENT_LEFT, cw - 10, fs_t, GIALLO)


static func ROSSO_DNS() -> Color:
	return Color("ff6a50")


func _multiriga(t: String, pos: Vector2, larg: float, fs: int, col: Color) -> void:
	for parola in t.split(" "):
		while fs > 8 and font_b.get_string_size(parola, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > larg:
			fs -= 1
	var riga := ""
	var y := pos.y
	for parola in t.split(" "):
		var prova := parola if riga == "" else riga + " " + parola
		if font_b.get_string_size(prova, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > larg and riga != "":
			draw_string(font_b, Vector2(pos.x, y), riga, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
			y += fs * 1.15
			riga = parola
		else:
			riga = prova
	draw_string(font_b, Vector2(pos.x, y), riga, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
