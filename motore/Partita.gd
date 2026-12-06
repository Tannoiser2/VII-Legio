class_name Partita
extends RefCounted
## Motore di regole di VII Legio con lo Spazio Computer automatico.
## Tutto lo stato sta in dizionari e array semplici, così si salva in JSON.
## Le regole seguono i regolamenti U.C. e S.C. del 1982; dove il testo lascia
## decidere lo Spazio Computer umano, la scelta fatta è annotata con [CASA].

const GRADI := ["Decurio", "Centurio", "Proconsul", "Consul", "Fabius"]
const ZONE := ["deserto", "piramide", "villaggio", "palude", "foresta", "acqua", "ghiaccio"]
const NOMI_VITA := {"M": "minerali", "V": "vegetali", "A": "animali", "SV": "nessuna (sine vita)"}
const NOMI_CLASSE := {"sub": "Sub Civiles", "civ": "Civiles", "super": "Super Civiles",
	"monstra": "Monstra", "velenosi": "Velenosi", "invisibili": "Non Visibiles"}
const SCIENZIATI := {"geologo": "M", "botanico": "V", "biologo": "A"}
const NOMI_VITA_2 := {"EL": "elettroniche", "BIO": "biologiche", "SV": "nessuna (sine vita)"}
const NOMI_SAP_2 := {"bellici": "Elettronici bellici", "scientifici": "Elettronici scientifici", "alia": "Alia", "socii": "Socii"}
const NOMI_CLASSE_2 := {"attivati": "attivati", "disattivati": "disattivati", "krets": "Krets", "dalmon": "Dalmon",
	"punii": "Punii", "fenic": "Fenic", "foederati": "Foederati", "subtablin": "Sub Tablin"}

var R: Dictionary = {}
var rng := RandomNumberGenerator.new()
var settore := Settore.new()
var giocatori: Array = []
var opz := {"esterno": false, "mosse_max": 0}
var mossa := 1
var di_turno := 0
var diario: Array = []      # {m, g, pub, t}: g = giocatore a cui è rivolto, -1 = tutti
var alieno = null           # nave aliena in gioco (Dictionary) oppure null
var visite := {}            # "pid:g" -> stato della visita di un giocatore su un pianeta
var incontri := {}          # pid -> {alieni:[{fc, ferito}], ostili, zona}
var vincitore := -1
var finita := false


static func carica_regole() -> Dictionary:
	var f := FileAccess.open("res://dati/regole.json", FileAccess.READ)
	return JSON.parse_string(f.get_as_text())


# ------------------------------------------------------------------ avvio
func inizia(nomi: Array, opzioni: Dictionary, seme: int, settore_pronto = null) -> void:
	R = carica_regole()
	rng.seed = seme
	opz = {"esterno": opzioni.get("esterno", false), "mosse_max": int(opzioni.get("mosse_max", 0)),
		"tablin": bool(opzioni.get("tablin", false))}
	if settore_pronto != null:
		settore.da_dizionario(settore_pronto)
		settore.esterno = opz.esterno  # i rischi del settore valgono solo nel gioco avanzato
	else:
		settore.genera(rng, opz.esterno)
	var b: Dictionary = settore.base()
	giocatori.clear()
	for n in nomi:
		giocatori.append({"nome": n, "grado": 0, "punti": 0, "pers": 0, "pers_scelta": false,
			"nave": {}, "us": {}, "x": b.x, "y": b.y, "l": b.l, "stato": "base",
			"da_allestire": true, "pid": -1, "visti": [], "info_usate": 0, "ha_mosso": false,
			"azione_fatta": false, "foglio": [], "uomini_persi": 0})
	mossa = 1
	di_turno = 0
	_dici(-1, "Lo Spazio Computer ha preparato la zona di galassia da esplorare%s. Tutte le navi sono sul pianeta base." % (" (spazio esterno)" if opz.esterno else ""))
	_inizio_turno()


## Tiri sulle Tabelle Operazioni, per mostrarli al tavolo (non vanno nel salvataggio).
## r = riga (dado - 1), c = colonna (-1 se la tabella ha una colonna sola), d = dado, n = nota.
var tiri: Array = []
var tiri_n := 0
var info_ev := 0              # cresce a ogni tentativo di informazione (anche D.N.S.)
var info_ultima := {}         # {pid, liv, dado, ok} dell'ultimo tentativo


func _tiro(g: int, tab: String, r: int, c := -1, d := 0, n := "") -> void:
	tiri_n += 1
	tiri.append({"k": tiri_n, "m": mossa, "g": g, "t": tab, "r": r, "c": c, "d": d if d > 0 else r + 1, "n": n})
	if tiri.size() > 30:
		tiri.pop_front()


func d6() -> int:
	return rng.randi_range(1, 6)


func d10() -> int:
	return rng.randi_range(1, 10)  # 10 = lo "0" del dado


func _dici(g: int, testo: String, pubblico := true) -> void:
	diario.append({"m": mossa, "g": g, "pub": pubblico, "t": testo})


func gioc(g: int) -> Dictionary:
	return giocatori[g]


func scafo(g: int) -> Dictionary:
	var s: Dictionary = R.navi[gioc(g).grado]
	if opz.get("tablin", false):
		# Tablin, parte speciale G: le navi superiori hanno solo 2 spazi container in piu'
		s = s.duplicate()
		s.spazi = [10, 12, 14, 16][mini(int(gioc(g).grado), 3)]
	return s


## Tablin, parte speciale D ed E: il livello della nave moltiplica i danni e divide i punti (0 = 1).
func livello_tablin(g: int) -> int:
	return maxi(1, int(scafo(g).livello))


func _nome(g: int) -> String:
	return "%s %s" % [GRADI[gioc(g).grado], gioc(g).nome]


# ------------------------------------------------------------ allestimento
## cfg: {e, moduli:[id arma...], scudi, laser, radar, computer, serbatoi, tot, pers, us:{tipo, val}}
## Restituisce "" se va bene, altrimenti il motivo del rifiuto.
func controlla_allestimento(g: int, cfg: Dictionary) -> String:
	var s: Dictionary = scafo(g)
	var e := int(cfg.get("e", 0))
	var moduli: Array = cfg.get("moduli", [])
	var tot := int(cfg.get("tot", 0))
	var somma := e + moduli.size() + int(cfg.get("scudi", 0)) + int(cfg.get("laser", 0)) \
		+ int(cfg.get("radar", 0)) + int(cfg.get("computer", 0)) + int(cfg.get("serbatoi", 0)) + tot
	if somma > s.spazi:
		return "Troppi elementi: %d su %d spazi." % [somma, s.spazi]
	if e < s.min_e:
		return "Servono almeno %d Equipaggi." % s.min_e
	if int(cfg.get("radar", 0)) > s.max_radar:
		return "Al massimo %d radar." % s.max_radar
	if int(cfg.get("serbatoi", 0)) > s.max_serb:
		return "Al massimo %d serbatoi." % s.max_serb
	if int(cfg.get("serbatoi", 0)) < 1:
		return "Serve almeno un serbatoio per muoversi."
	if moduli.size() > e:
		return "Ogni modulo trasporta un Equipaggio: non più moduli che Equipaggi."
	for m in moduli:
		if not R.armi.has(m):
			return "Arma individuale sconosciuta."
	if tot > 0 and not s.tot:
		return "Il Tot 100% si imbarca solo su Spatha e Hasta."
	var us: Dictionary = cfg.get("us", {})
	if not us.is_empty():
		if not opz.esterno:
			return "Gli Ufficiali Specialisti servono solo nello spazio esterno."
		if not ["psi", "robur", "geologo", "botanico", "biologo", "sociologo", "medico"].has(us.get("tipo", "")):
			return "Ufficiale Specialista sconosciuto."
	return ""


func allestisci(g: int, cfg: Dictionary) -> String:
	var p: Dictionary = gioc(g)
	if p.stato != "base":
		return "La nave si allestisce solo sul pianeta base."
	var err := controlla_allestimento(g, cfg)
	if err != "":
		return err
	var e: Array = []
	for i in int(cfg.e):
		e.append(3)
	p.nave = {"e": e, "moduli": cfg.get("moduli", []).duplicate(), "scudi": int(cfg.get("scudi", 0)),
		"laser": int(cfg.get("laser", 0)), "radar": int(cfg.get("radar", 0)),
		"computer": int(cfg.get("computer", 0)), "serbatoi": int(cfg.get("serbatoi", 0)),
		"tot": int(cfg.get("tot", 0))}
	# l'allestimento di partenza, per disegnare sulla planimetria i settori distrutti
	p.nave["origine"] = {"e": e.size(), "scudi": p.nave.scudi, "laser": p.nave.laser, "radar": p.nave.radar,
		"computer": p.nave.computer, "serbatoi": p.nave.serbatoi, "tot": p.nave.tot}
	p.us = {}
	var us: Dictionary = cfg.get("us", {})
	if not us.is_empty():
		var val := clampi(int(us.get("val", 1)), 1, 4)
		p.us = {"tipo": us.tipo, "val": val}
	if opz.esterno and not p.pers_scelta:
		p.pers = clampi(int(cfg.get("pers", 0)), 0, 5)
		p.pers_scelta = true  # una volta stabilita non si cambia più
	p.da_allestire = false
	_dici(g, "%s ha allestito la sua %s." % [_nome(g), scafo(g).nome])
	return ""


# ------------------------------------------------------------------ turni
func _inizio_turno() -> void:
	var p: Dictionary = gioc(di_turno)
	p.info_usate = 0
	p.ha_mosso = false
	p.azione_fatta = false
	p.visti = []
	if p.stato == "spazio" and not p.nave.is_empty():
		for pi in _in_radar(p.x, p.y, p.l, mini(p.nave.radar, 3)):
			p.visti.append(pi.id)


func fine_turno() -> void:
	if finita:
		return
	di_turno += 1
	if di_turno >= giocatori.size():
		di_turno = 0
		if opz.esterno:
			_fase_aliena()
		mossa += 1
		if opz.mosse_max > 0 and mossa > opz.mosse_max:
			_fine_a_tempo()
			return
	_inizio_turno()


func _fine_a_tempo() -> void:
	var migliore := 0
	for i in giocatori.size():
		var a: Dictionary = giocatori[i]
		var b: Dictionary = giocatori[migliore]
		if a.grado > b.grado or (a.grado == b.grado and a.punti > b.punti):
			migliore = i
	vincitore = migliore
	finita = true
	_dici(-1, "Mosse esaurite: vince %s, il grado più alto." % _nome(migliore))


func _in_radar(x: int, y: int, l: int, raggio: int) -> Array:
	var out: Array = []
	if raggio <= 0:
		return out
	for pi in settore.pianeti:
		if not pi.eliminato and pi.l == l and Settore.dist(pi.x, pi.y, x, y) <= raggio:
			out.append(pi)
	return out


# ------------------------------------------------------------ informazioni
func info_completa(pi: Dictionary) -> bool:
	return pi.base or pi.info.fine or pi.info.liv >= 6


func riassunto_info(pi: Dictionary) -> String:
	if pi.base:
		return "pianeta base"
	var i: Dictionary = pi.info
	if i.liv == 0:
		return "nessuna informazione"
	if int(i.get("guida", 1)) == 2:
		return _riassunto_2(pi)
	var pezzi: Array = ["tipo %s (%s)" % [i.tipo, R.info.pianeti[i.tipo].nome]]
	if opz.esterno and i.radio != "":
		pezzi.append("radioattività %s" % ("assente" if i.radio == "0" else i.radio))
	if i.vita != "":
		pezzi.append("forme di vita %s" % NOMI_VITA[i.vita])
	if i.extra == "OZ" and i.sap == "":
		pezzi.append("minerali di OZ")
	elif i.extra == "SECOR" and i.sap == "":
		pezzi.append("piante Secor")
	elif i.sap != "":
		pezzi.append("Sapiens" if i.sap == "S" else "Non Sapiens")
		if i.extra != "":
			pezzi.append("con %s" % ("minerali di OZ" if i.extra == "OZ" else "piante Secor"))
	if i.classe != "":
		pezzi.append(NOMI_CLASSE[i.classe])
	if i.natura != "":
		pezzi.append("natura %s" % i.natura)
	if i.creatura != "":
		pezzi.append("razza %s" % R.creature[i.creatura].nome)
	if pi.noto:
		pezzi.append("pianeta noto")
	return ", ".join(pezzi)


