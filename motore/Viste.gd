class_name Viste
extends RefCounted
## Quello che lo Spazio Computer comunica: la vista pubblica (per la TV e per tutti) e la vista
## privata di un comandante (per il suo telefono). Il motore resta l'unico arbitro: i telefoni
## mandano solo richieste, che qui vengono descritte e poi eseguite da Partita.

const NOMI_MISSIONE := {"cattura": "Cattura", "alleanza": "Proposta di alleanza", "commercio": "Scambi commerciali",
	"ricerca": "Ricerca scientifica", "rotsa": "Cattura pietra Rotsa", "raccolta": "Raccolta",
	"ricerca_el": "Ricerca tecnologica elettronica"}


static func _taglia(t: String, n := 700) -> String:
	return t if t.length() <= n else t.left(n - 3) + "..."


static func pubblica(p: Partita, posti: Array) -> Dictionary:
	var gs: Array = []
	for i in p.giocatori.size():
		var q: Dictionary = p.giocatori[i]
		gs.append({"n": q.nome, "grado": Partita.GRADI[q.grado], "gn": q.grado, "punti": q.punti,
			"promo": int(p.R.navi[mini(q.grado, 3)].promozione), "nave": p.R.navi[mini(q.grado, 3)].nome,
			"stato": q.stato, "s": posti[i] if i < posti.size() else -1})
	var diario: Array = []
	for v in p.diario:
		if p.finita or v.pub:
			var t: String = v.t.replace("[segreto] ", "")
			if v.g >= 0 and not t.contains(p.giocatori[v.g].nome):
				t = "%s: %s" % [p.giocatori[v.g].nome, t]  # sulla TV si capisce a chi parla lo Spazio Computer
			diario.append({"m": v.m, "t": _taglia(t, 400)})
	return {"mossa": p.mossa, "turno": p.di_turno, "esterno": p.opz.esterno, "finita": p.finita,
		"vinc": p.vincitore, "g": gs, "diario": diario.slice(maxi(0, diario.size() - 30)), "inc": ultimo_incontro(p),
		"tiro": p.tiri[-1] if not p.tiri.is_empty() else {}, "info": _ultima_info(p)}


## Il pianeta dell'ultima richiesta di informazioni, per la scheda dello Spazio Computer sulla TV.
static func _ultima_info(p: Partita) -> Dictionary:
	var pid := int(p.info_ultima.get("pid", -1))
	if pid < 0 or pid >= p.settore.pianeti.size():
		return {}
	return {"pid": pid, "info": p.settore.pianeti[pid].info.duplicate(true), "ultima": p.info_ultima.duplicate()}


## La razza dell'ultima pagina della Guida Incontri letta ad alta voce (per l'illustrazione sulla TV).
static func ultimo_incontro(p: Partita) -> Dictionary:
	for i in range(p.diario.size() - 1, -1, -1):
		var v: Dictionary = p.diario[i]
		var t: String = v.t
		if not t.begins_with("GUIDA INCONTRI ") or not (v.pub or p.finita):
			continue
		var chi: String = p.giocatori[v.g].nome if v.g >= 0 else ""
		if t.contains("Minerali di OZ"):
			return {"id": "oz", "nome": "Minerali di Oz", "rif": "1/9", "chi": chi}
		if t.contains("Piante Secor"):
			return {"id": "secor", "nome": "Piante Secor", "rif": "2/13", "chi": chi}
		var rif := t.substr(15).get_slice(" ", 0)
		for cid in p.R.creature:
			if str(p.R.creature[cid].rif) == rif:
				return {"id": cid, "nome": p.R.creature[cid].nome, "rif": rif, "chi": chi}
	return {}


static func privata(p: Partita, g: int, errore := "", eid := 0) -> Dictionary:
	var q: Dictionary = p.gioc(g)
	var s: Dictionary = p.scafo(g)
	var v := {"g": g, "nome": q.nome, "grado": Partita.GRADI[q.grado], "punti": q.punti,
		"promo": int(s.promozione), "stato": q.stato, "allestire": q.da_allestire,
		"turno": p.di_turno == g and not p.finita, "mosso": q.ha_mosso, "fatto": q.azione_fatta,
		"esterno": p.opz.esterno, "pers": q.pers, "pers_scelta": q.pers_scelta,
		"scafo": {"nome": s.nome, "spazi": s.spazi, "min_e": s.min_e, "max_radar": s.max_radar,
			"max_serb": s.max_serb, "spinta": s.spinta, "tot": s.tot, "livello": s.livello},
		"nave": q.nave, "us": q.us, "parsec": p.parsec_massimi(g), "info_usate": q.info_usate,
		"foglio": q.foglio, "err": errore, "eid": eid}
	# pianeti nel raggio dei radar in questo turno
	var visti: Array = []
	for pid in q.visti:
		var pi: Dictionary = p.settore.pianeti[pid]
		visti.append({"pid": pid, "base": pi.base, "completo": p.info_completa(pi), "info": p.riassunto_info(pi)})
	v["visti"] = visti
	# pianeti del foglio di rotta: tipo e se sono gia' noti
	var noti := {}
	for voce in q.foglio:
		for a in voce.get("avv", []):
			var pi2: Dictionary = p.settore.pianeti[int(a.pid)]
			noti[str(a.pid)] = {"t": pi2.info.tipo, "n": pi2.noto or pi2.eliminato, "b": pi2.base}
	v["noti"] = noti
	# diario: quello che lo Spazio Computer ha detto a tutti e a questo comandante
	var diario: Array = []
	for d in p.diario:
		if p.finita or d.pub or (d.g == g and not d.t.begins_with("[segreto]")):
			diario.append({"m": d.m, "t": _taglia(d.t.replace("[segreto] ", ""))})
	v["diario"] = diario.slice(maxi(0, diario.size() - 40))
	if q.stato == "agganciato" and p.alieno != null:
		v["alieno"] = {"nome": p.alieno.nome, "att": int(p.alieno.att), "dif": int(p.alieno.dif)}
	if q.stato == "pianeta":
		v["pianeta"] = _pianeta(p, g)
	return v


