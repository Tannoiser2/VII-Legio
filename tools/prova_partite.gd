extends SceneTree
## Partite automatiche di prova: un comandante-automa gioca contro lo Spazio Computer.
## Uso: godot --headless --path . -s tools/prova_partite.gd -- [n_partite] [mosse]

var errori := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 40
	var mosse := int(args[1]) if args.size() > 1 else 250
	var stat := {"vittorie": 0, "promozioni": 0, "salvataggi": 0, "missioni": 0, "agganci": 0, "mosse": 0, "tablin_info": 0, "tablin_incontri": 0, "caa": 0, "caa_citta": 0, "caa_pol": 0, "caa_duelli": 0, "caa_rischi": 0, "caa_iper": 0, "caa_guardiani": 0}
	for k in n:
		var esterno := k % 2 == 1
		var p := Partita.new()
		var pronto = null
		if k % 4 == 3:  # ogni tanto un settore gia' pronto
			var file: String = ["alderan", "balderjones", "magnapericula"][k % 3]
			pronto = JSON.parse_string(FileAccess.get_file_as_string("res://dati/settori/%s.json" % file))
		var caa := k % 5 == 4
		p.inizia(["Notius", "Varro", "Livia"].slice(0, 1 + k % 3), {"esterno": esterno, "mosse_max": 40 if caa else mosse, "tablin": k % 4 >= 2, "caa": caa}, 1000 + k, pronto)
		if caa:
			stat.caa += 1
			for gg in p.giocatori:
				gg.esp = 4  # per provare spesso le citta' Tablin

		var giri := 0
		while not p.finita and giri < mosse * 4:
			giri += 1
			_gioca_turno(p)
			p.fine_turno()
			if giri % 37 == 0:
				# salvataggio e ripresa: lo stato ripreso deve essere identico e la partita deve proseguire
				var js1: String = p.in_json()
				var q := Partita.new()
				q.da_dizionario(JSON.parse_string(js1))
				var js2: String = q.in_json()
				if js1 != js2:
					errori += 1
					print("RIPRESA DIVERSA alla partita %d, giro %d" % [k, giri])
					var i := 0
					while i < mini(js1.length(), js2.length()) and js1[i] == js2[i]:
						i += 1
					print("  originale: ", js1.substr(maxi(0, i - 120), 220))
					print("  ripresa:   ", js2.substr(maxi(0, i - 120), 220))
				p = q
		stat.mosse += p.mossa
		for v in p.diario:
			var t: String = v.t
			if t.contains("Promozione!"): stat.promozioni += 1
			if t.contains("Ritorno di salvataggio"): stat.salvataggi += 1
			if t.contains("Missione compiuta"): stat.missioni += 1
			if t.contains("aggancia la nave"): stat.agganci += 1
			if t.contains("FABIUS"): stat.vittorie += 1
			if t.contains("entra in un") or t.contains("entra in una"): stat.caa_citta += 1
			if t.contains("Duello con"): stat.caa_duelli += 1
			if t.contains("Frattura Temporale") or t.contains("Meteoriti") or t.contains("Mina Nucleare"): stat.caa_rischi += 1
			if t.contains("in iperspazio"): stat.caa_iper += 1
			if t.contains("Guardiano Orbitale"): stat.caa_guardiani += 1
			if t.contains("II Guida Incontri"): stat.tablin_info += 1
			if t.contains("GUIDA INCONTRI A/") or t.contains("GUIDA INCONTRI ST/") or t.contains("GUIDA INCONTRI E/") or t.contains("II GUIDA"): stat.tablin_incontri += 1
		for g in p.giocatori:
			stat.caa_pol += int(g.get("pol", 0))
			if (g.punti < -60 and not p.caa()) or g.punti < -400 or g.grado < 0 or g.grado > 4:
				errori += 1
				print("STATO STRANO ", g)
		var js: String = p.in_json()
		if JSON.parse_string(js) == null:
			errori += 1
			print("JSON non valido alla partita ", k)
		if k == 0:
			for v in p.diario.slice(0, 60):
				print("  M%d %s" % [v.m, v.t.left(230)])
	print("STATISTICHE su %d partite: %s" % [n, stat])
	print("ERRORI: %d" % errori)
	quit(1 if errori > 0 else 0)


func _vai(da: Vector3i, a: Vector3i, massimo: int) -> Dictionary:
	# rotta piu' breve: livelli, poi diagonale, poi rettilineo; troncata ai parsec disponibili
	var seg: Array = []
	var resto := massimo
	var arriva := true
	var dl := a.z - da.z
	var liv := mini(absi(dl), resto / 4)
	if liv > 0:
		seg.append({"n": liv, "dir": "BASSO" if dl > 0 else "ALTO"})
		resto -= liv * 4
	if liv < absi(dl):
		arriva = false
	var dx := a.x - da.x
	var dy := a.y - da.y
	var ns := "S" if dy > 0 else "N"
	var eo := "E" if dx > 0 else "O"
	var diag := mini(mini(absi(dx), absi(dy)), resto)
	if diag > 0:
		seg.append({"n": diag, "dir": ns + eo})
		resto -= diag
	var rx := absi(dx) - diag
	var ry := absi(dy) - diag
	if mini(absi(dx), absi(dy)) > diag:
		arriva = false
	elif rx > 0:
		var q := mini(rx, resto)
		if q > 0: seg.append({"n": q, "dir": eo})
		if q < rx: arriva = false
	elif ry > 0:
		var q2 := mini(ry, resto)
		if q2 > 0: seg.append({"n": q2, "dir": ns})
		if q2 < ry: arriva = false
	return {"seg": seg, "arriva": arriva}


