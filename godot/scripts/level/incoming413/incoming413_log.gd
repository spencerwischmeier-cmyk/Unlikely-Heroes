extends "res://scripts/level/bounds395/bounds395_probe.gd"
## incoming413 logger (`--incoming413-log=<file>`): every enemy projectile (combat.shots: hornet bolts, Crew Roller and
## Crew Chief shots, the Crane Bot's spray fan, the finale kit's) from spawn to its end. Run under xvfb GL
## (`xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 ...`) so the screen contrast can be read and
## multimesh dressing is real in the sight space; headless still logs everything but contrast.
## Per shot (SHOT line): who fired it (nearest bot at the muzzle), range to Vesk, whether its sound started (a pool player
## with key hornet_shot started at its muzzle that tick) and how far it was from the listener, when it was first on screen
## (in the frustum, in front, lens-to-shot line clear of walls), how it ended (HIT / WALL / OUT / PARRY / DODGED) and:
##   react    for a hit: seconds from first on screen to the hit (never seen = -1)
##   through  a hit where the line from the shot to Vesk's chest crossed a wall (collision) or drawn scenery (sight)
##   clip     the shot flew through drawn scenery that has no collider (sight-space ray on its step, past its first metre,
##            not near a bot); the place is named from bounds395's who-is-here lookup
##   contrast Weber contrast of the shot's core (3 px disc) against a ring 8-14 px round it, min and mean while on screen
##            (every 5th frame with shots on screen; the sil286/cvd272 screen-read method)
## SUM per shooter kind at the end. The sight space (every drawn mesh) is built from bounds395_probe in the first seconds.
var lf: FileAccess
var lt := 0.0
var trk := {}           # shot node id -> record
var built := false
var hurt_at: Array = []  # [t, pos] from Game.player_hit_from this tick
var frame_n := 0
var sums := {}
var img_ok := 0

static func wanted413() -> bool:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--incoming413-log"): return true
	return false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 900
	process_physics_priority = 900
	var out := "user://incoming413.log"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--incoming413-log="): out = a.substr(18)
	lf = FileAccess.open(out, FileAccess.WRITE)
	_lw("RUN incoming413=%s render=%s" % ["off" if OS.get_cmdline_user_args().has("--no-incoming413") else "on", RenderingServer.get_current_rendering_method()])
	Game.player_hit_from.connect(func(p): hurt_at.append([lt, p]))

func _lw(s: String) -> void:
	if lf: lf.store_line(s); lf.flush()

func _exit_tree() -> void:
	for id in trk.keys(): _end(trk[id], "OPEN")
	for k in sums:
		var s: Dictionary = sums[k]
		_lw("SUM %s shots %d hits %d seen %d hits_never_seen %d hits_react_under_0.4 %d no_sound %d clip %d through %d low_contrast %d contrast_mean %.2f" % [k, s.n, s.hit, s.seen, s.unseen_hit, s.fast_hit, s.nosnd, s.clip, s.through, s.lowc, s.csum / maxf(s.cn, 1)])
	_lw("SIGHT built %s pieces %d frames-with-image %d headless %s (multimesh dressing left out)" % [built, n_geo, img_ok, headless])
	for b in bodies: PhysicsServer3D.free_rid(b)
	if vspace.is_valid(): PhysicsServer3D.free_rid(vspace)

func _process(dt: float) -> void:
	if Game.level == null or Game.player == null or not is_instance_valid(Game.player): return
	st += dt
	if not built:
		if phase == "wait":
			if st < 12.0: return   # the level builds until ~10 s (nodes296)
			vspace = PhysicsServer3D.space_create(); PhysicsServer3D.space_set_active(vspace, true)
			_gather(get_tree().root, geo)
			phase = "sight"
		var n := 0
		while gi < geo.size() and n < 600:
			if is_instance_valid(geo[gi]): _add(geo[gi])
			gi += 1; n += 1
		if gi >= geo.size():
			_bake(); mfc.clear(); built = true; phase = "done"
			_lw("SIGHT %d drawn pieces, %d cell bodies (t %.1f)" % [n_geo, bodies.size(), lt])
	frame_n += 1
	if frame_n % 5 == 0: _contrast()

