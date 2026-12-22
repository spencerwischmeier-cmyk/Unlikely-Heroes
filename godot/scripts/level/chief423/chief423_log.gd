extends Node
## chief423 logger: `--chief423-log=<file>` with a Crew Chief run:
##   --no-title --save=x --enemy-test=zone --story-from=mast_pylon --et-bot [--et-weak] --no-cutscenes --et-secs=200
## The whole mid-boss fight as a timeline, and the SUM lines turned into the report's table by tools/chief423_sum.py:
##   BRAIN t from -> to hp seen lensblock dist    every change of the Chief's mind (attacks, orders, panel, dazed)
##   TELL  t kind lead seen hit                   each attack: the tell's lead (wind-up start -> first shot / charge),
##                                                whether the Chief was on screen when the tell began, whether it hurt Vesk
##   HURT  t src                                  every hit on Vesk: chief_fan / chief_charge / squad:<kind> / other
##   HIT   t amount part brain                    every hit Vesk lands on the Chief (part: panel_front / flank / body;
##                                                brain dazed = double damage)
##   PHASE t what seen cue                         half health (EVERYBODY IN + music lift), panel up/smashed, medic, down;
##                                                cue = the sting / Dodger line / float word that came with it (within 2.5 s)
##   CAM   frames seen lensblock behind               per fight, from 10 Hz samples
##   WIN   chief_down -> zone clear, squad gone, music, sting, Dodger, final blow
const Device := preload("res://scripts/device.gd")
var f: FileAccess
var t := 0.0
var chief: Node = null
var last_brain := ""
var tell := {}                 # the attack being told: {kind, t0, seen, fired}
var tells: Array = []
var hurts := {}
var hits := {}
var cam := {"n": 0, "seen": 0, "lensblock": 0, "behind": 0, "vesk_block": 0, "scenery": 0, "vesk_front": 0, "raw": 0}
var vblockers := {}
var acc := 0.0
var chief_shots := {}          # shot node id -> true (a rivet from the Chief's fan)
var shot_pos := {}             # shot node id -> last position
var last_cues: Array = []      # [t, what]
var phases: Array = []         # [t, what, seen]
var down_t := -1.0
var win := {}
var squad_at_down := 0
var started := false
var last_hp := 1.0
var last_sting_t := 0.0

static func wanted() -> bool:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--chief423-log") or a.begins_with("--chief423-stills"): return true
	return false

## `--chief423-stills=<dir>` (a rendering run under xvfb): a still at each beat of the fight, once each:
## arrive (1 s after boss_started), rev (0.5 s into the first charge wind-up), rev_off (a wind-up begun off screen,
## with the HUD chevron), panel (0.6 s after the panel goes up), half (0.5 s after half health), down (0.5 s after
## the fall), clear (1 s after the zone clears)
var stills_dir := ""
var snaps := {}
var pending: Array = []        # [t, name]
var lazy := OS.get_cmdline_user_args().has("--chief423-lazy")     # draw only the stills (software rendering: minutes instead of half an hour)
func _snap(name: String, after: float) -> void:
	if stills_dir == "" or snaps.has(name): return
	snaps[name] = true
	pending.append([t + after, name])
