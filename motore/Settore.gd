class_name Settore
extends RefCounted
## La zona di galassia da esplorare: la Tabula Spatii dello Spazio Computer.
## 4 livelli da 38 x 25 parsec quadrati, 9 pianeti per livello (uno è la base).
## Nello spazio esterno ci sono anche Buco Nero, Reti e Distorsioni Nullius.

const LARGH := 38  # dimensioni della Tabula Spatii originale
const ALT := 25
const LIVELLI := 4
const PASSO_LIVELLO := 4  # parsec per passare da un livello all'altro

const DIREZIONI := {
	"N": Vector2i(0, -1), "NE": Vector2i(1, -1), "E": Vector2i(1, 0), "SE": Vector2i(1, 1),
	"S": Vector2i(0, 1), "SO": Vector2i(-1, 1), "O": Vector2i(-1, 0), "NO": Vector2i(-1, -1),
}
const NOMI_DIR := {
	"N": "Nord", "NE": "Nord-Est", "E": "Est", "SE": "Sud-Est", "S": "Sud",
	"SO": "Sud-Ovest", "O": "Ovest", "NO": "Nord-Ovest", "ALTO": "Alto", "BASSO": "Basso",
}

## Ogni pianeta: {id, x, y, l, base, noto, scoperto, eliminato, info:{...}}
var pianeti: Array = []
var buco_nero = null            # Vector2i oppure null
var reti: Array = []            # per livello: Array di Vector2i (3 caselle adiacenti)
var distorsioni: Array = []     # per livello: Array di Vector2i (3 caselle)
var esterno := false
var larg := LARGH               # i settori pronti possono essere piu' grandi (40 x 26)
var alt := ALT
var nome := ""


static func dist(ax: int, ay: int, bx: int, by: int) -> int:
	return maxi(absi(ax - bx), absi(ay - by))


func dentro(x: int, y: int) -> bool:
	return x >= 0 and x < larg and y >= 0 and y < alt


static func nome_casella(x: int, y: int, l: int) -> String:
	return "%s%d livello %d" % [char(65 + y), x + 1, l + 1]


func genera(rng: RandomNumberGenerator, spazio_esterno: bool) -> void:
	esterno = spazio_esterno
	pianeti.clear()
	reti.clear()
	distorsioni.clear()
	buco_nero = null
	var id := 0
	for l in LIVELLI:
		var occupate := {}
		var n := 0
		while n < 9:
			var x := rng.randi_range(0, larg - 1)
			var y := rng.randi_range(0, alt - 1)
			if occupate.has(Vector2i(x, y)):
				continue
			occupate[Vector2i(x, y)] = true
			pianeti.append(_nuovo_pianeta(id, x, y, l))
			id += 1
			n += 1
	var base: Dictionary = pianeti[rng.randi_range(0, pianeti.size() - 1)]
	base.base = true
	base.scoperto = true
	if esterno:
		_genera_rischi(rng)
	while reti.size() < LIVELLI:
		reti.append([])
	while distorsioni.size() < LIVELLI:
		distorsioni.append([])


func _nuovo_pianeta(id: int, x: int, y: int, l: int) -> Dictionary:
	return {
		"id": id, "x": x, "y": y, "l": l, "base": false, "noto": false,
		"scoperto": false, "eliminato": false,
		"info": {"liv": 0, "tipo": "", "radio": "", "vita": "", "sap": "", "extra": "",
			"classe": "", "natura": "", "creatura": "", "fine": false},
	}


func _lontano_dai_pianeti(x: int, y: int, l: int, minimo: int) -> bool:
	for p in pianeti:
		if (l < 0 or p.l == l) and dist(p.x, p.y, x, y) < minimo:
			return false
	return true


func _genera_rischi(rng: RandomNumberGenerator) -> void:
	# Buco Nero: stesso parsec quadrato su tutti i livelli, a non meno di 5 parsec dai pianeti.
	for _i in 5000:
		var x := rng.randi_range(0, larg - 1)
		var y := rng.randi_range(0, alt - 1)
		if _lontano_dai_pianeti(x, y, -1, 5):
			buco_nero = Vector2i(x, y)
			break
	for l in LIVELLI:
		# Rete magneto-gravitazionale: 3 caselle adiacenti, a non meno di 4 parsec dai pianeti.
		var rete: Array = []
		for _i in 5000:
			rete.clear()
			var c := Vector2i(rng.randi_range(0, larg - 1), rng.randi_range(0, alt - 1))
			var ok := true
			for _k in 3:
				if not dentro(c.x, c.y) or not _lontano_dai_pianeti(c.x, c.y, l, 4) or rete.has(c) or c == buco_nero:
					ok = false
					break
				rete.append(c)
				c += DIREZIONI.values()[rng.randi_range(0, 7)]
			if ok:
				break
			rete.clear()
		reti.append(rete.duplicate())
		# Distorsioni Nullius: 3 caselle per livello, non necessariamente adiacenti.
		var dn: Array = []
		for _i in 5000:
			if dn.size() >= 3:
				break
			var c2 := Vector2i(rng.randi_range(0, larg - 1), rng.randi_range(0, alt - 1))
			if _lontano_dai_pianeti(c2.x, c2.y, l, 4) and not dn.has(c2) and not rete.has(c2) and c2 != buco_nero:
				dn.append(c2)
		distorsioni.append(dn)


