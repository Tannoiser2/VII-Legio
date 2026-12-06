extends SubViewportContainer
## Base delle viste 3D (spazio e diorama dello sbarco): mondo, luci morbide, cielo, camera che
## gira attorno a un punto e comandi con mouse e tocco.
## Mouse: trascinare sposta, tasto destro ruota e inclina, rotella avvicina.
## Tocco (iPad e telefono): un dito sposta, due dita pizzicano per lo zoom, ruotano la vista
## girando e la inclinano muovendosi insieme in su o in giu'.

const GIALLO := Color("f2c21a")

var font: Font
var _vp: SubViewport
var _cam: Camera3D
var _mondo: Node3D
var _env: Environment
var _rotanti: Array = []
var _modelli := {}
var _mat_cache := {}
var _bersaglio := Vector3.ZERO
var _yaw := -0.5
var _pitch := 0.75
var _dist := 26.0
var _dist_min := 5.0
var _dist_max := 120.0
var _tocchi := {}
var _tasto := -1
var _premuto_a := Vector2.ZERO


func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_vp = SubViewport.new()
	_vp.msaa_3d = Viewport.MSAA_2X
	_vp.own_world_3d = true
	add_child(_vp)
	var radice := Node3D.new()
	_vp.add_child(radice)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	_env = e
	e.background_mode = Environment.BG_SKY
	var cielo := Sky.new()
	var pano := PanoramaSkyMaterial.new()
	pano.panorama = _universo()
	cielo.sky_material = pano
	e.sky = cielo
	# luce morbida: niente bianchi bruciati sui pianeti
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.45, 0.47, 0.55)
	e.ambient_light_energy = 0.75
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 0.95
	env.environment = e
	radice.add_child(env)
	var sole := DirectionalLight3D.new()
	sole.rotation_degrees = Vector3(-38, -35, 0)
	sole.light_energy = 0.85
	sole.light_color = Color(1.0, 0.95, 0.88)
	radice.add_child(sole)
	var riempi := DirectionalLight3D.new()
	riempi.rotation_degrees = Vector3(-20, 150, 0)
	riempi.light_energy = 0.25
	riempi.light_color = Color(0.7, 0.78, 1.0)
	radice.add_child(riempi)
	_cam = Camera3D.new()
	_cam.fov = 45.0
	_cam.near = 0.1
	_cam.far = 2000.0
	radice.add_child(_cam)
	_cam.current = true
	_mondo = Node3D.new()
	radice.add_child(_mondo)
	_aggiorna_camera()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and _vp != null:
		_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if is_visible_in_tree() else SubViewport.UPDATE_DISABLED


func _modello(nome: String) -> PackedScene:
	if not _modelli.has(nome):
		var p := "res://modelli/%s.glb" % nome
		_modelli[nome] = load(p) if ResourceLoader.exists(p) else null
	return _modelli[nome]


func _piatto(c: Color) -> StandardMaterial3D:
	var k := c.to_html()
	if not _mat_cache.has(k):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = c
		if c.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat_cache[k] = m
	return _mat_cache[k]


## Un modello alla misura voluta (lato piu' lungo = misura), centrato.


func _istanza(nome: String, misura: float) -> Node3D:
	var sc := _modello(nome)
	var supporto := Node3D.new()
	if sc == null:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = misura / 2.0
		sm.height = misura
		mi.mesh = sm
		supporto.add_child(mi)
		return supporto
	var inst: Node3D = sc.instantiate()
	supporto.add_child(inst)
	var box := _aabb(inst, Transform3D.IDENTITY)
	var lato := maxf(box.size.x, maxf(box.size.y, box.size.z))
	if lato > 0.0001:
		var k := misura / lato
		inst.scale = Vector3.ONE * k
		inst.position = -box.get_center() * k
	return supporto


