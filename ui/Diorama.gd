extends "res://ui/Vista3D.gd"
## Il diorama dello sbarco: un pezzo di pianeta in 3D con il suolo e il cielo del suo tipo, la zona
## di atterraggio, la nave posata, gli Equipaggi come pedine di legionari (a bordo sulla rampa, a
## terra sul campo) e gli alieni come stendee con la loro illustrazione della Guida Incontri.
## Toccando un Equipaggio lo si sceglie per lo sbarco o per il fuoco; toccando un alieno se ne
## legge la scheda. I cambiamenti si vedono con piccole animazioni: chi sbarca cammina, chi cade
## si piega a terra, i colpi lasciano una scia.

signal equipaggio_toccato(indice: int)
signal alieno_toccato()

## per tipo di pianeta: suolo chiaro, suolo scuro, cielo in alto, orizzonte, nebbia (0 = niente aria)
## Le pianure sotterranee dei Tablin: pietra ocra, volta buia, foschia calda.
const CAVERNA := [Color(0.52, 0.43, 0.32), Color(0.3, 0.24, 0.18), Color(0.05, 0.04, 0.035), Color(0.36, 0.26, 0.16), 0.012]
const AMBIENTI := {
	"A": [Color(0.42, 0.52, 0.3), Color(0.3, 0.36, 0.22), Color(0.28, 0.48, 0.8), Color(0.78, 0.86, 0.94), 0.0025],
	"B": [Color(0.55, 0.55, 0.56), Color(0.32, 0.32, 0.34), Color(0.0, 0.0, 0.02), Color(0.06, 0.06, 0.09), 0.0],
	"C": [Color(0.6, 0.5, 0.38), Color(0.38, 0.3, 0.24), Color(0.04, 0.03, 0.03), Color(0.25, 0.18, 0.12), 0.0],
	"D": [Color(0.66, 0.35, 0.2), Color(0.44, 0.2, 0.12), Color(0.55, 0.38, 0.3), Color(0.86, 0.66, 0.5), 0.003],
	"E": [Color(0.72, 0.42, 0.24), Color(0.5, 0.26, 0.15), Color(0.48, 0.32, 0.28), Color(0.82, 0.6, 0.46), 0.003],
	"F": [Color(0.76, 0.62, 0.34), Color(0.55, 0.42, 0.22), Color(0.72, 0.58, 0.3), Color(0.93, 0.84, 0.56), 0.007],
	"G": [Color(0.62, 0.55, 0.45), Color(0.4, 0.33, 0.27), Color(0.55, 0.38, 0.22), Color(0.9, 0.75, 0.55), 0.004],
	"H": [Color(0.58, 0.6, 0.64), Color(0.36, 0.38, 0.44), Color(0.3, 0.38, 0.55), Color(0.78, 0.8, 0.86), 0.004],
}
const COLORI_EQ := [Color("d8b23a"), Color("4f8fd6"), Color("cf5b3c"), Color("5fae5a"), Color("b46ad1"), Color("e08a2f"), Color("3fb5b0"), Color("c9c9c9")]

const ALTO_LEGIONARIO := 1.25
var _ritardo_alieni := 0.0  # dopo una raffica dei legionari, gli esiti sugli alieni arrivano coi colpi
var _ritardo_eq := 0.0      # dopo un attacco delle creature, le perdite arrivano con la carica
## Quanto aspettare prima dello scontro: il tempo delle tabelle che salgono col tiro (lo imposta la
## schermata principale), perche' gli effetti si vedano DOPO il tiro.
var attesa_scontro := 0.0
var _citta := false          # l'U.C. e' nelle pianure sotterranee dei Tablin
var _t: Dictionary = {}      # lo stato della visita alla citta' (razza, citta', quartiere, guardie...)
## La navetta del modulo e' lunga quasi tre legionari; i tre sedili (pilota davanti, due passeggeri),
## col muso verso +X, nelle coordinate della pedina.
const LUNGA_NAVETTA := 2.8
const SEDILI := [Vector3(0.34, 0.3, 0.32), Vector3(-0.18, 0.3, -0.32), Vector3(0.53, 0.3, -0.32)]
var tipo := "A"
var _scala := {}
var zona := ""
var _pedine := {}          # "e<i>" -> Node3D, "a<i>" -> Node3D
var _prima := {}           # stato precedente, per animare le differenze
var _tiro_visto := 0
var _chiave_scena := ""
var droide := false          # C.A.A.: a terra scende il Droide Multiuso Veles invece degli Equipaggi


func _ready() -> void:
	super._ready()
	# il campo resta intero in larghezza anche in un riquadro stretto
	_cam.keep_aspect = Camera3D.KEEP_WIDTH
	_cam.fov = 62.0
	_yaw = -0.05
	_pitch = 0.4
	_dist = 20.5
	_dist_min = 6.0
	_dist_max = 40.0
	_bersaglio = Vector3(-1.6, 0.6, 0.9)
	if OS.get_environment("VII_CAM") != "":  # prova: "x,y,z,distanza,yaw,pitch"
		var v := OS.get_environment("VII_CAM").split_floats(",")
		_bersaglio = Vector3(v[0], v[1], v[2])
		_dist_min = 1.0
		_dist = v[3]
		_yaw = v[4]
		_pitch = v[5]
	_aggiorna_camera()


## Ricostruisce la scena se cambia pianeta, altrimenti anima le differenze.
func aggiorna(p: Partita, g: int, scelti: Array) -> void:
	droide = p.caa()
	var q: Dictionary = p.gioc(g)
	if q.stato != "pianeta":
		return
	var pi: Dictionary = p.settore.pianeti[q.pid]
	var inc: Dictionary = p.incontro_di(g)
	var v: Dictionary = p.visita_di(g)
	tipo = str(pi.info.tipo) if str(pi.info.tipo) != "" else "A"
	zona = str(inc.get("zona", ""))
	var tb: Dictionary = v.get("tablin", {})
	_citta = not tb.is_empty() and not bool(tb.get("fine", false)) and str(tb.get("razza", "")) != ""
	_t = tb
	var chiave := "%d:%d:%s" % [g, int(q.pid), zona]
	if _citta:
		chiave += ":T:%s:%s:%s" % [tb.razza, tb.citta, tb.quartiere]
	if chiave != _chiave_scena:
		_chiave_scena = chiave
		_scena(p, g)
		_prima = {}
		_tiro_visto = p.tiri_n
	# i tiri nuovi dall'ultima volta: prima si vedono i colpi, poi gli esiti delle tabelle
	var spara_legio := false
	var attaccano := false
	for t in p.tiri:
		if int(t.k) > _tiro_visto:
			spara_legio = spara_legio or t.t == "A"
			attaccano = attaccano or t.t == "B"
	_tiro_visto = p.tiri_n
	var att := attesa_scontro if (spara_legio or attaccano) else 0.0
	attesa_scontro = 0.0
	_ritardo_alieni = (att + 1.15) if spara_legio else 0.0
	# se rispondono subito, le creature caricano dopo la raffica
	var dopo := att + (1.4 if spara_legio and attaccano else 0.0)
	_ritardo_eq = (1.0 + dopo) if attaccano else 0.0
	if _citta:
		_pedine_citta(p, pi, tb)
	else:
		_pedine_equipaggi(q, v, scelti)
		_pedine_alieni(p, pi, inc)
	if spara_legio:
		if att > 0.0:
			get_tree().create_timer(att).timeout.connect(_raffica)
		else:
			_raffica()
	if attaccano:
		if dopo > 0.0:
			get_tree().create_timer(dopo).timeout.connect(_carica)
		else:
			_carica()


