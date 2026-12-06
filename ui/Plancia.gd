extends Control
## La plancia della nave come planimetria vista dall'alto, nello stile delle tavole tecniche della
## Guida Incontri: il ponte di comando a prua, i motori a poppa e in mezzo tanti alloggiamenti quanti
## sono gli spazi dello scafo. Ogni componente imbarcato (Equipaggi, scudi SOK 9, Laser ZIP 11,
## radar VISUS, computer MATER, serbatoi J.NA, moduli e specialista) occupa un alloggiamento e si
## raccorda al corridoio centrale; gli spazi liberi restano vuoti, quelli distrutti sono segnati.
## Toccando un alloggiamento se ne legge il nome.

const GIALLO := Color("f2c21a")
const CARTA := Color("f1ede3")
const INCHIOSTRO := Color("1d1d20")
const GRIGIO := Color("8a877f")
const ROSSO := Color("c23b2a")
const COLORI_EQ := [Color("d8b23a"), Color("4f8fd6"), Color("cf5b3c"), Color("5fae5a"), Color("b46ad1"), Color("e08a2f"), Color("3fb5b0"), Color("c9c9c9")]
const NOMI := {"e": "Equipaggio", "scudi": "Scudo SOK 9", "laser": "Laser di bordo ZIP 11", "radar": "Radar VISUS",
	"computer": "Computer MATER", "serbatoi": "Serbatoio J.NA", "tot": "Bomba TOT 100%", "zip3": "Modulo Laser ZIP 3",
	"ho12": "Modulo aria HO 12", "sil4": "Modulo siliconi SIL 4", "us": "Specialista", "libero": "Spazio libero"}

var font: Font
var font_b: Font
var partita: Partita
var giocatore := 0
var cfg_prova := {}         # durante l'allestimento: la configurazione che si sta scegliendo
var _celle: Array = []      # [{r: Rect2, t}] per i tocchi


func mostra(p: Partita, g: int, cfg := {}) -> void:
	partita = p
	giocatore = g
	cfg_prova = cfg
	queue_redraw()


## Gli alloggiamenti, da prua a poppa: [tipo, indice, stato] con stato "ok", "giu" (a terra), "rotto".
func _alloggiamenti(n: Dictionary, a_terra: Array) -> Array:
	var orig: Dictionary = n.get("origine", {})
	var out: Array = []
	if str(n.get("us_tipo", "")) != "":
		out.append(["us", 0, "ok"])
	for chiave in ["computer", "radar", "laser"]:
		for k in maxi(int(orig.get(chiave, 0)), int(n.get(chiave, 0))):
			out.append([chiave, k, "ok" if k < int(n.get(chiave, 0)) else "rotto"])
	var e: Array = n.get("e", [])
	for k in e.size():
		out.append(["e", k, "giu" if a_terra.has(k) else ("rotto" if int(e[k]) <= 0 else "ok")])
	for m in n.get("moduli", []):
		out.append([m, 0, "ok"])
	for chiave in ["tot", "scudi", "serbatoi"]:
		for k in maxi(int(orig.get(chiave, 0)), int(n.get(chiave, 0))):
			out.append([chiave, k, "ok" if k < int(n.get(chiave, 0)) else "rotto"])
	return out


func _nave_da_cfg(c: Dictionary) -> Dictionary:
	var e: Array = []
	for _i in int(c.get("e", 0)):
		e.append(3)
	var mod: Array = []
	for m in ["zip3", "ho12", "sil4"]:
		for _i in int(c.get(m, 0)):
			mod.append(m)
	return {"e": e, "moduli": mod, "scudi": int(c.get("scudi", 0)), "laser": int(c.get("laser", 0)),
		"radar": int(c.get("radar", 0)), "computer": int(c.get("computer", 0)), "serbatoi": int(c.get("serbatoi", 0)),
		"tot": int(c.get("tot", 0)), "us_tipo": "" if int(c.get("us", 0)) == 0 else "x"}


