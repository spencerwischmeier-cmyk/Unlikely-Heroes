extends Node
## muzzle385 logger (`--muzzle385-log=<file>`; use with --fixed-fps 60/144/240 and muzzle385_drive.gd): every drawn frame,
## for every shot: how far the drawn muzzle flash sits from the drawn barrel, how far a new bolt's trail tail pokes back
## behind where the bolt left (into Vesk) or near the lens, the angle between the bolt's flight and the reticle's point,
## whether the flash light shines with the gun inside a wall, the flash core's brightest channel, and (Arc Lancer) how
## long the coil glow takes to cool after the last shot. Rows: one per shot; summary per weapon x scenario at the end.
var out := ""
static var tag := "-"
var rows: PackedStringArray = []
var shots := {}        # flash root id -> current shot row dict
var bolts := {}        # bolt node id -> dict
var _last_fire := {}   # weapon -> flashes_shown seen
var heat_rel := -1.0
var heat_times: Array = []
var frame := 0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--muzzle385-log="): out = a.substr(16)
	process_priority = 10700
	set_process(out != "")

func _process(dt: float) -> void:
	frame += 1
	var pl = Game.player
	var c = Game.combat
	if pl == null or c == null or c.feel == null or not is_instance_valid(pl): return
	var feel = c.feel
	var cam: Camera3D = get_viewport().get_camera_3d()
	var space: PhysicsDirectSpaceState3D = (pl as Node3D).get_world_3d().direct_space_state
	var ref := _drawn_muzzle(pl)
	# flashes
	for id in feel.flashes:
		var f: Dictionary = feel.flashes[id]
		var r: Node3D = f.root
		var rid := r.get_instance_id()
		if not r.visible:
			if shots.has(rid): _close(rid)
			continue
		if not shots.has(rid) or float(f.t) < float(shots[rid].t_last):
			if shots.has(rid): _close(rid)
			var core: MeshInstance3D = f.core
			var pk := 0.0
			if core.material_override is StandardMaterial3D:
				var cc := (core.material_override as StandardMaterial3D).albedo_color
				pk = maxf(cc.r, maxf(cc.g, cc.b))
			var chest: Vector3 = (pl as Node3D).global_position + Vector3(0, 1.2, 0)
			var gun := ref
			var q := PhysicsRayQueryParameters3D.create(chest, gun, 1, [(pl as CollisionObject3D).get_rid()])
			var wall := not space.intersect_ray(q).is_empty()
			shots[rid] = { wpn = id, tag = tag, t_last = 0.0, n = 0, off_max = 0.0, off_sum = 0.0, peak = pk, wall = wall, wall_light = 0,
				first_off = -1.0 }
		var s: Dictionary = shots[rid]
		s.t_last = float(f.t)
		var drawn: Vector3 = r.global_position if r.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF else r.get_global_transform_interpolated().origin
		var off := drawn.distance_to(ref)
		s.n += 1; s.off_sum += off; s.off_max = maxf(s.off_max, off)
		if s.first_off < 0.0: s.first_off = off
		var lt: OmniLight3D = feel.flash_light
		if s.wall and lt and lt.visible and lt.light_energy > 0.2: s.wall_light += 1
	# bolts and their trails
	for b in c.bolts:
		var nd = b.get("node")
		if nd == null or not is_instance_valid(nd): continue
		var bid: int = nd.get_instance_id()
		var tr: MeshInstance3D = null
		for ch in nd.get_children():
			if ch is MeshInstance3D and (ch as MeshInstance3D).mesh == feel._cone: tr = ch; break
		if not bolts.has(bid):
			var st: Vector3 = b.get("lo", b.get("o", (nd as Node3D).global_position))      # where it left the gun
			var ang := -1.0
			var v: Vector3 = b.get("vel", Vector3.ZERO)
			if v.length() > 0.1 and pl.aim_point != Vector3.ZERO and (pl.aim_point - st).length() > 2.0:
				ang = rad_to_deg(v.normalized().angle_to((pl.aim_point - st).normalized()))
			bolts[bid] = { kind = b.get("kind", "?"), wpn = b.get("wpn", "?"), tag = tag, start = st, behind = 0.0, lens = 99.0, ang = ang, frames = 0, done = false }
		var e: Dictionary = bolts[bid]
		if e.done or tr == null: continue
		e.frames += 1
		var o: Vector3 = (nd as Node3D).get_global_transform_interpolated().origin
		var fwd: Vector3 = (nd as Node3D).global_basis.y.normalized()
		var vis_len: float = tr.scale.y * (nd as Node3D).global_basis.y.length()
		var tail: Vector3 = o - fwd * vis_len
		e.behind = maxf(e.behind, (e.start - tail).dot(fwd))
		if cam: e.lens = minf(e.lens, _seg_dist(cam.global_position, tail, o))
		if e.frames > 12: e.done = true
	# Arc Lancer coil heat after the last shot
	if c.current == "arc_lancer":
		if Input.is_action_pressed("fire"): heat_rel = -1.0
		elif heat_rel < 0.0 and float(c.heat) > 0.05: heat_rel = 0.0
		elif heat_rel >= 0.0:
			heat_rel += dt
			if float(c.heat) <= 0.05: heat_times.append(heat_rel); heat_rel = -2.0
	if frame % 600 == 0: _save()

func _close(rid: int) -> void:
	var s: Dictionary = shots[rid]
	shots.erase(rid)
	rows.append("SHOT\t%s\t%s\t%d\t%.3f\t%.3f\t%.3f\t%.2f\t%s\t%d" % [s.tag, s.wpn, s.n, s.first_off, s.off_sum / maxf(1, s.n), s.off_max, s.peak, s.wall, s.wall_light])

func _drawn_muzzle(pl) -> Vector3:
	var wm = pl.weapon_models.get(pl.held_weapon)
	if wm and (wm as Node3D).visible and wm.has_meta("muzzle") and wm.get_meta("muzzle"):
		return (wm.get_meta("muzzle") as Node3D).get_global_transform_interpolated().origin
	# (the Arc Lancer is skinned into the hero: its tick muzzle carried by the drawn body)
	var body: Node3D = pl.body
	return body.get_global_transform_interpolated() * (body.global_transform.affine_inverse() * pl._muzzle())

static func _seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	return p.distance_to(a + ab * t)

func _save() -> void:
	for bid in bolts.keys():
		var e: Dictionary = bolts[bid]
		if not e.done: continue
		rows.append("BOLT\t%s\t%s\t%s\t%.3f\t%.3f\t%.2f" % [e.tag, e.wpn, e.kind, e.behind, e.lens, e.ang])
		bolts.erase(bid)
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f:
		f.store_string("\n".join(rows) + "\nHEAT\t%s\n#stats\t%s\n" % [str(heat_times), str(preload("res://scripts/level/muzzle385/muzzle385.gd").stats)])
		f.close()

func _exit_tree() -> void:
	if out != "": _save()