func _shoot_pending() -> void:
	for i in range(pending.size() - 1, -1, -1):
		if t >= float(pending[i][0]):
			if lazy: RenderingServer.force_draw(false, 0.03); RenderingServer.force_draw(false, 0.03)
			var img := get_viewport().get_texture().get_image()
			if img: img.save_png("%s/%s.png" % [stills_dir, pending[i][1]]); _w("STILL %.2f %s" % [t, pending[i][1]])
			pending.remove_at(i)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 900
	var out := "user://chief423.log"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--chief423-log="): out = a.substr(15)
	f = FileAccess.open(out, FileAccess.WRITE)
	for a in OS.get_cmdline_user_args(): if a.begins_with("--chief423-stills="): stills_dir = a.substr(18); DirAccess.make_dir_recursive_absolute(stills_dir)
	var on := not OS.get_cmdline_user_args().has("--no-chief423") and not Device.phone()
	if lazy: RenderingServer.render_loop_enabled = false
	_w("RUN chief423=%s" % ["on" if on else "off"])
	Game.player_hit_from.connect(_on_hit_from)
	Game.bot_hit.connect(_on_bot_hit)
	Game.boss_started.connect(func(n): if n == "CREW CHIEF": started = true; _snap("arrive", 1.0); _w("EVT %.2f boss_started" % t))
	Game.boss_health.connect(_on_health)
	Game.boss_defeated.connect(func(n): if n == "CREW CHIEF": _w("EVT %.2f boss_defeated" % t))
	Game.combat_event.connect(_on_event)
	Game.zone_cleared.connect(func(id): _w("EVT %.2f zone_cleared %s" % [t, id]); _snap("clear", 1.0); if down_t >= 0.0 and not win.has("clear"): win["clear"] = t - down_t)
	if Snd.has_signal("line_started"): Snd.line_started.connect(func(id, sp, _tx): _cue("line:%s:%s" % [sp, id]))

func _w(s: String) -> void:
	if f: f.store_line(s); f.flush()

func _cue(what: String) -> void:
	last_cues.append([t, what])
	_w("CUE %.2f %s" % [t, what])
	if down_t >= 0.0 and t - down_t < 8.0:
		if what.begins_with("line:") and what.contains("odger") and not win.has("dodger"): win["dodger"] = t - down_t
		if what.begins_with("sting:") and not win.has("sting"): win["sting"] = t - down_t
	if down_t >= 0.0 and t - down_t < 1.0: win["at_down"] = String(win.get("at_down", "")) + what + " "

func _cues_near(t0: float) -> String:
	var s := []
	for c in last_cues: if absf(float(c[0]) - t0) <= 2.5: s.append(c[1])
	return ",".join(s) if not s.is_empty() else "-"

func _on_event(kind: String, _at: Vector3) -> void:
	if not (kind.begins_with("chief_") or kind == "final_blow"): return
	_w("EVT %.2f %s" % [t, kind])
	if kind == "final_blow" and down_t >= 0.0 and t - down_t < 1.0: win["final_blow"] = true
	if kind in ["chief_dazed", "chief_fried", "chief_flattened", "chief_medic", "chief_shield", "chief_rally", "chief_order"]:
		phases.append([t, kind, _seen()])

func _on_health(n: String, fr: float) -> void:
	if n != "CREW CHIEF": return
	if last_hp > 0.5 and fr <= 0.5 and fr > 0.0: phases.append([t, "half_health", _seen()]); _w("EVT %.2f half_health" % t); _snap("half", 0.5)
	last_hp = fr

func _on_bot_hit(b: Node, amount: float) -> void:
	if b != chief or chief == null: return
	var part := "body"
	var kit = chief.get("kit")
	if kit and kit.shield_up():
		var fwd: Vector3 = kit.chief_fwd()
		var d: Vector3 = (chief as Node3D).global_position - Game.player.global_position; d.y = 0
		part = "panel_front" if d.length() > 0.05 and d.normalized().dot(fwd) < -0.3 else "flank"
	var k := "%s%s" % [part, "_dazed" if chief.get("brain") == "dazed" else ""]
	hits[k] = int(hits.get(k, 0)) + 1
	hits[k + "_dmg"] = float(hits.get(k + "_dmg", 0.0)) + amount
	_w("HIT %.2f %.2f %s %s" % [t, amount, part, chief.get("brain")])

