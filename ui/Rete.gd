class_name Rete
extends Node
## Ponte tra Godot e la pagina web (web/js/ponte.js): stanza su Firebase, telefoni, salvataggi.
## Fuori dal browser (editor di Godot, test) i salvataggi vanno in user:// e i telefoni non ci sono.

signal evento(e: Dictionary)

var web := false
var vl = null
var codice := ""
var url := ""
var uid := ""


func _ready() -> void:
	web = OS.has_feature("web")
	if web:
		vl = JavaScriptBridge.get_interface("VL")
		if vl == null:
			web = false


func _process(_d: float) -> void:
	if vl == null:
		return
	var s = vl.preleva()
	if s == null or str(s) == "" or str(s) == "[]":
		return
	var l = JSON.parse_string(str(s))
	if l is Array:
		for e in l:
			if e is Dictionary:
				if e.get("e") == "stanza":
					codice = e.get("codice", "")
					url = e.get("url", "")
					uid = e.get("uid", "")
				evento.emit(e)


func telefoni_possibili() -> bool:
	return vl != null


func avvia(riprendi := "") -> void:
	if vl:
		vl.avvia(riprendi)


func stato(d: Dictionary) -> void:
	if vl:
		vl.stato(JSON.stringify(d))


func fase(s: String) -> void:
	if vl:
		vl.fase(s)


func caccia(i: int) -> void:
	if vl:
		vl.caccia(i)


## Salva un testo (la partita in corso, i settori dell'editor). Vuoto = cancella.
func salva(chiave: String, testo: String) -> void:
	if vl:
		vl.salva(chiave, testo)
		return
	var percorso := "user://%s.json" % chiave
	if testo == "":
		DirAccess.remove_absolute(ProjectSettings.globalize_path(percorso))
		return
	var f := FileAccess.open(percorso, FileAccess.WRITE)
	if f:
		f.store_string(testo)


## Risponde con l'evento {e: "caricato", chiave, j}.
func carica(chiave: String) -> void:
	if vl:
		vl.carica(chiave)
		return
	var j := ""
	var percorso := "user://%s.json" % chiave
	if FileAccess.file_exists(percorso):
		j = FileAccess.get_file_as_string(percorso)
	evento.emit.call_deferred({"e": "caricato", "chiave": chiave, "j": j})


func schermo_intero() -> void:
	if vl:
		vl.schermoIntero()
	else:
		var w := get_window()
		w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN


func qr(testo: String) -> String:
	if vl:
		return str(vl.qr(testo))
	return ""


func scarica(nome: String, testo: String) -> void:
	if vl:
		vl.scarica(nome, testo)


static func vela(testo: String, chiave: String) -> String:
	var b := testo.to_utf8_buffer()
	var k := chiave.to_utf8_buffer()
	if k.is_empty():
		k = "x".to_utf8_buffer()
	for i in b.size():
		b[i] = b[i] ^ k[i % k.size()] ^ ((i * 7 + 13) & 0xFF)
	return Marshalls.raw_to_base64(b)
