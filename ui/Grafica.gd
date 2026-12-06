class_name Grafica
extends RefCounted
## Le serie di immagini del gioco: "originale" (Silvio Cadelo, dalla ristampa) e quelle nuove (per
## esempio "reborn", a colori). Si sceglie dal menu; un'immagine che manca nella serie scelta viene
## presa dall'originale. L'elenco di cosa c'e' sta in grafica/indice.json (tools/importa_grafica.py).

static var serie := "originale"
static var _indice := {}
static var _cache := {}


static func indice() -> Dictionary:
	if _indice.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://grafica/indice.json"))
		_indice = d if d is Dictionary else {"originale": {}}
	return _indice


static func serie_disponibili() -> Array:
	var l: Array = indice().keys()
	l.sort_custom(func(a, b): return a == "originale" or (b != "originale" and a < b))
	return l


static func nome_serie(s: String) -> String:
	if s == "originale":
		return "Originale (Silvio Cadelo)"
	if s == "reborn":
		return "Reborn a colori"
	return s.capitalize()


static func ha(cat: String, id: String, s := "") -> bool:
	var d: Dictionary = indice().get(s if s != "" else serie, {})
	return d.get(cat, []).has(id)


## Percorso dell'immagine nella serie scelta, oppure nell'originale; "" se non c'e'.
static func percorso(cat: String, id: String) -> String:
	for s in [serie, "originale"]:
		if ha(cat, id, s):
			return "res://grafica/%s/%s/%s.webp" % [s, cat, id]
	return ""


static func texture(cat: String, id: String) -> Texture2D:
	var p := percorso(cat, id)
	if p == "":
		return null
	if not _cache.has(p):
		_cache[p] = load(p) if ResourceLoader.exists(p) else null
	return _cache[p]
