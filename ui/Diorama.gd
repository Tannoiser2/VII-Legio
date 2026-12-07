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
## I tre sedili della navetta vuota (pilota davanti, due passeggeri), muso verso +X.
const SEDILI := [Vector3(0.23, 0.22, 0.22), Vector3(-0.12, 0.22, -0.22), Vector3(0.36, 0.22, -0.22)]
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
	_dist = 15.5
	_dist_min = 6.0
	_dist_max = 40.0
	_bersaglio = Vector3(-0.4, 0.8, -0.4)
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
	var chiave := "%d:%d:%s" % [g, int(q.pid), zona]
	if chiave != _chiave_scena:
		_chiave_scena = chiave
		_scena(p, g)
		_prima = {}
		_tiro_visto = p.tiri_n
	_pedine_equipaggi(q, v, scelti)
	_pedine_alieni(p, pi, inc)
	# scie dei colpi dell'ultimo tiro
	if p.tiri_n != _tiro_visto and not p.tiri.is_empty():
		_tiro_visto = p.tiri_n
		var t: Dictionary = p.tiri[-1]
		if t.t == "A":
			_scie(true)
		elif t.t == "B":
			_scie(false)


# ------------------------------------------------------------------ scena
func _scena(p: Partita, g: int) -> void:
	for c in _mondo.get_children():
		c.queue_free()
	_rotanti.clear()
	_pedine.clear()
	var amb: Array = AMBIENTI.get(tipo, AMBIENTI.A)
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
	_oggetti_zona(amb)
	# l'astronave resta in orbita (si vede solo nella mappa stellare): qui la piazzola degli Equipaggi
	# ancora a bordo e il campo dove scendono con le navette
	var rampa := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(5.6, 0.08, 3.8)
	rampa.mesh = bm
	rampa.material_override = _opaco(Color("6b6c72"))
	rampa.position = Vector3(-5.6, 0.05, 2.6)
	_mondo.add_child(rampa)
	_etichetta("A BORDO", Vector3(-7.4, 0.11, 4.9), GIALLO, 100, true)
	_etichetta("A TERRA", Vector3(-2.8, 0.03, 4.9), Color(1, 1, 1, 0.75), 100, true)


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
	n.add_child(basetta)
	return n


