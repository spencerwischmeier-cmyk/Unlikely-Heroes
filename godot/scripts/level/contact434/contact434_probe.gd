extends Node
## `--contact434-probe=<tsv>` (dev, xvfb + gl_compatibility + `--quality=pc --draw309-pc --no-title --no-cutscenes --no-bots`;
## add `--dshadow382-force` so the PC shadow rules apply on the compatibility renderer): does each moving thing in level 1
## have a visible shadow or contact cue on PC? At 8 common fight / traversal spots Vesk stands on his spot; a roller, a
## hornet and a work crew (Crew Chief at the yard gate, the Crane Bot in the arena) are spawned 7-10 m ahead, a cell is
## dropped and a crate set down beside them. After 3 s the tree is paused and every thing on screen is measured in the
## still picture (gameplay camera):
##   A    the picture as drawn
##   B    the same with the thing's own meshes not casting and every contact cue for it hidden (jumpcue275 dot,
##        contact434 cues)
##   AOFF the same as A with only the contact434 cues hidden (= the game with --no-contact434)
## from those: "below" = how much darker the floor is right under it (a disc 0.45 m across, in luminance, B - A),
## "shadow" = the share of a 3 m disc round that spot darkened by > 0.03 (its sun shadow, wherever it falls), and the
## offset of that darkening from the spot under it ("detached" when it is > 1.2 m away and nothing is under it).
## Things: Vesk (airborne 1.2 m: the jumpcue dot), Dodger, roller, hornet, crew, chief, boss, nearest citizen, the cell,
## the crate, the nearest lift deck. Rows go to the TSV; stills to <tsv>_shots/<spot>.png (A) when `--contact434-shots`.
## Also, with Vesk hidden (visible = false) on his spot, any drawn thing within 1.5 m above his head is listed (HIDDEN rows).
const F := preload("res://scripts/level/flake265/flake265.gd")

const SPOTS := {
	"plaza":   [Vector3(0, 0.1, 40), PI],
	"docks":   [Vector3(39, 0.1, 24), PI],
	"pier_c":  [Vector3(64, 6.1, -38), -PI / 2],
	"terrace": [Vector3(-32, 0.1, 40), -PI / 2],
	"gardens": [Vector3(-23, 8.9, -36), PI / 2],
	"junk":    [Vector3(0, 0.5, 91), PI],
	"yard":    [Vector3(0, 0.1, -62), PI],
	"arena":   [Vector3(0, 0.1, -84), PI],
}
var out := ""
var shots := false
var rows: Array = []
var only: Array = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--contact434-probe="): out = a.get_slice("=", 1)
		if a == "--contact434-shots": shots = true
		if a.begins_with("--contact434-only="): only = Array(a.get_slice("=", 1).split(","))
	if shots: DirAccess.make_dir_recursive_absolute(out + "_shots")
	_run.call_deferred()

func _wait(n: int) -> bool:
	for i in n:
		if not await F.frame(self): return false
	return true

func _game_wait(sec: float) -> bool:
	var t := 0.0
	while t < sec:
		if not await F.frame(self): return false
		t += get_process_delta_time()
	return true

func _img() -> Image:
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()

func _cues() -> Array:
	var c: Array = []
	var C = get_parent().get_node_or_null("Contact434")
	if C: c.append_array(C.cue_nodes())
	return c

func _row(s: String) -> void:
	rows.append(s); print("[contact434] ", s)

func _run() -> void:
	if not await _wait(30): return
	if not await _game_wait(15.0): return
	var pl = Game.player
	# the level's own spots (layout/spread.gd moves them after the build: the fixed list above stood in mid-air at
	# Pier C, the terrace, the gardens and the yard); `--contact434-only=` may name any debug spot (gallery, dish, sp_lift...)
	var S := {}
	var ds: Dictionary = Game.level.get("debug_spots") if Game.level and Game.level.get("debug_spots") is Dictionary else {}
	for sp in SPOTS: S[sp] = ds.get(sp, SPOTS[sp])
	for sp in only: if ds.has(sp) and not S.has(sp): S[sp] = ds[sp]
	for sp in S:
		if not only.is_empty() and not only.has(sp): continue
		await _spot(sp, S[sp][0], S[sp][1])
	await _disc_test()
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string("spot\tthing\tdist\theight\tbelow_off\tbelow_on\tshadow\toffset\tflags\tsx\tsy\tpx_m\timg\tcanvas\n")
	for r in rows: f.store_string(r + "\n")
	f.close()
	print("[contact434] done")
	get_tree().paused = false
	get_tree().quit()