func _on_hit_from(from: Vector3) -> void:
	var src := "other"
	if chief != null and is_instance_valid(chief) and not chief.dead:
		var cp: Vector3 = (chief as Node3D).global_position
		if chief.get("brain") == "charge" and from.distance_to(cp) < 2.6: src = "chief_charge"
	if src == "other":
		for id in shot_pos:
			if (shot_pos[id] as Vector3).distance_to(from) < 1.0:
				src = "chief_fan" if chief_shots.has(id) else "shot"
				break
	if src == "other" or src == "shot":
		var best := 4.0
		for b in get_tree().get_nodes_in_group("bots"):
			if b == chief or not (b is Node3D) or b.get("dead") == true: continue
			var d: float = (b as Node3D).global_position.distance_to(from)
			if d < best: best = d; src = "squad:%s" % (b.kind() if b.has_method("kind") else b.name)
	hurts[src] = int(hurts.get(src, 0)) + 1
	if down_t >= 0.0: src += "_after_down"
	_w("HURT %.2f %s" % [t, src])
	if src.begins_with("chief") and not tell.is_empty() and not tell.has("hit"): tell["hit"] = true
	elif src.begins_with("chief") and not tells.is_empty(): tells[-1]["hit"] = true

func _find_chief() -> void:
	for b in get_tree().get_nodes_in_group("bots"):
		if b.get("NAME") == "CREW CHIEF" or (b.get_script() and String(b.get_script().resource_path).ends_with("enemy_chief.gd")):
			chief = b; return

func _seen() -> bool:
	if chief == null or not is_instance_valid(chief): return false
	return _on_screen(chief.center())

## on a 16:9 screen (a headless window is square, so the engine's own projection is the wrong shape)
func _on_screen(p: Vector3) -> bool:
	var c := get_viewport().get_camera_3d()
	if c == null: return false
	var l := c.global_transform.affine_inverse() * p
	if l.z > -0.05: return false
	var ty := tan(deg_to_rad(c.fov * 0.5))
	var sx := 0.5 + l.x / -l.z / (ty * 16.0 / 9.0) * 0.5
	var sy := 0.5 - l.y / -l.z / ty * 0.5
	return sx > 0.0 and sx < 1.0 and sy > 0.0 and sy < 1.0

## the charge's red floor lane: does the stretch of it at Vesk (where the player looks) read? (on screen, no scenery
## in front)
func _lane_seen() -> bool:
	var c := get_viewport().get_camera_3d()
	var ln: Node3D = chief.get("lane") if chief else null
	if c == null or ln == null or not ln.visible or Game.player == null: return false
	var d: Vector3 = chief.get("charge_dir")
	for k in [-1.5, 0.0, 1.5]:
		var p: Vector3 = Game.player.global_position + d * k
		p.y = ln.global_position.y + 0.02
		if not _on_screen(p): continue
		var q := PhysicsRayQueryParameters3D.create(c.global_position, p + Vector3(0, 0.1, 0)); q.collision_mask = 1
		q.exclude = [Game.player.get_rid(), chief.get_rid()]
		var h := get_viewport().world_3d.direct_space_state.intersect_ray(q)
		if h.is_empty() or (h.position - p).length() < 0.4 or preload("res://scripts/level/chief423/chief423.gd").hidden(h.rid): return true
	return false

var blockers := {}
func _lens_block(count := false) -> bool:
	var c := get_viewport().get_camera_3d()
	if c == null or chief == null: return false
	var q := PhysicsRayQueryParameters3D.create(c.global_position, chief.center()); q.collision_mask = 1
	q.exclude = [chief.get_rid()]
	var h := get_viewport().world_3d.direct_space_state.intersect_ray(q)
	if h.is_empty(): return false
	if count:
		var o: Object = h.collider
		var nm := "%s<%s" % [o.name, o.get_parent().name] if o is Node and o.get_parent() else str(o)
		nm += "@(%.0f,%.0f,%.0f)" % [h.position.x, h.position.y, h.position.z]
		if o is CollisionObject3D:
			var co := o as CollisionObject3D
			var ow := co.shape_find_owner(int(h.shape))
			var sh := co.shape_owner_get_shape(ow, 0)
			var so := co.shape_owner_get_owner(ow)
			if sh is BoxShape3D and so is Node3D: nm += " box%s at %s" % [str((sh as BoxShape3D).size), str((so as Node3D).global_position.snapped(Vector3.ONE * 0.1))]
			elif sh: nm += " " + sh.get_class()
		blockers[nm] = int(blockers.get(nm, 0)) + 1
	return true