## arma: l'arma del modulo di trasporto dell'Equipaggio ("zip3", "ho12", "sil4" o "" senza modulo).
## Con il modulo a terra l'Equipaggio viaggia sulla navetta armata; a bordo la navetta vuota gli e' accanto.
func _pedina_equipaggio(i: int, uomini: int, arma := "", giu := false) -> Node3D:
	var n := Node3D.new()
	var base := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.5
	cm.bottom_radius = 0.54
	cm.height = 0.07
	base.mesh = cm
	base.material_override = _opaco(COLORI_EQ[i % COLORI_EQ.size()].darkened(0.35))
	base.position.y = 0.035
	n.add_child(base)
	var anello := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.56
	tm.outer_radius = 0.64
	anello.mesh = tm
	anello.material_override = _piatto(GIALLO)
	anello.scale = Vector3(1, 0.3, 1)
	anello.position.y = 0.04
	anello.name = "Scelta"
	anello.visible = false
	n.add_child(anello)
	var posti := [Vector2(-0.24, -0.12), Vector2(0.0, 0.1), Vector2(0.24, -0.12), Vector2(-0.12, 0.3), Vector2(0.12, 0.3), Vector2(0, -0.32)]
	var tex := Grafica.texture("sagome", "legionario")
	if droide and Grafica.texture("sagome", "droide") != null and uomini > 0:
		var dr := _figura_3d("res://modelli/figure/droide.glb", ALTO_LEGIONARIO * 1.15, Color("2a2a2e"))
		if dr != null:
			dr.get_child(1).visible = false  # sta sulla basetta dell'Equipaggio
		else:
			dr = _figura(Grafica.texture("sagome", "droide"), ALTO_LEGIONARIO * 1.15, Color("2a2a2e"))
		dr.position = Vector3(0, 0.07, 0)
		dr.rotation.y = deg_to_rad(18)
		dr.name = "U0"
		n.add_child(dr)
		uomini = 0
	var uomini_a_piedi := uomini
	if giu and uomini > 0:
		# a terra si scende con la navetta del modulo: col modulo l'Equipaggio ci viaggia seduto
		# (il pilota ai comandi, gli altri con l'arma individuale in grembo); senza modulo la navetta
		# resta parcheggiata dietro gli uomini a piedi. In scala con i legionari.
		var nav := _nave_modulo("navetta_vuota", "")
		nav.name = "Navetta"
		n.add_child(nav)
		if arma != "":
			uomini_a_piedi = 0
			base.scale = Vector3(2.1, 1, 1.25)
			for k in mini(uomini, SEDILI.size()):
				var s := _figura_3d("res://modelli/figure/legionario.glb", ALTO_LEGIONARIO, Color("2a2a2e"), false, "pilota" if k == 0 else "seduto")
				if s == null:
					break
				s.get_child(1).visible = false
				s.scale = Vector3.ONE * 0.8
				s.position = SEDILI[k]
				s.rotation.y = PI / 2.0  # guardano verso il muso, cioe' verso gli alieni
				s.name = "U%d" % k
				nav.add_child(s)
				if k > 0:
					_arma_in_mano(s, arma)
		else:
			nav.position = Vector3(0, 0.0, -1.0)
	for k in mini(uomini_a_piedi, posti.size()):
		var l := _figura_3d("res://modelli/figure/legionario.glb", ALTO_LEGIONARIO, Color("2a2a2e"), false, "fermo" if arma != "" else "")
		if l != null:
			l.get_child(1).visible = false  # niente basetta per ogni uomo: c'e' quella dell'Equipaggio
			l.scale = Vector3.ONE * 0.8  # tre uomini a riposo stanno sulla basetta dell'Equipaggio
			if arma != "":
				_arma_in_mano(l, arma)
		else:
			l = _figura(tex, ALTO_LEGIONARIO, Color("2a2a2e"))
		l.position = Vector3(posti[k].x, 0.07, posti[k].y)
		l.rotation.y = deg_to_rad(18)  # di tre quarti verso il campo e gli alieni
		l.name = "U%d" % k
		n.add_child(l)
	var et := Label3D.new()
	et.text = "DROIDE" if droide else "E%d  %d" % [i + 1, uomini]
	et.font = font
	et.font_size = 64
	et.pixel_size = 0.006
	et.outline_size = 10
	et.outline_modulate = Color(0, 0, 0, 0.85)
	et.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	et.rotation_degrees = Vector3(-90, 0, 0)
	et.position = Vector3(0, 0.08, 0.78)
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
	var corpo := _istanza("navi/" + modello, ALTO_LEGIONARIO * 0.8 * 1.9)  # lunga quasi due uomini
	corpo.position.y = ALTO_LEGIONARIO * 0.8 * 1.9 * 0.16 + 0.1  # meta' altezza della navetta piu' un palmo: e' un hovercraft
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
	# il Princeps PSI o Robur imbarcato, in piedi accanto alla rampa della nave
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
				f.position = Vector3(-5.7, 0.09, 0.1)
				f.rotation.y = deg_to_rad(20)
				_mondo.add_child(f)
				_pedine["us"] = f
		_prima["us"] = us
	var e: Array = q.nave.get("e", [])
	var a_bordo := 0
	var a_terra := 0
	for i in e.size():
		var chiave := "e%d" % i
		var uomini := int(e[i])
		var giu: bool = v.a_terra.has(i)
		var meta: Vector3
		if giu:
			meta = Vector3(-2.4 + (a_terra % 2) * 3.2, 0, 0.6 + (a_terra / 2) * 2.4)
			a_terra += 1
		else:
			meta = Vector3(-7.4 + (a_bordo % 3) * 1.75, 0.09, 1.9 + (a_bordo / 3) * 1.75)
			a_bordo += 1
		var n: Node3D = _pedine.get(chiave)
		var prima: Dictionary = _prima.get(chiave, {})
		var arma: String = str(q.nave.get("moduli", [])[i]) if i < q.nave.get("moduli", []).size() else ""
		if n == null or int(prima.get("uomini", uomini)) != uomini or bool(prima.get("giu", giu)) != giu:
			var vecchia := n
			n = _pedina_equipaggio(i, uomini, arma, giu)
			n.position = vecchia.position if vecchia else meta
			_mondo.add_child(n)
			_pedine[chiave] = n
			if vecchia and int(prima.get("uomini", uomini)) != uomini:
				_cade(vecchia, int(prima.get("uomini", uomini)) - uomini)
			elif vecchia:
				vecchia.queue_free()  # stesso Equipaggio, sale o scende dalla navetta
		if uomini <= 0:
			n.visible = false
		n.get_node("Scelta").visible = scelti.has(i)
		if n.position.distance_to(meta) > 0.01:
			var tw := create_tween()
			tw.tween_property(n, "position", meta, 0.9 if prima.get("giu", giu) != giu else 0.3).set_trans(Tween.TRANS_SINE)
		_prima[chiave] = {"uomini": uomini, "giu": giu}