var cam: Camera3D

## a direction from the spot whose three spawn points and the cell / crate points all have floor near his level
func _dir(at: Vector3, yaw: float) -> Vector3:
	for k in 8:
		var y := yaw + k * PI / 4.0
		var f := Vector3(sin(y + PI), 0, cos(y + PI))
		var r := f.cross(Vector3.UP).normalized()
		var ok := true
		for p in [f * 8.0 - r * 3.0, f * 9.0 + r * 2.5, f * 7.0, f * 4.0 + r * 1.5, f * 5.0 - r * 2.0, -f * 5.5]:
			var g := _floor(at + p)
			if absf(g.y - at.y) > 1.5 or g == at + p: ok = false
		if ok: return f
	return Vector3(sin(yaw + PI), 0, cos(yaw + PI))

func _spot(sp: String, at0: Vector3, yaw: float) -> void:
	var pl = Game.player
	get_tree().paused = false
	Game.input_locked = true
	var at := _floor(at0)
	print("[contact434] spot %s start" % sp)
	pl.set_physics_process(false)
	pl.velocity = Vector3.ZERO
	pl.global_position = at
	pl.visible = true
	var fwd := _dir(at, yaw)
	pl.rotation.y = atan2(fwd.x, fwd.z)
	if cam == null:
		cam = Camera3D.new(); cam.name = "Contact434Cam"; cam.fov = 62.0; cam.far = 2000.0; add_child(cam)
	cam.current = true
	# from behind and to one side, high enough that Vesk never stands between the lens and the floor under the others
	var side := fwd.cross(Vector3.UP).normalized()
	cam.global_position = at - fwd * 3.0 - side * 5.0 + Vector3(0, 7.5, 0)
	cam.look_at(at + fwd * 5.0 + Vector3(0, 0.2, 0))
	# clear what the last spot left
	for b in get_tree().get_nodes_in_group("bots"): if is_instance_valid(b): b.queue_free()
	if is_instance_valid(_boss): _boss.queue_free()
	if not await _game_wait(0.5): return
	var right := fwd.cross(Vector3.UP).normalized()
	var spawned := {}
	var z := Rect2(Vector2(at.x - 30, at.z - 30), Vector2(60, 60))
	var p0 := _floor(at + fwd * 8.0 - right * 3.0)
	var p1 := _floor(at + fwd * 9.0 + right * 2.5)
	var p2 := _floor(at + fwd * 7.0)
	spawned.roller = Game.main.spawn_bot("roller", p0, z)
	spawned.hornet = Game.main.spawn_bot("hornet", p1, z)
	spawned[("chief" if sp == "yard" else "crew")] = Game.main.spawn_bot("chief" if sp == "yard" else "crew", p2, z)
	if sp == "arena":
		var CB := load("res://scripts/cranebot.gd")
		_boss = CB.new(); _boss.combat = Game.combat; _boss.player = Game.player
		_boss.spawn_roller = func(_p: Vector3): pass
		Game.main.add_child(_boss)
		_boss.spawn(at + fwd * 14.0, Rect2(Vector2(at.x - 22, at.z - 32), Vector2(44, 34)))
		spawned.boss = _boss
	Game.combat.drop_cell(_floor(at + fwd * 4.0 + right * 1.5) + Vector3(0, 1.0, 0))
	var cr = Game.main.get_node_or_null("Crates")
	var crate = cr.spawn(_floor(at + fwd * 5.0 - right * 2.0) + Vector3(0, 0.6, 0)) if cr and cr.has_method("spawn") else null
	if not await _game_wait(1.5): return
	# the drop-ins are left hanging while input is locked: set each on its mark (the hornet at a usual hover, 3.5 m)
	for k in spawned:
		var b = spawned[k]
		if k == "boss" or b == null or not is_instance_valid(b): continue
		var mark: Vector3 = p1 if k == "hornet" else (p0 if k == "roller" else p2)
		(b as Node3D).global_position = mark + Vector3(0, 3.5 if k == "hornet" else 0.0, 0)
	if not await _game_wait(3.0): return
	for k in spawned:
		var b = spawned[k]
		if k == "hornet" and b != null and is_instance_valid(b): (b as Node3D).global_position = p1 + Vector3(0, 3.5, 0)
	if not await _wait(3): return
	pl.global_position = at + Vector3(0, 1.2, 0)
	pl.set("grounded", false)
	if not await _wait(4): return
	get_tree().paused = true
	if not await _wait(3): return
	var things: Array = []
	things.append(["vesk", pl])
	var dg: Node = Game.main.get_node_or_null("DodgerDrone")
	if dg: things.append(["dodger", dg])
	for k in spawned: if spawned[k] != null and is_instance_valid(spawned[k]): things.append([k, spawned[k]])
	var cit := _citizen(at)
	if cit: things.append(["citizen", cit])
	var cell := _cell(at)
	if cell: things.append(["cell", cell])
	if crate and is_instance_valid(crate): things.append(["crate", crate])
	var lift := _lift(at)
	if lift: things.append(["lift", lift])
	print("[contact434] spot %s measuring %d things" % [sp, things.size()])
	if OS.get_cmdline_user_args().has("--contact434-diag"):
		var C = get_parent().get_node_or_null("Contact434")
		print("[c4diag] C=", C, " inside=", C.is_inside_tree() if C else false, " pm=", C.process_mode if C else -1, " can=", C.can_process() if C else false)
		for c in _cues(): print("[c4diag] dot ", c.name, " vis ", c.visible, " vit ", c.is_visible_in_tree(), " at ", (c as Node3D).global_position, " a ", (c as MeshInstance3D).material_override.get_shader_parameter("a"))
		var jd: Node = get_parent().find_child("Jumpcue275Dot", true, false)
		print("[c4diag] jumpcue ", jd, " vis ", jd.visible if jd else false, " grounded ", pl.get("grounded"), " riding ", pl.get("riding"))
		for t in things: print("[c4diag] thing ", t[0], " at ", (t[1] as Node3D).global_position, " vit ", (t[1] as Node3D).is_visible_in_tree())
		var dd: Array = _cues()
		if jd: dd.append(jd)
		for c in dd:
			if not c.visible: continue
			var gc := c as GeometryInstance3D
			var mm := gc.material_override as ShaderMaterial
			print("[c4diag] st ", c.name, " layers ", gc.layers, " vr ", gc.visibility_range_begin, "-", gc.visibility_range_end, " tr ", gc.transparency, " so ", gc.sorting_offset, " ecm ", gc.extra_cull_margin, " ovl ", gc.material_overlay, " prio ", mm.render_priority if mm else 0, " next ", mm.next_pass if mm else null, " xf ", gc.global_transform, " camcull ", cam.cull_mask, " near ", cam.near)
			if mm and mm.shader: print("[c4diag] code ", mm.shader.code.replace("\n", " | "))
		for c in _cues():
			if not c.visible: continue
			var cp: Vector3 = (c as Node3D).global_position
			for g in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
				var gi := g as GeometryInstance3D
				if not gi.is_visible_in_tree() or gi == c: continue
				var bb: AABB = gi.global_transform * gi.get_aabb()
				if bb.size.length() > 400.0: continue
				if cp.x < bb.position.x or cp.x > bb.end.x or cp.z < bb.position.z or cp.z > bb.end.z: continue
				if bb.end.y < cp.y - 0.6 or bb.position.y > cp.y + 0.6: continue
				var mat: Material = gi.material_override
				if mat == null and gi is MeshInstance3D and (gi as MeshInstance3D).mesh: mat = (gi as MeshInstance3D).mesh.surface_get_material(0)
				var tr := ""
				if mat is BaseMaterial3D: tr = "T%d" % (mat as BaseMaterial3D).transparency
				elif mat is ShaderMaterial and (mat as ShaderMaterial).shader: tr = "SH " + ((mat as ShaderMaterial).shader.code.get_slice("\n", 1).left(90)) + " prio %d" % mat.render_priority
				print("[c4diag] under ", c.name, " ", gi.get_path(), " top %.3f bot %.3f " % [bb.end.y, bb.position.y], gi.get_class(), " ", tr)
		get_tree().quit(); return
	var A: Image = await _img()
	if shots: A.save_png("%s_shots/%s.png" % [out, sp])
	var cues := _cues()
	for c in cues: c.visible = false
	if not await _wait(2): return
	var AOFF: Image = await _img()
	if shots: AOFF.save_png("%s_shots/%s_off.png" % [out, sp])
	for c in cues: c.visible = true
	for t in things: await _measure(sp, t[0], t[1], A, AOFF)
	# hidden Vesk: what is drawn over his spot
	pl.visible = false
	if not await _wait(3): return
	var head: Vector3 = (pl as Node3D).global_position + Vector3(0, 1.8, 0)
	for g in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		if not gi.is_visible_in_tree() or not gi.is_inside_tree(): continue
		var bb: AABB = gi.global_transform * gi.get_aabb()
		if bb.size.length() > 4.0: continue
		var c := bb.get_center()
		if Vector2(c.x - head.x, c.z - head.z).length() < 1.2 and c.y > head.y - 0.6 and c.y < head.y + 1.6:
			_row("%s\tHIDDEN %s\t-\t%.1f\t-\t-\t-\t-\t%s" % [sp, gi.get_path(), c.y - pl.global_position.y, gi.get_class()])
	pl.visible = true