## Riassunto delle informazioni lette sulla seconda scheda (II Guida Incontri, Tablin).
func _riassunto_2(pi: Dictionary) -> String:
	var i: Dictionary = pi.info
	var pezzi: Array = ["II Guida Incontri, tipo %s (%s)" % [i.tipo, R.info2.pianeti[i.tipo].nome]]
	if opz.esterno and i.radio != "":
		pezzi.append("radioattività %s" % ("assente" if i.radio == "0" else i.radio))
	if i.vita != "":
		pezzi.append("forme di vita %s" % NOMI_VITA_2.get(i.vita, i.vita))
	if i.sap != "":
		pezzi.append(NOMI_SAP_2.get(i.sap, i.sap))
	if i.extra in ["DEP1", "DEP3"]:
		pezzi.append("deposito (%s)" % ("1 punto" if i.extra == "DEP1" else "3 punti"))
	elif i.classe != "":
		pezzi.append(NOMI_CLASSE_2.get(i.classe, i.classe))
	if i.natura != "":
		pezzi.append("natura %s" % i.natura)
	if i.creatura != "":
		pezzi.append("razza %s" % R.creature[i.creatura].nome)
	if pi.noto:
		pezzi.append("pianeta noto")
	return ", ".join(pezzi)


## Prossimo livello sulla seconda scheda informazioni (Tablin). Come _prossimo_livello.
func _prossimo_livello_2(pi: Dictionary) -> bool:
	var i: Dictionary = pi.info
	var I: Dictionary = R.info2
	var liv := int(i.liv)
	var dado := 0
	var ok := true
	var salta := 0
	match liv:
		0:
			dado = d10()
			var t: String = I.liv1[dado - 1]
			if t == "DNS":
				ok = false
			else:
				i.tipo = t
				var dr := d6()
				i.radio = I.pianeti[t].radio[dr - 1]
				i["dado_radio"] = dr
		1:
			dado = d10()
			var v: String = I.pianeti[i.tipo].vita[dado - 1]
			if v == "DNS":
				ok = false
			else:
				i.vita = v
				if v == "SV":
					i.fine = true
		2:
			dado = d6()
			var s: String = I.liv3[i.vita][dado - 1]
			if s == "DNS":
				ok = false
			else:
				i.sap = s
		3:
			dado = d10()
			var c: String = I.liv4[i.sap][dado - 1]
			if c == "DNS":
				ok = false
			elif c in ["DEP1", "DEP3"]:
				i.extra = c
				i.fine = true
			else:
				i.classe = c
				if i.vita == "EL":
					# [CASA] gli elettronici non hanno il 5. livello: attivati = aggressivi, disattivati = pacifici
					i.natura = "aggressiva" if c == "attivati" else "pacifica"
					salta = 1
		4:
			dado = d6()
			var n: String = I.liv5[i.sap][dado - 1]
			if n == "DNS":
				ok = false
			else:
				i.natura = n
		5:
			dado = d10()
			var chiave: String = i.sap if i.vita == "EL" else i.classe
			i.creatura = I.liv6[chiave][dado - 1]
			_adatta_natura(pi)
	info_ev += 1
	info_ultima = {"pid": int(pi.id), "liv": liv + 1, "dado": dado, "ok": ok}
	if not ok:
		return false
	if not i.has("dadi"):
		i["dadi"] = [0, 0, 0, 0, 0, 0]
	i.dadi[liv] = dado
	i.liv = liv + 1 + salta
	return true


## Tira il prossimo livello di informazione. Restituisce false con D.N.S. (dati non sufficienti).
## I dadi usati restano in info.dadi (uno per livello) per mostrare il percorso sulla scheda.
func _prossimo_livello(pi: Dictionary) -> bool:
	var i: Dictionary = pi.info
	if int(i.liv) == 0 and opz.get("tablin", false) and not i.has("guida"):
		# Tablin, parte speciale C: al primo avvistamento un dado dice quale scheda usare (dispari = II)
		i["guida"] = 2 if d6() % 2 == 1 else 1
	if int(i.get("guida", 1)) == 2:
		return _prossimo_livello_2(pi)
	var I: Dictionary = R.info
	var liv := int(i.liv)
	var dado := 0
	var ok := true
	match liv:
		0:
			dado = d10()
			var t: String = I.liv1[dado - 1]
			if t == "DNS":
				ok = false
			else:
				i.tipo = t
				var dr := d6()
				i.radio = I.pianeti[t].radio[dr - 1]
				i["dado_radio"] = dr
		1:
			dado = d6()
			var v: String = I.pianeti[i.tipo].vita[dado - 1]
			if v == "DNS":
				ok = false
			else:
				i.vita = v
				if v == "SV":
					i.fine = true
		2:
			dado = d10()
			var s: String = I.liv3[i.vita][dado - 1]
			if s == "DNS":
				ok = false
			elif s == "OZ" or s == "SECOR":
				i.extra = s
				i.fine = true
			elif s == "NS+":
				i.sap = "NS"
				i.extra = "OZ" if i.vita == "M" else "SECOR"
			else:
				i.sap = s
		3:
			dado = d6()
			var c: String = I.liv4["%s_%s" % [i.vita, i.sap]][dado - 1]
			if c == "DNS":
				ok = false
			else:
				i.classe = c
		4:
			dado = d10() if i.sap == "S" else d6()
			var n: String = I.liv5[i.sap][dado - 1]
			if n == "DNS":
				ok = false
			else:
				i.natura = n
		5:
			dado = d10()
			var cr: String = I.liv6["%s_%s_%s" % [i.vita, i.sap, i.classe]][dado - 1]
			if cr == "DNS":
				ok = false
			else:
				i.creatura = cr
				_adatta_natura(pi)
	info_ev += 1
	info_ultima = {"pid": int(pi.id), "liv": liv + 1, "dado": dado, "ok": ok}
	if not ok:
		return false
	if not i.has("dadi"):
		i["dadi"] = [0, 0, 0, 0, 0, 0]
	i.dadi[liv] = dado
	i.liv = liv + 1
	return true


## Alcune razze non commerciano: un atteggiamento "mercantile" vale come pacifico od ostile.
func _adatta_natura(pi: Dictionary) -> void:
	var c: Dictionary = R.creature[pi.info.creatura]
	if pi.info.natura == "mercantile":
		if c.has("mercante_come"):
			pi.info.natura = c.mercante_come
		elif not c.missioni.has("commercio"):
			pi.info.natura = "pacifica"


func _completa_info(pi: Dictionary) -> void:
	var giri := 0
	while not info_completa(pi) and giri < 500:
		_prossimo_livello(pi)  # le risposte D.N.S. si ritirano finché il dato esce
		giri += 1


func chiedi_info(g: int, pid: int) -> String:
	var p: Dictionary = gioc(g)
	if g != di_turno or finita:
		return "Non è il tuo turno."
	if p.stato == "agganciato":
		return "Una nave agganciata non riceve informazioni dallo Spazio Computer."
	if p.nave.is_empty() or p.info_usate >= p.nave.computer:
		return "Hai già usato tutti i computer di bordo in questo turno."
	if not p.visti.has(pid):
		return "Quel pianeta non è nel raggio dei tuoi radar in questo turno."
	var pi: Dictionary = settore.pianeti[pid]
	if info_completa(pi):
		return "Di quel pianeta si sa già tutto."
	p.info_usate += 1
	var liv := int(pi.info.liv) + 1
	if _prossimo_livello(pi):
		_dici(g, "Informazione di %d. livello sul pianeta %d: %s." % [liv, pid + 1, riassunto_info(pi)])
	else:
		_dici(g, "Informazione di %d. livello sul pianeta %d: D.N.S., dati non sufficienti. Richiesta sprecata." % [liv, pid + 1])
	return ""


# ------------------------------------------------------------------ rotte
func parsec_massimi(g: int) -> int:
	if gioc(g).nave.is_empty():
		return 0
	return int(gioc(g).nave.serbatoi) * int(scafo(g).spinta)


func costo_rotta(segmenti: Array) -> int:
	var c := 0
	for s in segmenti:
		c += int(s.n) * (Settore.PASSO_LIVELLO if s.dir in ["ALTO", "BASSO"] else 1)
	return c


## segmenti: [{n, dir}] con dir N, NE, E, SE, S, SO, O, NO, ALTO, BASSO (per ALTO e BASSO n = livelli).
## atteggiamento: un'azione sul pianeta (vedi azione_pianeta) da eseguire appena atterrati.
func rotta(g: int, segmenti: Array, atterra := false, atteggiamento := {}) -> String:
	var p: Dictionary = gioc(g)
	if g != di_turno or finita:
		return "Non è il tuo turno."
	if p.ha_mosso or p.azione_fatta:
		return "Hai già agito in questo turno."
	if p.da_allestire or p.nave.is_empty():
		return "Prima devi allestire la nave."
	if p.stato == "agganciato":
		return "Sei agganciato da una nave aliena: combatti o prova a sganciarti."
	if p.stato == "pianeta":
		return "Sei atterrato: per ripartire usa il decollo."
	if costo_rotta(segmenti) > parsec_massimi(g):
		return "Rotta troppo lunga: %d parsec, i serbatoi ne permettono %d." % [costo_rotta(segmenti), parsec_massimi(g)]
	_esegui_rotta(g, segmenti, atterra, atteggiamento)
	return ""