## headless: multimesh instances read as identity (they would all pile up at their parent), so they stay out of sight
var headless := DisplayServer.get_name() == "headless"
func _add(g: GeometryInstance3D) -> void:
	if headless and g is MultiMeshInstance3D: return
	super._add(g)

func _contrast() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var on := []
	for id in trk:
		var r: Dictionary = trk[id]
		if r.vis_now: on.append(r)
	if on.is_empty(): return
	var tex := get_viewport().get_texture()
	if tex == null: return
	var img := tex.get_image()
	if img == null or img.is_empty(): return
	img_ok += 1
	var vs := get_viewport().get_visible_rect().size
	var sx := float(img.get_width()) / vs.x; var sy := float(img.get_height()) / vs.y
	for r in on.slice(0, 4):
		if not is_instance_valid(r.node): continue
		var sp := cam.unproject_position((r.node as Node3D).global_position)
		var cx := int(sp.x * sx); var cy := int(sp.y * sy)
		if cx < 16 or cy < 16 or cx >= img.get_width() - 16 or cy >= img.get_height() - 16: continue
		var core := 0.0; var cn := 0; var ring := 0.0; var rn := 0
		for dy in range(-14, 15):
			for dx in range(-14, 15):
				var d2 := dx * dx + dy * dy
				if d2 <= 9: core += img.get_pixel(cx + dx, cy + dy).get_luminance(); cn += 1
				elif d2 >= 64 and d2 <= 196 and (dx + dy) % 2 == 0: ring += img.get_pixel(cx + dx, cy + dy).get_luminance(); rn += 1
		core /= maxf(cn, 1); ring /= maxf(rn, 1)
		var c := absf(core - ring) / maxf(ring, 0.05)
		r.cmin = minf(r.cmin, c); r.csum += c; r.cn += 1

func _shooter(p: Vector3) -> String:
	var best := "?"; var bd := 3.5
	for b in get_tree().get_nodes_in_group("targets"):
		if not (b is Node3D) or b.is_in_group("crate"): continue
		var d := (b as Node3D).global_position.distance_to(p)
		if b.has_method("center"): d = minf(d, (b.center() as Vector3).distance_to(p))
		if b.is_in_group("boss"): d = minf(d, 3.0) if d < 12.0 else d
		if d < bd: bd = d; best = String(b.get_script().resource_path.get_file().get_basename()) if b.get_script() else b.get_class()
	return best

func _snd(p: Vector3) -> Array:
	for pl in Snd.pool3:
		if pl.playing and String(pl.get_meta("n", "")) == "hornet_shot" and pl.get_playback_position() < 0.06 and (pl as Node3D).global_position.distance_to(p) < 1.5:
			var lis: Vector3 = get_viewport().get_camera_3d().global_position if get_viewport().get_camera_3d() else p
			return [true, lis.distance_to(p), (pl as AudioStreamPlayer3D).max_distance]
	return [false, 0.0, 0.0]