var _boss: Node3D = null

func _floor(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 6, 0), p - Vector3(0, 20, 0)); q.collision_mask = 1
	q.exclude = [Game.player.get_rid()]
	var h: Dictionary = (Game.player as Node3D).get_world_3d().direct_space_state.intersect_ray(q)
	return h.position if not h.is_empty() else p

func _citizen(at: Vector3) -> Node3D:
	var best: Node3D = null; var bd := 25.0
	for n in get_parent().get_children():
		var ppl = n.get("people")
		if not (ppl is Array): continue
		for p in ppl:
			if not (p is Dictionary) or not p.has("node"): continue
			var nd = p.node
			if not (nd is Node3D) or not is_instance_valid(nd) or not (nd as Node3D).is_visible_in_tree(): continue
			var d := (nd as Node3D).global_position.distance_to(at)
			if d < bd and _on_screen((nd as Node3D).global_position): bd = d; best = nd
	return best

func _cell(at: Vector3) -> Node3D:
	for p in Game.combat.get("pickups"):
		if p is Dictionary and p.get("kind", "") == "cell" and is_instance_valid(p.node) and (p.node as Node3D).global_position.distance_to(at) < 12.0: return p.node
	return null

func _lift(at: Vector3) -> Node3D:
	var best: Node3D = null; var bd := 30.0
	for mv in Game.level.get("movers") if Game.level.get("movers") != null else []:
		if not is_instance_valid(mv.body): continue
		var d: float = (mv.body as Node3D).global_position.distance_to(at)
		if d < bd and _on_screen((mv.body as Node3D).global_position): bd = d; best = mv.body
	return best