func _esegui_rotta(g: int, segmenti: Array, atterra: bool, atteggiamento: Dictionary) -> void:
	var p: Dictionary = gioc(g)
	var voce := {"m": mossa, "seg": segmenti.duplicate(true), "noti": -1, "avv": [], "nota": ""}
	p.foglio.append(voce)
	p.ha_mosso = true
	p.stato = "spazio"
	# 1) caselle della rotta, fermandosi al limite della Tabula Spatii
	var celle: Array = [Vector3i(p.x, p.y, p.l)]
	var psc: Array = [0]  # parsec percorsi per arrivare a ogni casella (un cambio di livello ne vale 4)
	var x: int = p.x
	var y: int = p.y
	var l: int = p.l
	var al_limite := false
	for s in segmenti:
		for _i in int(s.n):
			if s.dir == "ALTO" or s.dir == "BASSO":
				var nl := l + (-1 if s.dir == "ALTO" else 1)
				if nl < 0 or nl >= Settore.LIVELLI:
					al_limite = true
					voce["limite"] = {"dz": nl - l}
					break
				l = nl
			else:
				var d: Vector2i = Settore.DIREZIONI[s.dir]
				if not settore.dentro(x + d.x, y + d.y):
					al_limite = true
					# quale bordo si e' toccato: serve per segnarlo in rosso sul foglio di rotta
					voce["limite"] = {"dx": d.x if not settore.dentro(x + d.x, y) else 0,
						"dy": d.y if not settore.dentro(x, y + d.y) else 0}
					break
				x += d.x
				y += d.y
			psc.append(psc[psc.size() - 1] + (Settore.PASSO_LIVELLO if s.dir in ["ALTO", "BASSO"] else 1))
			celle.append(Vector3i(x, y, l))
		if al_limite:
			break
	var descr: Array = []
	for s in segmenti:
		descr.append("%d %s" % [int(s.n), Settore.NOMI_DIR[s.dir]])
	_dici(g, "%s dichiara la rotta: %s%s. Radar: %d." % [_nome(g), " + ".join(descr), " con atterraggio" if atterra else "", p.nave.radar])
	# 2) un pianeta lungo la rotta la ferma dove lo si avvista (senza radar: atterraggio obbligato)
	var raggio := mini(int(p.nave.radar), 3)
	var atterra_su = null
	var fine := celle.size() - 1
	for i in range(1, celle.size()):
		var pi = settore.pianeta_in(celle[i].x, celle[i].y, celle[i].z)
		if pi == null:
			continue
		if i == celle.size() - 1 and atterra and not al_limite:
			atterra_su = pi
			break
		if raggio == 0:
			fine = i
			atterra_su = pi
			voce.nota = "atterraggio obbligato"
			voce.noti = psc[i]
			_dici(g, "Senza radar non hai visto il pianeta sulla tua rotta: atterraggio obbligato al %d. parsec." % psc[i])
			break
		var j := i - 1
		for k in range(0, i):
			if celle[k].z == pi.l and Settore.dist(celle[k].x, celle[k].y, pi.x, pi.y) <= raggio:
				j = k
				break
		fine = j
		al_limite = false
		voce.nota = "fermata davanti a un pianeta"
		voce.noti = psc[j]
		_dici(g, "C'è un pianeta esattamente sulla tua rotta: ti fermo al %d. parsec, dove lo avvisti." % psc[j])
		break
	celle = celle.slice(0, fine + 1)
	# 3) rischi dello spazio esterno: reti (in segreto) e distorsioni
	var spostato := false
	if opz.esterno:
		for i in range(1, celle.size()):
			var c: Vector3i = celle[i]
			if settore.e_rete(c.x, c.y, c.z):
				celle = celle.slice(0, i + 1)
				atterra_su = null
				al_limite = false
				_dici(g, "[segreto] La nave di %s si ferma in una rete magneto-gravitazionale al %d. parsec." % [p.nome, psc[i]], false)
				if p.us.get("tipo", "") == "psi":
					voce.noti = psc[i]
					voce.nota = "rete"
					_dici(g, "Il Princeps PSI avverte una rete magneto-gravitazionale: la tua rotta si è fermata al %d. parsec." % psc[i], false)
					_rischio_psi(g)
				break
			if settore.e_distorsione(c.x, c.y, c.z):
				celle = celle.slice(0, i + 1)
				atterra_su = null
				al_limite = false
				voce.noti = psc[i]
				voce.nota = "distorsione"
				_dici(g, "Distorsione Nullius al %d. parsec: la rotta finisce qui e la nave viene trasportata altrove." % psc[i])
				spostato = true
				break
	var ultima: Vector3i = celle[celle.size() - 1]
	p.x = ultima.x
	p.y = ultima.y
	p.l = ultima.z
	if al_limite:
		voce.noti = psc[celle.size() - 1]
		voce.nota = "limite"
		_dici(g, "Hai raggiunto il limite della zona da esplorare: ti fermo al %d. parsec di rotta." % psc[celle.size() - 1])
	# 4) avvistamenti lungo tutta la rotta
	_avvistamenti(g, celle, psc, voce)
	# 5) buco nero
	if opz.esterno and settore.buco_nero != null:
		_buco_nero(g, celle, psc)
		if p.stato == "base":
			return  # nave perduta: ritorno di salvataggio già avvenuto
	# 6) nave aliena captata dai radar durante il movimento
	if alieno != null and raggio > 0:
		for c in celle:
			if c.z == alieno.l and Settore.dist(c.x, c.y, alieno.x, alieno.y) <= raggio:
				_dici(g, "I radar captano una nave aliena %s a %s dalla tua rotta." % [alieno.nome, Settore.descrivi_scarto(alieno.x - c.x, alieno.y - c.y)])
				break
	# 7) il medico rimette in piedi un ferito per turno di volo
	if p.us.get("tipo", "") == "medico":
		for i in p.nave.e.size():
			if p.nave.e[i] > 0 and p.nave.e[i] < 3:
				p.nave.e[i] += 1
				_dici(g, "Il medico di bordo recupera un legionario ferito.")
				break
	if spostato:
		atterra_su = _distorsione(g)
	if atterra_su != null:
		_atterra(g, atterra_su, atteggiamento)


func _avvistamenti(g: int, celle: Array, psc: Array, voce: Dictionary) -> void:
	var p: Dictionary = gioc(g)
	var raggio := mini(int(p.nave.radar), 3)
	if raggio <= 0:
		return
	var visti := {}
	for i in celle.size():
		var c: Vector3i = celle[i]
		for pi in _in_radar(c.x, c.y, c.z, raggio):
			if not (c.x == pi.x and c.y == pi.y):
				var dd := Settore.dist(c.x, c.y, pi.x, pi.y)
				if not visti.has(pi.id) or dd < visti[pi.id].d:
					visti[pi.id] = {"i": psc[i], "d": dd, "dx": pi.x - c.x, "dy": pi.y - c.y}
	for pid in visti:
		var pi: Dictionary = settore.pianeti[pid]
		var v: Dictionary = visti[pid]
		if not p.visti.has(pid):
			p.visti.append(pid)
		voce.avv.append({"i": v.i, "dx": v.dx, "dy": v.dy, "pid": pid})
		var testo := "Avvistato il pianeta %d al %d. parsec di rotta; posizione: %s." % [pid + 1, v.i, Settore.descrivi_scarto(v.dx, v.dy)]
		if pi.base:
			testo += " È il pianeta base."
		elif not pi.scoperto:
			pi.scoperto = true
			var punti := maxi(0, 2 - int(scafo(g).livello))  # [CASA] mai sotto zero
			if opz.get("tablin", false):
				punti = int(ceil(2.0 / livello_tablin(g)))
			p.punti += punti
			testo += " Mai visto prima: %d punti." % punti
		elif pi.info.liv > 0 or pi.noto:
			testo += " Già noto: %s." % riassunto_info(pi)
		_dici(g, testo)


func _buco_nero(g: int, celle: Array, psc: Array) -> void:
	var bn: Vector2i = settore.buco_nero
	var minimo := 999
	var dove := 0
	for i in celle.size():
		var d := Settore.dist(celle[i].x, celle[i].y, bn.x, bn.y)
		if d < minimo:
			minimo = d
			dove = i
	var partenza := Settore.dist(celle[0].x, celle[0].y, bn.x, bn.y)
	if minimo > 4 or (dove == 0 and celle.size() > 1 and minimo == partenza):
		return  # fuori dalla zona di influenza, oppure rotta che se ne allontana
	var esito := minimo - int(scafo(g).livello) - d6()
	if esito < 0:
		_dici(g, "Al %d. parsec la nave risente di un Buco Nero: %d danni." % [psc[dove], -esito])
		_danni_nave(g, -esito)


func _rischio_psi(g: int) -> void:
	var p: Dictionary = gioc(g)
	if d6() % 2 == 1:  # 50%
		p.us = {}
		p.punti -= 3
		_dici(g, "Il Princeps PSI non regge lo sforzo e muore: perdi 3 punti.")


func _distorsione(g: int):
	var p: Dictionary = gioc(g)
	var dir := d6()
	var quanto := d6()
	var x: int = p.x
	var y: int = p.y
	var l: int = p.l
	match dir:
		1: y -= quanto
		2: x += quanto
		3: y += quanto
		4: x -= quanto
		5: l -= quanto / Settore.PASSO_LIVELLO  # [CASA] si cambia livello solo con 4 parsec o più
		6: l += quanto / Settore.PASSO_LIVELLO
	p.x = clampi(x, 0, settore.larg - 1)
	p.y = clampi(y, 0, settore.alt - 1)
	p.l = clampi(l, 0, Settore.LIVELLI - 1)
	_dici(g, "[segreto] La distorsione porta la nave di %s in %s." % [p.nome, Settore.nome_casella(p.x, p.y, p.l)], false)
	if p.us.get("tipo", "") == "psi":
		_dici(g, "Il Princeps PSI percepisce il punto di uscita: %d parsec verso %s." % [quanto, ["Nord", "Est", "Sud", "Ovest", "l'Alto", "il Basso"][dir - 1]], false)
		_rischio_psi(g)
	var pi = settore.pianeta_in(p.x, p.y, p.l)
	if pi != null:
		_dici(g, "La distorsione ti deposita su un pianeta: atterraggio immediato e obbligato.")
	return pi


# ------------------------------------------------------------ atterraggio
func _visita(pid: int, g: int) -> Dictionary:
	return visite["%d:%d" % [pid, g]]


func visita_di(g: int) -> Dictionary:
	var p: Dictionary = gioc(g)
	return visite.get("%d:%d" % [p.pid, g], {})


func incontro_di(g: int) -> Dictionary:
	return incontri.get(gioc(g).pid, {})


func creatura_di(pi: Dictionary) -> Dictionary:
	if pi.info.creatura == "":
		return {}
	var c: Dictionary = R.creature[pi.info.creatura]
	var inc: Dictionary = incontri.get(pi.id, {})
	if inc.has("var"):
		c = c.duplicate()
		c.merge(inc["var"], true)
	return c


func _atterra(g: int, pi: Dictionary, atteggiamento: Dictionary) -> void:
	var p: Dictionary = gioc(g)
	if pi.base:
		_arrivo_base(g)
		return
	p.stato = "pianeta"
	p.pid = pi.id
	p.azione_fatta = true
	if not p.foglio.is_empty():
		p.foglio[p.foglio.size() - 1]["att"] = pi.id
	if not pi.scoperto:
		pi.scoperto = true
	visite["%d:%d" % [pi.id, g]] = {"a_terra": [], "turni": 0, "scesi": false, "sparato": false,
		"subito": false, "missione": "", "punti": 0, "bonus_extra": false, "all_falliti": 0,
		"comm_turni": 0, "fatte": [], "riatterrato": false, "scudi": true, "tornati": false,
		"copia_nave": {"e": p.nave.e.duplicate(), "scudi": p.nave.scudi, "laser": p.nave.laser, "radar": p.nave.radar,
			"computer": p.nave.computer, "serbatoi": p.nave.serbatoi}}
	_dici(g, "%s atterra sul pianeta %d." % [_nome(g), pi.id + 1])
	if pi.noto:
		_dici(g, "Pianeta noto: qui non ci sono più punti da ottenere.")
		return
	if opz.esterno:
		_rischio_atterraggio(g, pi)
		if p.stato != "pianeta":
			return
	# lo Spazio Computer completa le informazioni mancanti, dopo l'atteggiamento dichiarato
	_completa_info(pi)
	if not incontri.has(pi.id):
		_crea_incontro(pi, atteggiamento.get("zona", "deserto"))
	_leggi_guida(g, pi)
	var errore := ""
	if not atteggiamento.is_empty() and atteggiamento.get("tipo", "attendi") != "attendi":
		errore = _controlla_azione(g, pi, atteggiamento)
		if errore != "":
			_dici(g, "L'atteggiamento dichiarato non è possibile (%s): la nave resta in attesa." % errore)
	if errore == "" and not atteggiamento.is_empty() and atteggiamento.get("tipo", "attendi") != "attendi":
		_risolvi_azione(g, pi, atteggiamento, true)
	else:
		var v: Dictionary = _visita(pi.id, g)
		v.scudi = atteggiamento.get("scudi", true)
		_turno_alieni(g, pi)
		v.turni += 1


func _rischio_atterraggio(g: int, pi: Dictionary) -> void:
	_completa_tipo(pi)
	var massa := int(R.tab.O[pi.info.tipo])
	# [CASA] lettura del regolamento S.C.: danni solo se il dado è uguale alla massa
	var dado_o := d6()
	_tiro(di_turno, "O", 0, "ABCDEFGH".find(pi.info.tipo), dado_o, "pianeta tipo %s" % pi.info.tipo)
	if massa > 0 and dado_o == massa:
		var danni := massa * (livello_tablin(g) if opz.get("tablin", false) else 1)
		_dici(g, "Atterraggio difficile per la massa del pianeta: %d danni." % danni)
		_danni_nave(g, danni)


func _completa_tipo(pi: Dictionary) -> void:
	while pi.info.liv < 1:
		_prossimo_livello(pi)


