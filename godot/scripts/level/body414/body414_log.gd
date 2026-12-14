extends Node
## body414 dev logger (`--body414-log=<file.tsv>`, `--body414-tag=`, `--body414-secs=N`): every 0.1 s while a fight is on,
## how much of what the player is aiming at, and of the next attacker, sits behind Vesk's own body on screen
## (body414_sil.gd: ~8000 of his skinned mesh's 36.7k vertices, carried by the live skeleton, splatted into an 8 px grid, gaps closed; parts nearer
## the lens than the middle of his near dither fade don't count, they show the target through).
## Row: t  tgt  tcov  acov  ret  att  boom  pitch  ctx  fix
##   tgt   the bot nearest the crosshair within 15 deg (on screen, alive, within 45 m), its kind
##   tcov  share of the middle 60 % of its drawn bounds behind Vesk (Vesk nearer the lens); acov the same for the attacker
##   att   the next attacker: a bot winding up a shot at Vesk (combat.is_aiming) on screen, else the nearest on-screen
##         bot within 8 m
##   ret   1 = the crosshair itself is on Vesk
##   boom  lens to Vesk's head (m); pitch the view's pitch (deg, + up); ctx: close (boom < 2.6 m), up / down (pitch
##         past +-20 deg), ride, ledge, aim (aim held)
##   fix   body414's own nudge / fade at that moment (on runs)
##   dc    body414's own cover test on the target (of 9 points; its disc model, so OFF runs show what it would see)
##   ta    the target's angle off the crosshair (deg)
##   td    the target's distance from Vesk (m; -1 none)
##   lens  a drawn mesh (not Vesk) crossing the first 0.6 m in front of the lens, by node path (the beta-55 "board fills
##         the lens" check: render-server ray cull, then the mesh's own triangles)
## Summary rows (#sum) at the end; rows rewritten every 5 s.

const Sil := preload("res://scripts/level/body414/body414_sil.gd")
const V176 := preload("res://scripts/level/voice176/voice176.gd")
var out := "/tmp/body414.tsv"
var tag := ""
var secs := 0.0
var t := 0.0
var t0 := -1.0
var tick := 0.0
var sil: Sil = null
var rows: PackedStringArray = []
var sums := {}
var meshes := {}         # bot instance id -> its MeshInstance3D list
var cost_us := 0
var cost_n := 0
var fix_us := 0          # body414's own cost over every frame it ran (its running sum)
var fix_n := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1002
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--body414-log="): out = a.substr(14)
		elif a.begins_with("--body414-tag="): tag = a.substr(14)
		elif a.begins_with("--body414-secs="): secs = float(a.substr(15))
		elif a.begins_with("--body414-shots="): shots = a.substr(16); DirAccess.make_dir_recursive_absolute(shots)
	print("[body414] logging to %s" % out)

