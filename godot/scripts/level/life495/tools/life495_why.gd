extends Node
## life495 dev (`--life495-why`, with `--clip231-probe`): which crowd people clip231's visible-mesh test catches, and what
## life495 had to do with them. Every 0.5 s each crowd person within 40 m of Vesk gets clip231's two body balls tested
## against the probe's own copy of the level's still meshes; a hit prints (once per person and state) the person's state,
## speed, path and life495 marks: in a chat (l495), on the way to one (go), just out of one (cooldown l495_cd ahead),
## greeted lately (l495_gc), cargo (l495c). Totals by mark at the end of every 60 s.

const U371 := preload("res://scripts/level/use371/use371.gd")
var acc := 0.0
var tt := 0.0
var seen := {}
var tot := {}
var _q := PhysicsShapeQueryParameters3D.new()
var _sp := SphereShape3D.new()

func _ready() -> void:
	_sp.radius = 0.2; _q.shape = _sp; _q.collision_mask = 0xFFFFFFFF

func _process(dt: float) -> void:
	acc += dt; tt += dt
	if acc < 0.5: return
	acc = 0.0
	var pr: Node = Game.level.get_node_or_null("Clip231Probe") if Game.level else null
	if pr == null or not pr.get("settled") or not (pr.vspace as RID).is_valid(): return
	var crowd: Node = U371.find_crowd(get_tree())
	var l5: Node = Game.level.get_node_or_null("Life495")
	if crowd == null or Game.player == null: return
	var vis := PhysicsServer3D.space_get_direct_state(pr.vspace)
	var vp: Vector3 = Game.player.global_position
	for p in crowd.people:
		if p.state == "gone" or not is_instance_valid(p.node) or not (p.node as Node3D).visible: continue
		if p.has("sl"): continue
		if (p.pos as Vector3).distance_to(vp) > 40.0: continue
		var what := ""
		var n3: Node3D = p.node
		for h in [0.45, 1.05]:
			_q.transform = Transform3D(Basis(), n3.global_position + Vector3(0, h * n3.global_transform.basis.get_scale().y, 0))
			for r in vis.intersect_shape(_q, 1):
				what = String(pr.vnames.get("%d:%d" % [(r.rid as RID).get_id(), int(r.shape)], "?")); break
			if what != "": break
		var mark := "none"
		var t5: float = float(l5.t) if l5 != null else 0.0
		if p.has("l495c"): mark = "cargo"
		elif p.has("l495"): mark = "chat_go" if (l5 != null and is_same(p.l495.get("go"), p)) else "chat"
		elif p.has("l495s"): mark = "serve"
		elif t5 < float(p.get("l495_cd", -1.0)): mark = "after_chat"
		elif t5 < float(p.get("l495_gc", -1.0)): mark = "greeted"
		elif p.has("u371"): mark = "u371"
		var k0 := "%s|%s" % [mark, p.state]
		tot[k0 + "|n"] = int(tot.get(k0 + "|n", 0)) + 1
		if what == "": continue
		tot[k0 + "|hit"] = int(tot.get(k0 + "|hit", 0)) + 1
		var k := "%d|%s|%s" % [n3.get_instance_id(), p.state, mark]
		if seen.has(k): continue
		seen[k] = true
		var path: PackedVector3Array = p.get("path", PackedVector3Array())
		var nxt: Vector3 = path[int(p.pi)] if int(p.pi) < path.size() else Vector3.INF
		var ly: Dictionary = crowd.layers[p.layer]
		print("[life495-why] t=%.1f %s in %s at %s state %s anim %s speed %.1f pi %d/%d next %s walk %d dest %s lib %s" % [tt, mark, what, (p.pos as Vector3).snapped(Vector3.ONE * 0.1), p.state, p.anim, float(p.get("speed", 0.0)), int(p.pi), path.size(), nxt.snapped(Vector3.ONE * 0.1) if nxt != Vector3.INF else "-", crowd._walk_at(ly, crowd._cell(ly, p.pos)), p.get("dest"), p.get("lib", false)])
	if int(tt) % 60 == 0 and tt - floorf(tt) < 0.5:
		var keys := tot.keys(); keys.sort()
		var s := ""
		for kk in keys: s += "%s=%d " % [kk, tot[kk]]
		print("[life495-why] totals t=%.0f %s" % [tt, s])