func _crea_incontro(pi: Dictionary, zona_scelta: String) -> void:
	var inc := {"alieni": [], "ostili": false, "zona": ""}
	incontri[pi.id] = inc
	if opz.esterno:
		if pi.info.extra == "SECOR" and pi.info.sap == "":
			inc.zona = "deserto"
		else:
			inc.zona = _tira_zona(zona_scelta)
	if pi.info.creatura == "":
		return
	var c: Dictionary = R.creature[pi.info.creatura]
	var n := int(c.presenze[d6() - 1])
	if c.id == "nubis" and inc.zona == "deserto":
		n = 3
	if c.get("casuali", false):
		# Fenic Nores: ogni caratteristica e' un esito casuale (10)
		inc["var"] = {"tec": d10(), "val_all": d10(), "f_all": clampi(int(ceil(d10() / 2.5)), 1, 4),
			"val_elim": d10(), "fc": float(d10())}
	for _i in n:
		var fc := float(inc["var"].fc) if inc.has("var") else float(c.fc)
		if c.get("speciale", "") == "storrii":
			fc = 15.0 if d6() % 2 == 0 else 25.0  # con dado dispari hanno i cuccioli
		inc.alieni.append({"fc": fc, "ferito": false})
	inc.ostili = pi.info.natura == "aggressiva" or c.get("sempre_ostili", false)


func _tira_zona(scelta: String) -> String:
	var dado_p := d10()
	var z: String = R.tab.P[dado_p - 1]
	_tiro(di_turno, "P", dado_p - 1)
	if z == "scelta":
		z = scelta if ZONE.has(scelta) else "deserto"
	return z


func _leggi_guida(g: int, pi: Dictionary) -> void:
	var inc: Dictionary = incontri[pi.id]
	_dici(g, "Pianeta %d: %s." % [pi.id + 1, riassunto_info(pi)])
	if inc.zona != "":
		_dici(g, "Zona di atterraggio: %s." % inc.zona)
	if pi.info.creatura == "":
		if pi.info.extra == "OZ":
			_dici(g, "GUIDA INCONTRI - Minerali di OZ. %s" % R.speciali.oz.testo)
		elif pi.info.extra == "SECOR":
			_dici(g, "GUIDA INCONTRI - Piante Secor. %s" % R.speciali.secor.testo)
		elif pi.info.extra in ["DEP1", "DEP3"]:
			_dici(g, "II GUIDA INCONTRI - %s" % R.speciali[str(pi.info.extra).to_lower()].testo)
		else:
			_dici(g, "Nessuna forma di vita: qui non c'è nulla da fare.")
		return
	var c: Dictionary = creatura_di(pi)
	_dici(g, "GUIDA INCONTRI %s - %s. %s" % [c.rif, c.nome.to_upper(), c.testo])
	var scheda: Array = ["Missioni possibili: %s" % ", ".join(c.missioni), "F.C. %s" % _fc_testo(c)]
	if c.val_elim > 0:
		scheda.append("eliminazione %d punti" % c.val_elim)
	if c.val_catt > 0:
		scheda.append("cattura %d punti" % c.val_catt)
	if c.f_all > 0:
		scheda.append("fattore alleanza %d, valore %d" % [c.f_all, c.val_all])
	if opz.esterno:
		if c.tec > 0:
			scheda.append("livello tecnologico %d" % c.tec)
		if not c.amb_pref.is_empty():
			scheda.append("ambiente preferito %s (+%d)" % ["/".join(c.amb_pref), c.bonus])
		if not c.amb_no.is_empty():
			scheda.append("ambiente non vitale %s" % "/".join(c.amb_no))
	_dici(g, "Scheda tecnica: %s." % "; ".join(scheda))
	_dici(g, "Presenti: %d. Atteggiamento: %s." % [inc.alieni.size(), "OSTILE" if inc.ostili else pi.info.natura])


func _fc_testo(c: Dictionary) -> String:
	if c.has("fc_speciale"):
		return "pari a quello legionario"
	if c.get("speciale", "") == "sphaerae":
		return "variabile secondo il bersaglio"
	if c.get("speciale", "") == "nubis":
		return "nessuno (danneggia i radar)"
	return str(int(c.fc))


# ------------------------------------------------- fattori di combattimento
func _pen_radio(pi: Dictionary) -> int:
	if not opz.esterno:
		return 0
	return {"0": 0, "alfa": 1, "beta": 2}.get(pi.info.radio, 0)


func _zona_non_vitale(pi: Dictionary) -> bool:
	var c: Dictionary = creatura_di(pi)
	return opz.esterno and not c.is_empty() and c.amb_no.has(incontri[pi.id].zona)


func _bonus_ambiente(pi: Dictionary) -> int:
	var c: Dictionary = creatura_di(pi)
	if opz.esterno and not c.is_empty() and c.amb_pref.has(incontri[pi.id].zona):
		return int(c.bonus)
	return 0


## F.C. in attacco degli Equipaggi sbarcati. Restituisce {fc, laser, sil}.
func fc_att_equipaggi(g: int, pi: Dictionary, con_armi := true) -> Dictionary:
	var p: Dictionary = gioc(g)
	var v: Dictionary = _visita(pi.id, g)
	var c: Dictionary = creatura_di(pi)
	var pen := _pen_radio(pi)
	var tot := 0
	var laser := false
	var sil := false
	for i in v.a_terra:
		var uomini: int = p.nave.e[i]
		if uomini <= 0:
			continue
		tot += maxi(0, uomini - pen)
		if con_armi and i < p.nave.moduli.size():
			var arma: String = p.nave.moduli[i]
			if c.is_empty() or not c.get("immune", []).has(arma):
				var val := int(R.armi[arma][pi.info.vita]) if pi.info.vita in ["M", "V", "A"] else int(R.armi[arma]["A"])
				if arma == "zip3" and c.get("laser_doppio", false):
					val *= 2
				tot += val
				if arma == "zip3":
					laser = true
				if arma == "sil4":
					sil = true
	if tot > 0:
		if opz.esterno:
			tot += int(p.pers)
		if p.us.get("tipo", "") == "robur":
			tot += 2
	return {"fc": tot, "laser": laser, "sil": sil}


## Mag ostili: qualunque difesa legionaria vale 1 punto.
func _mag_ostili(g: int) -> bool:
	var q: Dictionary = gioc(g)
	if q.stato != "pianeta" or q.pid < 0:
		return false
	var c := creatura_di(settore.pianeti[q.pid])
	return c.get("dif_legio_1", false) and incontri.get(int(q.pid), {}).get("ostili", false)


func fc_dif_equipaggi(g: int, pi: Dictionary) -> int:
	var p: Dictionary = gioc(g)
	if _mag_ostili(g):
		return 1
	var v: Dictionary = _visita(pi.id, g)
	var pen := _pen_radio(pi)
	var tot := 0
	for i in v.a_terra:
		var uomini: int = p.nave.e[i]
		if uomini <= 0:
			continue
		tot += maxi(0, uomini - pen)
		if i < p.nave.moduli.size():
			tot += 1
	if tot > 0:
		if opz.esterno:
			tot += int(p.pers)
		if p.us.get("tipo", "") == "robur":
			tot += 2
	return tot


func fc_att_nave(g: int, pi: Dictionary) -> int:
	var c: Dictionary = creatura_di(pi)
	var val := 6 * int(gioc(g).nave.laser)
	if c.get("laser_doppio", false):
		val *= 2
	return val


func fc_dif_nave(g: int, scudi_attivi: bool) -> int:
	var n: Dictionary = gioc(g).nave
	if _mag_ostili(g):
		return 1
	if scudi_attivi and n.scudi > 0:
		return 5 * int(n.scudi)
	return 2


static func col7(d: int) -> int:
	if d <= -4: return 0
	if d == -3: return 1
	if d <= -1: return 2
	if d == 0: return 3
	if d <= 2: return 4
	if d <= 5: return 5
	return 6


func _uomini_a_terra(g: int, pi: Dictionary) -> int:
	var tot := 0
	for i in _visita(pi.id, g).a_terra:
		tot += int(gioc(g).nave.e[i])
	return tot


# ------------------------------------------------------- azioni sul pianeta
## az: {tipo, ...}
##  attendi   {scudi}
##  sbarca    {equipaggi:[indici]}
##  fuoco     {con:"nave"|"equipaggi", equipaggi:[indici da sbarcare], k: quanti alieni (0 = tutti), scudi}
##  missione  {missione: cattura|alleanza|intimidazione|commercio|ricerca|rotsa|raccolta,
##             equipaggi:[indici da sbarcare], con:"nave"|"equipaggi" (intimidazione)}
##  reimbarca {}
##  riatterra {zona}
##  decolla   {segmenti, atterra, atteggiamento}
func azione_pianeta(g: int, az: Dictionary) -> String:
	var p: Dictionary = gioc(g)
	if g != di_turno or finita:
		return "Non è il tuo turno."
	if p.stato != "pianeta":
		return "Non sei atterrato su un pianeta."
	if p.azione_fatta or p.ha_mosso:
		return "Hai già agito in questo turno."
	var pi: Dictionary = settore.pianeti[p.pid]
	var err := _controlla_azione(g, pi, az)
	if err != "":
		return err
	p.azione_fatta = true
	var v: Dictionary = _visita(pi.id, g)
	# nuovi arrivi all'inizio di ogni turno passato sul pianeta
	if incontri.has(pi.id) and not creatura_di(pi).is_empty() and v.turni > 0 and not pi.noto:
		var c: Dictionary = creatura_di(pi)
		var nuovi := int(c.arrivi[d6() - 1])
		if nuovi > 0:
			for _i in nuovi:
				incontri[pi.id].alieni.append({"fc": float(c.fc), "ferito": false})
			_dici(g, "%s: ora sono %d." % [("Arriva 1 nuovo %s" % c.nome) if nuovi == 1 else ("Arrivano %d nuovi %s" % [nuovi, c.nome]), incontri[pi.id].alieni.size()])
	_risolvi_azione(g, pi, az, false)
	return ""


func _controlla_azione(g: int, pi: Dictionary, az: Dictionary) -> String:
	var p: Dictionary = gioc(g)
	var v: Dictionary = _visita(pi.id, g)
	var tipo: String = az.get("tipo", "")
	var da_sbarcare: Array = az.get("equipaggi", [])
	for i in da_sbarcare:
		if int(i) < 0 or int(i) >= p.nave.e.size() or p.nave.e[int(i)] < 3:
			return "È vietato sbarcare Equipaggi con meno di 3 uomini."
	match tipo:
		"attendi", "reimbarca", "sbarca":
			return ""
		"riatterra":
			if not opz.esterno:
				return "Nello spazio interno non si sceglie la zona di atterraggio."
			if v.riatterrato:
				return "Il riatterraggio è ammesso una sola volta."
			if not v.a_terra.is_empty():
				return "Prima reimbarca gli Equipaggi."
			return ""
		"decolla":
			if costo_rotta(az.get("segmenti", [])) > parsec_massimi(g):
				return "Rotta di decollo troppo lunga."
			if costo_rotta(az.get("segmenti", [])) < 1:
				return "Per decollare serve una rotta di almeno 1 parsec."
			return ""
		"fuoco":
			if incontri.get(pi.id, {}).get("alieni", []).is_empty():
				return "Non c'è nessuno a cui sparare."
			if az.get("con", "nave") == "nave":
				if not v.a_terra.is_empty() or not da_sbarcare.is_empty():
					return "I Laser di bordo non tirano con Equipaggi a terra."
				if p.nave.laser <= 0:
					return "Non hai Laser di bordo."
				if _zona_non_vitale(pi):
					return "In un ambiente non vitale i fattori della nave non si possono usare."
			elif v.a_terra.is_empty() and da_sbarcare.is_empty():
				return "Nessun Equipaggio a terra."
			return ""
		"missione":
			return _controlla_missione(g, pi, az)
	return "Azione sconosciuta."


