extends Control
## La plancia della nave: la sagoma dello scafo, gli Equipaggi con i loro uomini (a bordo, a terra
## o perduti) e gli impianti con i loro punti: scudi, Laser, radar, computer, serbatoi e moduli.

const GIALLO := Color("f2c21a")
const CHIARO := Color("e9e6df")
const COLORI_EQ := [Color("d8b23a"), Color("4f8fd6"), Color("cf5b3c"), Color("5fae5a"), Color("b46ad1"), Color("e08a2f"), Color("3fb5b0"), Color("c9c9c9")]
const IMPIANTI := [["scudi", "SCUDI SOK 9", "sok9"], ["laser", "LASER ZIP 11", "zip11"], ["radar", "RADAR VISUS", "visus"],
	["computer", "COMPUTER MATER", "mater"], ["serbatoi", "SERBATOI J.NA", "jna"], ["tot", "TOT 100%", ""]]

var font: Font
var font_b: Font
var partita: Partita
var giocatore := 0


func mostra(p: Partita, g: int) -> void:
	partita = p
	giocatore = g
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("131316"))
	if partita == null or font == null:
		return
	var q: Dictionary = partita.gioc(giocatore)
	var s: Dictionary = partita.scafo(giocatore)
	var marg := 12.0
	var w := size.x - 2 * marg
	var y := marg
	# sagoma e nome dello scafo
	var tex := Grafica.texture("navi", str(s.nome).to_lower())
	var alto_sag := clampf(size.y * 0.2, 50, 130)
	if tex:
		var k := minf(alto_sag / tex.get_height(), w * 0.45 / tex.get_width())
		var dim := Vector2(tex.get_width(), tex.get_height()) * k
		draw_rect(Rect2(Vector2(marg, y), dim).grow(4), Color("f3f0e8"))
		draw_texture_rect(tex, Rect2(Vector2(marg, y), dim), false)
		var xt := marg + dim.x + 18
		var titolo := "NAVE TIPO " + str(s.nome).to_upper()
		var ft := 22
		while ft > 12 and font_b.get_string_size(titolo, HORIZONTAL_ALIGNMENT_LEFT, -1, ft).x > w + marg - xt:
			ft -= 1
		draw_string(font_b, Vector2(xt, y + 26), titolo, HORIZONTAL_ALIGNMENT_LEFT, -1, ft, GIALLO)
		draw_string(font, Vector2(xt, y + 50), "%s %s" % [Partita.GRADI[q.grado], q.nome], HORIZONTAL_ALIGNMENT_LEFT, w - xt, 16, CHIARO)
		draw_string(font, Vector2(xt, y + 72), _dove(q), HORIZONTAL_ALIGNMENT_LEFT, w - xt + marg, 15, Color("b9b6af"))
		y += maxf(dim.y, 80) + 16
	if q.nave.is_empty():
		draw_string(font_b, Vector2(marg, y + 20), "Nave da allestire al pianeta base.", HORIZONTAL_ALIGNMENT_LEFT, w, 18, CHIARO)
		return
	var n: Dictionary = q.nave
	var v: Dictionary = partita.visita_di(giocatore) if q.stato == "pianeta" else {"a_terra": []}
	# Equipaggi
	var e: Array = n.e
	var tot := 0
	for x in e:
		tot += int(x)
	draw_string(font_b, Vector2(marg, y + 16), "EQUIPAGGI  -  %d uomini" % tot, HORIZONTAL_ALIGNMENT_LEFT, w, 17, GIALLO)
	y += 26
	var colonne := clampi(int(w / 150.0), 2, 6)
	var cw := w / colonne
	var righe := int(ceil(e.size() / float(colonne)))
	var spazio_imp := clampf(size.y * 0.34, 120, 260)
	var ch := clampf((size.y - y - spazio_imp) / maxi(1, righe), 70, 120)
	for i in e.size():
		var r := Rect2(marg + (i % colonne) * cw, y + (i / colonne) * ch, cw - 8, ch - 8)
		var uomini := int(e[i])
		var giu: bool = v.a_terra.has(i)
		draw_rect(r, Color("232326"))
		draw_rect(Rect2(r.position, Vector2(6, r.size.y)), COLORI_EQ[i % COLORI_EQ.size()])
		draw_string(font_b, r.position + Vector2(14, 20), "E%d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, CHIARO)
		var stato := "perduto" if uomini <= 0 else ("A TERRA" if giu else "a bordo")
		draw_string(font_b if giu else font, r.position + Vector2(48, 20), stato, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 52, 14, GIALLO if giu else Color("b9b6af"))
		var hf := minf(r.size.y - 30, 72.0)
		var leg := Grafica.texture("sagome", "legionario")
		for k in maxi(uomini, 3):
			var piede := r.position + Vector2(18 + k * hf * 0.5, r.size.y - 4)
			if leg:
				var lw := hf * leg.get_width() / leg.get_height()
				draw_texture_rect(leg, Rect2(piede + Vector2(0, -hf), Vector2(lw, hf)), false, Color.WHITE if k < uomini else Color(1, 1, 1, 0.12))
			else:
				_omino(piede, hf, k < uomini, COLORI_EQ[i % COLORI_EQ.size()])
	y += righe * ch + 8
	# impianti
	draw_string(font_b, Vector2(marg, y + 16), "IMPIANTI", HORIZONTAL_ALIGNMENT_LEFT, w, 17, GIALLO)
	y += 26
	var voci: Array = []
	for imp in IMPIANTI:
		if imp[0] == "tot" and not s.get("tot", false):
			continue
		voci.append([imp[1], int(n.get(imp[0], 0)), imp[2]])
	for mod in ["zip3", "ho12", "sil4"]:
		var c := (n.get("moduli", []) as Array).count(mod)
		if c > 0:
			voci.append([{"zip3": "MODULO LASER ZIP 3", "ho12": "MODULO ARIA HO 12", "sil4": "MODULO SILICONI SIL 4"}[mod], c, mod])
	var spec: Dictionary = q.get("us", {})
	if not spec.is_empty():
		var t := str(spec.get("tipo", ""))
		voci.append(["SPECIALISTA " + t.to_upper(), int(spec.get("val", 1)) if t in ["geologo", "botanico", "biologo", "sociologo"] else 1, {"psi": "psi", "robur": "robur"}.get(t, "")])
	var col2 := 2 if w > 420 else 1
	var rh := clampf((size.y - y - marg - 20) / ceil(voci.size() / float(col2)), 24, 70)
	var cw2 := w / col2
	for k in voci.size():
		var x := marg + (k % col2) * cw2
		var yy := y + (k / col2) * rh
		# la tavola tecnica dell'impianto, dalla Guida Incontri
		var icona: Texture2D = Grafica.texture("tecnica", voci[k][2]) if voci[k][2] != "" else null
		var li := 0.0
		if icona:
			var hi := rh - 6
			li = minf(hi * icona.get_width() / icona.get_height(), cw2 * 0.34)
			var r := Rect2(x, yy + 2, li, hi)
			draw_rect(r.grow(1), Color("f3f0e8"))
			var k2 := minf(r.size.x / icona.get_width(), r.size.y / icona.get_height())
			var d := Vector2(icona.get_width(), icona.get_height()) * k2
			draw_texture_rect(icona, Rect2(r.position + (r.size - d) / 2, d), false)
			li += 8
		var fs := int(clampf(rh * 0.3, 12, 16))
		draw_string(font_b, Vector2(x + li, yy + rh * 0.42), voci[k][0], HORIZONTAL_ALIGNMENT_LEFT, cw2 - li - 6, fs, CHIARO)
		for t in mini(int(voci[k][1]), 10):
			var lato := clampf(rh * 0.24, 9, 16)
			draw_rect(Rect2(x + li + t * (lato + 4), yy + rh * 0.55, lato, lato), GIALLO)
		if int(voci[k][1]) == 0:
			draw_string(font, Vector2(x + li, yy + rh * 0.8), "assente", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("8d8a84"))
	var autonomia := int(n.get("serbatoi", 0)) * int(s.spinta)
	draw_string(font, Vector2(marg, size.y - marg), "Autonomia: %d parsec per rotta." % autonomia, HORIZONTAL_ALIGNMENT_LEFT, w, 14, Color("b9b6af"))


func _dove(q: Dictionary) -> String:
	match str(q.stato):
		"base": return "al pianeta base"
		"pianeta": return "atterrata sul pianeta %d" % (int(q.pid) + 1)
		"agganciato": return "agganciata da una nave aliena"
	return "in volo"


## Un legionario disegnato: elmo con cresta, corpo e scudo; grigio e vuoto se il posto e' libero.
func _omino(piede: Vector2, h: float, pieno: bool, col: Color) -> void:
	var c := Color("d9c9a8") if pieno else Color(1, 1, 1, 0.12)
	var testa := piede + Vector2(0, -h * 0.8)
	draw_circle(testa, h * 0.11, c)
	if pieno:
		draw_rect(Rect2(testa + Vector2(-h * 0.03, -h * 0.22), Vector2(h * 0.06, h * 0.1)), GIALLO)
	var corpo := PackedVector2Array([piede + Vector2(-h * 0.15, 0), piede + Vector2(h * 0.15, 0),
		testa + Vector2(h * 0.12, h * 0.14), testa + Vector2(-h * 0.12, h * 0.14)])
	draw_colored_polygon(corpo, Color("9c2b22") if pieno else Color(1, 1, 1, 0.08))
	if pieno:
		draw_rect(Rect2(piede + Vector2(h * 0.08, -h * 0.55), Vector2(h * 0.14, h * 0.32)), col)
		draw_line(piede + Vector2(-h * 0.2, 0), testa + Vector2(-h * 0.2, -h * 0.25), Color("8a7450"), 2.0)
