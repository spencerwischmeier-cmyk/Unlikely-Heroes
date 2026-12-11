extends Node
## mach230 scan (`--mach230-scan`, with --no-title --no-bots --no-cutscenes --no-capture): every node whose name (or its
## parent's / its mesh's) reads as machinery, whether it already moves (transform sampled 5 s apart, and any shader on it
## that moves with TIME), its area, whether it is (or carries) a collider Vesk could stand on, and its path. Then quits.
const WORDS := ["crane", "conveyor", "belt", "turbine", "blade", "rotor", "fan", "gear", "cog", "winch", "pulley", "lift",
	"hoist", "wheel", "propeller", "prop_", "windmill", "pump", "piston", "spool", "reel", "drum", "flywheel", "jib", "boom",
	"hook", "chain", "vane", "dish", "antenna", "radar", "spinner", "sprocket", "crank", "engine", "motor", "elevator", "cable"]

func _ready() -> void:
	_run.call_deferred()

func _hit(n: Node) -> String:
	var nm := String(n.name).to_lower()
	for w in WORDS:
		if nm.contains(w): return w
	if n is MeshInstance3D and (n as MeshInstance3D).mesh and (n as MeshInstance3D).mesh.resource_name != "":
		var rn := (n as MeshInstance3D).mesh.resource_name.to_lower()
		for w in WORDS: if rn.contains(w): return w
	return ""

func _run() -> void:
	for i in 120:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	if "--mach230-models" in OS.get_cmdline_user_args():
		await _models()
		get_tree().quit()
		return
	var L = Game.level
	var rows: Array = []
	for n in L.find_children("*", "Node3D", true, false):
		var w := _hit(n)
		if w == "": continue
		# keep the top-most named node of a group (not every child of a crane)
		var p := n.get_parent()
		var dup := false
		while p != null and p != L:
			if _hit(p) != "": dup = true; break
			p = p.get_parent()
		if dup: continue
		rows.append({ n = n, w = w, xf = (n as Node3D).global_transform, sub = _sub_xf(n) })
	# per candidate, with Vesk standing near it (systems sleep what is far from him)
	Game.player.set_physics_process(false)
	for r in rows:
		var n: Node3D = r.n
		if not is_instance_valid(n): continue
		var at := n.global_position if n.global_position.length() > 1.0 else (n.global_transform * _aabb(n)).get_center()
		Game.player.global_position = at + Vector3(6, 1, 0)
		for i in 20:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
		r.xf = n.global_transform; r.sub = _sub_xf(n)
		for i in 150:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
		r.moved = not (n.global_transform as Transform3D).is_equal_approx(r.xf) or _sub_xf(n) != r.sub
	var by := {}
	for r in rows:
		var n: Node3D = r.n
		if not is_instance_valid(n): continue
		var moved: bool = r.get("moved", false)
		var col := n.find_children("*", "CollisionObject3D", true, false).size() + (1 if n is CollisionObject3D else 0)
		var area: String = Snd.director._locate(n.global_position) if Snd.director else "?"
		var key := "%s|%s|%s" % [area, r.w, "MOVES" if moved else "still"]
		if not by.has(key): by[key] = []
		by[key].append("%s%s@%s" % [_path(n), " [col%d]" % col if col > 0 else "", n.global_position.snapped(Vector3.ONE)])
	var ks := by.keys(); ks.sort()
	for k in ks:
		print("[mach230] %-40s x%d  %s" % [k, by[k].size(), " ; ".join((by[k] as Array).slice(0, 4))])
	get_tree().quit()

func _aabb(n: Node) -> AABB:
	if n is VisualInstance3D: return (n as VisualInstance3D).get_aabb()
	for c in n.find_children("*", "VisualInstance3D", true, false):
		return (n as Node3D).global_transform.affine_inverse() * ((c as Node3D).global_transform * (c as VisualInstance3D).get_aabb())
	return AABB()

## a cheap fingerprint of the children's local transforms (a spinning rotor inside a still housing)
func _sub_xf(n: Node) -> float:
	var s := 0.0
	var k := 0
	for c in n.find_children("*", "Node3D", true, false):
		var t: Transform3D = (c as Node3D).transform
		s += t.basis.x.x * 1.3 + t.basis.x.z * 2.1 + t.basis.y.x * 0.7 + t.origin.x * 0.11 + t.origin.y * 0.13 + t.origin.z * 0.17
		k += 1
		if k > 60: break
	return snappedf(s, 0.0001)

func _path(n: Node) -> String:
	var s := []
	for i in 4:
		if n == null or n == Game.level: break
		s.append(String(n.name)); n = n.get_parent()
	return "/".join(s)

## `--mach230-models`: every mesh grouped by the model it came from (its resource path), checked cell by cell (40 m) with
## Vesk standing in the cell; prints each model with how many copies moved, and where the still ones are
func _models() -> void:
	var L = Game.level
	Game.player.set_physics_process(false)
	var cells := {}
	for n in L.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree(): continue
		var rp := mi.mesh.resource_path
		var stem := rp.get_file().get_slice("::", 0).get_basename() if rp != "" else ""
		if stem == "":
			var q: Node = mi.get_parent()
			stem = "~" + (String(q.name).rstrip("0123456789@_") if q else "?") + "/" + String(mi.name).rstrip("0123456789@_")
		var c := Vector2i(floori(mi.global_position.x / 40.0), floori(mi.global_position.z / 40.0))
		if not cells.has(c): cells[c] = []
		cells[c].append([mi, stem])
	var stat := {}
	for c in cells:
		var arr: Array = cells[c].filter(func(e): return is_instance_valid(e[0]))
		if arr.is_empty(): continue
		Game.player.global_position = Vector3(c.x * 40 + 20, (arr[0][0] as Node3D).global_position.y + 1.0, c.y * 40 + 20)
		for i in 20:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
		var snap := []
		for e in arr: snap.append((e[0] as Node3D).global_transform if is_instance_valid(e[0]) else Transform3D())
		for i in 90:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
		for k in arr.size():
			var mi = arr[k][0]
			if not is_instance_valid(mi): continue
			var st: Dictionary = stat.get(arr[k][1], { n = 0, mv = 0, at = [] })
			st.n += 1
			if not (mi.global_transform as Transform3D).is_equal_approx(snap[k]): st.mv += 1
			elif st.at.size() < 4:
				var area: String = Snd.director._locate(mi.global_position) if Snd.director else "?"
				st.at.append("%s%s" % [area, mi.global_position.snapped(Vector3.ONE)])
			stat[arr[k][1]] = st
	var ks := stat.keys(); ks.sort()
	for k in ks:
		var st: Dictionary = stat[k]
		print("[m230m] %-34s %3d/%-3d moving  still at %s" % [k, st.mv, st.n, " ".join(st.at)])