static func _pianeta(p: Partita, g: int) -> Dictionary:
	var q: Dictionary = p.gioc(g)
	var pi: Dictionary = p.settore.pianeti[q.pid]
	var vis: Dictionary = p.visita_di(g)
	var inc: Dictionary = p.incontro_di(g)
	var c: Dictionary = p.creatura_di(pi)
	var completi: Array = []
	for i in q.nave.e.size():
		if q.nave.e[i] >= 3 and not vis.a_terra.has(i):
			completi.append(i)
	var a_terra := 0
	for i in vis.a_terra:
		a_terra += int(q.nave.e[i])
	var testo := "Nessun alieno presente."
	if not inc.is_empty() and not inc.alieni.is_empty():
		testo = "%d %s, %s." % [inc.alieni.size(), c.nome, "OSTILI" if inc.ostili else "non ostili"]
	# "E" = gli Equipaggi scelti sul telefono, "K" = quanti alieni colpire
	var voci: Array = [
		["Attendi a scudi attivati", {"tipo": "attendi", "scudi": true}],
		["Sbarca gli Equipaggi", {"tipo": "sbarca", "equipaggi": "E"}],
		["Reimbarca", {"tipo": "reimbarca"}],
		["Fuoco Laser di bordo", {"tipo": "fuoco", "con": "nave", "k": "K", "scudi": true}],
		["Fuoco degli Equipaggi", {"tipo": "fuoco", "con": "equipaggi", "equipaggi": "E", "k": "K"}],
	]
	var missioni: Array = c.get("missioni", []).duplicate()
	if pi.info.extra != "" and pi.info.sap == "":
		missioni.append("raccolta")
	for m in missioni:
		if m == "eliminazione" or (m != "intimidazione" and not NOMI_MISSIONE.has(m)):
			continue
		if m == "intimidazione":
			voci.append(["Intimidazione con i Laser", {"tipo": "missione", "missione": m, "con": "nave"}])
			voci.append(["Intimidazione con Equipaggi", {"tipo": "missione", "missione": m, "con": "equipaggi", "equipaggi": "E"}])
		else:
			voci.append([NOMI_MISSIONE[m], {"tipo": "missione", "missione": m, "equipaggi": "E"}])
	if p.opz.esterno:
		voci.append(["Nuovo atterraggio", {"tipo": "riatterra", "zona": "deserto"}])
	var azioni: Array = []
	for voce in voci:
		var prova: Dictionary = _sostituisci(voce[1], completi, 0)
		var motivo := "" if q.azione_fatta else p._controlla_azione(g, pi, prova)
		azioni.append({"n": voce[0], "az": voce[1], "motivo": motivo})
	return {"id": pi.id, "info": p.riassunto_info(pi), "testo": testo, "a_terra": a_terra,
		"punti": vis.punti, "completi": completi, "n_alieni": inc.get("alieni", []).size(), "azioni": azioni,
		"cid": id_illustrazione(pi), "cnome": c.get("nome", "")}


## Quale illustrazione della Guida Incontri va con questo pianeta ("" = nessuna forma di vita).
static func id_illustrazione(pi: Dictionary) -> String:
	if pi.info.creatura != "":
		return pi.info.creatura
	if pi.info.extra in ["OZ", "SECOR"]:
		return str(pi.info.extra).to_lower()
	return ""


## Sostituisce "E" e "K" con gli Equipaggi scelti e il numero di bersagli.
static func _sostituisci(az: Dictionary, equipaggi: Array, k: int) -> Dictionary:
	var out := az.duplicate(true)
	if out.get("equipaggi", null) is String:
		out.equipaggi = equipaggi
	if out.get("k", null) is String:
		out.k = k
	return out