func _controlla_missione(g: int, pi: Dictionary, az: Dictionary) -> String:
	var p: Dictionary = gioc(g)
	var v: Dictionary = _visita(pi.id, g)
	var m: String = az.get("missione", "")
	var c: Dictionary = creatura_di(pi)
	var a_terra = not v.a_terra.is_empty() or not az.get("equipaggi", []).is_empty()
	if pi.noto:
		return "Pianeta noto: nessuna missione."
	if m == "raccolta":
		if pi.info.extra == "":
			return "Qui non c'è nulla da raccogliere."
		if pi.info.sap != "":
			return "Con Non Sapiens presenti i punti in più arrivano da soli al decollo, dopo una missione riuscita."
		if v.fatte.has("raccolta"):
			return "La raccolta si fa una sola volta per pianeta."
		return "" if a_terra else "Serve un Equipaggio a terra."
	if c.is_empty() or incontri[pi.id].alieni.is_empty():
		return "Non ci sono alieni con cui svolgere missioni."
	if not c.missioni.has(m):
		return "Con i %s questa missione non è possibile." % c.nome
	if v.missione != "" and v.missione != m:
		return "Su ogni pianeta è concesso un solo tipo di missione (oltre all'eliminazione)."
	var ostili: bool = incontri[pi.id].ostili
	match m:
		"cattura":
			if not a_terra:
				return "La cattura si fa solo con Equipaggi sbarcati."
			if ostili and not v.subito:
				return "Con alieni ostili si tenta la cattura solo dopo aver subito un attacco."
		"alleanza":
			if not a_terra:
				return "Serve almeno un Equipaggio sbarcato."
			if v.sparato:
				return "Dopo aver aperto il fuoco l'alleanza non è più possibile."
			if v.all_falliti >= 2:
				return "Dopo due tentativi falliti l'alleanza è impossibile."
			if p.us.get("tipo", "") == "robur":
				return "Il Princeps Robur impedisce ogni alleanza."
			if ostili and not v.subito:
				return "Con alieni ostili devi prima sostenere un attacco senza reagire."
		"intimidazione":
			if az.get("con", "nave") == "nave":
				if not v.a_terra.is_empty() or not az.get("equipaggi", []).is_empty():
					return "I Laser di bordo non tirano con Equipaggi a terra."
				if p.nave.laser <= 0:
					return "Non hai Laser di bordo."
			elif not a_terra:
				return "Nessun Equipaggio a terra."
			if ostili and not v.subito:
				return "Con alieni già aggressivi devi prima sopportare un loro attacco."
		"commercio":
			if pi.info.natura != "mercantile":
				return "Si commercia solo con alieni mercanti."
			if not a_terra:
				return "Serve un Equipaggio a terra."
			if v.comm_turni >= 2:
				return "Il commercio si ripete per non più di due turni consecutivi."
			if p.us.get("tipo", "") == "robur":
				return "Il Princeps Robur impedisce ogni commercio."
		"ricerca":
			if not opz.esterno:
				return "La ricerca scientifica esiste solo nello spazio esterno."
			if SCIENZIATI.get(p.us.get("tipo", ""), "") != (c.regno if int(pi.info.get("guida", 1)) == 2 else pi.info.vita):
				return "Serve a bordo lo scienziato adatto a queste forme di vita."
			if int(c.tec) <= 0:
				return "Questa razza non ha un livello tecnologico da studiare."
			if v.fatte.has("ricerca"):
				return "La ricerca è già stata fatta."
			if not a_terra:
				return "Serve un Equipaggio a terra."
		"ricerca_el":
			if v.fatte.has("ricerca_el"):
				return "La ricerca tecnologica elettronica non si ripete."
			if not a_terra:
				return "Serve un Equipaggio a terra."
		"rotsa":
			if ostili:
				return "La pietra Rotsa si cerca solo presso Nilbog pacifici."
			if v.fatte.has("rotsa"):
				return "Il tentativo non si può ripetere."
			if not a_terra:
				return "Servono Equipaggi a terra."
	return ""


func _risolvi_azione(g: int, pi: Dictionary, az: Dictionary, appena_atterrato: bool) -> void:
	var p: Dictionary = gioc(g)
	var v: Dictionary = _visita(pi.id, g)
	var tipo: String = az.get("tipo", "attendi")
	var c: Dictionary = creatura_di(pi)
	var inc: Dictionary = incontri.get(pi.id, {"alieni": [], "ostili": false, "zona": ""})
	var ostili_prima: bool = inc.ostili and not inc.alieni.is_empty()
	var invisibili: bool = c.get("invisibile", false)
	v.scudi = az.get("scudi", tipo == "attendi" or (tipo == "fuoco" and az.get("con", "nave") == "nave"))
	if tipo == "decolla" and not appena_atterrato:
		# reimbarco e partenza: gli alieni presenti possono attaccare chi si ritira
		v.scudi = false if not v.a_terra.is_empty() else v.scudi
		_turno_alieni(g, pi)
		if p.stato != "pianeta":
			return
		_decolla(g, pi, az)
		return
	# sbarco di Equipaggi: in quel turno niente scudi
	var da_sbarcare: Array = az.get("equipaggi", [])
	if tipo in ["sbarca", "fuoco", "missione"] and not da_sbarcare.is_empty():
		v.scudi = false
		for i in da_sbarcare:
			if not v.a_terra.has(int(i)):
				v.a_terra.append(int(i))
		v.scesi = true
		_dici(g, "%s disattiva gli scudi e sbarca %d Equipaggi." % [_nome(g), da_sbarcare.size()])
		_dopo_lo_sbarco(g, pi)
		ostili_prima = inc.ostili and not inc.alieni.is_empty()
	if not v.a_terra.is_empty():
		v.scudi = false
	match tipo:
		"attendi", "sbarca":
			_turno_alieni(g, pi)
		"reimbarca":
			_turno_alieni(g, pi)
			if p.stato == "pianeta":
				_reimbarca(g, pi)
		"riatterra":
			v.riatterrato = true
			inc.zona = _tira_zona(az.get("zona", "deserto"))
			_dici(g, "Decollo e nuovo atterraggio: la zona ora è %s." % inc.zona)
			_rischio_atterraggio(g, pi)
			if p.stato == "pianeta":
				_turno_alieni(g, pi)
		"fuoco":
			var con_nave: bool = az.get("con", "nave") == "nave"
			var forza := {"fc": fc_att_nave(g, pi), "laser": true, "sil": false} if con_nave else fc_att_equipaggi(g, pi)
			if ostili_prima and not invisibili:
				# fuoco contro ostili: tiri contemporanei (la Legio spara con la forza di prima)
				_turno_alieni(g, pi, not con_nave)
				if p.stato == "pianeta":
					_attacco_legio(g, pi, forza, int(az.get("k", 0)), con_nave)
			elif ostili_prima:
				# invisibili aggressivi: prima il loro attacco, poi quel che resta della Legio
				_turno_alieni(g, pi, not con_nave)
				if p.stato == "pianeta":
					forza = {"fc": fc_att_nave(g, pi), "laser": true, "sil": false} if con_nave else fc_att_equipaggi(g, pi)
					_attacco_legio(g, pi, forza, int(az.get("k", 0)), con_nave)
			else:
				if invisibili:
					forza.fc = int(forza.fc) / 2  # contro invisibili pacifici il F.C. è dimezzato
				_attacco_legio(g, pi, forza, int(az.get("k", 0)), con_nave)
				_turno_alieni(g, pi, not con_nave)
		"missione":
			if ostili_prima:
				_turno_alieni(g, pi)  # missione pacifica contro ostili: prima tirano loro
			if p.stato == "pianeta":
				_missione(g, pi, az)
	if p.stato == "pianeta":
		v.turni += 1


func _dopo_lo_sbarco(g: int, pi: Dictionary) -> void:
	var p: Dictionary = gioc(g)
	var c: Dictionary = creatura_di(pi)
	if c.is_empty():
		return
	if c.get("ricontrolla_indole", false):
		# le Manta ingannano: l'indole si ricontrolla quando gli Equipaggi sbarcano
		var d := d6()
		while d > 4:
			d = d6()
		var ostili := d <= 2
		if ostili != incontri[pi.id].ostili:
			incontri[pi.id].ostili = ostili
			_dici(g, "Le %s si rivelano %s." % [c.nome, "ostili" if ostili else "pacifiche"])
	if opz.esterno and c.get("diserzione", false):
		var esito := d6() + int(p.pers)
		if esito > 7:
			_dici(g, "Il fascino di questo popolo fa disertare %d legionari." % (esito - 7))
			_perdi_uomini(g, pi, esito - 7, false)


## Attacco della Legio contro k alieni (0 = tutti), letto sulla tabella A.
func _attacco_legio(g: int, pi: Dictionary, forza: Dictionary, k: int, con_nave: bool) -> void:
	var v: Dictionary = _visita(pi.id, g)
	var inc: Dictionary = incontri[pi.id]
	var c: Dictionary = creatura_di(pi)
	var alieni: Array = inc.alieni
	v.sparato = true
	if not con_nave:
		v.sparato_e = true
	inc.ostili = true
	if alieni.is_empty():
		return
	if c.get("speciale", "") == "nubis":
		if forza.sil:
			_dici(g, "Il SIL 4 disintegra all'istante tutte le Nubis Arenae.")
			alieni.clear()
			_eliminati(g, pi, forza)
		else:
			_dici(g, "Contro le Nubis Arenae agisce solo il SIL 4: il fuoco non ha effetto.")
		return
	alieni.sort_custom(func(a, b): return a.fc < b.fc)
	if k <= 0 or k > alieni.size():
		k = alieni.size()
	var difesa := 0.0
	for i in k:
		var f: float = alieni[i].fc
		if c.has("fc_dif"):
			f = float(c.fc_dif) / (2.0 if alieni[i].ferito else 1.0)
		difesa += f + _bonus_ambiente(pi)
	if c.get("speciale", "") == "sphaerae":
		difesa = float(k)  # [CASA] ogni sfera vale 1 in difesa
	var diff := int(forza.fc) - int(ceil(difesa))
	if c.has("fc_speciale"):
		diff = 0  # i Super Civiles pareggiano qualunque attacco
	var dado := d6()
	var esito: String = R.tab.A[dado - 1][col7(diff)]
	_tiro(di_turno, "A", dado - 1, col7(diff), dado, "differenza %+d" % diff)
	var uccisi := 0
	if esito == "U":
		uccisi = k
	elif esito == "F":
		if k == 1:
			if alieni[0].ferito:
				uccisi = 1  # [CASA] un secondo "Ferito" sullo stesso alieno lo elimina
			else:
				alieni[0].ferito = true
				alieni[0].fc = ceil(alieni[0].fc / 2.0)
		else:
			uccisi = k / 2
			if k % 2 == 1 and not alieni[k - 1].ferito:
				alieni[k - 1].ferito = true
				alieni[k - 1].fc = ceil(alieni[k - 1].fc / 2.0)
	var nomi_esito := {"": "nessun effetto", "F": "Feriti (metà dei fattori eliminata)", "U": "Uccisi"}
	_dici(g, "Fuoco %s: F.C. %d contro %d, differenza %+d, dado %d: %s." % ["dei Laser di bordo" if con_nave else "degli Equipaggi", forza.fc, int(ceil(difesa)), diff, dado, nomi_esito[esito]])
	if uccisi > 0:
		var punti_amoeba := 0
		if c.get("speciale", "") == "amoeba":
			punti_amoeba = _kg_amoeba(int(forza.fc), float(c.fc))
		for _i in uccisi:
			alieni.pop_front()
		_dici(g, "%d %s eliminati; ne restano %d." % [uccisi, c.nome, alieni.size()])
		_eliminati(g, pi, forza, punti_amoeba)


func _kg_amoeba(fc_legio: int, fc_amoeba: float) -> int:
	var r := float(fc_legio) / maxf(1.0, fc_amoeba)
	var col := 5
	if r <= 1.0 / 3.0: col = 0
	elif r <= 0.5: col = 1
	elif r <= 1.0: col = 2
	elif r <= 2.0: col = 3
	elif r <= 3.0: col = 4
	return int(R.speciali.amoeba_kg[d6() - 1][col])