func _process(_dt: float) -> void:
	if not pending.is_empty(): _shoot_pending()

## the SWING prompt and the weapon's ready hint up together: does the hint's text (18 px, baseline at hint_y) sit on the
## prompt's box?
var prompt := {"both": 0, "overlap": 0}
func _prompt_sample() -> void:
	var hud = Game.hud
	var cb = Game.combat
	if hud == null or cb == null or float(hud.get("prompt_a")) < 0.05 or not cb.has_method("secondary_state"): return
	var st: Dictionary = cb.secondary_state()
	if not (st.get("on", false) and st.get("ready", false)): return
	prompt.both += 1
	var c := get_viewport().get_visible_rect().size * 0.5
	var y: float = preload("res://scripts/level/chief423/chief423.gd").hint_y(112.0, c) + c.y
	var pr: Control = hud.get("prompt")
	var top: float = (pr.get_global_transform_with_canvas() * Vector2(320.0, 6.0)).y
	var bottom: float = (pr.get_global_transform_with_canvas() * Vector2(320.0, 56.0)).y
	if y > top and y - 18.0 < bottom: prompt.overlap += 1

## what the eye sees in front of the Chief: deck units chief423 has hidden don't count; Vesk in front is told apart
func _visible_block() -> String:
	var c := get_viewport().get_camera_3d()
	if c == null or chief == null: return ""
	var C := preload("res://scripts/level/chief423/chief423.gd")
	var q := PhysicsRayQueryParameters3D.create(c.global_position, chief.center()); q.collision_mask = 1
	q.exclude = [chief.get_rid()]
	var space := get_viewport().world_3d.direct_space_state
	for k in 5:
		var h := space.intersect_ray(q)
		if h.is_empty(): return ""
		if C.hidden(h.rid): var e := q.exclude; e.append(h.rid); q.exclude = e; continue
		if h.collider == Game.player: return "vesk"
		var o: Object = h.collider
		return "%s<%s" % [o.name, o.get_parent().name] if o is Node and o.get_parent() else str(o)
	return ""