## Una pedina che perde uomini: la vecchia si piega a terra e svanisce.
func _cade(n: Node3D, persi: int) -> void:
	var tw := create_tween()
	if not n.find_children("*", "AnimationPlayer", true, false).is_empty():
		_recita(n, "morte")  # le figure Mixamo cadono da sole, poi la pedina svanisce
		tw.tween_interval(2.2)
	else:
		tw.tween_property(n, "rotation:z", deg_to_rad(80), 0.5).set_trans(Tween.TRANS_QUAD)
	tw.tween_interval(0.4)
	tw.tween_property(n, "scale", Vector3(0.01, 0.01, 0.01), 0.4)
	tw.tween_callback(n.queue_free)
	if persi > 0:
		_etichetta("-%d" % persi, n.position + Vector3(0, 1.2, 0), Color("ff6a50"), 90)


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
	n.set_meta("scelta", "a")
	n.add_to_group("sceglibili_%d" % get_instance_id())
	return n


func _pedine_alieni(p: Partita, pi: Dictionary, inc: Dictionary) -> void:
	var cid := Viste.id_illustrazione(pi)
	var alieni: Array = inc.get("alieni", [])
	var ostili: bool = inc.get("ostili", false)
	var mostrati := mini(alieni.size(), 8)
	var prima_n := int(_prima.get("n_alieni", -1))
	var campione := _stendee(cid, ostili, false)
	var passo := clampf(float(campione.get_meta("largo", 2.0)) * 0.9, 0.9, 5.0)
	campione.free()
	# chi non c'e' piu' cade
	for k in range(mostrati, 8):
		var vecchio: Node3D = _pedine.get("a%d" % k)
		if vecchio:
			_pedine.erase("a%d" % k)
			var tw := create_tween()
			tw.tween_property(vecchio, "rotation:x", deg_to_rad(-88), 0.6).set_trans(Tween.TRANS_BOUNCE)
			tw.tween_interval(0.6)
			tw.tween_property(vecchio, "scale", Vector3(0.01, 0.01, 0.01), 0.4)
			tw.tween_callback(vecchio.queue_free)
	for k in mostrati:
		var chiave := "a%d" % k
		var ferito: bool = alieni[k].get("ferito", false)
		var stato := "%s:%s:%s" % [cid, ostili, ferito]
		var n: Node3D = _pedine.get(chiave)
		var meta := Vector3(2.4 + (k % 4) * passo, 0, -1.6 + (k / 4) * maxf(2.4, passo) + (k % 2) * 0.6)
		if n == null or str(_prima.get(chiave, "")) != stato:
			if n:
				n.queue_free()
			n = _stendee(cid, ostili, ferito)
			n.position = meta
			n.rotation.y = deg_to_rad(-25 - (k % 4) * 6)  # rivolti verso la nave, fermi sul terreno
			_mondo.add_child(n)
			if prima_n >= 0 and k >= prima_n:
				n.scale = Vector3(0.01, 0.01, 0.01)
				create_tween().tween_property(n, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_BACK)
			_pedine[chiave] = n
			_prima[chiave] = stato
	var vecchia := _mondo.get_node_or_null("Conteggio")
	if vecchia:
		vecchia.free()
	if alieni.size() > mostrati:
		var et := _etichetta("x %d" % alieni.size(), Vector3(9.8, 0.05, 1.8), Color("ff6a50") if ostili else Color.WHITE, 110)
		et.name = "Conteggio"
	_prima["n_alieni"] = alieni.size()


## Scie dei colpi: dagli Equipaggi a terra (o dalla nave) agli alieni, o al contrario.
func _scie(dei_legionari: bool) -> void:
	var da: Array = []
	var a: Array = []
	for k in _pedine:
		var n: Node3D = _pedine[k]
		if not is_instance_valid(n):
			continue
		if k.begins_with("e"):
			da.append(n.position + Vector3(0, 0.45, 0))
			if dei_legionari:
				_recita(n, "spara", "fermo")
			else:
				_recita(n, "colpito", "fermo")
		else:
			a.append(n.position + Vector3(0, 1.0, 0))
	if da.is_empty():
		da.append(Vector3(-5.5, 1.6, -0.5))
	if a.is_empty():
		return
	for k in mini(6, maxi(da.size(), a.size())):
		var p0: Vector3 = da[k % da.size()]
		var p1: Vector3 = a[k % a.size()]
		if not dei_legionari:
			var t := p0
			p0 = p1
			p1 = t
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.05, 0.05, p0.distance_to(p1))
		mi.mesh = bm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 0.85, 0.25, 0.9) if dei_legionari else Color(1.0, 0.35, 0.25, 0.9)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mi.material_override = m
		_mondo.add_child(mi)
		mi.look_at_from_position((p0 + p1) / 2.0, p1, Vector3.UP)
		var tw := create_tween()
		tw.tween_interval(0.08 * k)
		tw.tween_property(m, "albedo_color:a", 0.0, 0.9)
		tw.tween_callback(mi.queue_free)


func _clic(pos: Vector2) -> void:
	var n := _scelto(pos, 60.0)
	if n == null:
		return
	var s: String = n.get_meta("scelta")
	if s.begins_with("e"):
		equipaggio_toccato.emit(int(s.substr(1)))
	else:
		alieno_toccato.emit()