func _aabb(n: Node, t: Transform3D) -> AABB:
	var out := AABB()
	var primo := true
	var tt := t
	if n is Node3D:
		tt = t * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		out = tt * (n as MeshInstance3D).mesh.get_aabb()
		primo = false
	for c in n.get_children():
		var b := _aabb(c, tt)
		if b.size == Vector3.ZERO:
			continue
		out = b if primo else out.merge(b)
		primo = false
	return out


func _tubo(a: Vector3, b: Vector3, c: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var l := a.distance_to(b)
	bm.size = Vector3(0.09, 0.05, l + 0.09)
	mi.mesh = bm
	mi.material_override = _piatto(c)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mondo.add_child(mi)
	mi.position = (a + b) / 2.0
	if l > 0.001:
		mi.look_at_from_position(mi.position, b, Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT)


func _linee(punti: PackedVector3Array, c: Color, _spessore: int) -> void:
	if punti.size() < 2:
		return
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES, _piatto(c))
	for v in punti:
		im.surface_add_vertex(v)
	im.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mondo.add_child(mi)


## Scritta stesa sul piano del livello (non segue la camera).


func _etichetta(t: String, pos: Vector3, c: Color, dim := 80, sinistra := false) -> Label3D:
	var l := Label3D.new()
	l.text = t
	l.font = font
	l.font_size = dim
	l.pixel_size = 0.006
	l.modulate = c
	l.outline_size = 10
	l.outline_modulate = Color(0, 0, 0, 0.8)
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l.rotation_degrees = Vector3(-90, 0, 0)
	l.double_sided = true
	if sinistra:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.position = pos
	_mondo.add_child(l)
	return l


## Il panorama dell'universo (tools/genera_cielo.py): Via Lattea, nebulose, galassie lontane.
func _universo() -> Texture2D:
	if ResourceLoader.exists("res://grafica/cielo/universo.webp"):
		return load("res://grafica/cielo/universo.webp")
	return _stelle()


func _stelle() -> Texture2D:
	var img := Image.create(2048, 1024, false, Image.FORMAT_RGB8)
	img.fill(Color("07070b"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for _i in 1600:
		var x := rng.randi_range(0, 2047)
		var y := rng.randi_range(0, 1023)
		var v := rng.randf_range(0.25, 0.8)
		img.set_pixel(x, y, Color(v, v, v * 1.05))
	return ImageTexture.create_from_image(img)


func _process(delta: float) -> void:
	for r in _rotanti:
		if is_instance_valid(r[0]):
			r[0].rotate_y(delta * float(r[1]))


func _aggiorna_camera() -> void:
	if _cam == null:
		return
	_pitch = clampf(_pitch, 0.12, 1.45)
	_dist = clampf(_dist, _dist_min, _dist_max)
	var off := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch)) * _dist
	_cam.position = _bersaglio + off
	_cam.look_at(_bersaglio, Vector3.UP)