func _on_screen(p: Vector3) -> bool:
	if cam == null or cam.is_position_behind(p): return false
	var s := cam.unproject_position(p)
	var r := get_viewport().get_visible_rect()
	return r.grow(-10).has_point(s)

## screen point in picture pixels (unproject_position already gives the viewport's own pixels, not the 1600x900 canvas)
func _px(p: Vector3) -> Vector2:
	return cam.unproject_position(p)

func _rids(n: Node) -> Array:
	var out_: Array = []
	if n is CollisionObject3D: out_.append((n as CollisionObject3D).get_rid())
	for c in n.find_children("*", "CollisionObject3D", true, false): out_.append((c as CollisionObject3D).get_rid())
	return out_

func _lum(im: Image, c: Vector2, r: float) -> float:
	var s := 0.0; var n := 0
	var ri := int(ceil(r))
	for y in range(-ri, ri + 1, maxi(1, ri / 4)):
		for x in range(-ri, ri + 1, maxi(1, ri / 4)):
			if x * x + y * y > r * r: continue
			var px := Vector2i(int(c.x) + x, int(c.y) + y)
			if px.x < 0 or px.y < 0 or px.x >= im.get_width() or px.y >= im.get_height(): continue
			s += im.get_pixelv(px).get_luminance(); n += 1
	return s / maxf(n, 1)