func _eliminati(g: int, pi: Dictionary, forza: Dictionary, punti_amoeba := -1) -> void:
	var v: Dictionary = _visita(pi.id, g)
	var c: Dictionary = creatura_di(pi)
	if not c.missioni.has("eliminazione") or v.fatte.has("eliminazione"):
		return  # i punti dell'eliminazione si prendono una volta sola
	v.fatte.append("eliminazione")
	var punti := int(c.val_elim)
	if punti_amoeba >= 0 and c.get("speciale", "") == "amoeba":
		punti = punti_amoeba
		_dici(g, "Dall'Amoeba recuperi %d kg di materia utilizzabile." % punti)
	if c.get("speciale", "") == "aeriformi" and not forza.sil:
		punti = 0
		_dici(g, "Solo il SIL 4 trasforma gli Aeriformi in polvere utile: nessun punto.")
	if c.has("laser_zero") and forza.laser:
		var pari := d6() % 2 == 0
		if pari == (c.laser_zero == "pari"):
			punti = 0
			_dici(g, "Il Laser ha incendiato i resti: l'eliminazione non rende nulla.")
	if punti > 0:
		v.punti += punti
		v.bonus_extra = true
		_dici(g, "Eliminazione riuscita: %d punti, se un Equipaggio completo sbarca e si reimbarca." % punti)


## Tiro degli alieni ostili, letto sulla tabella B. e_hanno_sparato: gli Equipaggi hanno fatto fuoco.
func _turno_alieni(g: int, pi: Dictionary, e_hanno_sparato := false) -> void:
	if not incontri.has(pi.id):
		return
	var p: Dictionary = gioc(g)
	var v: Dictionary = _visita(pi.id, g)
	var inc: Dictionary = incontri[pi.id]
	var c: Dictionary = creatura_di(pi)
	if c.is_empty() or inc.alieni.is_empty() or c.get("inerme", false):
		return
	if not inc.ostili and not c.get("attacca_sempre", false):
		return
	var n: int = inc.alieni.size()
	var a_terra := _uomini_a_terra(g, pi) > 0
	var non_vitale := _zona_non_vitale(pi)
	# chi è l'obiettivo: dalle caratteristiche dell'alieno, altrimenti [CASA] gli Equipaggi se sbarcati
	var bersaglio := "e" if a_terra else "nave"
	if c.get("solo_nave", false):
		bersaglio = "nave"
	elif c.get("prima_nave", false) and not e_hanno_sparato and not non_vitale:
		bersaglio = "nave"
	if bersaglio == "nave" and (c.get("no_nave", false) or non_vitale):
		bersaglio = "e" if a_terra else ""
	if bersaglio == "":
		return
	v.subito = true
	if bersaglio == "nave":
		_alieni_contro_nave(g, pi, n)
		return
	var att := 0.0
	for a in inc.alieni:
		var base_fc: float = a.fc
		if c.has("fc_att_e"):
			base_fc = float(c.fc_att_e) / (2.0 if a.ferito else 1.0)
		if c.get("speciale", "") == "nonons":
			base_fc = 5.0 if d6() <= 3 else 3.0  # armi a bordo o armi a frusta
		if c.get("speciale", "") == "sphaerae":
			base_fc = 0.5
		att += base_fc + _bonus_ambiente(pi)
	var dif := fc_dif_equipaggi(g, pi)
	var diff := int(floor(att)) - dif
	match c.get("fc_speciale", ""):
		"attlers": diff = d6()
		"sipco": diff = 2
		"cronos", "normo": diff = 0
	var dado := d6()
	var perdite := int(R.tab.B[dado - 1][col7(diff)])
	_tiro(di_turno, "B", dado - 1, col7(diff), dado, "differenza %+d" % diff)
	if perdite > 0 and c.get("velenoso", false):
		perdite *= 2
	if perdite > 0 and c.get("perdite_pari", false) and perdite % 2 == 1:
		perdite += 1
	if perdite > 0 and c.get("fc_speciale", "") == "cronos":
		perdite *= d6()
	_dici(g, "I %s attaccano gli Equipaggi: differenza %+d, dado %d: %s." % [c.nome, diff, dado, ("%d uomini perduti" % perdite) if perdite > 0 else "nessuna perdita"])
	if perdite > 0:
		_perdi_uomini(g, pi, perdite, true)


func _alieni_contro_nave(g: int, pi: Dictionary, n: int) -> void:
	var p: Dictionary = gioc(g)
	var v: Dictionary = _visita(pi.id, g)
	var inc: Dictionary = incontri[pi.id]
	var c: Dictionary = creatura_di(pi)
	var scudi_su: bool = v.scudi and p.nave.scudi > 0
	match c.get("speciale", ""):
		"aeriformi":
			if scudi_su:
				_dici(g, "Gli Aeriformi si disintegrano contro gli scudi attivati.")
			else:
				_dici(g, "Senza scudi gli Aeriformi si infiltrano nella nave e sterminano tutti a bordo.")
				_salvataggio(g, "nave invasa dagli Aeriformi")
			return
		"nubis":
			if scudi_su and d6() % 2 == 0:
				_dici(g, "Gli scudi respingono le Nubis Arenae.")
				return
			var persi := mini(int(R.speciali.nubis_radar[d6() - 1][mini(n, 3) - 1]), int(p.nave.radar))
			p.nave.radar -= persi
			_dici(g, "Le Nubis Arenae raggiungono la nave: %d radar distrutti." % persi)
			return
	if c.get("scudi_immuni", false) and scudi_su:
		_dici(g, "Le armi dei %s non possono nulla contro gli scudi attivati." % c.nome)
		return
	if c.get("speciale", "") == "nonons" and scudi_su:
		if d6() >= 5:
			p.nave.scudi = maxi(0, int(p.nave.scudi) - 1)
			_dici(g, "I Nonons colpiscono gli scudi attivati: uno scudo distrutto.")
		else:
			_dici(g, "I Nonons non riescono a superare gli scudi attivati.")
		return
	var att := 0.0
	for a in inc.alieni:
		var base_fc: float = a.fc
		if c.get("speciale", "") == "sphaerae":
			base_fc = 1.0 + 0.5 * float(scafo(g).livello)
		att += base_fc + _bonus_ambiente(pi)
	var dif := fc_dif_nave(g, scudi_su)
	var diff := int(floor(att)) - dif
	match c.get("fc_speciale", ""):
		"attlers": diff = d6()
		"sipco": diff = 2
		"cronos", "normo": diff = 0
	var dado := d6()
	var danni := int(R.tab.B[dado - 1][col7(diff)])
	_tiro(di_turno, "B", dado - 1, col7(diff), dado, "differenza %+d" % diff)
	if danni > 0 and c.get("fc_speciale", "") == "cronos":
		danni *= d6()
	if danni > 0 and c.has("danni_x"):
		danni *= int(c.danni_x)
	_dici(g, "I %s attaccano la nave (difesa %d): differenza %+d, dado %d: %s." % [c.nome, dif, diff, dado, ("%d danni" % danni) if danni > 0 else "nessun danno"])
	if danni > 0:
		_danni_nave(g, danni)


func _perdi_uomini(g: int, pi: Dictionary, quanti: int, in_combattimento: bool) -> void:
	var p: Dictionary = gioc(g)
	var v: Dictionary = _visita(pi.id, g)
	var persi := 0
	for _k in quanti:
		var scelto := -1
		for i in v.a_terra:  # prima gli Equipaggi già ridotti
			if p.nave.e[i] > 0 and (scelto < 0 or p.nave.e[i] < p.nave.e[scelto]):
				scelto = i
		if scelto < 0:
			break
		p.nave.e[scelto] -= 1
		persi += 1
		if p.nave.e[scelto] == 0:
			if scelto < p.nave.moduli.size():
				p.nave.moduli[scelto] = ""  # perso l'Equipaggio, perso anche il modulo
			if in_combattimento and p.us.get("tipo", "") == "robur":
				p.us = {}
				p.punti -= 5
				_dici(g, "Il Princeps Robur cade con il primo Equipaggio eliminato: perdi 5 punti.")
	p.uomini_persi += persi
	for i in v.a_terra.duplicate():
		if p.nave.e[i] <= 0:
			v.a_terra.erase(i)
	if persi > 0 and int(scafo(g).livello) >= 2:
		p.punti -= persi
		_dici(g, "Ogni uomo perso su una %s costa 1 punto: -%d." % [scafo(g).nome, persi])
	# i moduli svuotati restano come segnaposto: tolgo quelli in coda
	while not p.nave.moduli.is_empty() and p.nave.moduli[p.nave.moduli.size() - 1] == "":
		p.nave.moduli.pop_back()


## Danni alla nave, uno per uno sulla tabella C. Due danni allo scafo di fila la distruggono.
func _danni_nave(g: int, quanti: int) -> void:
	var p: Dictionary = gioc(g)
	var n: Dictionary = p.nave
	var scafo_prima := false
	var elenco: Array = []
	for _i in quanti:
		var dado_c := d6()
		var voce: String = R.tab.C[dado_c - 1]
		_tiro(di_turno, "C", dado_c - 1)
		if voce == "scafo":
			if scafo_prima:
				_dici(g, "Danni: %s, poi di nuovo allo scafo. La nave si disgrega!" % ", ".join(elenco + ["scafo"]))
				_salvataggio(g, "nave distrutta")
				return
			scafo_prima = true
			elenco.append("scafo (assorbito)")
			continue
		scafo_prima = false
		var chiave: String = {"scudo": "scudi", "laser": "laser", "radar": "radar", "computer": "computer", "serbatoio": "serbatoi"}[voce]
		if n[chiave] > 0:
			n[chiave] -= 1
			elenco.append(voce)
		else:
			elenco.append("%s (assente, nessun danno)" % voce)
	_dici(g, "Danni alla nave: %s." % ", ".join(elenco))
	# gli Ufficiali Specialisti rischiano la vita a ogni danno subito dalla nave
	var tipo: String = p.us.get("tipo", "")
	if SCIENZIATI.has(tipo) or tipo == "sociologo":
		if d6() % 2 == 1:
			p.punti -= int(p.us.val)
			_dici(g, "Lo specialista di bordo non sopravvive ai danni: perdi %d punti." % p.us.val)
			p.us = {}
	elif tipo == "medico":
		if d6() <= 2:
			p.punti -= 3
			_dici(g, "Il medico di bordo muore nell'incidente: perdi 3 punti.")
			p.us = {}
	if n.serbatoi <= 0:
		_dici(g, "Tutti i serbatoi sono distrutti: la nave non può più muoversi.")
		_salvataggio(g, "serbatoi distrutti")


