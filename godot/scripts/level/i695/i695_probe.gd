extends Node
## i695 dev probe (`--i695-probe`, a real renderer: headless can't read batches back; `--i695-step=<m>`, `--i695-rows=<file>`).
## Every place he could stand, every storey: the footstep set with i695 off and on against the drawn triangles, by surface.
const D := preload("res://scripts/level/i657/i657_drawn.gd")
const I657 := preload("res://scripts/level/i657/i657.gd")
const I695 := preload("res://scripts/level/i695/i695.gd")
const F := preload("res://scripts/level/surf221/surf221.gd")
const F265 := preload("res://scripts/level/flake265/flake265.gd")

var rows := {}
var tab := {}        # where | surface -> [places, right before, right now, spoilt]

func _ready() -> void:
	if DisplayServer.get_name() != "headless": RenderingServer.viewport_set_disable_3d(get_viewport().get_viewport_rid(), true)
	_run.call_deferred()

func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with(k + "="): return a.get_slice("=", 1)
	return d

func _run() -> void:
	for i in 700: if not await F265.frame(self): return
	var L: Node = Game.level
	while I657.inst == null or not I657.inst.ready_ or not F.A671.ready_for(L): if not await F265.frame(self): return
	var d := D.new()
	for gi in L.find_children("*", "GeometryInstance3D", true, false): d.add(gi)
	var pl = Game.player; pl.set_physics_process(false); Game.input_locked = true; pl.riding = false
	var step := float(_arg("--i695-step", "1.5"))
	var sp: PhysicsDirectSpaceState3D = get_viewport().world_3d.direct_space_state
	var body := PhysicsShapeQueryParameters3D.new(); body.shape = CapsuleShape3D.new(); body.collision_mask = 1; body.exclude = [pl.get_rid()]
	body.shape.radius = 0.3; body.shape.height = 1.7
	var seen := {}; var n := 0
	for k: String in L.islands:
		var r: Rect2 = (L.islands[k] as Rect2).grow(4.0); var top := float(L.heights.get(k, 0.0)) + 14.0
		var x := snappedf(r.position.x, step) + 0.13
		while x < r.end.x:
			var z := snappedf(r.position.y, step) + 0.17
			while z < r.end.y:
				var y := top
				for storey in 12:
					var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, y, z), Vector3(x, top - 24.0, z), 1, [pl.get_rid()]))
					if h.is_empty(): break
					var p: Vector3 = h.position; y = p.y - 0.3
					var c := Vector3i(roundi(x * 10), roundi(p.y * 5), roundi(z * 10))
					if seen.has(c) or (h.normal as Vector3).y < 0.7: continue
					seen[c] = true
					if not sp.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.1, 0), p + Vector3(0, 1.7, 0), 1, [pl.get_rid()])).is_empty(): continue
					body.transform.origin = p + Vector3(0, 1.0, 0)
					if not sp.intersect_shape(body, 1).is_empty(): continue          # no room for him there
					pl.global_position = p + Vector3(0, 0.02, 0)
					Snd.director.cur_island = k if (L.islands[k] as Rect2).has_point(Vector2(x, z)) else ""
					n += 1
					I695.on = false; var old: String = Snd.director.surface(); var why: String = F.last_why
					I695.on = true; var now: String = Snd.director.surface()
					var u := d.feet(p); var kd: String = "" if u.is_empty() else String(u.kind)
					var want: String = "gravel" if kd == "gravel" else String(I695.SET.get(kd, ""))
					var place := "a671" if why in ["prop", "garden roof"] else ("lawn" if why.begins_with("cover") else ("floor" if F.slab_at(p) != "" else "rest"))
					_row(place, kd, want, old, now, u, k, p, h.collider, why)
				z += step
			x += step
		if not await F265.frame(self): return
	var t0 := Time.get_ticks_usec(); var worst := 0
	for i in 2000:
		var t1 := Time.get_ticks_usec(); I657.inst.drawn.boxed(pl.global_position + Vector3(i % 40, 0, i / 40)); worst = maxi(worst, Time.get_ticks_usec() - t1)
	print("[i695-probe] %d places; a look-up takes %.0f us, worst %d" % [n, (Time.get_ticks_usec() - t0) / 2000.0, worst])
	var ks := tab.keys(); ks.sort()
	for k in ks: print("[i695-probe] %-22s places %5d  right before %5d  now %5d  spoilt %d" % [k, tab[k][0], tab[k][1], tab[k][2], tab[k][3]])
	ks = rows.keys(); ks.sort_custom(func(a, b): return rows[a][0] > rows[b][0])
	var f := FileAccess.open(_arg("--i695-rows", "user://i695_rows.tsv"), FileAccess.WRITE)
	for k in ks: f.store_line("%d\t%s\t%s" % [rows[k][0], k, rows[k][1]])
	f.close()
	get_tree().quit()

func _row(place: String, kd: String, want: String, old: String, now: String, u: Dictionary, isle: String, p: Vector3, col: Node, why: String) -> void:
	var t: Array = tab.get_or_add("%s | %s" % [place, kd if kd != "" else "?"], [0, 0, 0, 0])
	t[0] += 1; t[1] += int(old == want); t[2] += int(now == want); t[3] += int(old == want and now != want)
	var key := "%s\tdrawn %s\t%s -> %s\t%s\t%s\t%s" % [place, kd, old, now, "ok" if now == want else ("-" if want == "" else "WRONG"), "" if u.is_empty() else _nm(u.node), why + _box(p)]
	if not rows.has(key): rows[key] = [0, "%s %s %s" % [isle, p.snappedf(0.1), _nm(col)]]
	rows[key][0] += 1

## what the game's box lookup took for the ground there
func _box(p: Vector3) -> String:
	var b: Dictionary = I657.inst.drawn.boxed(p)
	if b.is_empty(): return " box none"
	var n: Node = b.node; var m: Mesh = n.mesh if n is MeshInstance3D else n.multimesh.mesh
	return " box %s %s %s %s %s" % [b.kind, "flat" if b.flat else "in", _nm(n), F.S._key(D.material(n, m, 0)), I657.inst.drawn.boxes[b.k].size.snappedf(0.5)]

func _nm(n: Node) -> String:
	var o := []
	while n != null and n != Game.level and o.size() < 4:
		var s := String(n.name)
		o.append("@" if s.begins_with("@") else s.rstrip("0123456789")); n = n.get_parent()
	return "<".join(o)