func pianeta_in(x: int, y: int, l: int):
	for p in pianeti:
		if not p.eliminato and p.x == x and p.y == y and p.l == l:
			return p
	return null


func base() -> Dictionary:
	for p in pianeti:
		if p.base:
			return p
	return {}


func e_rete(x: int, y: int, l: int) -> bool:
	return esterno and l < reti.size() and reti[l].has(Vector2i(x, y))


func e_distorsione(x: int, y: int, l: int) -> bool:
	return esterno and l < distorsioni.size() and distorsioni[l].has(Vector2i(x, y))


## Descrive uno spostamento come lo direbbe lo Spazio Computer: "2 Ovest + 1 Nord-Ovest".
static func descrivi_scarto(dx: int, dy: int) -> String:
	if dx == 0 and dy == 0:
		return "stesso parsec"
	var diag := mini(absi(dx), absi(dy))
	var pezzi: Array = []
	var ns := "S" if dy > 0 else "N"
	var eo := "E" if dx > 0 else "O"
	var resto_x := absi(dx) - diag
	var resto_y := absi(dy) - diag
	if resto_x > 0:
		pezzi.append("%d %s" % [resto_x, NOMI_DIR[eo]])
	if resto_y > 0:
		pezzi.append("%d %s" % [resto_y, NOMI_DIR[ns]])
	if diag > 0:
		pezzi.append("%d %s" % [diag, NOMI_DIR[ns + eo]])
	return " + ".join(pezzi)


func in_dizionario() -> Dictionary:
	var r: Array = []
	for rete in reti:
		var a: Array = []
		for c in rete:
			a.append([c.x, c.y])
		r.append(a)
	var d: Array = []
	for dn in distorsioni:
		var a2: Array = []
		for c in dn:
			a2.append([c.x, c.y])
		d.append(a2)
	return {"pianeti": pianeti.duplicate(true), "esterno": esterno, "larg": larg, "alt": alt, "nome": nome,
		"bn": [buco_nero.x, buco_nero.y] if buco_nero != null else [], "reti": r, "dist": d}


func da_dizionario(diz: Dictionary) -> void:
	pianeti.clear()
	var i := 0
	for q in diz.pianeti:  # il JSON restituisce numeri in virgola: li riporto a interi
		var p := _nuovo_pianeta(i, int(q.x), int(q.y), int(q.l))
		for k in q:
			if k != "info":
				p[k] = q[k]
		if q.has("info"):
			p.info = q.info.duplicate(true)
			p.info.liv = int(p.info.liv)
			if p.info.has("dadi"):
				p.info.dadi = p.info.dadi.map(func(x): return int(x))
			if p.info.has("dado_radio"):
				p.info.dado_radio = int(p.info.dado_radio)
			if p.info.has("guida"):
				p.info.guida = int(p.info.guida)
		for k in ["id", "x", "y", "l"]:
			p[k] = int(p[k])
		p.id = i
		if p.base:
			p.scoperto = true
		pianeti.append(p)
		i += 1
	esterno = diz.get("esterno", false)
	larg = int(diz.get("larg", LARGH))
	alt = int(diz.get("alt", ALT))
	nome = str(diz.get("nome", ""))
	var bn: Array = diz.get("bn", [])
	buco_nero = Vector2i(int(bn[0]), int(bn[1])) if bn.size() == 2 else null
	reti.clear()
	for rete in diz.get("reti", []):
		var a: Array = []
		for c in rete:
			a.append(Vector2i(int(c[0]), int(c[1])))
		reti.append(a)
	distorsioni.clear()
	while reti.size() < LIVELLI:
		reti.append([])
	for dn in diz.get("dist", []):
		var a2: Array = []
		for c in dn:
			a2.append(Vector2i(int(c[0]), int(c[1])))
		distorsioni.append(a2)
	while distorsioni.size() < LIVELLI:
		distorsioni.append([])