func _measure(sp: String, name_: String, n: Node3D, A: Image, AOFF: Image) -> void:
	var pos := n.global_position
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 0.3, 0), pos - Vector3(0, 30, 0)); q.collision_mask = 1
	q.exclude = _rids(n) + [Game.player.get_rid()]
	var h := n.get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty():
		_row("%s\t%s\t-\t-\t-\t-\t-\t-\tNO_FLOOR" % [sp, name_]); return
	var g: Vector3 = h.position
	if cam.is_position_behind(g) or not get_viewport().get_visible_rect().grow(-10).has_point(cam.unproject_position(g)):
		_row("%s\t%s\t%.1f\t%.1f\t-\t-\t-\t-\tOFF_SCREEN" % [sp, name_, cam.global_position.distance_to(pos), pos.y - g.y]); return
	var sc := _px(g)
	# the floor point itself seen from the lens? (Vesk or a prop between them makes the below numbers meaningless)
	var lq := PhysicsRayQueryParameters3D.create(cam.global_position, g + Vector3(0, 0.05, 0)); lq.collision_mask = 0xFFFFFFFF
	lq.exclude = _rids(n)
	var lh := n.get_world_3d().direct_space_state.intersect_ray(lq)
	var blocked := not lh.is_empty() and (lh.position as Vector3).distance_to(g) > 0.35
	var dist := cam.global_position.distance_to(g)
	var px_m := _px(g).distance_to(_px(g + cam.global_basis.x * 1.0))
	# B: its own meshes not casting, every cue hidden
	var keep := {}
	var ms: Array = []
	if n is GeometryInstance3D: ms.append(n)
	for m in n.find_children("*", "GeometryInstance3D", true, false): ms.append(m)
	for m in ms:
		keep[m] = (m as GeometryInstance3D).cast_shadow
		(m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cues := _cues()
	var dot: Node = get_parent().find_child("Jumpcue275Dot", true, false)
	if dot: cues.append(dot)
	var vis := {}
	for c in cues: vis[c] = c.visible; c.visible = false
	if not await _wait(2): return
	var B: Image = await _img()
	if shots: B.save_png("%s_shots/%s_%s_B.png" % [out, sp, name_])
	for m in keep: (m as GeometryInstance3D).cast_shadow = keep[m]
	for c in vis: c.visible = vis[c]
	if not await _wait(1): return
	var r := maxf(px_m * 0.45, 2.0)
	var below_on := _lum(B, sc, r) - _lum(A, sc, r)
	var below_off := _lum(B, sc, r) - _lum(AOFF, sc, r)
	# its shadow anywhere within 3 m of the spot under it (A vs B)
	var R := px_m * 3.0
	var cnt := 0; var tot := 0; var cen := Vector2.ZERO
	var step := maxi(1, int(R / 30.0))
	for y in range(int(-R), int(R) + 1, step):
		for x in range(int(-R), int(R) + 1, step):
			if x * x + y * y > R * R: continue
			var p := Vector2i(int(sc.x) + x, int(sc.y) + y)
			if p.x < 0 or p.y < 0 or p.x >= A.get_width() or p.y >= A.get_height(): continue
			tot += 1
			if B.get_pixelv(p).get_luminance() - AOFF.get_pixelv(p).get_luminance() > 0.03:
				cnt += 1; cen += Vector2(x, y)
	var share := float(cnt) / maxf(tot, 1)
	var off := (cen / maxf(cnt, 1)).length() / maxf(px_m, 0.01) if cnt > 0 else -1.0
	var flags: Array = []
	if blocked: flags.append("FLOOR_BLOCKED")
	if below_off < 0.02 and below_on < 0.02: flags.append("NO_CUE_BELOW")
	if share > 0.01 and off > 1.2 and below_off < 0.02: flags.append("DETACHED")
	if share < 0.005 and below_off < 0.02: flags.append("NO_SHADOW")
	if below_on - below_off > 0.02 and share > 0.01 and off >= 0.0 and off < 1.2: flags.append("DOUBLE?")
	_row("%s\t%s\t%.1f\t%.2f\t%.3f\t%.3f\t%.3f\t%.2f\t%s\t%.1f\t%.1f\t%.1f\t%s\t%s" % [sp, name_, dist, pos.y - g.y, below_off, below_on, share, off, ",".join(flags), sc.x, sc.y, px_m, Vector2(A.get_size()), get_viewport().get_visible_rect().size])

## sky429's black disc: Vesk hidden (visible = false) on the terrace spot, the camera where sky429's terrace view was
## (3 m behind, 2.2 m up, looking out). Pictures: as is, Dodger's lens hidden, the whole drone hidden, Vesk shown again;
## the darkest small blob near the expected point is measured in each (DISC rows), and the drone's state printed.
func _disc_test() -> void:
	get_tree().paused = false
	var pl = Game.player
	for b in get_tree().get_nodes_in_group("bots"): if is_instance_valid(b): b.queue_free()
	if is_instance_valid(_boss): _boss.queue_free()
	var spot := _floor(Vector3(-32, 0.1, 40))
	var o := Vector3(-1, 0, 0.25).normalized()
	pl.global_position = spot
	pl.visible = false
	cam.global_position = spot + Vector3(0, 2.2, 0) - o * 3.0
	cam.look_at(cam.global_position + o * 100.0 + Vector3(0, tan(deg_to_rad(4.0)) * 100.0, 0))
	if not await _game_wait(3.0): return
	var dg: Node3D = Game.main.get_node_or_null("DodgerDrone")
	var lens: Node3D = dg.find_child("Lens", true, false) if dg else null
	var body: Node = dg.find_child("DodgerBody", true, false) if dg else null
	var info := "drone %s visible %s" % [(dg.global_position - spot).snapped(Vector3.ONE * 0.1) if dg else "-", dg.is_visible_in_tree() if dg else "-"]
	if body:
		for m in body.find_children("*", "MeshInstance3D", true, false):
			var mm := m as MeshInstance3D
			var mat = mm.get_active_material(0)
			info += "; body mesh layers %d visible %s mat %s" % [mm.layers, mm.is_visible_in_tree(), mat.get_class() if mat else "-"]
			if mat is BaseMaterial3D: info += " fade %d %.2f-%.2f transp %d" % [(mat as BaseMaterial3D).distance_fade_mode, (mat as BaseMaterial3D).distance_fade_min_distance, (mat as BaseMaterial3D).distance_fade_max_distance, (mat as BaseMaterial3D).transparency]
			break
	if lens: info += "; lens layers %d, %.1f m from the camera" % [(lens as VisualInstance3D).layers, lens.global_position.distance_to(cam.global_position)]
	_row("disc\tDISC_STATE\t-\t-\t-\t-\t-\t-\t" + info)
	get_tree().paused = true
	if not await _wait(3): return
	var imgs := {}
	imgs.as_is = await _img()
	if lens:
		lens.visible = false
		if not await _wait(2): return
		imgs.no_lens = await _img()
		lens.visible = true
	if dg:
		dg.visible = false
		if not await _wait(2): return
		imgs.no_drone = await _img()
		dg.visible = true
	pl.visible = true
	if not await _wait(2): return
	imgs.vesk_shown = await _img()
	if shots: (imgs.as_is as Image).save_png("%s_shots/disc_as_is.png" % out)
	# where is the darkest blob in the as-is picture near the middle-top, and how dark is that spot in the others
	var im: Image = imgs.as_is
	var best := 9.0; var at := Vector2i.ZERO
	for y in range(80, 420, 4):
		for x in range(300, 980, 4):
			var l := _lum(im, Vector2(x, y), 5.0)
			if l < best: best = l; at = Vector2i(x, y)
	var line := "blob at %s lum %.3f" % [at, best]
	for k in imgs: line += "; %s %.3f" % [k, _lum(imgs[k], Vector2(at), 5.0)]
	if dg: line += "; drone on screen at %s" % [_px(dg.global_position)]
	if lens: line += ", lens at %s" % [_px(lens.global_position)]
	_row("disc\tDISC\t-\t-\t-\t-\t-\t-\t" + line)
	get_tree().paused = false
