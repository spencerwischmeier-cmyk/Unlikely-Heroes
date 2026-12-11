extends Node
## `--sky208-scan` (dev): after sky208 has settled (or with --no-sky208 on the plain movers), sweeps every sky mover
## along its path and prints how many static boxes (global, no cables) its ship box crosses. Quits afterwards.
var L: Node3D
var _boxes: Array = []

func _ready() -> void:
	_go.call_deferred()

func _bx(n: Node) -> AABB:
	var box := AABB(); var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		var b: AABB = m.global_transform * m.get_aabb()
		box = b if first else box.merge(b); first = false
	return box

var _u := 0.0
func _hits(bx: AABB, seen: Dictionary) -> void:
	for s in _boxes:
		if bx.intersects(s) and not seen.has(s):
			seen[s] = _u
			if OS.get_cmdline_user_args().has("--sky208-detail"): print("      u=%.2f ship %s hits %s" % [_u, bx, s])

func _go() -> void:
	for i in 700:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	L = Game.level
	var S: Node = L.get_node_or_null("Sky208")
	if S: 
		_boxes = S.boxes
		print("[sky208-scan] sky208 on, ", S.stats)
	else:
		# same gather as sky208 would do, for the untouched movers
		var P: Node = load("res://scripts/level/sky208/sky208.gd").new(); P.L = L
		P._gather_prepare()
		while not P._gather_chunk(): pass
		_boxes = P.boxes
		print("[sky208-scan] sky208 off, boxes ", _boxes.size())
	var A: Node = L.find_child("DocksAnim", true, false)
	var tot := 0
	if A:
		var k := 0
		for ln in A.lanes:
			var seen := {}
			var len: float = ln.len
			for i in 301:
				ln.u = i / 300.0; _u = ln.u
				if S: S._dock_lanes()
				else:
					var pos: Vector3 = ln.a.lerp(ln.b, ln.u); ln.node.position = pos
				var bx := _bx(ln.node)
				_hits(bx.grow(1.0), seen)
			print("[sky208-scan] dock_lane%d hits=%d" % [k, seen.size()]); tot += seen.size(); k += 1
	var R: Node = L.find_child("RouteLife", true, false)
	if R:
		var k := 0
		var t0: float = R.t
		for sp in R.ships:
			var seen := {}
			var per := TAU / absf(float(sp[4]))
			for i in 361:
				R.t = t0 + per * i / 360.0
				if S: R._process(0.0); S._orbit_ships()
				else: R._process(0.0)
				_hits(_bx(sp[0]).grow(1.0), seen)
			print("[sky208-scan] route_ship%d hits=%d" % [k, seen.size()]); tot += seen.size(); k += 1
		R.t = t0
	var l70: Node = null
	for c in L.get_children():
		if c.get("cars") != null and c.get("gulls") != null and c.get("flags") != null: l70 = c
	if l70:
		var k := 0
		for c in l70.cars:
			var seen := {}
			var n: Node3D = c.n
			var box0 := _bx(n)
			var e = null
			if S:
				for q in S._cars:
					if q.c == c: e = q
			for i in 201:
				var u := i / 200.0
				var p: Vector3 = (c.a as Vector3).lerp(c.b, u)
				if e != null: p.y += S.lift_at(e, u)
				n.position = p
				var d: Vector3 = c.b - c.a
				n.rotation = Vector3(0, atan2(d.x, d.z) + PI + float(c.yo), 0)
				_hits(_bx(n).grow(0.5), seen)
			print("[sky208-scan] l70_car%d hits=%d (lane y %.0f)" % [k, seen.size(), c.a.y]); tot += seen.size(); k += 1
	print("[sky208-scan] TOTAL hits ", tot)
	get_tree().quit()