func _sposta(rel: Vector2) -> void:
	var k := _dist / maxf(size.y, 1.0) * 1.1
	var destra := Vector3(cos(_yaw), 0, -sin(_yaw))
	var avanti := Vector3(-sin(_yaw), 0, -cos(_yaw))
	_bersaglio += (-destra * rel.x + avanti * rel.y) * k
	_aggiorna_camera()


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP and ev.pressed:
			_dist *= 0.9
			_aggiorna_camera()
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN and ev.pressed:
			_dist *= 1.1
			_aggiorna_camera()
		elif ev.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			_tasto = ev.button_index if ev.pressed else -1
			if ev.button_index == MOUSE_BUTTON_LEFT:
				if ev.pressed:
					_premuto_a = ev.position
				elif ev.position.distance_to(_premuto_a) < 8.0:
					_clic(ev.position)
		accept_event()
	elif ev is InputEventMouseMotion and _tasto >= 0 and _tocchi.is_empty():
		if _tasto == MOUSE_BUTTON_LEFT:
			_sposta(ev.relative)
		else:
			_yaw -= ev.relative.x * 0.008
			_pitch += ev.relative.y * 0.006
			_aggiorna_camera()
		accept_event()
	elif ev is InputEventMagnifyGesture:
		_dist /= ev.factor
		_aggiorna_camera()
	elif ev is InputEventPanGesture:
		_sposta(-ev.delta * 8.0)
	elif ev is InputEventScreenTouch:
		if ev.pressed:
			_tocchi[ev.index] = ev.position
			if _tocchi.size() == 1:
				_premuto_a = ev.position
		else:
			if _tocchi.size() == 1 and ev.position.distance_to(_premuto_a) < 10.0:
				_clic(ev.position)
			_tocchi.erase(ev.index)
		accept_event()
	elif ev is InputEventScreenDrag:
		if not _tocchi.has(ev.index):
			_tocchi[ev.index] = ev.position
		var prima: Dictionary = _tocchi.duplicate()
		_tocchi[ev.index] = ev.position
		if _tocchi.size() == 1:
			_sposta(ev.relative)
		elif _tocchi.size() >= 2:
			var k: Array = _tocchi.keys()
			var a0: Vector2 = prima[k[0]]
			var b0: Vector2 = prima[k[1]]
			var a1: Vector2 = _tocchi[k[0]]
			var b1: Vector2 = _tocchi[k[1]]
			var d0 := a0.distance_to(b0)
			var d1 := a1.distance_to(b1)
			if d0 > 1.0 and d1 > 1.0:
				_dist *= d0 / d1                                   # pizzico: zoom
			_yaw -= wrapf((b1 - a1).angle() - (b0 - a0).angle(), -PI, PI)   # rotazione a due dita
			_pitch += ((a1 + b1) / 2.0 - (a0 + b0) / 2.0).y * 0.006        # due dita insieme: inclina
			_aggiorna_camera()
		accept_event()


## Un clic o un tocco senza trascinare: le viste che hanno oggetti da scegliere lo usano.
func _clic(_pos: Vector2) -> void:
	pass


## Il nodo con metadato "scelta" piu' vicino al punto toccato (entro un raggio sullo schermo).
func _scelto(pos: Vector2, raggio := 46.0) -> Node3D:
	var migliore: Node3D = null
	var d_min := raggio
	var scala_vp := Vector2(_vp.size) / size if size.x > 0 else Vector2.ONE
	for n in get_tree().get_nodes_in_group("sceglibili_%d" % get_instance_id()):
		if not is_instance_valid(n) or not (n is Node3D):
			continue
		var w: Vector3 = (n as Node3D).global_position
		if _cam.is_position_behind(w):
			continue
		var s := _cam.unproject_position(w) / scala_vp
		var d := s.distance_to(pos)
		if d < d_min:
			d_min = d
			migliore = n
	return migliore


## Le navi della Legione (modelli Meshy dalle tavole), con il muso girato lungo -X.
const MODELLO_NAVE := {"Frombola": "frombola", "Gladium": "gladium", "Spatha": "spatha", "Hasta": "hasta", "Gladiator": "gladiator"}
const NAVE_ROVESCIA := ["hasta", "spatha", "gladium"]
## Su questi modelli il fianco con il nome dipinto bene sta dall'altra parte rispetto alle altre.
const NAVE_ALTRO_FIANCO := ["hasta", "spatha", "gladiator"]


## fianco_nome: gira la nave in modo che il fianco col nome leggibile stia dal lato -Z.
func _nave(scafo: String, misura: float, fianco_nome := false) -> Node3D:
	var nome: String = MODELLO_NAVE.get(scafo, "frombola")
	if OS.get_environment("VII_NAVE") != "":  # solo per gli screenshot di prova
		nome = OS.get_environment("VII_NAVE")
	var interno := _istanza("navi/" + nome, misura)
	if nome in NAVE_ROVESCIA:
		interno.rotation.y = PI
	if fianco_nome and nome in NAVE_ALTRO_FIANCO:
		interno.rotation.y += PI
	var perno := Node3D.new()
	perno.add_child(interno)
	return perno
