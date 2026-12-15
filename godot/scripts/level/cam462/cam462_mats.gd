extends Node
## cam462 material check (`--cam462-mats`, with --enemy-test=boss): spawns each level 1 bot kind, gives it fix399b's
## near-lens fade (bot_near) and lists every drawn piece of it that the fade does not reach (class, material, why). Quits.
const F := preload("res://scripts/level/fix399/fix399.gd")
var _t := 0.0
var _done := false
var _bots: Array = []
var _spawned := false

func _process(dt: float) -> void:
	_t += dt
	if Game.player == null or Game.level == null: return
	if _t > 6.0 and not _spawned:
		_spawned = true
		var M: Node = Game.level.get_parent()
		var p := (Game.player as Node3D).global_position
		var i := 0
		for k in ["roller", "plated", "hornet", "crew", "chief"]:
			var b = M.spawn_bot(k, p + Vector3(6 + i * 3, 0, 6), Rect2())
			if b is Array: _bots.append_array(b)
			elif b != null: _bots.append(b)
			i += 1
		for b in get_tree().get_nodes_in_group("bots"):
			if not _bots.has(b): _bots.append(b)
	if _t > 16.0 and not _done:
		for b in get_tree().get_nodes_in_group("bots"):
			if not _bots.has(b): _bots.append(b)
		_done = true
		for b in _bots:
			if not is_instance_valid(b): continue
			F.bot_near(b)
			var miss := {}
			var n := 0
			for g in (b as Node).find_children("*", "GeometryInstance3D", true, false):
				if not (g as GeometryInstance3D).is_visible_in_tree(): continue
				n += 1
				var why := _why(g)
				if why != "": miss[why] = int(miss.get(why, 0)) + 1
			print("[cam462-mats] %s %s pieces %d unfaded %s" % [(b as Node).get_script().resource_path.get_file() if b.get_script() else b.get_class(), b.name, n, miss])
		for g in (Game.player as Node).find_children("*", "GeometryInstance3D", true, false):
			var gi := g as GeometryInstance3D
			var info := "%s vis=%s" % [gi.get_class(), gi.is_visible_in_tree()]
			if gi is MeshInstance3D and (gi as MeshInstance3D).mesh:
				var m3 := gi as MeshInstance3D
				var aabb := m3.get_aabb()
				info += " aabb=%s ov=%s" % [aabb.size, m3.material_override]
				for i in m3.mesh.get_surface_count():
					var m := m3.get_active_material(i)
					var t := "null"
					if m is BaseMaterial3D: t = "Std fade=%d tr=%d cull=%d" % [(m as BaseMaterial3D).distance_fade_mode, (m as BaseMaterial3D).transparency, (m as BaseMaterial3D).cull_mode]
					elif m is ShaderMaterial: t = "Shader %s" % ((m as ShaderMaterial).shader.resource_path if (m as ShaderMaterial).shader else "?")
					info += " [%d %s]" % [i, t]
				if m3.material_overlay: info += " overlay=%s" % m3.material_overlay.get_class()
			print("[cam462-vesk] %s %s" % [gi.get_path().get_concatenated_names().right(60), info])
		get_tree().quit()

func _why(g: GeometryInstance3D) -> String:
	if not (g is MeshInstance3D): return g.get_class()
	var m3 := g as MeshInstance3D
	var mats: Array = []
	if m3.material_override: mats.append(m3.material_override)
	elif m3.mesh:
		for i in m3.mesh.get_surface_count(): mats.append(m3.get_active_material(i))
	if m3.material_overlay: mats.append(m3.material_overlay)
	for m in mats:
		if m == null: return "null mat"
		if not (m is BaseMaterial3D): return "%s %s" % [m.get_class(), (m as Material).resource_path.get_file() if m is ShaderMaterial and (m as ShaderMaterial).shader == null else ((m as ShaderMaterial).shader.resource_path.get_file() if m is ShaderMaterial else "")]
		if (m as BaseMaterial3D).distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_DISABLED: return "fade off"
	return ""