var pad := OS.get_cmdline_user_args().has("--body414-pad")    # a pad run: the game treats the input as a controller's (aim assist)
func _process(_dt: float) -> void:
	if pad: preload("res://scripts/pad.gd").using = true
	var now := Time.get_ticks_msec() / 1000.0
	if t0 < 0.0: t0 = now
	t = now - t0
	if secs > 0.0 and t > secs: _write(); get_tree().quit(); return
	if t - tick < 0.1: return
	tick = t
	var pl = Game.player
	var cam := get_viewport().get_camera_3d()
	if pl == null or not is_instance_valid(pl) or cam == null or Game.input_locked: return
	if sil == null:
		sil = Sil.new()
		if not sil.setup(pl, 8000): sil = null; return
		print("[body414] silhouette: %d points" % sil.local.size())
		sil.splat(cam)
		var mn := Vector2(1e9, 1e9); var mx := Vector2(-1e9, -1e9)
		for k in sil.grid: mn = mn.min(Vector2(k) * Sil.CELL); mx = mx.max(Vector2(k) * Sil.CELL)
		print("[body414] check: silhouette cells span %s..%s px; Vesk's feet at %s, head at %s" % [mn, mx, sil.proj(pl.global_position), sil.proj(pl.global_position + Vector3(0, 1.7, 0))])
	if not V176.fight_on(): return
	var c0 := Time.get_ticks_usec()
	sil.splat(cam)
	var vs: Vector2 = sil.vp_size
	var ctr := vs * 0.5
	var fwd := -cam.global_transform.basis.z
	var tgt: Node3D = null; var tbest := deg_to_rad(15.0)
	var att: Node3D = null; var abest := 99.0; var aaim := false
	var combat = Game.combat
	for b in get_tree().get_nodes_in_group("bots"):
		if not (b is Node3D) or b.get("dead") == true or not b.is_inside_tree(): continue
		var bc: Vector3 = b.center() if b.has_method("center") else (b as Node3D).global_position + Vector3(0, 0.6, 0)
		var to := bc - cam.global_position
		var dist := to.length()
		var q := sil.proj(bc)
		if dist > 45.0 or q.z <= 0.0: continue
		if q.x < 0 or q.y < 0 or q.x > vs.x or q.y > vs.y: continue
		var a := fwd.angle_to(to)
		if a < tbest: tbest = a; tgt = b
		var aiming: bool = combat != null and is_instance_valid(combat) and combat.has_method("is_aiming") and combat.is_aiming(b)
		var dv: float = (b as Node3D).global_position.distance_to(pl.global_position)
		if aiming and (not aaim or dv < abest): att = b; abest = dv; aaim = true
		elif not aaim and dv < 8.0 and dv < abest: att = b; abest = dv
	var head: Vector3 = pl.global_position + Vector3(0, 1.5, 0)
	var boom := cam.global_position.distance_to(head)
	var rig = Game.cam
	var pitch: float = rad_to_deg(float(rig.get("pitch"))) if rig else 0.0
	if boom > 8.0: return       # (the camera still flying in after a load or a teleport)
	var ret := sil.covered_at(ctr, 1e9)
	if ret and OS.get_cmdline_user_args().has("--body414-debug"):
		var mn := Vector2(1e9, 1e9); var mx := Vector2(-1e9, -1e9)
		for k in sil.grid: mn = mn.min(Vector2(k) * Sil.CELL); mx = mx.max(Vector2(k) * Sil.CELL)
		var shown := 0
		var inv: Transform3D = (pl as Node3D).global_transform.affine_inverse()
		for i in sil.local.size():
			var w: Vector3 = sil.sk.global_transform * sil.sk.get_bone_global_pose(sil.bones[i]) * sil.local[i]
			var q := sil.proj(w)
			if q.z > 0.0 and Vector2(q.x, q.y).distance_to(ctr) < 24.0 and shown < 6:
				shown += 1
				print("[body414]   pt bone %s local %s px %s" % [sil.sk.get_bone_name(sil.bones[i]), inv * w, q])
		print("[body414] ret t=%.1f cells %s..%s n=%d feet %s head %s vp %s" % [t, mn, mx, sil.grid.size(), sil.proj(pl.global_position), sil.proj(pl.global_position + Vector3(0, 1.7, 0)), vs])
	var tcov := -1.0; var acov := -1.0
	if tgt: _last_rect = _rect(cam, tgt)
	if tgt: tcov = sil.coverage(_rect(cam, tgt), cam.global_position.distance_to(tgt.center() if tgt.has_method("center") else tgt.global_position))
	if att: acov = sil.coverage(_rect(cam, att), cam.global_position.distance_to(att.global_position))
	cost_us += Time.get_ticks_usec() - c0; cost_n += 1
	var ctx := []
	if boom < 2.6: ctx.append("close")
	if pitch > 20.0: ctx.append("up")
	elif pitch < -20.0: ctx.append("down")
	if pl.get("riding") == true: ctx.append("ride")
	if float(pl.get("ledge_t")) > 0.0: ctx.append("ledge")
	if float(pl.get("aim_hold")) > 0.0: ctx.append("aim")
	var fx := ""
	var fixn = get_parent().get_node_or_null("Body414")
	if fixn and fixn.has_method("state"):
		fx = fixn.state(); fix_us = int(fixn.get("cost_sum")); fix_n = int(fixn.get("cost_frames"))
	var ln := _lens(cam, pl)
	if ln != "": _sum("lens_block", 1)
	var ta := rad_to_deg(tbest) if tgt else -1.0
	var dc := -1
	if tgt:
		if disc == null:
			disc = preload("res://scripts/level/body414/body414.gd").new(); disc.bind(pl)
		var live = get_parent().get_node_or_null("Body414")
		if live: disc._fmin = live._fmin; disc._fmax = live._fmax
		disc.discs_now(cam); dc = disc.count(tgt)
	var td: float = (tgt as Node3D).global_position.distance_to(pl.global_position) if tgt else -1.0
	rows.append("%.1f\t%s\t%.2f\t%.2f\t%d\t%s\t%.2f\t%.0f\t%s\t%s\t%s\t%.1f\t%.1f\t%d" % [t, _kind(tgt), tcov, acov, 1 if ret else 0, _kind(att), boom, pitch, ",".join(ctx), fx, ln, td, ta, dc])
	_sum("ticks", 1)
	if shots != "" and ret and not _shot_ret: _shot_ret = true; _save("ret")
	if shots != "" and tcov >= 0.25 and td >= 2.5 and _shot_cov < 2: _shot_cov += 1; _save("cov%d" % _shot_cov)
	if shots != "": _shoot(fx.contains("*") or (fixn == null and dc >= 4 and td >= 2.5 and ta <= 8.0 and boom > 1.8))
	if tgt:
		_sum("tgt_ticks", 1)
		if tcov >= 0.25: _sum("tgt_cov25", 1)
		if tcov >= 0.5: _sum("tgt_cov50", 1)
	if att:
		_sum("att_ticks", 1)
		if acov >= 0.25: _sum("att_cov25", 1)
	if ret: _sum("ret_on_vesk", 1)
	if t - float(sums.get("_w", 0.0)) > 5.0: sums["_w"] = t; _write()