func _draw() -> void:
	_celle.clear()
	draw_rect(Rect2(Vector2.ZERO, size), Color("131316"))
	if partita == null or font == null:
		return
	if partita.caa():
		_disegna_caa()
		return
	var q: Dictionary = partita.gioc(giocatore)
	var s: Dictionary = partita.scafo(giocatore)
	var marg := 10.0
	draw_string(font_b, Vector2(marg, marg + 20), "NAVE TIPO %s" % str(s.nome).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.7, 20, GIALLO)
	draw_string(font, Vector2(marg, marg + 42), "%s %s - %s" % [Partita.GRADI[q.grado], q.nome, _dove(q)], HORIZONTAL_ALIGNMENT_LEFT, size.x - 2 * marg, 14, Color("b9b6af"))
	var n := {}
	var a_terra: Array = []
	if not cfg_prova.is_empty():
		n = _nave_da_cfg(cfg_prova)
	elif not q.nave.is_empty():
		n = q.nave.duplicate()
		n["us_tipo"] = str(q.get("us", {}).get("tipo", ""))
		if q.stato == "pianeta":
			a_terra = partita.visita_di(giocatore).a_terra
	var spazi := int(s.spazi)
	var all: Array = _alloggiamenti(n, a_terra) if not n.is_empty() else []
	var usati := all.size() - (1 if str(n.get("us_tipo", "")) != "" else 0)  # lo specialista non occupa spazio
	for _i in maxi(0, spazi - usati):
		all.append(["libero", 0, "ok"])
	var foglio := Rect2(marg, marg + 54, size.x - 2 * marg, size.y - marg * 2 - 54 - 26)
	if Grafica.texture("planimetria", "equipaggio") != null:
		draw_rect(foglio, Color("1a1b1f"))
		_disegna_tessere(foglio.grow(-8), all, n)
	else:
		draw_rect(foglio, CARTA)
		_disegna_scafo(foglio.grow(-14), all)
	var auton := int(n.get("serbatoi", 0)) * int(s.spinta)
	var testo := "Spazi occupati %d su %d   -   autonomia %d parsec per rotta" % [mini(usati, spazi), spazi, auton]
	if n.is_empty():
		testo = "Nave da allestire al pianeta base: %d spazi disponibili." % spazi
	draw_string(font, Vector2(marg, size.y - marg - 2), testo, HORIZONTAL_ALIGNMENT_LEFT, size.x - 2 * marg, 14, Color("b9b6af"))


func _dove(q: Dictionary) -> String:
	if not cfg_prova.is_empty():
		return "allestimento in corso"
	match str(q.stato):
		"base": return "al pianeta base"
		"pianeta": return "atterrata sul pianeta %d" % (int(q.pid) + 1)
		"agganciato": return "agganciata da una nave aliena"
	return "in volo"


# --------------------------------------------------------------- scafo
func _disegna_scafo(area: Rect2, all: Array) -> void:
	# ponte a prua, due file di alloggiamenti ai lati del corridoio, motori a poppa;
	# in un riquadro alto la nave si mette in piedi (prua in alto)
	var colonne := int(ceil(all.size() / 2.0))
	var orizzontale := area.size.x >= area.size.y
	var lungo := area.size.x if orizzontale else area.size.y
	var largo := area.size.y if orizzontale else area.size.x
	var cella := minf(lungo / (colonne + 2.6), largo / 2.7)
	var prua := cella * 1.5
	var poppa := cella * 1.1
	var corr := cella * 0.3
	var tot_lungo := prua + poppa + cella * colonne
	var tot_largo := cella * 2 + corr
	var o := area.position
	if orizzontale:
		o += Vector2(lungo - tot_lungo, largo - tot_largo) / 2.0
	else:
		o += Vector2(largo - tot_largo, lungo - tot_lungo) / 2.0
	var T := func(u: float, v: float) -> Vector2:
		return o + (Vector2(u, v) if orizzontale else Vector2(v, u))
	var lw := maxf(1.2, cella * 0.022)
	# sagoma dello scafo
	var y0 := -cella * 0.14
	var y1 := tot_largo + cella * 0.14
	var bordo := PackedVector2Array([T.call(0.0, tot_largo * 0.5), T.call(prua * 0.4, y0 + cella * 0.25),
		T.call(prua * 0.9, y0), T.call(tot_lungo - poppa * 0.55, y0), T.call(tot_lungo, y0 + cella * 0.45),
		T.call(tot_lungo, y1 - cella * 0.45), T.call(tot_lungo - poppa * 0.55, y1), T.call(prua * 0.9, y1),
		T.call(prua * 0.4, y1 - cella * 0.25)])
	draw_colored_polygon(bordo, Color("e1dbcc"))
	bordo.append(bordo[0])
	draw_polyline(bordo, INCHIOSTRO, lw * 2.4, true)
	# costolature della corazza
	for k in colonne + 1:
		var u := prua + k * cella
		draw_line(T.call(u, y0), T.call(u, y0 + cella * 0.1), INCHIOSTRO, lw)
		draw_line(T.call(u, y1), T.call(u, y1 - cella * 0.1), INCHIOSTRO, lw)
	# corridoio centrale con le porte
	var c0: Vector2 = T.call(prua * 0.75, cella)
	var c1: Vector2 = T.call(tot_lungo - poppa * 0.35, cella + corr)
	draw_rect(Rect2(c0, c1 - c0).abs(), Color("d2cab6"))
	var passo := cella * 0.25
	var u2 := prua * 0.8
	while u2 < tot_lungo - poppa * 0.4:
		draw_line(T.call(u2, cella + corr * 0.5), T.call(u2 + passo * 0.45, cella + corr * 0.5), GRIGIO, lw)
		u2 += passo
	_ponte(T, prua, tot_largo, cella, lw)
	_motori(T, tot_lungo, poppa, tot_largo, cella, lw)
	for k in all.size():
		var basso := k % 2 == 1
		var u := prua + (k / 2) * cella
		var v := cella + corr if basso else 0.0
		var a: Vector2 = T.call(u, v)
		var b: Vector2 = T.call(u + cella, v + cella)
		_alloggio(Rect2(a, b - a).abs(), all[k], basso, orizzontale, lw)


