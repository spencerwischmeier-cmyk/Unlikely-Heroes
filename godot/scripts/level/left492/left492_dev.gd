extends Node
## left492 dev (`--left492-who=x,z[,r]`): at 150 frames and every 600 after, every react44 / react71 item and every
## visible character node (a citizen scene) within r m (2.5) of (x, z): kind, home, drawn box, script
var _a := OS.get_cmdline_user_args()
var _f := 0
var _c := Vector3.ZERO
var _r := 2.5

func _ready() -> void:
	for a in _a:
		if a.begins_with("--left492-who="):
			var v := a.substr(14).split(",")
			_c = Vector3(float(v[0]), 0, float(v[1])); if v.size() > 2: _r = float(v[2])

func _process(_dt: float) -> void:
	_f += 1
	if _f != 150 and (_f - 150) % 600 != 0: return
	var L := get_parent()
	for r in L.get_children():
		if not (r.get_script() and String(r.get_script().resource_path).ends_with("react/react44.gd")): continue
		for it in r.items:
			var nd = it.get("node")
			if not (nd is Node3D) or not is_instance_valid(nd): continue
			var p: Vector3 = (nd as Node3D).global_position
			if Vector2(p.x - _c.x, p.z - _c.z).length() > _r: continue
			var ab := AABB()
			var first := true
			for m in (nd as Node).find_children("*", "VisualInstance3D", true, false) + [nd]:
				if m is VisualInstance3D:
					var b: AABB = (m as VisualInstance3D).global_transform * (m as VisualInstance3D).get_aabb()
					ab = b if first else ab.merge(b); first = false
			print("[left492 who] f %d %s %s home %s at %s box %s..%s" % [_f, r.name, it.get("kind"), it.get("home"), p, ab.position, ab.end])
	for n in get_tree().root.find_children("cit_*", "Node3D", true, false):
		var p: Vector3 = (n as Node3D).global_position
		if Vector2(p.x - _c.x, p.z - _c.z).length() > _r or not (n as Node3D).is_visible_in_tree(): continue
		var o: Node = n.get_parent()
		var chain := []
		for k in 4:
			if o == null: break
			chain.append("%s%s" % [o.name, "(" + String(o.get_script().resource_path.get_file()) + ")" if o.get_script() else ""]); o = o.get_parent()
		print("[left492 who] f %d citizen %s id %d at %s under %s" % [_f, n.name, n.get_instance_id(), p, " < ".join(chain)])
