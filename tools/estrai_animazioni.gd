extends SceneTree
## Estrae le animazioni Mixamo (convertite in .glb con FBX2glTF) in risorse Animation di Godot,
## da aggiungere al legionario a runtime. Uso: godot --headless -s tools/estrai_animazioni.gd -- cartella


func _carica(p: String) -> Node:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(p, st) != OK:
		return null
	return doc.generate_scene(st)


func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var rif := (load("res://modelli/figure/legionario.glb") as PackedScene).instantiate()
	var ap_rif: AnimationPlayer = rif.find_children("*", "AnimationPlayer", true, false)[0]
	var a0 := ap_rif.get_animation(ap_rif.get_animation_list()[0])
	print("legionario: ", a0.track_get_path(0), "  radice ", ap_rif.root_node)
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".glb"):
			continue
		var s := _carica(dir + "/" + f)
		var ap: AnimationPlayer = s.find_children("*", "AnimationPlayer", true, false)[0]
		var nome: String = ap.get_animation_list()[0]
		var a := ap.get_animation(nome).duplicate(true)
		# le animazioni scaricate senza personaggio non hanno lo Skeleton3D: le ossa sono nodi
		for t in a.get_track_count():
			var pth := str(a.track_get_path(t))
			if not pth.contains("Skeleton3D:"):
				var nodo := pth.get_slice(":", 0).get_file()
				var prop := pth.substr(pth.get_slice(":", 0).length())
				a.track_set_path(t, NodePath("RootNode/Skeleton3D:" + nodo + prop))
		var anche := Vector3.ZERO
		for t in a.get_track_count():
			if a.track_get_type(t) == Animation.TYPE_POSITION_3D and str(a.track_get_path(t)).ends_with("Hips"):
				anche = a.position_track_interpolate(t, 0.0)
		print("   anche ", anche)
		var out := "res://modelli/animazioni/" + f.get_basename() + ".res"
		ResourceSaver.save(a, out, ResourceSaver.FLAG_COMPRESS)
		print(f, ": ", a.get_track_count(), " tracce, ", snappedf(a.length, 0.01), " s, primo ", a.track_get_path(0), " -> ", out)
		s.free()
	rif.free()
	quit()