# ------------------------------------------------- planimetria a tessere
## Le tessere dipinte (grafica/<serie>/planimetria): ogni alloggiamento ha la porta sul lato basso,
## che si gira verso il corridoio; il ponte ha la vetrata in alto (verso prua), i motori gli ugelli
## in alto (verso poppa).
func _tessera(nome: String, r: Rect2, verso_porta: Vector2, scuro := false, banda := Rect2(0, 0, 1, 1)) -> void:
	var tex := Grafica.texture("planimetria", nome)
	if tex == null:
		return
	var ang := verso_porta.angle() - PI / 2.0
	var c := r.get_center()
	var dim := r.size
	if absf(sin(ang)) > 0.5:
		dim = Vector2(dim.y, dim.x)  # ruotata di 90 gradi: larghezza e altezza si scambiano
	draw_set_transform(c, ang, Vector2.ONE)
	var src := Rect2(banda.position * Vector2(tex.get_width(), tex.get_height()), banda.size * Vector2(tex.get_width(), tex.get_height()))
	draw_texture_rect_region(tex, Rect2(-dim / 2.0, dim), src, Color(0.45, 0.4, 0.38) if scuro else Color.WHITE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _disegna_tessere(area: Rect2, all: Array, n: Dictionary) -> void:
	var colonne := int(ceil(all.size() / 2.0))
	var orizzontale := area.size.x >= area.size.y
	var lungo := area.size.x if orizzontale else area.size.y
	var largo := area.size.y if orizzontale else area.size.x
	var k_corr := 0.42                      # il corridoio e' una striscia della sua tessera
	var k_largo := 2.0 + k_corr            # ponte e motori sono larghi quanto la nave
	var k_fondo := 0.66                    # e se ne mostra la parte lontana dalla porta
	var cella := minf(lungo / (colonne + 2.0 * k_largo * k_fondo), largo / k_largo)
	var corr := cella * k_corr
	var tot_largo := cella * 2.0 + corr
	var fondo := tot_largo * k_fondo
	var tot_lungo := cella * colonne + fondo * 2.0
	var o := area.position
	if orizzontale:
		o += Vector2(lungo - tot_lungo, largo - tot_largo) / 2.0
	else:
		o += Vector2(largo - tot_largo, lungo - tot_lungo) / 2.0
	var R2 := func(u: float, v: float, du: float, dv: float) -> Rect2:
		return Rect2(o + Vector2(u, v), Vector2(du, dv)) if orizzontale else Rect2(o + Vector2(v, u), Vector2(dv, du))
	var avanti := Vector2(1, 0) if orizzontale else Vector2(0, 1)    # da prua verso poppa
	var traverso := Vector2(0, 1) if orizzontale else Vector2(1, 0)  # dalla fila alta alla bassa
	# ombra dello scafo
	var tutto: Rect2 = R2.call(0.0, 0.0, tot_lungo, tot_largo)
	draw_rect(tutto.grow(6), Color(0, 0, 0, 0.35))
	# ponte a prua (vetrata verso prua: la porta guarda verso poppa) e motori a poppa
	_tessera("ponte", R2.call(0.0, 0.0, fondo, tot_largo), avanti, false, Rect2(0, 0, 1, k_fondo))
	_tessera("motori", R2.call(fondo + cella * colonne, 0.0, fondo, tot_largo), -avanti, false, Rect2(0, 0, 1, k_fondo))
	_celle.append({"r": R2.call(0.0, 0.0, fondo, tot_largo), "t": "Ponte di comando"})
	_celle.append({"r": R2.call(fondo + cella * colonne, 0.0, fondo, tot_largo), "t": "Motori"})
	# corridoio centrale
	if true:  # fondo continuo sotto le lastre del corridoio
		var cr: Rect2 = R2.call(fondo - cella * 0.1, cella, cella * (colonne + 0.2), corr)
		draw_rect(cr, Color("4a4237"))
		draw_rect(cr.grow(-corr * 0.18), Color("6b604d"))
	for k in colonne:
		_tessera("corridoio", R2.call(fondo + k * cella, cella, cella, corr), traverso if orizzontale else Vector2(1, 0),
			false)
	# alloggiamenti
	for k in all.size():
		var basso := k % 2 == 1
		var r: Rect2 = R2.call(fondo + (k / 2) * cella, cella + corr if basso else 0.0, cella, cella)
		var verso: Vector2 = -traverso if basso else traverso
		_alloggio_tessera(r, all[k], verso, n)


const TESSERA := {"e": "equipaggio", "scudi": "scudi", "laser": "laser", "radar": "radar", "computer": "computer",
	"serbatoi": "serbatoi", "tot": "tot", "zip3": "zip3", "ho12": "ho12", "sil4": "sil4", "us": "specialista", "libero": "libero"}


func _alloggio_tessera(r: Rect2, voce: Array, verso: Vector2, n: Dictionary) -> void:
	var tipo: String = voce[0]
	var stato: String = voce[2]
	var nome: String = TESSERA.get(tipo, "libero")
	if tipo == "us" and _sigla_us() == "MEDICO" and Grafica.texture("planimetria", "medico"):
		nome = "medico"
	if stato == "rotto" and tipo != "e":
		nome = "distrutto"
	_tessera(nome, r, verso, stato == "rotto" and tipo == "e")
	var s := r.size.x
	var fs := int(clampf(s * 0.12, 9, 16))
	var testo := ""
	match tipo:
		"e":
			testo = "E%d" % (int(voce[1]) + 1)
		"libero":
			testo = ""
		_:
			testo = {"scudi": "SOK 9", "laser": "ZIP 11", "radar": "VISUS", "computer": "MATER", "serbatoi": "J.NA",
				"tot": "TOT", "zip3": "ZIP 3", "ho12": "HO 12", "sil4": "SIL 4", "us": _sigla_us()}.get(tipo, "")
	# cartellino con la sigla e, per gli Equipaggi, gli uomini a bordo
	if testo != "":
		var w := font_b.get_string_size(testo, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 10
		var uomini := 0
		if tipo == "e":
			uomini = 3
			if cfg_prova.is_empty() and partita != null and not partita.gioc(giocatore).nave.is_empty():
				uomini = int(partita.gioc(giocatore).nave.e[voce[1]])
			w += 3 * (fs * 0.7 + 3)
		var cart := Rect2(r.position + Vector2(s * 0.1, s * 0.1), Vector2(w, fs + 8))
		draw_rect(cart, Color(0.08, 0.08, 0.09, 0.82))
		var col_t := GIALLO
		if tipo == "e":
			col_t = COLORI_EQ[int(voce[1]) % COLORI_EQ.size()]
		draw_string(font_b, cart.position + Vector2(5, fs + 2), testo, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col_t)
		if tipo == "e":
			var x0 := cart.position.x + font_b.get_string_size(testo, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 10
			for k in 3:
				var cc := Vector2(x0 + k * (fs * 0.7 + 3) + fs * 0.35, cart.get_center().y)
				if k < uomini and stato == "ok":
					draw_circle(cc, fs * 0.3, Color("e9e6df"))
				else:
					draw_arc(cc, fs * 0.3, 0, TAU, 12, Color(1, 1, 1, 0.45), 1.5)
	if stato == "giu":
		_banda(r, "A TERRA", Color("f2c21a"))
	elif stato == "rotto" and tipo == "e":
		_banda(r, "PERDUTO", ROSSO)
	elif stato == "rotto":
		_banda(r, "DISTRUTTO", ROSSO)
	var nome_c: String = NOMI.get(tipo, tipo)
	if tipo == "e":
		nome_c = "Equipaggio E%d" % (int(voce[1]) + 1)
	_celle.append({"r": r, "t": nome_c + (" (distrutto)" if stato == "rotto" else (" (a terra)" if stato == "giu" else ""))})


func _banda(r: Rect2, t: String, col: Color) -> void:
	var fs := int(clampf(r.size.x * 0.11, 9, 16))
	var b := Rect2(r.position + Vector2(0, r.size.y * 0.42), Vector2(r.size.x, fs + 10))
	draw_rect(b, Color(0.08, 0.08, 0.09, 0.78))
	var w := font_b.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font_b, Vector2(b.get_center().x - w / 2.0, b.position.y + fs + 3), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _ponte(T: Callable, prua: float, largo: float, cella: float, lw: float) -> void:
	var s := cella * 0.32
	draw_arc(T.call(prua * 0.85, largo * 0.5), prua * 0.62, 0, TAU, 32, Color(INCHIOSTRO, 0.0), 1)
	# vetrata e consolle del ponte
	var punti := PackedVector2Array()
	for k in 13:
		var a := lerpf(-0.9, 0.9, k / 12.0)
		punti.append(T.call(prua * 0.85 - cos(a) * prua * 0.62, largo * 0.5 + sin(a) * largo * 0.42))
	draw_polyline(punti, INCHIOSTRO, lw * 3, true)
	_sedile(T.call(prua * 0.62, largo * 0.5), s * 1.25, true)
	_sedile(T.call(prua * 0.55, largo * 0.5 - cella * 0.5), s * 0.9, true)
	_sedile(T.call(prua * 0.55, largo * 0.5 + cella * 0.5), s * 0.9, true)
	_scritta("PONTE", T.call(prua * 0.55, largo * 0.5 + cella * 0.86), cella * 0.13)


func _motori(T: Callable, fine: float, poppa: float, largo: float, cella: float, lw: float) -> void:
	for k in 3:
		var v := largo * (0.2 + 0.3 * k)
		var a: Vector2 = T.call(fine - poppa * 0.95, v - cella * 0.17)
		var b: Vector2 = T.call(fine + poppa * 0.12, v + cella * 0.17)
		var r := Rect2(a, b - a).abs()
		draw_rect(r, Color("bdb49f"))
		draw_rect(r, INCHIOSTRO, false, lw)
		for t in 6:
			var u := fine - poppa * 0.9 + t * poppa * 0.17
			draw_line(T.call(u, v - cella * 0.17), T.call(u, v + cella * 0.17), INCHIOSTRO, lw * 0.7)


func _scritta(t: String, centro: Vector2, alto: float, col := INCHIOSTRO) -> void:
	var fs := int(clampf(alto, 8, 18))
	var w := font_b.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font_b, centro + Vector2(-w / 2.0, fs * 0.35), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


## Il sedile delle tavole tecniche: schienale, cuscino e due braccioli; vuoto se il posto e' libero.
func _sedile(c: Vector2, s: float, pieno: bool) -> void:
	var r := Rect2(c - Vector2(s * 0.5, s * 0.5), Vector2(s, s))
	if pieno:
		draw_rect(r, INCHIOSTRO)
		draw_rect(Rect2(r.position + Vector2(s * 0.15, s * 0.12), Vector2(s * 0.7, s * 0.22)), Color("faf7ef"))
	else:
		draw_rect(r, INCHIOSTRO, false, maxf(1.0, s * 0.08))
	draw_rect(Rect2(r.position + Vector2(-s * 0.16, s * 0.3), Vector2(s * 0.16, s * 0.5)), INCHIOSTRO)
	draw_rect(Rect2(r.position + Vector2(s, s * 0.3), Vector2(s * 0.16, s * 0.5)), INCHIOSTRO)


func _alloggio(r: Rect2, voce: Array, basso: bool, orizzontale: bool, lw: float) -> void:
	var tipo: String = voce[0]
	var stato: String = voce[2]
	var rr := r.grow(-r.size.x * 0.045)
	var fuori := Vector2(0, 1) if basso else Vector2(0, -1)  # verso la murata
	if not orizzontale:
		fuori = Vector2(1, 0) if basso else Vector2(-1, 0)
	var lato := fuori.orthogonal()
	if tipo == "libero":
		_tratteggio(rr, GRIGIO, lw)
		_scritta("libero", rr.get_center(), rr.size.x * 0.13, GRIGIO)
		_celle.append({"r": rr, "t": NOMI.libero})
		return
	var fondo := Color("faf7ef")
	draw_rect(rr, fondo)
	draw_rect(rr, INCHIOSTRO, false, lw * 1.4)
	# porta verso il corridoio
	var porta := rr.get_center() - fuori * rr.size.y * 0.5
	draw_line(porta - lato * rr.size.x * 0.15, porta + lato * rr.size.x * 0.15, fondo, lw * 4)
	var c := rr.get_center()
	var s := rr.size.x
	match tipo:
		"e":
			var uomini := 3
			if cfg_prova.is_empty() and not partita.gioc(giocatore).nave.is_empty():
				uomini = int(partita.gioc(giocatore).nave.e[voce[1]])
			var colore: Color = COLORI_EQ[int(voce[1]) % COLORI_EQ.size()]
			var striscia := Rect2(c + fuori * s * 0.42 - lato.abs() * s * 0.455 - fuori.abs() * s * 0.04, lato.abs() * s * 0.91 + fuori.abs() * s * 0.08)
			draw_rect(striscia, colore)
			for k in 3:
				_sedile(c + lato * (k - 1) * s * 0.28 + fuori * s * 0.05, s * 0.19, k < uomini and stato == "ok")
			for k in 3:  # cuccette
				var bc := c + lato * (k - 1) * s * 0.28 - fuori * s * 0.26
				draw_rect(Rect2(bc - Vector2(s * 0.1, s * 0.06), Vector2(s * 0.2, s * 0.12)), INCHIOSTRO, false, lw * 0.8)
			_scritta("E%d" % (int(voce[1]) + 1), c + fuori * s * 0.28, s * 0.15)
			if stato == "giu":
				_scritta("A TERRA", c - fuori * s * 0.1, s * 0.13, Color("a66f00"))
		"scudi":
			var p0 := c + fuori * s * 0.2
			draw_arc(p0, s * 0.3, fuori.angle() - 1.0, fuori.angle() + 1.0, 16, INCHIOSTRO, lw * 1.6, true)
			for k in 11:
				var ang := fuori.angle() - 0.9 + k * 0.18
				draw_line(p0 + Vector2.from_angle(ang) * s * 0.12, p0 + Vector2.from_angle(ang) * s * 0.36, GRIGIO, lw * 0.5)
			draw_rect(Rect2(c - lato.abs() * s * 0.28 - fuori.abs() * s * 0.03, lato.abs() * s * 0.56 + fuori.abs() * s * 0.06), INCHIOSTRO)
			_sedile(c - fuori * s * 0.25, s * 0.19, true)
		"laser":
			for k in 3:
				var off := lato * (k - 1) * s * 0.22
				var a := c + off - fuori * s * 0.08
				var b := c + off + fuori * s * 0.52
				draw_line(a, b, INCHIOSTRO, s * 0.1)
				for t in 4:
					var m := a.lerp(b, 0.2 + t * 0.18)
					draw_line(m - lato * s * 0.05, m + lato * s * 0.05, fondo, lw * 0.8)
			_sedile(c - fuori * s * 0.3, s * 0.19, true)
		"radar":
			var d := c + fuori * s * 0.12
			draw_circle(d, s * 0.23, Color("e6e0d0"))
			draw_arc(d, s * 0.23, 0, TAU, 28, INCHIOSTRO, lw * 1.3, true)
			draw_arc(d, s * 0.12, 0, TAU, 20, INCHIOSTRO, lw * 0.8, true)
			draw_line(d - lato * s * 0.23, d + lato * s * 0.23, INCHIOSTRO, lw * 0.7)
			draw_line(d - fuori * s * 0.23, d + fuori * s * 0.23, INCHIOSTRO, lw * 0.7)
			_sedile(c - fuori * s * 0.3 + lato * s * 0.17, s * 0.17, true)
			_sedile(c - fuori * s * 0.3 - lato * s * 0.17, s * 0.17, true)
		"computer":
			var ca := c + fuori * s * 0.36
			draw_arc(ca, s * 0.42, fuori.angle() + PI - 0.95, fuori.angle() + PI + 0.95, 20, INCHIOSTRO, s * 0.07, true)
			for k in 5:
				draw_rect(Rect2(c + lato * (k - 2) * s * 0.1 + fuori * s * 0.1 - Vector2(s * 0.03, s * 0.03), Vector2(s * 0.06, s * 0.06)), INCHIOSTRO)
			_sedile(c - fuori * s * 0.2 + lato * s * 0.16, s * 0.17, true)
			_sedile(c - fuori * s * 0.2 - lato * s * 0.16, s * 0.17, true)
		"serbatoi":
			var a2 := c - lato * s * 0.26
			var b2 := c + lato * s * 0.26
			draw_line(a2, b2, INCHIOSTRO, s * 0.44)
			draw_circle(a2, s * 0.22, INCHIOSTRO)
			draw_circle(b2, s * 0.22, INCHIOSTRO)
			for t in 5:
				var m2 := a2.lerp(b2, t / 4.0)
				draw_line(m2 - fuori * s * 0.19, m2 + fuori * s * 0.19, fondo, lw)
		"tot":
			draw_circle(c, s * 0.25, INCHIOSTRO)
			for k in 3:
				draw_arc(c, s * 0.15, k * TAU / 3.0 - 0.45, k * TAU / 3.0 + 0.45, 8, GIALLO, s * 0.15)
			draw_circle(c, s * 0.05, GIALLO)
		"zip3", "ho12", "sil4":
			for k in 3:
				var bb := c + lato * (k - 1) * s * 0.24
				if tipo == "zip3":
					draw_line(bb - fuori * s * 0.22, bb + fuori * s * 0.22, INCHIOSTRO, s * 0.08)
				elif tipo == "ho12":
					draw_circle(bb, s * 0.1, INCHIOSTRO)
					draw_circle(bb, s * 0.045, fondo)
				else:
					draw_colored_polygon(PackedVector2Array([bb - fuori * s * 0.2, bb + lato * s * 0.09, bb + fuori * s * 0.14, bb - lato * s * 0.09]), INCHIOSTRO)
		"us":
			_sedile(c, s * 0.24, true)
			draw_arc(c, s * 0.34, 0, TAU, 28, INCHIOSTRO, lw, true)
	# sigla dell'alloggiamento, piccola, verso il corridoio
	var sigla: String = {"scudi": "SOK 9", "laser": "ZIP 11", "radar": "VISUS", "computer": "MATER", "serbatoi": "J.NA",
		"tot": "TOT", "zip3": "ZIP 3", "ho12": "HO 12", "sil4": "SIL 4", "us": _sigla_us()}.get(tipo, "")
	if sigla != "":  # nell'angolo, come il riferimento delle tavole
		var fs := int(clampf(s * 0.1, 8, 14))
		draw_string(font_b, rr.position + Vector2(s * 0.05, fs * 1.05), sigla, HORIZONTAL_ALIGNMENT_LEFT, s * 0.9, fs, INCHIOSTRO)
	if stato == "rotto":
		draw_rect(rr, Color(0.76, 0.23, 0.16, 0.22))
		draw_line(rr.position, rr.end, ROSSO, lw * 2.5)
		draw_line(Vector2(rr.position.x, rr.end.y), Vector2(rr.end.x, rr.position.y), ROSSO, lw * 2.5)
	var nome_c: String = NOMI.get(tipo, tipo)
	if tipo == "e":
		nome_c = "Equipaggio E%d" % (int(voce[1]) + 1)
	_celle.append({"r": rr, "t": nome_c + (" (distrutto)" if stato == "rotto" else (" (a terra)" if stato == "giu" else ""))})


func _sigla_us() -> String:
	if not cfg_prova.is_empty() or partita == null:
		return "SPEC."
	return str(partita.gioc(giocatore).get("us", {}).get("tipo", "")).to_upper().left(9)


func _tratteggio(r: Rect2, col: Color, lw: float) -> void:
	var passo := r.size.x / 8.0
	var lati := [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.end.x, r.position.y), r.end],
		[r.end, Vector2(r.position.x, r.end.y)], [Vector2(r.position.x, r.end.y), r.position]]
	for l2 in lati:
		var a: Vector2 = l2[0]
		var b: Vector2 = l2[1]
		var l := a.distance_to(b)
		var k := 0.0
		while k < l:
			draw_line(a.lerp(b, k / l), a.lerp(b, minf(k + passo * 0.5, l) / l), col, lw)
			k += passo


func _get_tooltip(at: Vector2) -> String:
	for c in _celle:
		if c.r.has_point(at):
			return c.t
	return ""



# ------------------------------------------------------ C.A.A.: Gladiator e Droide
## Le tessere della planimetria per i componenti dei container del Gladiator.
const TESSERA_CAA := {"jna": "serbatoi", "is": "is", "po": "po", "fi": "fi", "z11": "laser",
	"sok": "scudi", "m2": "m2", "mls": "mls", "msl": "msl", "vss": "radar",
	"c9": "c9", "b22": "b22", "tot": "tot", "mca": "mca", "": "libero"}


func _disegna_caa() -> void:
	var q: Dictionary = partita.gioc(giocatore)
	var marg := 10.0
	draw_string(font_b, Vector2(marg, marg + 20), "GLADIATOR E DROIDE MULTIUSO VELES", HORIZONTAL_ALIGNMENT_LEFT, size.x - 2 * marg, 20, GIALLO)
	draw_string(font, Vector2(marg, marg + 42), "Proconsul %s - %s" % [q.nome, _dove(q)], HORIZONTAL_ALIGNMENT_LEFT, size.x - 2 * marg, 14, Color("b9b6af"))
	var n: Dictionary = q.nave
	var cont: Array = ["", "", "", "", "", ""]
	var rotti: Array = [false, false, false, false, false, false]
	var dmv: Array = ["", "", "", "", "", "", "", "", "", ""]
	var dmv_rotti: Array = [false, false, false, false, false, false, false, false, false, false]
	var vivo := true
	var giu := false
	if not cfg_prova.is_empty():
		cont = cfg_prova.get("cont", cont)
		dmv = cfg_prova.get("dmv", dmv)
	elif not n.is_empty():
		cont = n.cont
		rotti = n.rotti
		dmv = n.dmv
		dmv_rotti = n.dmv_rotti
		vivo = int(n.e[0]) > 0
		if q.stato == "pianeta":
			giu = not partita.visita_di(giocatore).get("a_terra", []).is_empty()
	var foglio := Rect2(marg, marg + 54, size.x - 2 * marg, size.y - marg * 2 - 54 - 26)
	draw_rect(foglio, Color("1a1b1f"))
	var area := foglio.grow(-8)
	var alto_nave := area.size.y * 0.58
	_nave_caa(Rect2(area.position, Vector2(area.size.x, alto_nave)), cont, rotti)
	_droide_caa(Rect2(area.position + Vector2(0, alto_nave + 8), Vector2(area.size.x, area.size.y - alto_nave - 8)), dmv, dmv_rotti, vivo, giu)
	var testo := "Punti missione %d   -   esperienza %d   -   punti politici %d" % [int(q.punti), int(q.get("esp", 0)), int(q.get("pol", 0))]
	if n.is_empty() and cfg_prova.is_empty():
		testo = "Gladiator da allestire al pianeta base: 6 container, un J.NA corazzato e il Droide."
	elif not n.is_empty():
		testo += "   -   autonomia %d parsec" % (int(n.serbatoi) * 5)
	draw_string(font, Vector2(marg, size.y - marg - 2), testo, HORIZONTAL_ALIGNMENT_LEFT, size.x - 2 * marg, 14, Color("b9b6af"))


func _nave_caa(area: Rect2, cont: Array, rotti: Array) -> void:
	# ponte corazzato a prua (U.C. e Droide), 3 + 3 container ai lati del corridoio, motori con il J.NA corazzato
	var k_corr := 0.42
	var k_fondo := 0.66
	var largo := 2.0 + k_corr
	var cella := minf(area.size.x / (3.0 + 2.0 * largo * k_fondo), area.size.y / largo)
	var corr := cella * k_corr
	var tot_largo := cella * 2.0 + corr
	var fondo := tot_largo * k_fondo
	var tot_lungo := cella * 3.0 + fondo * 2.0
	var o := area.position + Vector2((area.size.x - tot_lungo) / 2.0, (area.size.y - tot_largo) / 2.0)
	draw_rect(Rect2(o, Vector2(tot_lungo, tot_largo)).grow(6), Color(0, 0, 0, 0.35))
	var avanti := Vector2(1, 0)
	_tessera("ponte", Rect2(o, Vector2(fondo, tot_largo)), avanti, false, Rect2(0, 0, 1, k_fondo))
	_tessera("motori", Rect2(o + Vector2(fondo + cella * 3.0, 0), Vector2(fondo, tot_largo)), -avanti, false, Rect2(0, 0, 1, k_fondo))
	_cartellino(Rect2(o, Vector2(fondo, tot_largo)), "COMANDO", Color("e9e6df"))
	_cartellino(Rect2(o + Vector2(fondo + cella * 3.0, 0), Vector2(fondo, tot_largo)), "J.NA", Color("e9e6df"))
	_celle.append({"r": Rect2(o, Vector2(fondo, tot_largo)), "t": "Settore di comando corazzato: l'U.C. e il Droide"})
	_celle.append({"r": Rect2(o + Vector2(fondo + cella * 3.0, 0), Vector2(fondo, tot_largo)), "t": "Settore motori corazzato: J.NA indistruttibile"})
	var cr := Rect2(o + Vector2(fondo - cella * 0.1, cella), Vector2(cella * 3.2, corr))
	draw_rect(cr, Color("4a4237"))
	for k in 3:
		_tessera("corridoio", Rect2(o + Vector2(fondo + k * cella, cella), Vector2(cella, corr)), Vector2(0, 1))
	for i in 6:
		var basso := i >= 3
		var r := Rect2(o + Vector2(fondo + (i % 3) * cella, cella + corr if basso else 0.0), Vector2(cella, cella))
		var id: String = cont[i]
		var nome: String = "distrutto" if rotti[i] else TESSERA_CAA.get(id, "libero")
		if Grafica.texture("planimetria", nome) == null:
			nome = "libero"
		_tessera(nome, r, Vector2(0, -1) if basso else Vector2(0, 1))
		var sigla: String = Partita.COMP_CAA[id].sigla if id != "" else ""
		_cartellino(r, "%d %s" % [i + 1, sigla], GIALLO)
		if rotti[i]:
			_banda(r, "DISTRUTTO", ROSSO)
		_celle.append({"r": r, "t": "Container %d: %s%s" % [i + 1, Partita.COMP_CAA[id].nome if id != "" else "vuoto", " (distrutto)" if rotti[i] else ""]})


func _cartellino(r: Rect2, testo: String, col: Color) -> void:
	var fs := int(clampf(r.size.x * 0.12, 9, 16))
	var w := font_b.get_string_size(testo, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 10
	var cart := Rect2(r.position + Vector2(r.size.x * 0.08, r.size.y * 0.08), Vector2(w, fs + 8))
	draw_rect(cart, Color(0.08, 0.08, 0.09, 0.82))
	draw_string(font_b, cart.position + Vector2(5, fs + 2), testo, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _droide_caa(area: Rect2, dmv: Array, rotti: Array, vivo: bool, giu: bool) -> void:
	# la scheda del Droide: la sua figura e i dieci spazi con le sigle dei componenti
	var tex := Grafica.texture("sagome", "droide")
	var x0 := area.position.x
	if tex != null:
		var h := area.size.y
		var w := h * float(tex.get_width()) / float(tex.get_height())
		var rf := Rect2(area.position, Vector2(w, h))
		draw_texture_rect(tex, rf, false, Color.WHITE if vivo else Color(0.5, 0.35, 0.3))
		if not vivo:
			_banda(rf, "DISTRUTTO", ROSSO)
		elif giu:
			_banda(rf, "A TERRA", GIALLO)
		_celle.append({"r": rf, "t": "Droide Multiuso Veles%s" % ("" if vivo else " (distrutto)")})
		x0 += w + 12
	var larg := area.position.x + area.size.x - x0
	var cw := larg / 5.0
	var ch := minf(area.size.y / 2.0, cw * 0.8)
	var y0 := area.position.y + (area.size.y - ch * 2.0) / 2.0
	var fs := int(clampf(ch * 0.24, 10, 18))
	for i in 10:
		var r := Rect2(Vector2(x0 + (i % 5) * cw, y0 + (i / 5) * ch), Vector2(cw, ch)).grow(-3)
		draw_rect(r, Color("2b2c31"))
		draw_rect(r, Color("57585f"), false, 1.5)
		var id: String = dmv[i]
		# l'icona del modulo intercambiabile (braccio o programma), quadrata, sopra la sigla
		var icona := Grafica.texture("planimetria", "dmv_" + ("danneggiato" if rotti[i] else (id if id != "" else "vuoto")))
		var lato := minf(r.size.x, r.size.y - fs * 1.3) - 4
		if icona != null and lato > 8:
			draw_texture_rect(icona, Rect2(Vector2(r.get_center().x - lato / 2.0, r.position.y + 2), Vector2(lato, lato)), false)
		draw_string(font, r.position + Vector2(6, fs + 2), str((i + 1) % 10), HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs * 0.8), Color("8d8a84"))
		if id != "":
			var sigla: String = Partita.DROIDE_CAA[id].sigla
			var tw := font_b.get_string_size(sigla, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var ys := r.end.y - fs * 0.35 if icona != null else r.get_center().y + fs * 0.45
			draw_string(font_b, Vector2(r.get_center().x - tw / 2.0, ys), sigla, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, GIALLO if not rotti[i] else Color("8d8a84"))
		if rotti[i]:
			draw_line(r.position + Vector2(6, 6), r.end - Vector2(6, 6), ROSSO, 3.0)
			draw_line(Vector2(r.end.x - 6, r.position.y + 6), Vector2(r.position.x + 6, r.end.y - 6), ROSSO, 3.0)
		_celle.append({"r": r, "t": "Droide, spazio %d: %s%s" % [(i + 1) % 10, Partita.DROIDE_CAA[id].nome if id != "" else "vuoto", " (danneggiato)" if rotti[i] else ""]})