func _physics_process(dt: float) -> void:
	t += dt
	var cb = Game.combat
	# shots: which are the Chief's fan rivets
	if cb != null and is_instance_valid(cb):
		var live := {}
		for s in cb.shots:
			var n = s.get("node")
			if n == null or not is_instance_valid(n): continue
			var id: int = (n as Node).get_instance_id()
			live[id] = true
			if not shot_pos.has(id) and chief != null and is_instance_valid(chief) and not chief.dead and chief.get("brain") == "fan" \
					and (n as Node3D).global_position.distance_to(chief.center()) < 3.5:
				chief_shots[id] = true
				if not tell.is_empty() and not tell.has("fired"): tell["fired"] = t
			shot_pos[id] = (n as Node3D).global_position
		for id in shot_pos.keys(): if not live.has(id): shot_pos.erase(id); chief_shots.erase(id)
	var sp = Snd.get("sting_player")
	var st := float(Snd.sting_t)
	if st > last_sting_t + 0.05 and sp and (sp as AudioStreamPlayer).stream:
		_cue("sting:%s" % String((sp as AudioStreamPlayer).stream.resource_path).get_file().get_basename())
	last_sting_t = st
	if chief == null or not is_instance_valid(chief):
		if chief != null and down_t >= 0.0 and not win.has("chief_gone"): win["chief_gone"] = t - down_t
		chief = null
		if down_t < 0.0: _find_chief()
		_squad_watch()
		return
	if chief.dead:
		if down_t < 0.0: _on_down()
		_squad_watch()
		return
	var br := String(chief.get("brain"))
	if br != last_brain:
		var seen := _seen()
		_w("BRAIN %.2f %s -> %s hp %.1f seen %d lensblock %d dist %.1f" % [t, last_brain, br, float(chief.get("hp")), 1 if seen else 0,
			1 if (_lens_block() and not _visible_block() in ["", "vesk"]) else 0, (chief as Node3D).global_position.distance_to(Game.player.global_position)])
		# an attack's tell starts / ends
		if br in ["fan_wind", "rev"]:
			_close_tell()
			tell = {"kind": "fan" if br == "fan_wind" else "charge", "t0": t, "seen": seen}
			if br == "rev": _snap("rev" if seen else "rev_off", 0.5)
			var x = chief.get("x495")
			if x != null and x.second: _snap("again_" + tell.kind, 0.6)     # chief495: the second half's second attack
		elif br == "charge" and not tell.is_empty() and tell.kind == "charge": tell["fired"] = t
		elif br == "shield": phases.append([t, "panel_up", seen]); _snap("panel", 0.6)
		last_brain = br
	if not tell.is_empty() and t - float(tell.t0) > 3.0: _close_tell()
	# while the tell is up: did the Chief or (for the charge) its lane read, and for how long
	if not tell.is_empty() and not tell.has("fired"):
		var ok: bool = _seen() and _visible_block() == ""
		var lane_ok: bool = tell.kind == "charge" and _lane_seen()
		tell["n"] = int(tell.get("n", 0)) + 1
		if ok: tell["chief_ok"] = int(tell.get("chief_ok", 0)) + 1
		if ok or lane_ok: tell["ok"] = int(tell.get("ok", 0)) + 1
		elif OS.get_cmdline_user_args().has("--chief423-telldbg") and int(tell.n) % 5 == 1:
			var c := get_viewport().get_camera_3d()
			var l: Vector3 = c.global_transform.affine_inverse() * chief.center()
			var lf: Vector3 = c.global_transform.affine_inverse() * Game.player.global_position
			_w("TD %.2f chief_local %s feet_local %s vb %s fov %.1f cam %s" % [t, str(l.snapped(Vector3.ONE * 0.1)), str(lf.snapped(Vector3.ONE * 0.1)), _visible_block(), c.fov, str(c.global_position.snapped(Vector3.ONE * 0.1))])
	acc += dt
	if acc >= 0.1 and started:
		acc = 0.0
		cam.n += 1
		var c := get_viewport().get_camera_3d()
		if c and c.is_position_behind(chief.center()): cam.behind += 1
		if _seen(): cam.seen += 1
		var raw := _lens_block(true)
		_prompt_sample()
		var vb := _visible_block()
		# lensblock: something the player sees in front of the Chief (a deck unit chief423 has hidden is not seen;
		# the raw ray, hidden units and all, is raw_block below). Beta 61 read the raw ray as lensblock.
		if raw and vb != "" and vb != "vesk": cam.lensblock += 1
		if raw: cam.raw += 1
		if vb == "vesk": cam.vesk_front += 1
		elif vb != "": cam.scenery += 1; vblockers[vb] = int(vblockers.get(vb, 0)) + 1
		if c and Game.player:
			var q := PhysicsRayQueryParameters3D.create(c.global_position, Game.player.global_position + Vector3(0, 1.0, 0)); q.collision_mask = 1
			q.exclude = [Game.player.get_rid()]
			if not get_viewport().world_3d.direct_space_state.intersect_ray(q).is_empty(): cam.vesk_block += 1

func _close_tell() -> void:
	if tell.is_empty(): return
	var lead := float(tell.fired) - float(tell.t0) if tell.has("fired") else -1.0
	# seen: the Chief or its lane read for at least 0.3 s of the tell (seen_start: the Chief on screen as it began)
	var hz := float(Engine.physics_ticks_per_second)
	tell["seen_start"] = tell.seen
	tell.seen = int(tell.get("ok", 0)) >= mini(int(0.3 * hz), maxi(1, int(int(tell.get("n", 0)) * 0.5)))
	_w("TELL %.2f %s lead %.2f seen %d hit %d seen_start %d chief_read %.2f any_read %.2f" % [float(tell.t0), tell.kind, lead, 1 if tell.seen else 0, 1 if tell.has("hit") else 0,
		1 if tell.seen_start else 0, float(tell.get("chief_ok", 0)) / maxf(1.0, float(tell.get("n", 0))), float(tell.get("ok", 0)) / maxf(1.0, float(tell.get("n", 0)))])
	tells.append(tell)
	tell = {}