func _atteggiamento(p: Partita, g: int) -> Dictionary:
	var n: Dictionary = p.gioc(g).nave
	var completi: Array = []
	for i in n.e.size():
		if n.e[i] >= 3: completi.append(i)
	match p.rng.randi_range(0, 3):
		0: return {"tipo": "attendi", "scudi": true}
		1: return {"tipo": "fuoco", "con": "nave", "k": 0, "scudi": true}
		2: return {"tipo": "sbarca", "equipaggi": completi}
		_: return {"tipo": "fuoco", "con": "equipaggi", "equipaggi": completi, "k": 0}


func _gioca_turno(p: Partita) -> void:
	var g := p.di_turno
	var q: Dictionary = p.gioc(g)
	if q.stato == "base" and q.da_allestire and p.caa():
		var comp: Array = Partita.COMP_CAA.keys()
		var cont: Array = q.get("cfg_caa", {}).get("cont", [])
		var dmv: Array = q.get("cfg_caa", {}).get("dmv", [])
		if cont.is_empty() or p.rng.randf() < 0.15:
			cont = ["jna", "z11", "vss", "m2", "sok", comp[p.rng.randi_range(0, comp.size() - 1)]]
			if p.rng.randf() < 0.5: cont[4] = ["is", "c9", "b22", "fi", "po", "msl", "mca"][p.rng.randi_range(0, 6)]
			if cont.count("jna") > 2: cont[5] = "sok"
			var dk: Array = Partita.DROIDE_CAA.keys()
			dmv = ["bal", "bs", "bma", "trd", "mec"]
			for i in 5:
				dmv.append(dk[p.rng.randi_range(0, dk.size() - 1)] if p.rng.randf() < 0.8 else "")
		var cfg_caa := {"cont": cont, "dmv": dmv, "pers": p.rng.randi_range(0, 5)}
		q["cfg_caa"] = cfg_caa
		var e0 := p.allestisci(g, cfg_caa)
		if e0 != "":
			errori += 1
			print("ALLESTIMENTO C.A.A. RIFIUTATO: ", e0, cont, dmv)
			return
	elif q.stato == "base" and q.da_allestire:
		var s: Dictionary = p.scafo(g)
		var cfg := {"e": int(s.min_e) + (1 if s.livello < 2 else 0), "radar": 2, "computer": 1, "serbatoi": int(s.max_serb) - 1,
			"laser": 2, "moduli": ["zip3"], "pers": p.rng.randi_range(0, 5)}
		if p.opz.esterno and p.rng.randf() < 0.7:
			cfg.us = {"tipo": ["psi", "robur", "geologo", "botanico", "biologo", "sociologo", "medico"][p.rng.randi_range(0, 6)], "val": p.rng.randi_range(1, 4)}
		var usati: int = cfg.e + 1 + 2 + 1 + cfg.serbatoi + 2
		if usati + (1 if s.tot else 0) > int(s.spazi):  # navi piu' piccole (Tablin): si rinuncia a qualcosa
			cfg.laser = 1
			cfg.radar = 1
			cfg.moduli = []
			cfg.serbatoi = 2
			usati = cfg.e + 1 + 1 + 1 + cfg.serbatoi
		cfg.scudi = maxi(0, int(s.spazi) - usati - (1 if s.tot else 0))
		if s.tot and usati < int(s.spazi): cfg.tot = 1
		var e := p.allestisci(g, cfg)
		if e != "":
			errori += 1
			print("ALLESTIMENTO RIFIUTATO: ", e, cfg)
			return
	if q.stato == "agganciato":
		p.azione_agganciato(g, true)
		if q.stato != "spazio": return
	if q.stato == "pianeta":
		_sul_pianeta(p, g)
		return
	if q.stato != "base" and q.stato != "spazio": return
	if q.nave.is_empty(): return
	for pid in q.visti.duplicate():
		p.chiedi_info(g, pid)
	if q.nave.get("tot", 0) > 0 and p.rng.randf() < 0.05 and not q.visti.is_empty():
		p.lancia_tot(g, q.visti[0])
		if q.azione_fatta: return
	if p.caa() and p.n_caa(g, "is") > 0 and p.rng.randf() < 0.3:
		var dirs := ["N", "S", "E", "O", "NE", "SO"]
		var r0 := p.rotta(g, [{"n": p.rng.randi_range(3, 25), "dir": dirs[p.rng.randi_range(0, 5)]}], false, {}, true)
		if r0 != "":
			errori += 1
			print("IPERSPAZIO RIFIUTATO: ", r0)
		return
	var res := _rotta_automa(p, g)
	if res != "":
		errori += 1
		print("ROTTA RIFIUTATA: ", res)