func _missione(g: int, pi: Dictionary, az: Dictionary) -> void:
	var p: Dictionary = gioc(g)
	var v: Dictionary = _visita(pi.id, g)
	var m: String = az.missione
	var c: Dictionary = creatura_di(pi)
	if m == "raccolta":
		v.fatte.append("raccolta")
		var punti := int(R.speciali[str(pi.info.extra).to_lower()].punti)
		v.punti += punti
		var cosa := {"OZ": "i minerali di OZ", "SECOR": "le gemme delle piante Secor", "DEP1": "i reperti del deposito", "DEP3": "i reperti del deposito"}
		_dici(g, "Gli Equipaggi raccolgono %s: %d punti al reimbarco." % [cosa.get(pi.info.extra, "il bottino"), punti])
		return
	var inc: Dictionary = incontri[pi.id]
	v.missione = m
	var era_ostile: bool = inc.ostili
	match m:
		"cattura":
			var forza: Dictionary = fc_att_equipaggi(g, pi, false)
			inc.alieni.sort_custom(func(a, b): return a.fc < b.fc)
			var preda: Dictionary = inc.alieni[0]
			var diff := int(forza.fc) - int(ceil(preda.fc + _bonus_ambiente(pi)))
			var col := 4
			if diff <= -4: col = 0
			elif diff == -3: col = 1
			elif diff <= -1: col = 2
			elif diff == 0: col = 3
			var dado := d6()
			var esito: String = R.tab.D[dado - 1][col]
			_tiro(g, "D", dado - 1, col, dado)
			if esito == "si":
				var punti := int(c.val_catt)
				if preda.ferito:
					punti = punti / 2  # un alieno ferito vale la metà
				inc.alieni.pop_front()
				if not v.fatte.has("cattura"):
					v.fatte.append("cattura")
					v.punti += punti
					v.bonus_extra = true
				_dici(g, "Cattura: differenza %+d, dado %d: riuscita! %d punti al reimbarco." % [diff, dado, punti])
			elif esito == "":
				_dici(g, "Cattura: differenza %+d, dado %d: nulla di fatto." % [diff, dado])
			else:
				_dici(g, "Cattura: differenza %+d, dado %d: fallita, l'alieno si rivolta." % [diff, dado])
				inc.ostili = true
				if not era_ostile:
					_turno_alieni(g, pi)
		"alleanza":
			var fattore := clampi(int(c.f_all), 1, 4)
			if p.us.get("tipo", "") == "sociologo":
				fattore = mini(4, fattore + int(p.us.val))
			var dado2 := d6()
			var letto := clampi(dado2 - (int(p.pers) if opz.esterno else 0), 1, 6)
			var esito2: String = R.tab.E[letto - 1][4 - fattore]
			_tiro(g, "E", letto - 1, 4 - fattore, dado2, "fattore alleanza %d" % fattore)
			if esito2 == "si" and opz.esterno and c.has("alleanza_pers_max") and int(p.pers) > int(c.alleanza_pers_max):
				_dici(g, "Gli %s accettano, ma con un comandante di personalità %d non danno punti." % [c.nome, p.pers])
				esito2 = "nulla"
				v.all_falliti = 9
			if esito2 == "si":
				v.punti += int(c.val_all)
				v.bonus_extra = true
				v.all_falliti = 9
				_dici(g, "Proposta di alleanza (fattore %d, dado %d): accettata! %d punti al reimbarco." % [fattore, letto, c.val_all])
			elif esito2 == "nulla":
				pass
			else:
				v.all_falliti += 1
				if p.us.get("tipo", "") == "sociologo":
					p.punti -= int(p.us.val)
					_dici(g, "Il sociologo insiste troppo e viene eliminato dagli alieni: perdi %d punti." % p.us.val)
					p.us = {}
				if esito2 == "":
					_dici(g, "Proposta di alleanza (fattore %d, dado %d): nessuna risposta." % [fattore, letto])
				else:
					_dici(g, "Proposta di alleanza (fattore %d, dado %d): respinta, gli alieni attaccano." % [fattore, letto])
					inc.ostili = true
					if not era_ostile:
						_turno_alieni(g, pi)
		"intimidazione":
			var con_nave: bool = az.get("con", "nave") == "nave"
			var fc := fc_att_nave(g, pi) if con_nave else int(fc_att_equipaggi(g, pi).fc)
			var tot := 0.0
			for a in inc.alieni:
				tot += a.fc + _bonus_ambiente(pi)
			var diff3 := fc - int(ceil(tot))
			var col3 := 5
			if diff3 <= -1: col3 = 0
			elif diff3 <= 2: col3 = diff3 + 1
			elif diff3 <= 5: col3 = 4
			var dado3 := d6()
			var esito3: String = R.tab.F[dado3 - 1][col3]
			_tiro(g, "F", dado3 - 1, col3, dado3, "differenza %+d" % diff3)
			if esito3 == "no" and era_ostile:
				esito3 = ""  # con alieni già aggressivi il No vale come nulla di fatto
			if esito3 == "si":
				var dado_g := clampi(d6() - (int(p.pers) if opz.esterno else 0), 1, 6)
				var punti3 := int(R.tab.G[dado_g - 1])
				_tiro(g, "G", 0, dado_g - 1, dado_g)
				v.punti += punti3
				v.bonus_extra = true
				v.missione = "fatta"
				_dici(g, "Intimidazione: differenza %+d, dado %d: riuscita. Punti venerazione: %d." % [diff3, dado3, punti3])
			elif esito3 == "":
				_dici(g, "Intimidazione: differenza %+d, dado %d: nessun effetto, puoi ritentare." % [diff3, dado3])
			else:
				_dici(g, "Intimidazione: differenza %+d, dado %d: fallita, gli alieni contrattaccano." % [diff3, dado3])
				inc.ostili = true
				_turno_alieni(g, pi)
		"commercio":
			v.comm_turni += 1
			var dado4 := d6()
			var punti4 = R.tab.I[dado4 - 1][int(p.pers)] if opz.esterno else R.tab.H[dado4 - 1]
			if opz.esterno:
				_tiro(g, "I", dado4 - 1, int(p.pers), dado4, "personalità %d" % int(p.pers))
			else:
				_tiro(g, "H", 0, dado4 - 1, dado4)
			if punti4 == null or int(punti4) == 0:
				_dici(g, "Scambi commerciali (dado %d): nessun affare." % dado4)
			elif int(punti4) > 0:
				if c.get("commercio_doppio", false):
					punti4 = int(punti4) * 2  # Fenic Edites: utili mercantili raddoppiati
				v.punti += int(punti4)
				v.bonus_extra = true
				_dici(g, "Scambi commerciali (dado %d): buon affare, %d punti al reimbarco." % [dado4, punti4])
			else:
				_dici(g, "Scambi commerciali (dado %d): l'alieno è più abile e ti porta via parti di nave." % dado4)
				_danni_nave(g, -int(punti4))
		"ricerca":
			v.fatte.append("ricerca")
			var dado5 := d6()
			var punti5 := dado5 + int(p.us.val) - int(c.tec)
			if punti5 > 0:
				v.punti += punti5
				v.bonus_extra = true
			_dici(g, "Ricerca scientifica: dado %d + scienziato %d - tecnologia aliena %d = %d punti." % [dado5, p.us.val, c.tec, maxi(0, punti5)])
		"ricerca_el":
			# centri studi elettronici Tablin: (10) contro la capacita' del centro; senza programmi
			# elettronici (che ha solo il Droide della C.A.A.) si tira il solo dado
			v.fatte.append("ricerca_el")
			var dado7 := d10()
			var punti7 := int(R.tab_tablin.ric_el[dado7 - 1][int(c.capacita) - 1])
			if pi.info.classe == "disattivati" and punti7 > 0:
				punti7 = 1  # centri disattivati: un solo punto
			if punti7 >= 0:
				v.punti += punti7
				v.bonus_extra = true
				_dici(g, "Ricerca tecnologica elettronica (dado %d, centro %s): %d punti al reimbarco." % [dado7, c.nome, punti7])
			else:
				p.punti += punti7
				_dici(g, "Ricerca tecnologica elettronica (dado %d): sono loro a carpire i nostri segreti. %d punti." % [dado7, punti7])
		"rotsa":
			v.fatte.append("rotsa")
			var n_e := clampi(v.a_terra.size(), 1, 5)
			var dado6 := d6()
			var punti6 := int(R.speciali.rotsa[dado6 - 1][n_e - 1])
			if punti6 < 0:
				_dici(g, "Cattura della pietra Rotsa (dado %d): scoperti! I Nilbog si arrabbiano e attaccano." % dado6)
				inc.ostili = true
				_turno_alieni(g, pi)
			elif punti6 == 0:
				_dici(g, "Cattura della pietra Rotsa (dado %d): nessun punto." % dado6)
			else:
				v.punti += punti6
				v.bonus_extra = true
				_dici(g, "Cattura della pietra Rotsa (dado %d): presa! %d punti al reimbarco." % [dado6, punti6])


func _reimbarca(g: int, pi: Dictionary) -> void:
	var p: Dictionary = gioc(g)
	var v: Dictionary = _visita(pi.id, g)
	if v.a_terra.is_empty():
		return
	for i in v.a_terra:
		if p.nave.e[i] >= 3:
			v.tornati = true
	v.a_terra.clear()
	_dici(g, "Gli Equipaggi si reimbarcano.")


func _decolla(g: int, pi: Dictionary, az: Dictionary) -> void:
	var p: Dictionary = gioc(g)
	var v: Dictionary = _visita(pi.id, g)
	_reimbarca(g, pi)
	if creatura_di(pi).get("danni_annullati_pari", false) and v.has("copia_nave"):
		if d6() % 2 == 0:
			for k in ["scudi", "laser", "radar", "computer", "serbatoi"]:
				p.nave[k] = maxi(int(p.nave[k]), int(v.copia_nave[k]))
			var e0: Array = v.copia_nave.e
			for k in mini(e0.size(), p.nave.e.size()):
				p.nave.e[k] = maxi(int(p.nave.e[k]), int(e0[k]))
			_dici(g, "Al decollo il terrore psichico dei Krets Koron svanisce: perdite e danni erano solo visioni.")
	if not pi.noto:
		var punti: int = v.punti
		if punti > 0 and pi.info.extra != "" and pi.info.sap != "" and v.bonus_extra:
			var piu := int(R.speciali.oz.punti if pi.info.extra == "OZ" else R.speciali.secor.punti)
			punti += piu
			_dici(g, "In più raccogli %s: +%d." % ["minerali di OZ" if pi.info.extra == "OZ" else "gemme Secor", piu])
		var sci: String = SCIENZIATI.get(p.us.get("tipo", ""), "")
		if punti > 0 and sci != "" and sci == pi.info.vita:
			punti += int(p.us.val)
			_dici(g, "Lo scienziato di bordo aggiunge %d punti." % p.us.val)
		if punti > 0:
			if v.scesi and v.tornati and opz.get("tablin", false):
				var divisi := int(ceil(float(punti) / livello_tablin(g)))  # [CASA] arrotondato per eccesso
				p.punti += divisi
				_dici(g, "Missione compiuta sul pianeta %d: %d punti divisi per %d (livello della nave) = %d. Totale: %d." % [pi.id + 1, punti, livello_tablin(g), divisi, p.punti])
			elif v.scesi and v.tornati:
				var netti := maxi(0, punti - int(scafo(g).livello))  # [CASA] mai sotto zero
				p.punti += netti
				_dici(g, "Missione compiuta sul pianeta %d: %d punti meno %d per il livello della nave = %d. Totale: %d." % [pi.id + 1, punti, scafo(g).livello, netti, p.punti])
			else:
				_dici(g, "Nessun Equipaggio completo è sbarcato e rientrato: i %d punti sono perduti." % punti)
		pi.noto = true  # dal momento del decollo il pianeta è "noto" e non rende più punti
	visite.erase("%d:%d" % [pi.id, g])
	p.pid = -1
	p.azione_fatta = false
	_esegui_rotta(g, az.get("segmenti", []), az.get("atterra", false), az.get("atteggiamento", {}))
	p.azione_fatta = true


# ------------------------------------------------------------- Tot 100%
func lancia_tot(g: int, pid: int) -> String:
	var p: Dictionary = gioc(g)
	if g != di_turno or finita or p.azione_fatta or p.ha_mosso:
		return "Non puoi farlo adesso."
	if p.stato != "spazio" or p.nave.get("tot", 0) <= 0:
		return "Serve un Tot 100% a bordo, in volo."
	if not p.visti.has(pid) or settore.pianeti[pid].base:
		return "Bersaglio non valido: deve essere un pianeta nel raggio dei radar."
	p.azione_fatta = true
	var col := int(p.pers) if opz.esterno else 3
	var dado_l := d6()
	_tiro(g, "L", dado_l - 1, col, dado_l)
	if not R.tab.L[dado_l - 1][col]:
		_dici(g, "%s esita: gli scrupoli impediscono il lancio del Tot 100%%." % _nome(g))
		return ""
	p.nave.tot -= 1
	var pi: Dictionary = settore.pianeti[pid]
	pi.eliminato = true
	_dici(g, "%s lancia un Tot 100%%: il pianeta %d è cancellato dalla galassia." % [_nome(g), pid + 1])
	for i in giocatori.size():
		if giocatori[i].stato == "pianeta" and giocatori[i].pid == pid:
			_salvataggio(i, "pianeta distrutto da un Tot 100%")
	return ""