func _on_down() -> void:
	_close_tell()
	down_t = t
	squad_at_down = (chief.get("squad") as Array).filter(func(b): return is_instance_valid(b) and not b.dead).size()
	win["seen"] = _seen()
	win["track_before"] = Snd.track
	_w("EVT %.2f chief_dead squad %d seen %d track %s" % [t, squad_at_down, 1 if win.seen else 0, Snd.track])
	var sq: Array = chief.get("squad")
	for b in get_tree().get_nodes_in_group("bots"):
		if b == chief or not (b is Node3D) or b.get("dead") == true: continue
		_w("LEFT %.2f %s squad %d dist %.1f" % [t, b.kind() if b.has_method("kind") else String(b.name), 1 if sq.has(b) else 0,
			(b as Node3D).global_position.distance_to((chief as Node3D).global_position)])
	phases.append([t, "down", win.seen])
	_snap("down", 0.5)

func _squad_watch() -> void:
	if down_t < 0.0: return
	if not win.has("squad_gone"):
		var n := 0
		for b in get_tree().get_nodes_in_group("bots"): if not b.get("dead"): n += 1
		if n == 0: win["squad_gone"] = t - down_t
	if not win.has("music") and Snd.track != String(win.get("track_before", "")): win["music"] = t - down_t; win["track_after"] = Snd.track
	if ((win.has("clear") and win.has("music") and t - down_t > float(win.clear) + 4.0) or t - down_t > 45.0) and not win.has("done"):
		win["done"] = true
		_sum()

func _exit_tree() -> void:
	if not win.has("done"): _sum()

func _sum() -> void:
	for p in phases: _w("PHASE %.2f %s seen %d cue %s" % [float(p[0]), p[1], 1 if p[2] else 0, _cues_near(float(p[0]))])
	var by := {}
	for tl in tells:
		var k: String = tl.kind
		if not by.has(k): by[k] = {"n": 0, "seen": 0, "hit": 0, "lead": 0.0, "lead_n": 0, "lead_min": 99.0}
		by[k].n += 1
		if tl.seen: by[k].seen += 1
		if tl.has("hit"): by[k].hit += 1
		if tl.has("fired"):
			var l := float(tl.fired) - float(tl.t0)
			by[k].lead += l; by[k].lead_n += 1; by[k].lead_min = minf(by[k].lead_min, l)
	for k in by:
		var b: Dictionary = by[k]
		_w("SUM tell %s n %d seen %d hit %d lead_mean %.2f lead_min %.2f" % [k, b.n, b.seen, b.hit, b.lead / maxf(b.lead_n, 1), b.lead_min])
	_w("SUM hurts %s" % JSON.stringify(hurts))
	_w("SUM hits %s" % JSON.stringify(hits))
	_w("SUM cam samples %d seen %.2f lensblock %.2f behind %.2f vesk_block %.2f" % [cam.n, cam.seen / maxf(cam.n, 1.0), cam.lensblock / maxf(cam.n, 1.0),
		cam.behind / maxf(cam.n, 1.0), cam.vesk_block / maxf(cam.n, 1.0)])
	_w("SUM prompt both %d overlap %d" % [prompt.both, prompt.overlap])
	_w("SUM sight samples %d scenery_block %.3f vesk_front %.3f raw_block %.3f" % [cam.n, cam.scenery / maxf(cam.n, 1.0), cam.vesk_front / maxf(cam.n, 1.0), cam.raw / maxf(cam.n, 1.0)])
	var vl := vblockers.keys(); vl.sort_custom(func(a, b): return vblockers[a] > vblockers[b])
	for k in vl.slice(0, 6): _w("SUM vblocker %d %s" % [vblockers[k], k])
	var bl := blockers.keys(); bl.sort_custom(func(a, b): return blockers[a] > blockers[b])
	for k in bl.slice(0, 6): _w("SUM blocker %d %s" % [blockers[k], k])
	_w("SUM win %s squad_at_down %d" % [JSON.stringify(win), squad_at_down])