func _rotta_automa(p: Partita, g: int) -> String:
	var q: Dictionary = p.gioc(g)
	var qui := Vector3i(q.x, q.y, q.l)
	var b: Dictionary = p.settore.base()
	var meta: Dictionary = b
	if q.punti < int(p.scafo(g).promozione):
		var minimo := 99999
		for pi in p.settore.pianeti:
			if pi.base or pi.noto or pi.eliminato: continue
			var d := Settore.dist(pi.x, pi.y, q.x, q.y) + absi(pi.l - q.l) * 4
			if d > 0 and d < minimo:
				minimo = d
				meta = pi
	if meta.x == q.x and meta.y == q.y and meta.l == q.l:
		return p.rotta(g, [{"n": 1, "dir": "N" if q.y > 0 else "S"}])
	var r := _vai(qui, Vector3i(meta.x, meta.y, meta.l), p.parsec_massimi(g))
	if r.seg.is_empty():
		return p.rotta(g, [{"n": 1, "dir": "E" if q.x < 30 else "O"}])
	return p.rotta(g, r.seg, r.arriva, _atteggiamento(p, g) if r.arriva else {})


func _sul_pianeta(p: Partita, g: int) -> void:
	var q: Dictionary = p.gioc(g)
	var v: Dictionary = p.visita_di(g)
	var pi: Dictionary = p.settore.pianeti[q.pid]
	var completi: Array = []
	for i in q.nave.e.size():
		if q.nave.e[i] >= 3 and not v.a_terra.has(i): completi.append(i)
	var prove: Array = []
	if p.caa():
		if v.has("tablin") and not v.tablin.fine:
			_in_citta(p, g)
			return
		if p.tablin_possibile(g) == "":
			if p.azione_pianeta(g, {"tipo": "tablin", "passo": "cerca"}) == "":
				_in_citta(p, g)
				return
		for m in ["duello", "informazioni"]:
			prove.append({"tipo": "missione", "missione": m, "equipaggi": completi, "resa": p.rng.randf() < 0.5})
		prove.append({"tipo": "fuoco", "con": "nave", "k": 0, "fi": true, "po": true})
		prove.append({"tipo": "attendi", "imago": true})
	for m in ["raccolta", "cattura", "alleanza", "intimidazione", "commercio", "ricerca", "rotsa", "ricerca_el"]:
		prove.append({"tipo": "missione", "missione": m, "equipaggi": completi, "con": "equipaggi"})
	prove.append({"tipo": "missione", "missione": "intimidazione", "con": "nave"})
	prove.append({"tipo": "fuoco", "con": "nave", "k": 0})
	prove.append({"tipo": "fuoco", "con": "equipaggi", "equipaggi": completi, "k": p.rng.randi_range(0, 2)})
	prove.append({"tipo": "sbarca", "equipaggi": completi})
	prove.append({"tipo": "reimbarca"})
	prove.append({"tipo": "riatterra", "zona": "foresta"})
	prove.shuffle()
	if v.turni < 4 and not pi.noto and not v.get("deve_partire", false):
		for az in prove:
			if p.azione_pianeta(g, az) == "":
				return
	var dir := "N" if q.y > 3 else "S"
	var e := p.azione_pianeta(g, {"tipo": "decolla", "segmenti": [{"n": mini(3, p.parsec_massimi(g)), "dir": dir}]})
	if e != "":
		errori += 1
		print("DECOLLO RIFIUTATO: ", e)


func _in_citta(p: Partita, g: int) -> void:
	# percorso casuale nella citta' Tablin, tutto nello stesso turno
	for _i in 40:
		var v: Dictionary = p.visita_di(g)
		if v.is_empty() or not v.has("tablin") or v.tablin.fine:
			return
		var t: Dictionary = v.tablin
		if t.citta == "":
			_esegui(p, g, {"tipo": "tablin", "passo": "citta", "citta": ["villaggio", "piccola", "grande"][p.rng.randi_range(0, 2)]})
			continue
		if t.ok and p.rng.randf() < 0.7 and t.quartiere != "palazzo":
			_esegui(p, g, {"tipo": "tablin", "passo": "prosegui"})
			continue
		var cose: Array = {"taverna": ["beve", "toroks"], "insulae": ["autoproclamazione"], "guarnigione": ["combatti", "combatti", "fuggi"],
			"palazzo": ["diplomazia", "corruzione", "duello"]}[t.quartiere]
		var fatto := false
		cose.shuffle()
		for c in cose:
			if p.azione_pianeta(g, {"tipo": "tablin", "passo": "agisci", "cosa": c, "resa": true}) == "":
				fatto = true
				break
		if not fatto:
			_esegui(p, g, {"tipo": "tablin", "passo": "esci" if not t.ok or t.mazzo.is_empty() else "prosegui"})


func _esegui(p: Partita, g: int, az: Dictionary) -> void:
	var e := p.azione_pianeta(g, az)
	if e != "":
		errori += 1
		print("AZIONE TABLIN RIFIUTATA: ", e, " ", az)