# ------------------------------------------------------ base e promozioni
func _arrivo_base(g: int) -> void:
	var p: Dictionary = gioc(g)
	p.foglio.append({"reset": true})
	p.stato = "base"
	p.pid = -1
	p.da_allestire = true  # al rientro si sostituisce o si ripara qualsiasi elemento
	p.azione_fatta = true
	_dici(g, "%s rientra al pianeta base con %d punti." % [_nome(g), p.punti])
	if p.punti >= int(scafo(g).promozione):
		p.grado += 1
		p.punti = 0
		if p.grado >= 4:
			vincitore = g
			finita = true
			_dici(-1, "Il Missus repubblicano proclama %s FABIUS, comandante in capo della VII Legio. Partita finita!" % p.nome)
			return
		p.nave = {}
		_dici(g, "Promozione! %s è ora %s e riceve una nave tipo %s. Si riparte da 0 punti." % [p.nome, GRADI[p.grado], scafo(g).nome])


## Ritorno di salvataggio: nave abbandonata, degradazione e punteggio a zero.
func _salvataggio(g: int, motivo: String) -> void:
	var p: Dictionary = gioc(g)
	if p.pid >= 0:
		visite.erase("%d:%d" % [p.pid, g])
	if alieno != null and alieno.get("preda", -1) == g:
		alieno.preda = -1
	var b: Dictionary = settore.base()
	p.foglio.append({"reset": true})
	p.grado = maxi(0, p.grado - 1)
	p.punti = 0
	p.x = b.x
	p.y = b.y
	p.l = b.l
	p.stato = "base"
	p.pid = -1
	p.nave = {}
	p.us = {}
	p.da_allestire = true
	p.azione_fatta = true
	p.ha_mosso = true
	_dici(g, "Ritorno di salvataggio (%s): %s abbandona la nave e torna alla base attraverso la porta iperspaziale. Riparte da %s con 0 punti." % [motivo, p.nome, GRADI[p.grado]])


func salvataggio(g: int) -> String:
	if g != di_turno or finita:
		return "Non è il tuo turno."
	if gioc(g).stato == "base":
		return "Sei già alla base."
	_salvataggio(g, "richiesto dal comandante")
	return ""


# -------------------------------------------------------------- navi aliene
static func col8(d: int) -> int:
	if d <= -4: return 0
	if d == -3: return 1
	if d <= -1: return 2
	if d == 0: return 3
	if d <= 2: return 4
	if d <= 5: return 5
	if d <= 8: return 6
	return 7


func _navi_in_volo() -> Array:
	var out: Array = []
	for i in giocatori.size():
		if giocatori[i].stato in ["spazio", "agganciato"] and not giocatori[i].nave.is_empty():
			out.append(i)
	return out


func _livello_piu_popolato() -> int:
	var conta := [0, 0, 0, 0]
	for i in _navi_in_volo():
		conta[giocatori[i].l] += 1
	var meglio := -1
	for l in 4:
		if conta[l] > 0 and (meglio < 0 or conta[l] > conta[meglio]):
			meglio = l
	return meglio


func _fase_aliena() -> void:
	if alieno == null:
		var dado_r := d6()
		var lato: String = R.tab.R[dado_r - 1]
		_tiro(-1, "R", 0, mini(dado_r - 1, 4), dado_r)
		var liv := _livello_piu_popolato()
		if lato == "" or liv < 0:
			return
		var dado_q := d6()
		var tipo: Dictionary = R.tab.Q[dado_q - 1]
		_tiro(-1, "Q", dado_q - 1)
		var vicino: Dictionary = giocatori[_navi_in_volo()[0]]
		for i in _navi_in_volo():
			if giocatori[i].l == liv:
				vicino = giocatori[i]
				break
		var x: int = vicino.x
		var y: int = vicino.y
		match lato:  # [CASA] entra dal parsec di quel lato più vicino a una nave della Legio
			"nord": y = 0
			"sud": y = settore.alt - 1
			"est": x = settore.larg - 1
			"ovest": x = 0
		alieno = {"nome": tipo.nome, "att": float(tipo.att), "dif": float(tipo.dif), "mov": int(tipo.mov),
			"x": x, "y": y, "l": liv, "ridotta": false, "preda": -1}
		_dici(-1, "[segreto] Una nave aliena %s entra dal lato %s al livello %d." % [tipo.nome, lato, liv + 1], false)
	if alieno.preda >= 0:
		_attacco_nave_aliena(alieno.preda)
		return
	var bersaglio := -1
	var minimo := 9999
	for i in _navi_in_volo():
		var q: Dictionary = giocatori[i]
		if q.l == alieno.l:
			var d := Settore.dist(q.x, q.y, alieno.x, alieno.y)
			if d < minimo:
				minimo = d
				bersaglio = i
	if bersaglio < 0:
		var liv2 := _livello_piu_popolato()
		if liv2 >= 0 and liv2 != alieno.l:
			alieno.l += 1 if liv2 > alieno.l else -1
		return
	var q2: Dictionary = giocatori[bersaglio]
	for _i in alieno.mov:
		if alieno.x == q2.x and alieno.y == q2.y:
			break
		alieno.x += signi(q2.x - alieno.x)
		alieno.y += signi(q2.y - alieno.y)
	if alieno.x == q2.x and alieno.y == q2.y:
		alieno.preda = bersaglio
		q2.stato = "agganciato"
		_dici(bersaglio, "Una nave aliena %s aggancia la nave di %s: non potrà andarsene finché uno dei due non è distrutto." % [alieno.nome, _nome(bersaglio)])
		_attacco_nave_aliena(bersaglio)


func _attacco_nave_aliena(g: int) -> void:
	var p: Dictionary = gioc(g)
	var diff := int(alieno.att) - 5 * int(p.nave.scudi)
	var dado := d6()
	var danni := int(R.tab.N[dado - 1][col8(diff)])
	_tiro(g, "N", dado - 1, col8(diff), dado, "differenza %+d" % diff)
	_dici(g, "La nave %s attacca %s: differenza %+d, dado %d: %s." % [alieno.nome, p.nome, diff, dado, ("%d danni" % danni) if danni > 0 else "nessun danno"])
	if danni > 0:
		_danni_nave(g, danni)


## Turno di una nave agganciata: fuoco con i Laser di bordo e, volendo, tentativo di sganciarsi.
func azione_agganciato(g: int, sgancia: bool) -> String:
	var p: Dictionary = gioc(g)
	if g != di_turno or finita:
		return "Non è il tuo turno."
	if p.stato != "agganciato" or alieno == null:
		return "Non sei agganciato."
	if p.azione_fatta:
		return "Hai già agito in questo turno."
	p.azione_fatta = true
	if p.nave.laser > 0:
		var diff := 6 * int(p.nave.laser) - int(alieno.dif)
		var dado := d6()
		var esito: String = R.tab.M[dado - 1][col7(diff)]
		_tiro(g, "M", dado - 1, col7(diff), dado, "differenza %+d" % diff)
		if esito == "R" and alieno.ridotta:
			esito = "D"  # un doppio R equivale a D
		if esito == "D":
			_dici(g, "Fuoco contro la nave %s: differenza %+d, dado %d: DISTRUTTA." % [alieno.nome, diff, dado])
			alieno = null
			p.stato = "spazio"
			p.azione_fatta = false
			return ""
		if esito == "R":
			alieno.ridotta = true
			alieno.att = ceil(alieno.att / 2.0)
			alieno.dif = ceil(alieno.dif / 2.0)
		_dici(g, "Fuoco contro la nave %s: differenza %+d, dado %d: %s." % [alieno.nome, diff, dado, "ridotta del 50%" if esito == "R" else "nessun effetto"])
	if sgancia:
		var d := d6()
		if d >= 5:
			alieno.preda = -1
			p.stato = "spazio"
			p.azione_fatta = false  # sganciato: può ripartire normalmente
			_dici(g, "Sganciamento (dado %d): riuscito, puoi ripartire." % d)
		else:
			_dici(g, "Sganciamento (dado %d): fallito." % d)
	return ""


# ------------------------------------------------- comandi dai telefoni
## Esegue una richiesta di un comandante (dal telefono o dallo schermo). Restituisce "" o il motivo del rifiuto.
func comando(g: int, k: String, v) -> String:
	if g < 0 or g >= giocatori.size():
		return "Comandante sconosciuto."
	if finita:
		return "La partita è finita."
	if g != di_turno:
		return "Non è il tuo turno."
	match k:
		"allestisci":
			return allestisci(g, v if v is Dictionary else {})
		"rotta":
			if not v is Dictionary:
				return "Rotta non valida."
			return rotta(g, _segmenti(v.get("seg", [])), bool(v.get("atterra", false)), v.get("att", {}) if v.get("att", {}) is Dictionary else {})
		"info":
			return chiedi_info(g, int(v))
		"tot":
			return lancia_tot(g, int(v))
		"pianeta":
			if not v is Dictionary:
				return "Azione non valida."
			var az: Dictionary = v.duplicate(true)
			if az.has("segmenti"):
				az.segmenti = _segmenti(az.segmenti)
			if az.has("equipaggi"):
				var e: Array = []
				for i in az.equipaggi:
					e.append(int(i))
				az.equipaggi = e
			if az.has("k"):
				az.k = int(az.k)
			return azione_pianeta(g, az)
		"aggancio":
			return azione_agganciato(g, bool(v))
		"salvataggio":
			return salvataggio(g)
		"fine":
			fine_turno()
			return ""
	return "Richiesta sconosciuta."


func _segmenti(a) -> Array:
	var out: Array = []
	if not a is Array:
		return out
	for s in a:
		if s is Dictionary and Settore.NOMI_DIR.has(str(s.get("dir", ""))):
			out.append({"n": clampi(int(s.get("n", 0)), 0, 99), "dir": str(s.dir)})
	return out


# ------------------------------------------------------------ salvataggio
func in_dizionario() -> Dictionary:
	return {"v": 1, "opz": opz, "mossa": mossa, "di_turno": di_turno, "giocatori": giocatori,
		"settore": settore.in_dizionario(), "diario": diario, "alieno": alieno if alieno != null else {},
		"visite": visite, "incontri": incontri, "vincitore": vincitore, "finita": finita,
		"rng": str(rng.state), "seme": str(rng.seed)}


func in_json() -> String:
	return JSON.stringify(in_dizionario())


## Riprende una partita salvata (da in_dizionario, passata per JSON).
func da_dizionario(d: Dictionary) -> void:
	R = carica_regole()
	opz = {"esterno": bool(d.opz.get("esterno", false)), "mosse_max": int(d.opz.get("mosse_max", 0)),
		"tablin": bool(d.opz.get("tablin", false))}
	mossa = int(d.mossa)
	di_turno = int(d.di_turno)
	giocatori = _interi(d.giocatori.duplicate(true))
	settore.da_dizionario(d.settore)
	diario = _interi(d.diario.duplicate(true))
	alieno = _interi(d.alieno.duplicate(true)) if not d.alieno.is_empty() else null
	if alieno != null:
		alieno.att = float(alieno.att)
		alieno.dif = float(alieno.dif)
	visite = _interi(d.visite.duplicate(true))
	incontri = {}
	for k in d.incontri:
		incontri[int(k)] = _interi(d.incontri[k].duplicate(true))
	vincitore = int(d.vincitore)
	finita = bool(d.finita)
	rng.seed = int(d.get("seme", "1"))
	rng.state = int(d.get("rng", "1"))


## Il JSON trasforma ogni numero in virgola mobile: riporto a interi quelli che lo sono.
func _interi(v):
	if v is Dictionary:
		for k in v.keys():
			v[k] = _interi(v[k])
		if v.has("fc"):
			v.fc = float(v.fc)  # i fattori degli alieni possono essere dimezzati
	elif v is Array:
		for i in v.size():
			v[i] = _interi(v[i])
	elif v is float and v == floorf(v) and absf(v) < 1e15:
		return int(v)
	return v
