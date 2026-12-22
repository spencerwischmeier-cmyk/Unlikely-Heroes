extends Node
## life498 dev (`--life498-at=x,z`): every 10 s, the citizens within 2 m of the point (path, position, visible) and the
## react44 / react71 props within 3.5 m (kind, sub, root, drawn box, whether left492's test meets each citizen).
const L492 := preload("res://scripts/level/left492/left492.gd")
const P231 := preload("res://scripts/level/clip231/clip231_probe.gd")
var at := Vector3.ZERO
var t := 0.0
var _next := 3.0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--life498-at="):
			var xz := a.substr(13).split(",")
			at = Vector3(float(xz[0]), 0, float(xz[1]))

func _process(dt: float) -> void:
	t += dt
	if t < _next: return
	_next = t + 10.0
	var cits: Array = []
	var st: Array = [Game.main]
	while not st.is_empty():
		var n: Node = st.pop_back()
		if n is Node3D and P231._is_citizen(n):
			var p: Vector3 = (n as Node3D).global_position
			if Vector2(p.x - at.x, p.z - at.z).length() < 2.0: cits.append(n)
			continue
		for c in n.get_children(): st.append(c)
	for n in cits:
		print("[life498-at] t=%.0f citizen %s at %s visible %s scale %.2f" % [t, (n as Node).get_path(), (n as Node3D).global_position.snapped(Vector3.ONE * 0.01), (n as Node3D).is_visible_in_tree(), (n as Node3D).global_transform.basis.get_scale().y])
	for r in get_parent().get_children():
		if not (r.get_script() and String(r.get_script().resource_path).ends_with("react/react44.gd")): continue
		for it in r.items:
			if not (it.get("node") is Node3D): continue
			var root: Node3D = L492.prop_root(it)
			var h: Vector3 = root.global_position
			if Vector2(h.x - at.x, h.z - at.z).length() > 3.5: continue
			var bx := L492.boxes(root)
			var ab := AABB()
			for i in bx.size(): ab = bx[i] if i == 0 else ab.merge(bx[i])
			var hit := []
			for n in cits: hit.append(L492.hits(bx, (n as Node3D).global_position, 1.7))
			print("[life498-at] t=%.0f %s %s %s root %s at %s home %s box %s..%s state %s hits %s" % [t, r.name, it.kind, it.get("sub", ""), root.name, h.snapped(Vector3.ONE * 0.01), (it.home as Vector3).snapped(Vector3.ONE * 0.01), ab.position.snapped(Vector3.ONE * 0.01), ab.end.snapped(Vector3.ONE * 0.01), it.get("state", "-"), hit])