var disc = null    # a body414 kept out of the tree: its cover test, for the dc column
var tris := {}   # mesh instance id -> TriangleMesh (logger only)
func _lens(cam: Camera3D, pl: Node) -> String:
	var a := cam.global_position
	var b := a - cam.global_transform.basis.z * 0.6
	var hit := []
	for id in RenderingServer.instances_cull_ray(a, b, get_viewport().world_3d.scenario):
		var o := instance_from_id(id)
		if not (o is MeshInstance3D) or not (o as Node3D).is_visible_in_tree() or pl.is_ancestor_of(o): continue
		var mi := o as MeshInstance3D
		if mi.mesh == null: continue
		var k := mi.get_instance_id()
		if not tris.has(k): tris[k] = mi.mesh.generate_triangle_mesh()
		var tm: TriangleMesh = tris[k]
		if tm == null: continue
		var inv := mi.global_transform.affine_inverse()
		if tm.intersect_segment(inv * a, inv * b).is_empty(): continue
		var p := str(mi.get_path())
		hit.append(p.substr(maxi(0, p.length() - 70)))
	return ";".join(hit)

## `--body414-shots=<dir>` (xvfb): a frame when the target first goes behind him (on runs: when body414 starts its slide;
## off runs: when its test would), and one 1 s later; up to 4 such moments.
var shots := ""
var _last_rect := Rect2()
var _shot_ret := false
var _shot_cov := 0
var _shot_t := -1.0
var _shot_n := 0
func _shoot(cov: bool) -> void:
	if _shot_n >= 4: return
	if _shot_t < 0.0:
		if cov: _shot_t = t; _save("%02d_a" % _shot_n)
	elif t - _shot_t >= 1.0:
		_save("%02d_b" % _shot_n); _shot_n += 1; _shot_t = -1.0

func _save(nm: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null: return
	img.resize(1280, 720, Image.INTERPOLATE_BILINEAR)
	img.save_png("%s/%s_%s.png" % [shots, tag, nm])
	# the same frame with the logger's view of his body (red cells) and the target's middle box (yellow), to check it
	var sc := 1280.0 / sil.vp_size.x
	var c := int(ceil(Sil.CELL * sc))
	for k: Vector2i in sil.grid:
		var x0 := int(k.x * Sil.CELL * sc); var y0 := int(k.y * Sil.CELL * sc)
		for x in range(x0, mini(x0 + c, 1280)):
			for y in range(y0, mini(y0 + c, 720)):
				if x >= 0 and y >= 0: img.set_pixel(x, y, img.get_pixel(x, y).lerp(Color(1, 0, 0), 0.45))
	var r := Rect2(_last_rect.position * sc, _last_rect.size * sc)
	for x in range(int(r.position.x), int(r.end.x)):
		for y in [int(r.position.y), int(r.end.y)]:
			if x >= 0 and x < 1280 and y >= 0 and y < 720: img.set_pixel(x, y, Color(1, 1, 0))
	for y in range(int(r.position.y), int(r.end.y)):
		for x in [int(r.position.x), int(r.end.x)]:
			if x >= 0 and x < 1280 and y >= 0 and y < 720: img.set_pixel(x, y, Color(1, 1, 0))
	img.save_png("%s/%s_%s_check.png" % [shots, tag, nm])
	print("[body414] shot %s t=%.1f" % [nm, t])

func _sum(k: String, n: int) -> void: sums[k] = int(sums.get(k, 0)) + n

func _kind(b) -> String:
	if b == null: return "-"
	return str(b.kind()) if b.has_method("kind") else str(b.name)

func _rect(cam: Camera3D, b: Node) -> Rect2:
	var id := b.get_instance_id()
	if not meshes.has(id): meshes[id] = b.find_children("*", "MeshInstance3D", true, false)
	var r: Rect2 = sil.screen_rect(meshes[id])
	return r.grow_individual(-r.size.x * 0.2, -r.size.y * 0.2, -r.size.x * 0.2, -r.size.y * 0.2)   # its middle 60 %: box corners aren't bot

func _exit_tree() -> void:
	_write()
	if disc: disc.free()

func _write() -> void:
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f == null: return
	var s := "t\ttgt\ttcov\tacov\tret\tatt\tboom\tpitch\tctx\tfix\tlens\ttd\tta\tdc\n" + "\n".join(rows) + "\n"
	for k in sums: if not str(k).begins_with("_"): s += "#sum\t%s\t%d\n" % [k, sums[k]]
	s += "#cost\tlog_us_avg\t%.0f\n#cost\tfix_us_avg\t%.1f\n#tag\t%s\n" % [float(cost_us) / maxi(cost_n, 1), float(fix_us) / maxi(fix_n, 1), tag]
	f.store_string(s)