func _physics_process(dt: float) -> void:
	lt += dt
	var cb = Game.combat
	var pl = Game.player
	if cb == null or pl == null or not is_instance_valid(pl): return
	var sp: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
	var cam := get_viewport().get_camera_3d()
	var chest: Vector3 = pl.global_position + Vector3(0, 0.9, 0)
	var live := {}
	for s in cb.shots:
		if not is_instance_valid(s.node): continue
		var id: int = s.node.get_instance_id()
		live[id] = s
		var pos: Vector3 = (s.node as Node3D).global_position
		if not trk.has(id):
			var sn := _snd(pos)
			trk[id] = { node = s.node, t0 = lt, p0 = pos, last = pos, vel = s.vel, who = _shooter(pos), d0 = pos.distance_to(chest), snd = sn[0], snd_d = sn[1], snd_max = sn[2],
				seen = -1.0, vis_now = false, clip = "", cmin = 99.0, csum = 0.0, cn = 0, parried = false, dodged = false }
		var r: Dictionary = trk[id]
		if s.get("reflected", false): r.parried = true
		if s.get("dodged", false): r.dodged = true
		# on screen: in the frustum, in front, and the lens can see it (walls)
		r.vis_now = false
		if cam and cam.is_position_in_frustum(pos):
			var q := PhysicsRayQueryParameters3D.create(cam.global_position, pos); q.collision_mask = 1; q.exclude = [pl.get_rid()]
			if sp.intersect_ray(q).is_empty():
				r.vis_now = true
				if r.seen < 0.0: r.seen = lt
		# flying through drawn scenery that has no collider
		if built and r.clip == "" and pos.distance_to(r.p0) > 1.0 and not r.parried:
			var h := _vray(r.last, pos)
			if not h.is_empty():
				var hp: Vector3 = h.position
				var near_bot := false
				for b in get_tree().get_nodes_in_group("targets"):
					if b is Node3D and b.has_method("center") and (b.center() as Vector3).distance_to(hp) < 1.8: near_bot = true; break
				if not near_bot and hp.distance_to(chest) > 1.2:
					var q2 := PhysicsRayQueryParameters3D.create(r.last, pos + (pos - r.last).normalized() * 0.2); q2.collision_mask = 1
					if sp.intersect_ray(q2).is_empty(): r.clip = _who(hp) + "@" + str(hp.snapped(Vector3.ONE * 0.1))
		r.last = pos
	for id in trk.keys():
		if live.has(id): continue
		var r: Dictionary = trk[id]
		var endp: Vector3 = (r.last as Vector3) + (r.vel as Vector3) * dt
		var how := "WALL"
		var seg: Vector3 = endp - r.last
		var kk := clampf((chest - r.last).dot(seg) / maxf(seg.length_squared(), 1e-6), 0.0, 1.0)
		if (r.last + seg * kk).distance_to(chest) < 0.7: how = "HIT"   # (combat's own test: 0.6 m from the chest along the step)
		for h in hurt_at:
			if (h[1] as Vector3).distance_to(r.last) < 1.2 or (h[1] as Vector3).distance_to(endp) < 1.2: how = "HIT"; break
		if how != "HIT" and r.dodged: how = "DODGED"
		if how != "HIT":
			if r.parried: how = "PARRY"
			elif lt - r.t0 > 2.9: how = "OUT"
		var thr := ""
		if how == "HIT":
			var q := PhysicsRayQueryParameters3D.create(r.last, chest); q.collision_mask = 1; q.exclude = [pl.get_rid()]
			var hw := sp.intersect_ray(q)
			if not hw.is_empty(): thr = "wall:" + _name(hw.collider)
			elif built and r.last.distance_to(chest) > 0.3:
				var hv := _vray(r.last, chest)
				if not hv.is_empty() and (hv.position as Vector3).distance_to(chest) > 0.35: thr = "drawn:" + _who(hv.position)
		r.how = how; r.thr = thr
		_end(r, how)
		trk.erase(id)
	hurt_at = hurt_at.filter(func(h): return lt - float(h[0]) < 0.1)

func _end(r: Dictionary, how: String) -> void:
	var react := (lt - float(r.seen)) if r.seen >= 0.0 else -1.0
	var k: String = r.who
	if not sums.has(k): sums[k] = { n = 0, hit = 0, seen = 0, unseen_hit = 0, fast_hit = 0, nosnd = 0, clip = 0, through = 0, lowc = 0, csum = 0.0, cn = 0 }
	var s: Dictionary = sums[k]
	s.n += 1
	if r.seen >= 0.0: s.seen += 1
	if not r.snd: s.nosnd += 1
	if r.clip != "": s.clip += 1
	var thr: String = r.get("thr", "")
	if how == "HIT":
		s.hit += 1
		if r.seen < 0.0: s.unseen_hit += 1
		elif react < 0.4: s.fast_hit += 1
		if thr != "": s.through += 1
	var cm := float(r.csum) / maxf(r.cn, 1)
	if r.cn > 0:
		s.csum += cm; s.cn += 1
		if float(r.cmin) < 0.5: s.lowc += 1
	_lw("SHOT t %.2f who %s range %.1f snd %s %.1f/%.0f m seen %s end %s %.2f s react %.2f through %s clip %s contrast %s dodged %s" % [r.t0, k, r.d0, r.snd, r.snd_d, r.snd_max,
		("%.2f" % (float(r.seen) - float(r.t0))) if r.seen >= 0.0 else "never", how, lt - float(r.t0), react, thr if thr != "" else "-", r.clip if r.clip != "" else "-",
		("%.2f/%.2f" % [r.cmin, cm]) if r.cn > 0 else "-", r.dodged])