# ------------------------------------------------------------------ scena
func _scena(p: Partita, g: int) -> void:
	for c in _mondo.get_children():
		c.queue_free()
	_rotanti.clear()
	_pedine.clear()
	var amb: Array = AMBIENTI.get(tipo, AMBIENTI.A)
	if _citta:
		amb = CAVERNA
	var pano := PanoramaSkyMaterial.new()
	pano.panorama = _cielo(amb)
	_env.sky.sky_material = pano
	_env.fog_enabled = float(amb[4]) > 0.0
	_env.fog_light_color = amb[3]
	_env.fog_density = float(amb[4])
	_env.fog_sky_affect = 0.0
	_env.ambient_light_color = (amb[3] as Color).lerp(Color(0.5, 0.5, 0.55), 0.5)
	# suolo con macchie e rilievi disegnati da uno shader
	var suolo := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	pm.subdivide_width = 80
	pm.subdivide_depth = 80
	suolo.mesh = pm
	var sm := ShaderMaterial.new()
	sm.shader = _shader_suolo()
	sm.set_shader_parameter("chiaro", amb[0])
	sm.set_shader_parameter("scuro", amb[1])
	sm.set_shader_parameter("seme", float(hash(_chiave_scena) % 1000))
	suolo.material_override = sm
	_mondo.add_child(suolo)
	if _citta:
		_scena_citta(str(_t.razza), str(_t.quartiere))
	else:
		_oggetti_zona(amb)
	# l'astronave resta in orbita (si vede solo nella mappa stellare): gli Equipaggi sono nelle navette


# ------------------------------------------------------------ citta' tablin
func _pedine_citta(p: Partita, pi: Dictionary, t: Dictionary) -> void:
	# l'U.C. a piedi, con l'arma, rivolto verso gli abitanti (o la guarnigione) a destra
	var n: Node3D = _pedine.get("e0")
	var ferite := int(t.get("ferite", 0))
	if n == null:
		n = Node3D.new()
		var gr := Node3D.new()
		gr.name = "Gruppo"
		n.add_child(gr)
		var uc := _figura_3d("res://modelli/figure/legionario.glb", ALTO_LEGIONARIO, Color("2a2a2e"), false, "fermo")
		if uc:
			uc.get_child(1).visible = false
			uc.scale = Vector3.ONE * 0.8
			uc.rotation.y = PI / 2.0
			uc.name = "U0"
			gr.add_child(uc)
			_arma_in_mano(uc, "zip3")
		var et := Label3D.new()
		et.font = font
		et.font_size = 64
		et.pixel_size = 0.006
		et.outline_size = 10
		et.outline_modulate = Color(0, 0, 0, 0.85)
		et.modulate = GIALLO
		et.rotation_degrees = Vector3(-90, 0, 0)
		et.position = Vector3(0, 0.06, 0.75)
		et.name = "Nome"
		n.add_child(et)
		n.scale = Vector3.ONE * 1.4
		n.position = Vector3(-3.4, 0, 1.0)
		_mondo.add_child(n)
		_pedine["e0"] = n
	(n.get_node("Nome") as Label3D).text = "U.C." if ferite == 0 else "U.C.  %d ferite" % ferite
	if ferite > int(_prima.get("ferite_uc", ferite)):
		var et2 := _etichetta("-%d" % (ferite - int(_prima.get("ferite_uc", ferite))), n.position + Vector3(0, 2.4, 0), Color("ff6a50"), 90)
		et2.visible = false
		var tw := create_tween()
		tw.tween_interval(_ritardo_eq)
		tw.tween_callback(func(): et2.visible = true)
		tw.tween_interval(1.6)
		tw.tween_callback(et2.queue_free)
	_prima["ferite_uc"] = ferite
	# gli abitanti della razza: nella Guarnigione i soldati ostili, altrove qualche Tablin pacifico
	var q := str(t.quartiere)
	var lista: Array = t.get("guardie", []) if q == "guarnigione" else []
	if q in ["taverna", "insulae", "palazzo"]:
		for _i in (4 if q == "palazzo" else 3):
			lista.append({"fc": 1.0, "ferito": false})
	_pedine_alieni(p, pi, {"alieni": lista, "ostili": q == "guarnigione"}, str(t.razza))


## La volta della caverna, i cristalli, l'architettura della razza e il quartiere in cui si e'.
func _scena_citta(razza: String, quartiere: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(_chiave_scena)
	var pietra := _opaco(Color(0.36, 0.29, 0.22))
	# stalattiti dalla volta e qualche stalagmite ai bordi
	for i in 46:
		var c := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		var lun := rng.randf_range(1.5, 5.0)
		cm.top_radius = rng.randf_range(0.3, 0.9)
		cm.bottom_radius = 0.0
		cm.height = lun
		cm.radial_segments = 7
		c.mesh = cm
		c.material_override = pietra
		c.position = Vector3(rng.randf_range(-22, 22), 12.0 - lun / 2.0, rng.randf_range(-18, 4))
		_mondo.add_child(c)
	var volta := MeshInstance3D.new()
	var pv := PlaneMesh.new()
	pv.size = Vector2(70, 60)
	volta.mesh = pv
	volta.material_override = _opaco(Color(0.16, 0.12, 0.1))
	volta.rotation.x = PI
	volta.position = Vector3(0, 12.0, -6)
	_mondo.add_child(volta)
	# cristalli luminosi
	for i in 14:
		var gruppo := Node3D.new()
		var lato := -1.0 if i % 2 == 0 else 1.0
		gruppo.position = Vector3(lato * rng.randf_range(9, 18), 0, rng.randf_range(-12, 6))
		var col := Color("8fe0e8") if i % 3 else Color("c79bf0")
		for k in rng.randi_range(3, 6):
			var cr := MeshInstance3D.new()
			var cy := CylinderMesh.new()
			cy.top_radius = 0.0
			cy.bottom_radius = rng.randf_range(0.12, 0.3)
			cy.height = rng.randf_range(0.6, 1.8)
			cy.radial_segments = 6
			cr.mesh = cy
			cr.material_override = _luce(col)
			cr.position = Vector3(rng.randf_range(-0.4, 0.4), cy.height / 2.0 - 0.05, rng.randf_range(-0.4, 0.4))
			cr.rotation = Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
			gruppo.add_child(cr)
		_mondo.add_child(gruppo)
	# la citta' sullo sfondo, nello stile della razza
	for i in 9:
		var x := -16.0 + i * 4.0 + rng.randf_range(-1, 1)
		var z := rng.randf_range(-15, -10)
		_edificio(razza, Vector3(x, 0, z), rng)
	for lato in [-1.0, 1.0]:
		for i in 2:
			_edificio(razza, Vector3(lato * rng.randf_range(15, 19), 0, -6.0 + i * 5.0), rng)
	# il quartiere in cui si e', al centro dietro la scena
	match quartiere:
		"taverna": _taverna(rng)
		"insulae": _insulae(razza, rng)
		"guarnigione": _guarnigione(rng)
		"palazzo": _palazzo(rng)
	# qualche Tablin tra gli edifici (non nella guarnigione, dove si combatte)
	if quartiere != "guarnigione" and quartiere != "":
		for i in 4:
			var f := _figura_3d("res://modelli/creature/tablin.glb", ALTO_LEGIONARIO * 1.15, Color("2a2a2e"), false)
			if f == null:
				break
			f.get_child(1).visible = false
			f.position = Vector3(rng.randf_range(-7, 9), 0, rng.randf_range(-6.5, -4.5))
			f.rotation.y = rng.randf_range(-0.6, 0.6)
			_mondo.add_child(f)
	var luce := OmniLight3D.new()
	luce.light_color = Color(1.0, 0.72, 0.42)
	luce.light_energy = 1.4
	luce.omni_range = 16.0
	luce.position = Vector3(0, 5.0, -2.0)
	_mondo.add_child(luce)
	var nome: String = {"taverna": "TAVERNARIO", "insulae": "INSULAE", "guarnigione": "GUARNIGIONE", "palazzo": "PALAZZO"}.get(quartiere, "PIANURE SOTTERRANEE")
	_etichetta(nome, Vector3(-1.0, 0.03, 5.2), Color(1, 0.85, 0.55, 0.85), 120, true)


func _luce(c: Color) -> StandardMaterial3D:
	var k := "l" + c.to_html()
	if not _mat_cache.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 0.9
		_mat_cache[k] = m
	return _mat_cache[k]


func _blocco(dim: Vector3, pos: Vector3, mat: Material, mesh: Mesh = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	if mesh == null:
		var b := BoxMesh.new()
		b.size = dim
		mesh = b
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	_mondo.add_child(m)
	return m


func _cil(r_basso: float, r_alto: float, alto: float, pos: Vector3, mat: Material, lati := 16) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.bottom_radius = r_basso
	c.top_radius = r_alto
	c.height = alto
	c.radial_segments = lati
	return _blocco(Vector3.ZERO, pos + Vector3(0, alto / 2.0, 0), mat, c)


## Duel: torri slanciate color osso coi cappelli viola; Nummos: cupole viola con fasce d'oro;
## Fagan: ziggurat di arenaria a gradoni.
func _edificio(razza: String, p: Vector3, rng: RandomNumberGenerator) -> void:
	match razza:
		"nummos":
			var r := rng.randf_range(1.4, 2.6)
			var sf := SphereMesh.new()
			sf.radius = r
			sf.height = r * 2.0
			_blocco(Vector3.ZERO, p, _opaco(Color(0.52, 0.36, 0.52)), sf)
			var fascia := TorusMesh.new()
			fascia.inner_radius = r * 0.98
			fascia.outer_radius = r * 1.06
			var fb := _blocco(Vector3.ZERO, p + Vector3(0, r * 0.35, 0), _opaco(Color(0.78, 0.6, 0.25)), fascia)
			fb.scale = Vector3(1, 0.4, 1)
			_cil(0.08, 0.0, 1.6, p + Vector3(0, r * 0.95, 0), _opaco(Color(0.78, 0.6, 0.25)), 6)
		"fagan":
			var lato := rng.randf_range(3.0, 4.4)
			var y := 0.0
			for k in 3:
				var h := 1.1
				_blocco(Vector3(lato, h, lato), p + Vector3(0, y + h / 2.0, 0), _opaco(Color(0.74, 0.56, 0.36).darkened(k * 0.06)))
				y += h
				lato *= 0.7
			_blocco(Vector3(0.6, 0.9, 0.2), p + Vector3(0, 0.45, 2.0 * 0.5 + 0.9), _opaco(Color(0.15, 0.1, 0.08)))
		_:
			var h := rng.randf_range(3.5, 7.5)
			var r := rng.randf_range(0.55, 0.95)
			_cil(r * 1.15, r, h, p, _opaco(Color(0.86, 0.8, 0.68)))
			_cil(r * 1.35, 0.0, h * 0.35, p + Vector3(0, h, 0), _opaco(Color(0.48, 0.32, 0.5)), 8)
			for k in 3:
				_blocco(Vector3(0.25, 0.45, 0.06), p + Vector3(0, h * (0.35 + k * 0.2), r), _opaco(Color(0.2, 0.14, 0.1)))


func _taverna(rng: RandomNumberGenerator) -> void:
	var legno := _opaco(Color(0.45, 0.3, 0.18))
	_blocco(Vector3(7.0, 2.4, 2.6), Vector3(1.0, 1.2, -5.6), _opaco(Color(0.7, 0.55, 0.38)))
	var tenda := _blocco(Vector3(7.4, 0.08, 1.6), Vector3(1.0, 2.3, -3.9), _opaco(Color(0.62, 0.22, 0.16)))
	tenda.rotation.x = deg_to_rad(-14)
	for x in [-2.0, 4.0]:
		_cil(0.06, 0.06, 2.3, Vector3(x, 0, -3.2), legno, 6)
	for k in 3:
		var c := Vector3(-1.5 + k * 2.6, 0, -2.2 + (k % 2) * 0.5)
		_cil(0.55, 0.55, 0.06, c + Vector3(0, 0.8, 0), legno)
		_cil(0.1, 0.1, 0.8, c, legno, 8)
		for a in 3:
			var ang := a * TAU / 3.0
			_cil(0.2, 0.2, 0.45, c + Vector3(cos(ang) * 0.95, 0, sin(ang) * 0.95), legno, 8)
	for k in 4:
		_cil(0.32, 0.36, 0.8, Vector3(5.2 + (k % 2) * 0.7, 0, -4.4 + (k / 2) * 0.7), _opaco(Color(0.5, 0.34, 0.2)), 12)
	for x in [-2.6, 1.0, 4.6]:
		_cil(0.04, 0.04, 2.0, Vector3(x, 0, -1.2), _opaco(Color(0.2, 0.18, 0.16)), 6)
		var lan := SphereMesh.new()
		lan.radius = 0.16
		lan.height = 0.32
		_blocco(Vector3.ZERO, Vector3(x, 2.05, -1.2), _luce(Color(1.0, 0.65, 0.3)), lan)


func _insulae(razza: String, rng: RandomNumberGenerator) -> void:
	var muro := _opaco(Color(0.78, 0.68, 0.54) if razza != "nummos" else Color(0.6, 0.46, 0.58))
	var buio := _opaco(Color(0.12, 0.09, 0.08))
	for b in 3:
		var piani := rng.randi_range(3, 5)
		var x := -3.5 + b * 4.2
		var z := -5.2 - (b % 2) * 1.2
		_blocco(Vector3(3.2, piani * 1.1, 2.4), Vector3(x, piani * 0.55, z), muro)
		for pz in piani:
			for f in 3:
				_blocco(Vector3(0.42, 0.55, 0.06), Vector3(x - 1.0 + f * 1.0, 0.6 + pz * 1.1, z + 1.22), buio)
		_blocco(Vector3(3.5, 0.15, 2.7), Vector3(x, piani * 1.1 + 0.07, z), _opaco(Color(0.48, 0.32, 0.5)))


func _guarnigione(rng: RandomNumberGenerator) -> void:
	var muro := _opaco(Color(0.5, 0.42, 0.34))
	for x in [-6.0, -3.6, 4.0, 6.4]:
		_blocco(Vector3(2.4, 2.6, 0.8), Vector3(x, 1.3, -5.4), muro)
		for k in 3:
			_blocco(Vector3(0.45, 0.45, 0.8), Vector3(x - 0.8 + k * 0.8, 2.8, -5.4), muro)
	for x in [-7.6, 8.0]:
		_cil(1.1, 1.0, 4.2, Vector3(x, 0, -5.4), muro, 12)
		_cil(1.3, 0.0, 1.4, Vector3(x, 4.2, -5.4), _opaco(Color(0.55, 0.2, 0.16)), 12)
	for x in [-5.0, 5.2]:
		_blocco(Vector3(0.9, 1.6, 0.05), Vector3(x, 1.7, -4.95), _opaco(Color(0.62, 0.16, 0.14)))
	_blocco(Vector3(1.8, 1.2, 0.3), Vector3(0.4, 0.6, -4.2), _opaco(Color(0.35, 0.25, 0.16)))


func _palazzo(rng: RandomNumberGenerator) -> void:
	var marmo := _opaco(Color(0.86, 0.82, 0.74))
	var oro := _opaco(Color(0.82, 0.64, 0.26))
	for k in 3:
		_blocco(Vector3(13.0 - k * 1.2, 0.3, 4.6 - k * 0.5), Vector3(0.5, 0.15 + k * 0.3, -6.4 - k * 0.2), marmo)
	for k in 7:
		_cil(0.28, 0.24, 3.4, Vector3(-4.3 + k * 1.6, 0.9, -5.0), marmo, 12)
	_blocco(Vector3(11.4, 0.6, 1.2), Vector3(0.5, 4.6, -5.0), marmo)
	_blocco(Vector3(10.0, 3.6, 3.2), Vector3(0.5, 2.7, -7.2), _opaco(Color(0.78, 0.72, 0.62)))
	var cup := SphereMesh.new()
	cup.radius = 2.4
	cup.height = 4.8
	_blocco(Vector3.ZERO, Vector3(0.5, 4.5, -7.2), _opaco(Color(0.5, 0.34, 0.52)), cup)
	_cil(0.1, 0.0, 1.8, Vector3(0.5, 6.8, -7.2), oro, 6)
	for x in [-4.6, 5.6]:
		_blocco(Vector3(0.9, 2.2, 0.05), Vector3(x, 2.9, -4.5), _opaco(Color(0.75, 0.56, 0.2)))


func _opaco(c: Color) -> StandardMaterial3D:
	var k := "o" + c.to_html()
	if not _mat_cache.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.85
		_mat_cache[k] = m
	return _mat_cache[k]


func _cielo(amb: Array) -> Texture2D:
	var w := 1024
	var h := 512
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var alto: Color = amb[2]
	var oriz: Color = amb[3]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(tipo)
	for y in h:
		var t := clampf(float(y) / (h * 0.5), 0.0, 1.0)
		var c := alto.lerp(oriz, pow(t, 1.6)) if y < h / 2 else oriz.darkened(0.25)
		for x in w:
			img.set_pixel(x, y, c)
	if float(amb[4]) == 0.0:
		# senza atmosfera: stelle e il pianeta madre all'orizzonte
		for _i in 900:
			var v := rng.randf_range(0.3, 0.9)
			img.set_pixel(rng.randi_range(0, w - 1), rng.randi_range(0, int(h * 0.48)), Color(v, v, v))
		_disco(img, Vector2(w * 0.62, h * 0.30), 46.0, Color(0.55, 0.6, 0.75), Color(0.25, 0.28, 0.4))
	elif tipo in ["G", "H"]:
		# giganti gassosi: bande di nubi
		for y in int(h * 0.5):
			var b := sin(y * 0.11) * 0.06 + sin(y * 0.031) * 0.05
			for x in w:
				img.set_pixel(x, y, img.get_pixel(x, y).lightened(b) if b > 0 else img.get_pixel(x, y).darkened(-b))
	else:
		_disco(img, Vector2(w * 0.3, h * 0.2), 18.0, Color(1.0, 0.97, 0.88), Color(1.0, 0.9, 0.7))
	return ImageTexture.create_from_image(img)


static func _disco(img: Image, c: Vector2, r: float, luce: Color, ombra: Color) -> void:
	for y in range(int(c.y - r), int(c.y + r) + 1):
		for x in range(int(c.x - r), int(c.x + r) + 1):
			var d := Vector2(x, y).distance_to(c)
			if d <= r and x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
				var t := clampf((x - c.x + r * 0.4) / (r * 1.6), 0.0, 1.0)
				img.set_pixel(x, y, ombra.lerp(luce, t))


func _shader_suolo() -> Shader:
	var s := Shader.new()
	s.code = """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 chiaro : source_color;
uniform vec4 scuro : source_color;
uniform float seme = 0.0;
varying vec3 mondo;
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seme) * 43758.5453); }
float rumore(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { float v = 0.0; float a = 0.5; for (int k = 0; k < 5; k++) { v += a * rumore(p); p *= 2.03; a *= 0.5; } return v; }
void vertex() {
	mondo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float lontano = smoothstep(9.0, 26.0, length(mondo.xz));
	VERTEX.y += (fbm(mondo.xz * 0.12) - 0.4) * 3.5 * lontano;
}
void fragment() {
	float n = fbm(mondo.xz * 0.35);
	float m = fbm(mondo.xz * 2.2);
	ALBEDO = mix(scuro.rgb, chiaro.rgb, smoothstep(0.25, 0.75, n)) * (0.85 + 0.25 * m);
	ROUGHNESS = 0.95;
}
"""
	return s


## Oggetti della zona di atterraggio (gioco avanzato) o qualche roccia.
func _oggetti_zona(amb: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(_chiave_scena)
	var roccia := _opaco((amb[1] as Color).darkened(0.15))
	match zona:
		"piramide":
			var pir := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.0
			cm.bottom_radius = 4.2
			cm.height = 3.6
			cm.radial_segments = 4
			cm.rings = 1
			pir.mesh = cm
			pir.material_override = _opaco(Color("b49a6a"))
			pir.position = Vector3(5.5, 1.8, -9.5)
			pir.rotation.y = PI / 4
			_mondo.add_child(pir)
		"villaggio":
			for k in 6:
				var casa := Node3D.new()
				var corpo := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(1.0, 0.8, 1.0)
				corpo.mesh = bm
				corpo.material_override = _opaco(Color("8b7a5e"))
				corpo.position.y = 0.4
				casa.add_child(corpo)
				var tetto := MeshInstance3D.new()
				var tm := CylinderMesh.new()
				tm.top_radius = 0.0
				tm.bottom_radius = 0.85
				tm.height = 0.7
				tm.radial_segments = 6
				tetto.mesh = tm
				tetto.material_override = _opaco(Color("6d4a32"))
				tetto.position.y = 1.15
				casa.add_child(tetto)
				casa.position = Vector3(4.0 + (k % 3) * 1.8, 0, -5.5 - (k / 3) * 1.9)
				_mondo.add_child(casa)
		"foresta", "palude":
			for k in 26:
				var albero := MeshInstance3D.new()
				var cm2 := CylinderMesh.new()
				cm2.top_radius = 0.0
				cm2.bottom_radius = rng.randf_range(0.35, 0.6)
				cm2.height = rng.randf_range(1.4, 2.6) * (0.6 if zona == "palude" else 1.0)
				albero.mesh = cm2
				albero.material_override = _opaco(Color("2f5a2c") if zona == "foresta" else Color("4d5a2a"))
				albero.position = Vector3(rng.randf_range(-11, 11), cm2.height / 2.0, rng.randf_range(-11, -4.5))
				_mondo.add_child(albero)
			if zona == "palude":
				_specchio(Color(0.2, 0.28, 0.18, 0.85), Vector3(5, 0.03, 4.5), Vector2(7, 4))
		"acqua":
			_specchio(Color(0.18, 0.35, 0.55, 0.85), Vector3(6.5, 0.04, 0), Vector2(9, 14))
		"ghiaccio":
			for k in 16:
				var cr := MeshInstance3D.new()
				var pm := PrismMesh.new()
				pm.size = Vector3(rng.randf_range(0.4, 0.9), rng.randf_range(0.8, 2.2), 0.5)
				cr.mesh = pm
				var m := StandardMaterial3D.new()
				m.albedo_color = Color(0.82, 0.9, 1.0, 0.85)
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.roughness = 0.2
				cr.material_override = m
				cr.position = Vector3(rng.randf_range(-11, 11), pm.size.y / 2.0, rng.randf_range(-11, -4.5))
				cr.rotation.y = rng.randf_range(0, PI)
				_mondo.add_child(cr)
	# rocce sparse ai margini
	for k in 18:
		var r := MeshInstance3D.new()
		var sp := SphereMesh.new()
		var raggio := rng.randf_range(0.2, 0.7)
		sp.radius = raggio
		sp.height = raggio * 1.1
		sp.radial_segments = 7
		sp.rings = 4
		r.mesh = sp
		r.material_override = roccia
		var ang := rng.randf_range(0, TAU)
		var dist := rng.randf_range(8.5, 14.0)
		r.position = Vector3(cos(ang) * dist, raggio * 0.25, sin(ang) * dist * 0.8)
		_mondo.add_child(r)


func _specchio(c: Color, pos: Vector3, dim: Vector2) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = dim
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.1
	m.metallic = 0.3
	mi.material_override = m
	mi.position = pos
	_mondo.add_child(mi)


# ------------------------------------------------------------- Equipaggi
## Un modello 3D (Meshy) alto `alto` sulla sua basetta; resta fermo con il suo orientamento.
## Restituisce null se il modello non c'e'. Il largo e' messo nel meta "largo".



func _figura_3d(percorso: String, alto: float, colore_base: Color, ferito := false, anim := "") -> Node3D:
	if not ResourceLoader.exists(percorso):
		return null
	if not _modelli.has(percorso):
		_modelli[percorso] = load(percorso)
	var scena: PackedScene = _modelli[percorso]
	if scena == null:
		return null
	var n := Node3D.new()
	var m: Node3D = scena.instantiate()
	n.add_child(m)
	_anima(m, anim)
	var aabb := _aabb_di(m, Transform3D.IDENTITY)
	if aabb.size.y <= 0.001:
		return null
	var k := alto / aabb.size.y
	m.scale = Vector3.ONE * k
	m.position = Vector3(-aabb.get_center().x * k, -aabb.position.y * k + 0.07, -aabb.get_center().z * k)
	var largo := maxf(aabb.size.x, aabb.size.z) * k
	var scheletri := m.find_children("*", "Skeleton3D", true, false)
	if not scheletri.is_empty():
		# figura Mixamo: la mesh misura la posa a T e non sta dove la mette lo scheletro,
		# quindi si centra sulle anche e si posa sul piede piu' basso, dalle ossa a riposo
		var sk: Skeleton3D = scheletri[0]
		var t := Transform3D.IDENTITY
		var nodo: Node = sk
		while nodo != m and nodo is Node3D:
			t = (nodo as Node3D).transform * t
			nodo = nodo.get_parent()
		# l'animazione di Mixamo sposta le anche rispetto al riposo: se ne tiene conto
		var spinta := Vector3.ZERO
		for ap in m.find_children("*", "AnimationPlayer", true, false):
			for nome in (ap as AnimationPlayer).get_animation_list():
				if str(nome).begins_with("vii/"):
					continue
				var a := (ap as AnimationPlayer).get_animation(nome)
				for tr in a.get_track_count():
					if a.track_get_type(tr) == Animation.TYPE_POSITION_3D and str(a.track_get_path(tr)).ends_with(sk.get_bone_name(0)):
						spinta = a.position_track_interpolate(tr, 0.0) - sk.get_bone_rest(0).origin
				break
		var anche := t * (sk.get_bone_global_rest(0).origin + spinta)
		var giu := INF
		var su := -INF
		for b in sk.get_bone_count():
			var y := (t * (sk.get_bone_global_rest(b).origin + spinta)).y
			giu = minf(giu, y)
			su = maxf(su, y)
		k = alto / maxf((su - giu) * 1.06, 0.001)
		m.scale = Vector3.ONE * k
		m.position = Vector3(-anche.x * k, -giu * k + 0.07, -anche.z * k)
		largo = alto * 0.5
	var basetta := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = clampf(largo * 0.42, 0.3, 2.6)
	cm.bottom_radius = cm.top_radius + 0.04
	cm.height = 0.07
	basetta.mesh = cm
	basetta.material_override = _opaco(colore_base.lerp(Color("d0402c"), 0.5) if ferito else colore_base)
	basetta.position.y = 0.035
	basetta.visible = false  # niente basette da miniatura: le figure stanno sul terreno
	n.add_child(basetta)
	n.set_meta("largo", largo)
	return n


## Le animazioni Mixamo del legionario (tools/estrai_animazioni.gd): ferma col fucile, spara, seduto,
## pilota, colpito, morte, mira. Una libreria sola, condivisa da tutte le figure.
const ANIMAZIONI := ["fermo", "spara", "seduto", "pilota", "colpito", "morte", "mira"]
static var _libreria_anim: AnimationLibrary = null


static func libreria_anim() -> AnimationLibrary:
	if _libreria_anim == null:
		_libreria_anim = AnimationLibrary.new()
		for a in ANIMAZIONI:
			var r := load("res://modelli/animazioni/%s.res" % a) as Animation
			if r != null:
				r = r.duplicate()
				r.loop_mode = Animation.LOOP_NONE if a in ["morte", "colpito"] else Animation.LOOP_LINEAR
				_libreria_anim.add_animation(a, r)
	return _libreria_anim


## Le figure animate con Mixamo (legionario, Princeps Robur): l'animazione in ciclo (quella del
## modello, oppure una della libreria), partita da un punto a caso perche' gli uomini dello stesso
## Equipaggio non si muovano all'unisono.
func _anima(m: Node, quale := "") -> void:
	var ap: AnimationPlayer = null
	for c in m.find_children("*", "AnimationPlayer", true, false):
		ap = c
		break
	if ap == null or ap.get_animation_list().is_empty():
		return
	var nome: String = ap.get_animation_list()[0]
	if quale != "":
		if not ap.has_animation_library("vii"):
			ap.add_animation_library("vii", libreria_anim())
		if ap.has_animation("vii/" + quale):
			nome = "vii/" + quale
	var a := ap.get_animation(nome)
	if not nome.begins_with("vii/"):
		a.loop_mode = Animation.LOOP_LINEAR
	ap.play(nome)
	ap.seek(randf() * a.length, true)
	ap.speed_scale = randf_range(0.85, 1.1)


## Fa eseguire a tutte le figure di una pedina un'animazione della libreria (sparare, morire).
func _recita(pedina: Node, quale: String, poi := "") -> void:
	for ap in pedina.find_children("*", "AnimationPlayer", true, false):
		var p := ap as AnimationPlayer
		if not p.has_animation("vii/" + quale) or p.current_animation in ["vii/seduto", "vii/pilota"]:
			continue
		p.play("vii/" + quale, 0.2)
		if poi != "" and p.has_animation("vii/" + poi):
			p.queue("vii/" + poi)


# ---------------------------------------------------------- armi in mano
## Le armi individuali (00/6 HO-12, 00/7 ZIP-3, 00/8 SIL-4, modelli Meshy dalle tavole) seguono la
## mano destra del legionario e puntano verso la sinistra, che nelle pose da fucile regge la canna.
var _armati: Array = []


func _arma_in_mano(fig: Node3D, arma: String) -> void:
	var percorso := "res://modelli/armi/%s.glb" % arma
	if not ResourceLoader.exists(percorso):
		return
	var sks := fig.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		return
	var sk: Skeleton3D = sks[0]
	var dx := sk.find_bone("mixamorig_RightHand")
	var sx := sk.find_bone("mixamorig_LeftHand")
	if dx < 0 or sx < 0:
		return
	if not _modelli.has(percorso):
		_modelli[percorso] = load(percorso)
	var arma_n: Node3D = (_modelli[percorso] as PackedScene).instantiate()
	arma_n.name = "Arma"
	fig.add_child(arma_n)
	_armati.append([sk, dx, sx, arma_n, sk.find_bone("mixamorig_Head"), sk.find_bone("mixamorig_LeftFoot"), 0.42 if arma == "sil4" else 0.62])


func _process(_delta: float) -> void:
	for k in range(_armati.size() - 1, -1, -1):
		var e: Array = _armati[k]
		if not is_instance_valid(e[0]) or not is_instance_valid(e[3]) or not (e[0] as Node3D).is_inside_tree():
			if not is_instance_valid(e[0]) or not is_instance_valid(e[3]):
				_armati.remove_at(k)
			continue
		var sk: Skeleton3D = e[0]
		var g := sk.global_transform
		var mano := g * sk.get_bone_global_pose(e[1]).origin
		var altra := g * sk.get_bone_global_pose(e[2]).origin
		var dir := altra - mano
		if dir.length() < 0.0001:
			continue
		# lunga circa mezza figura: dalla testa al piede
		var alto := (g * sk.get_bone_global_pose(e[4]).origin).distance_to(g * sk.get_bone_global_pose(e[5]).origin) if e[4] >= 0 and e[5] >= 0 else 1.0
		var s := alto * float(e[6]) / 1.9  # la SIL-4 e' tozza: piu' corta delle altre
		var x := -dir.normalized()  # i modelli delle armi hanno la canna lungo -X
		var z := x.cross(Vector3.UP).normalized()
		if z.length() < 0.5:
			z = Vector3.FORWARD
		var y := z.cross(x).normalized()
		var b := Basis(x, y, z).scaled(Vector3.ONE * s)
		# l'impugnatura sta verso il calcio (+X) e sotto il corpo dell'arma
		(e[3] as Node3D).global_transform = Transform3D(b, mano - b * Vector3(0.42, -0.22, 0))


func _aabb_di(n: Node, x: Transform3D) -> AABB:
	var out := AABB()
	var vuoto := true
	var xn := x * (n as Node3D).transform if n is Node3D else x
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		out = xn * (n as MeshInstance3D).get_aabb()
		vuoto = false
	for c in n.get_children():
		var b := _aabb_di(c, xn)
		if b.size != Vector3.ZERO:
			out = b if vuoto else out.merge(b)
			vuoto = false
	return out


## Uno stendee: la figura scontornata su cartoncino, in piedi su una basetta di plastica.
## Resta fermo con il suo orientamento (non si gira verso la camera).
func _figura(tex: Texture2D, alto: float, colore_base: Color, tinta := Color.WHITE) -> Node3D:
	var n := Node3D.new()
	var largo := alto * 0.6
	if tex:
		var aspetto := float(tex.get_width()) / float(tex.get_height())
		largo = alto * aspetto
	var carta := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(largo, alto)
	carta.mesh = qm
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = tinta
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.9
	carta.material_override = m
	carta.position.y = alto / 2.0 + 0.05
	n.add_child(carta)
	var basetta := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(clampf(largo * 0.55, 0.25, 1.6), 0.07, clampf(alto * 0.16, 0.18, 0.6))
	basetta.mesh = bm
	basetta.material_override = _opaco(colore_base)
	basetta.position.y = 0.035
	basetta.visible = false  # niente basette da miniatura: le figure stanno sul terreno
	n.add_child(basetta)
	return n


## arma: l'arma del modulo di trasporto dell'Equipaggio ("zip3", "ho12", "sil4" o "" senza modulo).
## Con il modulo a terra l'Equipaggio viaggia sulla navetta armata; a bordo la navetta vuota gli e' accanto.
func _pedina_equipaggio(i: int, uomini: int, arma := "", giu := false, scesi := Vector3(3.0, 0, 0)) -> Node3D:
	# la pedina e' la navetta dell'Equipaggio: chi non e' sbarcato ci sta seduto dentro, chi e' sbarcato
	# sta a piedi davanti (scesi, nelle coordinate della pedina), rivolto verso le creature (+X)
	var n := Node3D.new()
	var colore: Color = COLORI_EQ[i % COLORI_EQ.size()]
	var base := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.5
	cm.bottom_radius = 0.53
	cm.height = 0.05
	base.mesh = cm
	base.material_override = _opaco(colore.darkened(0.35))
	base.scale = Vector3(LUNGA_NAVETTA * 1.1, 1, LUNGA_NAVETTA * 0.62)
	base.position.y = 0.025
	base.visible = false  # niente basetta: la navetta galleggia sul suo cuscino d'aria
	n.add_child(base)
	var anello := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.53
	tm.outer_radius = 0.58
	anello.mesh = tm
	anello.material_override = _piatto(GIALLO)
	anello.scale = Vector3(LUNGA_NAVETTA * 1.1, 0.3, LUNGA_NAVETTA * 0.62)
	anello.position.y = 0.04
	anello.name = "Scelta"
	anello.visible = false
	n.add_child(anello)
	var nav := _nave_modulo("navetta_vuota", "")
	nav.name = "Navetta"
	n.add_child(nav)
	var gruppo := Node3D.new()
	gruppo.name = "Gruppo"
	n.add_child(gruppo)
	if giu:
		gruppo.position = scesi
	if droide and uomini > 0:
		var dr := _figura_3d("res://modelli/figure/droide.glb", ALTO_LEGIONARIO * 1.15, Color("2a2a2e"))
		if dr != null:
			dr.get_child(1).visible = false
		else:
			dr = _figura(Grafica.texture("sagome", "droide"), ALTO_LEGIONARIO * 1.15, Color("2a2a2e"))
		dr.rotation.y = PI / 2.0
		dr.name = "U0"
		if giu:
			dr.position = Vector3(0, 0.05, 0)
			gruppo.add_child(dr)
		else:
			dr.scale = Vector3.ONE * 0.8
			dr.position = Vector3(0.2, 0.25, 0)
			nav.add_child(dr)
		uomini = 0
	var posti := [Vector3(0.0, 0.05, 0.0), Vector3(-0.3, 0.05, -0.42), Vector3(-0.3, 0.05, 0.42)]
	for k in mini(uomini, 3):
		var a_piedi := giu
		var l := _figura_3d("res://modelli/figure/legionario.glb", ALTO_LEGIONARIO, Color("2a2a2e"), false,
			("fermo" if arma != "" else "") if a_piedi else ("pilota" if k == 0 else "seduto"))
		if l == null:
			l = _figura(Grafica.texture("sagome", "legionario"), ALTO_LEGIONARIO, Color("2a2a2e"))
		else:
			l.get_child(1).visible = false
		l.scale = Vector3.ONE * 0.8
		l.rotation.y = PI / 2.0  # tutti rivolti verso le creature, a destra
		l.name = "U%d" % k
		if a_piedi:
			l.position = posti[k]
			gruppo.add_child(l)
		else:
			l.position = SEDILI[k]
			nav.add_child(l)
		if arma != "" and (a_piedi or k > 0):
			_arma_in_mano(l, arma)
	var et := Label3D.new()
	et.text = "DROIDE" if droide else "E%d  %d" % [i + 1, uomini]
	et.font = font
	et.font_size = 64
	et.pixel_size = 0.006
	et.outline_size = 10
	et.outline_modulate = Color(0, 0, 0, 0.85)
	et.modulate = colore.lightened(0.35)  # il colore dell'Equipaggio, senza basetta, sta nel nome
	et.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	et.rotation_degrees = Vector3(-90, 0, 0)
	et.position = Vector3(-0.3, 0.06, LUNGA_NAVETTA * 0.36)
	et.name = "Nome"
	n.add_child(et)
	n.scale = Vector3.ONE * 1.4
	n.set_meta("scelta", "e%d" % i)
	n.add_to_group("sceglibili_%d" % get_instance_id())
	return n


## La navetta del modulo di trasporto (Meshy), lunga quanto la basetta, con il muso verso il campo
## e l'arma individuale montata sul dorso: ZIP-3 (00/7) laser, HO-12 (00/6) ad aria, SIL-4 (00/8) ai siliconi.
func _nave_modulo(modello: String, arma: String) -> Node3D:
	var perno := Node3D.new()
	var corpo := _istanza("navi/" + modello, LUNGA_NAVETTA)
	corpo.position.y = LUNGA_NAVETTA * 0.16 + 0.1  # meta' altezza della navetta piu' un palmo: e' un hovercraft
	corpo.rotation.y = PI  # i modelli hanno il muso lungo -X: lo si gira verso gli alieni (+X)
	perno.add_child(corpo)
	if arma == "":
		return perno
	var torretta := _arma_modulo(arma)
	torretta.position = Vector3(0.45, 0.72, 0)
	torretta.scale = Vector3.ONE * 1.5
	torretta.rotation.y = PI  # le canne seguono il muso
	perno.add_child(torretta)
	return perno


func _arma_modulo(arma: String) -> Node3D:
	var t := Node3D.new()
	var crema := _opaco(Color("e9dcb8"))
	var ottone := _opaco(Color("c9a227"))
	var scuro := _opaco(Color("2c2e33"))
	var zoccolo := MeshInstance3D.new()
	var zc := CylinderMesh.new()
	zc.top_radius = 0.07
	zc.bottom_radius = 0.09
	zc.height = 0.06
	zoccolo.mesh = zc
	zoccolo.material_override = _opaco(Color("1f5f6b"))
	t.add_child(zoccolo)
	var canne: Array = []
	match arma:
		"ho12":  # canna grossa e corta, due bombole di compressione ai lati
			canne = [[Vector3.ZERO, 0.045, 0.34, scuro]]
			for z in [-0.08, 0.08]:
				var b := MeshInstance3D.new()
				var cp := CapsuleMesh.new()
				cp.radius = 0.035
				cp.height = 0.2
				b.mesh = cp
				b.material_override = crema
				b.rotation.z = PI / 2.0
				b.position = Vector3(0.06, 0.05, z)
				t.add_child(b)
		"sil4":  # tre canne parallele e il serbatoio di silicio violetto
			for d in [Vector3(0, 0.07, 0), Vector3(0, 0.02, -0.04), Vector3(0, 0.02, 0.04)]:
				canne.append([d, 0.014, 0.3, ottone])
			var cr := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.05
			sm.height = 0.1
			cr.mesh = sm
			var mv := StandardMaterial3D.new()
			mv.albedo_color = Color("a77bd6")
			mv.emission_enabled = true
			mv.emission = Color("7a4fb0")
			mv.emission_energy_multiplier = 0.6
			cr.material_override = mv
			cr.position = Vector3(0.1, 0.05, 0)
			t.add_child(cr)
		_:  # zip3: canna laser lunga e sottile con anelli di ottone e la punta rossa
			canne = [[Vector3(0, 0.04, 0), 0.02, 0.46, crema]]
			for x in [-0.08, -0.16, -0.24]:
				var an := MeshInstance3D.new()
				var tm := TorusMesh.new()
				tm.inner_radius = 0.02
				tm.outer_radius = 0.034
				an.mesh = tm
				an.material_override = ottone
				an.rotation.z = PI / 2.0
				an.position = Vector3(x, 0.04, 0)
				t.add_child(an)
			var punta := MeshInstance3D.new()
			var ps := SphereMesh.new()
			ps.radius = 0.022
			ps.height = 0.044
			punta.mesh = ps
			punta.material_override = _piatto(Color("e0452f"))
			punta.position = Vector3(-0.3, 0.04, 0)
			t.add_child(punta)
	for c in canne:
		var cn := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = c[1]
		cy.bottom_radius = c[1] * 1.15
		cy.height = c[2]
		cn.mesh = cy
		cn.material_override = c[3]
		cn.rotation.z = PI / 2.0  # canna orizzontale, verso -X locale (il muso)
		cn.position = (c[0] as Vector3) + Vector3(-c[2] * 0.4, 0.04 if (c[0] as Vector3) == Vector3.ZERO else 0.0, 0)
		t.add_child(cn)
	return t


func _pedine_equipaggi(q: Dictionary, v: Dictionary, scelti: Array) -> void:
	# il Princeps PSI o Robur imbarcato, in piedi dietro le navette
	var us: String = str(q.get("us", {}).get("tipo", ""))
	var vecchio_us: Node3D = _pedine.get("us")
	if str(_prima.get("us", "")) != us:
		if vecchio_us:
			vecchio_us.queue_free()
			_pedine.erase("us")
		if us in ["psi", "robur"]:
			var f := _figura_3d("res://modelli/figure/princeps_%s.glb" % us, ALTO_LEGIONARIO * 1.4 * (0.95 if us == "robur" else 0.85), Color("c9a227"))
			if f:
				if us == "psi":
					f.get_child(1).scale = Vector3(0.45, 1, 0.45)  # il PSI e' ancora in posa a T
				f.position = Vector3(-11.4, 0.0, 0.4)
				f.rotation.y = PI / 2.0
				_mondo.add_child(f)
				_pedine["us"] = f
		_prima["us"] = us
	var e: Array = q.nave.get("e", [])
	for i in e.size():
		var chiave := "e%d" % i
		var uomini := int(e[i])
		var giu: bool = v.a_terra.has(i)
		# le navette in due colonne sfalsate a sinistra; chi sbarca si mette davanti, verso le creature
		var col := i % 2
		var riga := i / 2
		var meta := Vector3(-8.6 + col * 4.2, 0, -3.2 + riga * 3.2 + col * 1.6)
		var scesi := Vector3((-1.4 + col * 1.2 - meta.x) / 1.4, 0, 0)
		var n: Node3D = _pedine.get(chiave)
		var prima: Dictionary = _prima.get(chiave, {})
		var arma: String = str(q.nave.get("moduli", [])[i]) if i < q.nave.get("moduli", []).size() else ""
		if n == null or int(prima.get("uomini", uomini)) != uomini or bool(prima.get("giu", giu)) != giu:
			var vecchia := n
			n = _pedina_equipaggio(i, uomini, arma, giu, scesi)
			n.position = meta
			_mondo.add_child(n)
			_pedine[chiave] = n
			if vecchia and int(prima.get("uomini", uomini)) != uomini:
				_cade(vecchia, n, uomini)
			elif vecchia:
				vecchia.queue_free()
				if giu:
					# lo sbarco: gli uomini escono dalla navetta e avanzano fino al loro posto
					var gr: Node3D = n.get_node("Gruppo")
					gr.position = Vector3(0.6, 0, 0)
					create_tween().tween_property(gr, "position", scesi, 1.0).set_trans(Tween.TRANS_SINE)
		if uomini <= 0:
			n.visible = false
		n.get_node("Scelta").visible = scelti.has(i)
		_prima[chiave] = {"uomini": uomini, "giu": giu}


## Un Equipaggio che perde uomini: arriva il colpo (dopo la carica delle creature), chi muore cade
## con l'animazione di morte, i sopravvissuti restano nella nuova pedina.
func _cade(vecchia: Node3D, nuova: Node3D, restano: int) -> void:
	var persi := 0
	for f in vecchia.find_children("U*", "Node3D", true, false):
		if int(str(f.name).substr(1)) >= restano:
			persi += 1
	if _ritardo_eq > 0.0:
		nuova.visible = false
	var tw := create_tween()
	tw.tween_interval(_ritardo_eq)
	tw.tween_callback(func():
		if not is_instance_valid(vecchia):
			return
		if is_instance_valid(nuova):
			nuova.visible = true
		for c in vecchia.get_children():
			if c.name != "Gruppo" and c.name != "Navetta":
				c.visible = false
		for f in vecchia.find_children("U*", "Node3D", true, false):
			if int(str(f.name).substr(1)) < restano:
				f.visible = false
			else:
				_recita(f, "morte")
		var nv := vecchia.get_node_or_null("Navetta")
		if nv:
			for c in nv.get_children():
				if not str(c.name).begins_with("U"):
					c.visible = false)
	tw.tween_interval(2.3)
	tw.tween_property(vecchia, "scale", Vector3(0.01, 0.01, 0.01), 0.4)
	tw.tween_callback(vecchia.queue_free)
	if persi > 0:
		var et := _etichetta("-%d" % persi, vecchia.position + Vector3(0, 2.2, 0), Color("ff6a50"), 90)
		et.visible = false
		var t2 := create_tween()
		t2.tween_interval(_ritardo_eq)
		t2.tween_callback(func(): et.visible = true)
		t2.tween_interval(1.6)
		t2.tween_callback(et.queue_free)


# ----------------------------------------------------------------- alieni
func _stendee(id: String, ostile: bool, ferito: bool) -> Node3D:
	var tex := Grafica.texture("sagome", id)
	if tex == null:
		tex = Grafica.texture("creature", id)
	# la stessa proporzione con il legionario che c'e' sulla tavola della creatura
	if _scala.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://dati/scala.json"))
		_scala = d if d is Dictionary else {"_": 1}
	var alto := ALTO_LEGIONARIO * 1.4 * clampf(float(_scala.get(id, 1.5)), 0.2, 6.0)  # 1.4 = scala delle pedine degli Equipaggi
	var n := _figura_3d("res://modelli/creature/%s.glb" % id, alto, Color("a83a2c") if ostile else Color("3d8a49"), ferito)
	if n == null:
		n = _figura(tex, alto, Color("a83a2c") if ostile else Color("3d8a49"), Color(1, 0.72, 0.68) if ferito else Color.WHITE)
		n.set_meta("largo", alto * (float(tex.get_width()) / tex.get_height() if tex else 0.7))
		n.set_meta("piatta", true)
	n.set_meta("scelta", "a")
	n.add_to_group("sceglibili_%d" % get_instance_id())
	return n


func _pedine_alieni(p: Partita, pi: Dictionary, inc: Dictionary, cid_forzato := "") -> void:
	var cid := cid_forzato if cid_forzato != "" else Viste.id_illustrazione(pi)
	var alieni: Array = inc.get("alieni", [])
	var ostili: bool = inc.get("ostili", false)
	var mostrati := mini(alieni.size(), 8)
	var prima_n := int(_prima.get("n_alieni", -1))
	var campione := _stendee(cid, ostili, false)
	var passo := clampf(float(campione.get_meta("largo", 2.0)) * 0.9, 0.9, 5.0)
	campione.free()
	# chi non c'e' piu' cade, quando lo raggiungono i colpi della raffica
	for k in range(mostrati, 8):
		var vecchio: Node3D = _pedine.get("a%d" % k)
		if vecchio:
			_pedine.erase("a%d" % k)
			vecchio.remove_from_group("sceglibili_%d" % get_instance_id())
			var tw := create_tween()
			tw.tween_interval(_ritardo_alieni)
			tw.tween_property(vecchio, "position:x", vecchio.position.x + 0.7, 0.25).set_trans(Tween.TRANS_QUAD)
			tw.tween_property(vecchio, "rotation:z", deg_to_rad(-80), 0.6).set_trans(Tween.TRANS_BOUNCE)
			tw.tween_interval(0.7)
			tw.tween_property(vecchio, "scale", Vector3(0.01, 0.01, 0.01), 0.4)
			tw.tween_callback(vecchio.queue_free)
	for k in mostrati:
		var chiave := "a%d" % k
		var ferito: bool = alieni[k].get("ferito", false)
		var stato := "%s:%s:%s" % [cid, ostili, ferito]
		var n: Node3D = _pedine.get(chiave)
		var meta := Vector3(2.6 + (k % 4) * passo, 0, -2.6 + (k / 4) * maxf(2.6, passo) + (k % 2) * 0.9)
		if n == null or str(_prima.get(chiave, "")) != stato:
			var vecchio2 := n
			n = _stendee(cid, ostili, ferito)
			n.position = meta
			# rivolte verso i legionari, a sinistra; le sagome piatte restano quasi di fronte
			n.rotation.y = deg_to_rad(-30) if n.has_meta("piatta") else -PI / 2.0
			_mondo.add_child(n)
			if vecchio2:
				# ferita: la vecchia figura resta finche' arriva il colpo, poi la creatura sobbalza
				n.visible = _ritardo_alieni <= 0.0
				var tw2 := create_tween()
				tw2.tween_interval(_ritardo_alieni)
				tw2.tween_callback(func():
					if is_instance_valid(vecchio2):
						vecchio2.queue_free()
					if is_instance_valid(n):
						n.visible = true)
				tw2.tween_property(n, "position:x", meta.x + 0.6, 0.12).set_trans(Tween.TRANS_QUAD)
				tw2.tween_property(n, "position:x", meta.x, 0.35).set_trans(Tween.TRANS_SINE)
				var et := _etichetta("FERITA" if ferito else "", meta + Vector3(0, 2.4, 0), Color("ff6a50"), 70)
				et.visible = false
				var t3 := create_tween()
				t3.tween_interval(_ritardo_alieni)
				t3.tween_callback(func(): et.visible = ferito)
				t3.tween_interval(1.4)
				t3.tween_callback(et.queue_free)
			elif prima_n >= 0 and k >= prima_n:
				n.scale = Vector3(0.01, 0.01, 0.01)
				create_tween().tween_property(n, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_BACK)
			_pedine[chiave] = n
			_prima[chiave] = stato
	var vecchia := _mondo.get_node_or_null("Conteggio")
	if vecchia:
		vecchia.free()
	if alieni.size() > mostrati:
		var et := _etichetta("x %d" % alieni.size(), Vector3(9.8, 0.05, 2.8), Color("ff6a50") if ostili else Color.WHITE, 110)
		et.name = "Conteggio"
	_prima["n_alieni"] = alieni.size()


## La raffica dei legionari sbarcati: sparano e i colpi laser (gialli) volano dalle canne alle
## creature; senza Equipaggi a terra spara il laser della nave, dall'alto.
func _raffica() -> void:
	var bersagli: Array = []
	for k in _pedine:
		if str(k).begins_with("a") and is_instance_valid(_pedine[k]):
			bersagli.append(_pedine[k])
	# gli alieni che muoiono sono gia' tolti da _pedine ma restano in scena fino al colpo
	for c in _mondo.get_children():
		if c.is_in_group("sceglibili_%d" % get_instance_id()) == false and c.has_meta("scelta") and str(c.get_meta("scelta")) == "a":
			bersagli.append(c)
	if bersagli.is_empty():
		return
	var bocche: Array = []
	for k in _pedine:
		var n = _pedine[k]
		if not str(k).begins_with("e") or not is_instance_valid(n):
			continue
		var gr: Node3D = n.get_node_or_null("Gruppo")
		if gr == null or gr.get_child_count() == 0:
			continue
		for f in gr.get_children():
			if str(f.name).begins_with("U"):
				_recita(f, "spara", "fermo")
				var arma: Node3D = f.get_node_or_null("Arma")
				bocche.append(arma if arma else f)
	var k2 := 0
	var colpi := maxi(bocche.size(), 3)
	for j in colpi:
		var bersaglio: Node3D = bersagli[j % bersagli.size()]
		var da: Vector3
		if bocche.is_empty():
			da = Vector3(-12.0, 7.0, -2.0)  # il laser di bordo, dalla nave in orbita
		else:
			var b = bocche[j % bocche.size()]
			if b.name == "Arma":
				da = (b as Node3D).global_transform * Vector3(-0.95, 0.05, 0)
			else:
				da = (b as Node3D).global_position + Vector3(0.4, 1.0, 0)
		var alto := float(bersaglio.get_meta("largo", 1.5)) * 0.5
		var a := bersaglio.global_position + Vector3(randf_range(-0.2, 0.2), clampf(alto, 0.6, 2.5), randf_range(-0.3, 0.3))
		_proiettile(da, a, Color(1.0, 0.9, 0.35), 0.12 + 0.09 * k2, 0.42)
		k2 += 1


## L'attacco delle creature: caricano verso i legionari e tornano indietro; i colpi (rossi) arrivano
## sugli Equipaggi sbarcati (o sulle navette), che sobbalzano.
func _carica() -> void:
	var vittime: Array = []
	for k in _pedine:
		var n = _pedine[k]
		if str(k).begins_with("e") and is_instance_valid(n) and n.visible:
			var gr: Node3D = n.get_node_or_null("Gruppo")
			var nv: Node3D = n.get_node_or_null("Navetta")
			if gr and (gr.get_child_count() > 1 or nv == null):
				vittime.append(gr)
			elif nv:
				vittime.append(nv)
	var j := 0
	for k in _pedine:
		var a = _pedine[k]
		if not str(k).begins_with("a") or not is_instance_valid(a):
			continue
		var da: Vector3 = a.position
		var tw := create_tween()
		tw.tween_interval(0.08 * j)
		tw.tween_property(a, "position:x", da.x - 1.6, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(a, "position:x", da.x, 0.55).set_trans(Tween.TRANS_SINE)
		if not vittime.is_empty():
			var v: Node3D = vittime[j % vittime.size()]
			_proiettile(a.global_position + Vector3(-0.8, 1.2, 0), v.global_position + Vector3(0, 0.9, 0), Color(1.0, 0.35, 0.25), 0.3 + 0.08 * j, 0.35)
		j += 1
	for v in vittime:
		var t2 := create_tween()
		t2.tween_interval(0.55)
		t2.tween_callback(func():
			if is_instance_valid(v):
				_recita(v, "colpito", "fermo"))


## Un colpo che vola da da ad a: un dardo luminoso, poi un lampo dove arriva.
func _proiettile(da: Vector3, a: Vector3, col: Color, attesa: float, durata: float) -> void:
	var dardo := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.05
	cm.height = 0.7
	dardo.mesh = cm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	dardo.material_override = m
	dardo.visible = false
	_mondo.add_child(dardo)
	dardo.look_at_from_position(da, a, Vector3.UP)
	dardo.rotate_object_local(Vector3.RIGHT, PI / 2.0)  # la capsula e' lungo Y: la si stende lungo la rotta
	var tw := create_tween()
	tw.tween_interval(attesa)
	tw.tween_callback(func(): dardo.visible = true)
	tw.tween_property(dardo, "position", a, durata).from(da)
	tw.tween_callback(func():
		dardo.queue_free()
		_lampo(a, col))


func _lampo(p: Vector3, col: Color) -> void:
	var sf := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.25
	sm.height = 0.5
	sf.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(col, 0.9)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sf.material_override = m
	sf.position = p
	_mondo.add_child(sf)
	var tw := create_tween().set_parallel()
	tw.tween_property(sf, "scale", Vector3.ONE * 2.6, 0.35)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.35)
	tw.chain().tween_callback(sf.queue_free)


func _clic(pos: Vector2) -> void:
	var n := _scelto(pos, 60.0)
	if n == null:
		return
	var s: String = n.get_meta("scelta")
	if s.begins_with("e"):
		equipaggio_toccato.emit(int(s.substr(1)))
	else:
		alieno_toccato.emit()
