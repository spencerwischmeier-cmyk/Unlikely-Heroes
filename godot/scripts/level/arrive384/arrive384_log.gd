extends Node
## arrive384 arrival logger (test tool): how each enemy enters a fight.
## `--arrive384-log[=file]` (default user://arrive384.tsv); run with a real fight, e.g.
##   --no-title --no-cutscenes --enemy-test=zone --story-from=<zone> --et-bot [--et-weak]
## For every bot that joins the "bots" group it notes, from its first frame:
##   start  where it first is, whether that spot is in the picture with a clear line from the lens (POP if so: it
##          appeared in view), its height above the ground under it (a drop), spawn250's entry note
##   land   when it stops falling (floor contact, or for flyers its height steadying): distance to Vesk, in view or not,
##          behind the camera (more than 100 deg off its forward), whether it is inside level geometry (CLIP) then or at any
##          frame of its entry, and over a roof/ledge rather than the fight floor
##   seen   the first frame it is in view at all
##   first  the first hit it lands on Vesk (player_hit_from within 3 m of it) and whether it had been seen by then
##          (BLIND: hit before ever being in view) and how long after it landed (tell259: under 1.2 s is unfair)
## Waves are spawn bursts (bots within 0.6 s of each other); per wave: first contact = the first hit either way
## (Vesk hurt by one of them, or one of them hurt) after the burst.
## Prints a summary per run: bots, POP, CLIP, BLIND, behind landings, landed within 8 m, median drop height, contact.
var out_file := "user://arrive384.tsv"
var bots := {}      # id -> record
var waves: Array = []
var t := 0.0
var cam: Camera3D
var shots := ""          # `--arrive384-shots=<dir>` (xvfb): a still of the first in-view arrivals of each kind, mid-drop and landed
var shot_n := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--arrive384-log="): out_file = a.substr(16)
		if a.begins_with("--arrive384-shots="): shots = a.substr(18); DirAccess.make_dir_recursive_absolute(shots)
	get_tree().node_added.connect(_added)
	Game.player_hit_from.connect(_hit_from)
	Game.bot_hit.connect(_bot_hit)
	Game.zone_cleared.connect(func(_id): report())

func _added(n: Node) -> void:
	if not (n is Node3D) or n.get_script() == null: return
	var sp := String(n.get_script().resource_path)
	if not (sp.contains("/enemy_") or sp.ends_with("cranebot.gd")): return
	if sp.ends_with("enemy_crew.gd"): return     # the crew node is a holder; its rollers are logged
	_track.call_deferred(n)

func _track(n: Node3D) -> void:
	if not is_instance_valid(n) or not n.is_inside_tree() or bots.has(n.get_instance_id()): return
	var kind := String(n.get_script().resource_path).get_file().get_basename().trim_prefix("enemy_")
	if n.get("plated") == true: kind = "plated"
	var p := n.global_position
	var r := {"n": n, "kind": kind, "t0": t, "p0": p, "pop": _seen(n, p + Vector3(0, 0.4, 0)), "drop": _drop(n, p),
		"entry": ("cable " if n.get("cable_on") == true else "swoop " if kind == "hornet" else "NO-SOURCE ") + str(n.get_meta("spawn250_entry", "")), "landed": false, "tl": -1.0, "pl": Vector3.ZERO, "seen_t": -1.0,
		"clip": false, "clip_at": Vector3.ZERO, "hit_t": -1.0, "blind": false, "still": 0.0, "lasty": p.y, "wave": -1,
		"d0": _vesk_d(p)}
	if r.pop: r.seen_t = t
	bots[n.get_instance_id()] = r
	# waves: bursts of spawns
	if waves.is_empty() or t - float(waves[-1].t) > 0.6:
		waves.append({"t": t, "ids": [], "contact": -1.0, "how": ""})
	waves[-1].ids.append(n.get_instance_id()); r.wave = waves.size() - 1

func _cam() -> Camera3D:
	if Game.cam and "camera" in Game.cam: return Game.cam.camera
	return get_viewport().get_camera_3d()

func _vesk_d(p: Vector3) -> float:
	return Game.player.global_position.distance_to(p) if Game.player else -1.0

func _seen(n: Node3D, p: Vector3) -> bool:
	var c := _cam()
	if c == null or not c.is_position_in_frustum(p) or c.global_position.distance_to(p) > 90.0: return false
	var skip: Array = []
	for b in [n, Game.player]:
		if b is CollisionObject3D: skip.append((b as CollisionObject3D).get_rid())
	var q := PhysicsRayQueryParameters3D.create(c.global_position, p, 1, skip)
	return n.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _drop(n: Node3D, p: Vector3) -> float:
	var skip: Array = [(n as CollisionObject3D).get_rid()] if n is CollisionObject3D else []
	var h := n.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p, p - Vector3(0, 60, 0), 1, skip))
	return p.y - float(h.position.y) if not h.is_empty() else 99.0

## inside level geometry: the body's middle is inside a static collider (layer 1)
func _inside(n: Node3D) -> bool:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = n.global_position + Vector3(0, 0.45, 0); q.collision_mask = 1
	if n is CollisionObject3D: q.exclude = [(n as CollisionObject3D).get_rid()]
	for h in n.get_world_3d().direct_space_state.intersect_point(q, 4):
		var c: Object = h.collider
		if c is StaticBody3D or c is AnimatableBody3D: return true
	return false

func _shot(r: Dictionary, what: String) -> void:
	var k: String = r.kind
	shot_n[k] = int(shot_n.get(k, 0)) + 1
	if shot_n[k] > 3: return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img: img.save_png("%s/%s_%d_%s_%.0fm.png" % [shots, k, shot_n[k], what, _vesk_d((r.n as Node3D).global_position) if is_instance_valid(r.n) else -1.0])

func _physics_process(dt: float) -> void:
	t += dt
	for id in bots:
		var r: Dictionary = bots[id]
		if not is_instance_valid(r.n): continue
		var n: Node3D = r.n
		if not n.is_inside_tree() or n.get("dead") == true: continue
		var p := n.global_position
		if r.seen_t < 0.0 and (_seen(n, p + Vector3(0, 0.4, 0)) or (n.has_method("center") and _seen(n, n.center()))): r.seen_t = t
		if shots != "" and not r.get("shot_drop", false) and t - r.t0 > 0.35 and _seen(n, n.global_position + Vector3(0, 0.4, 0)):
			r.shot_drop = true; _shot(r, "landed" if r.landed else "arriving")
		if r.landed: continue
		if t - r.t0 > 0.05 and _inside(n) and not r.clip: r.clip = true; r.clip_at = p
		var fl := n is CharacterBody3D and (n as CharacterBody3D).is_on_floor()
		if absf(p.y - r.lasty) < 0.02 * 60.0 * dt: r.still += dt
		else: r.still = 0.0
		r.lasty = p.y
		if fl or r.still > 0.3 or t - r.t0 > 6.0:
			r.landed = true; r.tl = t; r.pl = p
			r.ld = _vesk_d(p); r.lview = _seen(n, p + Vector3(0, 0.4, 0))
			var c := _cam()
			var behind := false
			if c:
				var f := -c.global_basis.z; var d := (p - c.global_position); d.y = 0.0; f.y = 0.0
				behind = d.length() > 0.1 and f.normalized().dot(d.normalized()) < cos(deg_to_rad(100.0))
			r.behind = behind
			if _inside(n): r.clip = true; r.clip_at = p

func _hit_from(pos: Vector3) -> void:
	var best := -1; var bd := 3.0
	for id in bots:
		var r: Dictionary = bots[id]
		if not is_instance_valid(r.n): continue
		var d: float = (r.n as Node3D).global_position.distance_to(pos)
		if d < bd: bd = d; best = id
	if best < 0:
		# shots: the hit came from where the shooter was; take the nearest bot within 30 m that is in line
		for id in bots:
			var r: Dictionary = bots[id]
			if not is_instance_valid(r.n) or not (r.kind in ["hornet", "chief", "crew_roller", "welder"]): continue   # only shooters hit from range
			var d: float = (r.n as Node3D).global_position.distance_to(pos)
			if d < 30.0 and (best < 0 or d < bd): bd = d; best = id
	if best < 0: return
	var r: Dictionary = bots[best]
	if r.hit_t < 0.0:
		r.hit_t = t; r.blind = r.seen_t < 0.0
	_contact(r.wave, "vesk hit")

func _bot_hit(b: Node, _amt: float) -> void:
	if b == null or not bots.has(b.get_instance_id()): return
	_contact(bots[b.get_instance_id()].wave, "bot hit")

func _contact(w: int, how: String) -> void:
	if w < 0 or w >= waves.size(): return
	if waves[w].contact < 0.0: waves[w].contact = t - float(waves[w].t); waves[w].how = how

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		report()

var _done := false
func report() -> void:
	if _done: return
	_done = true
	var lines: Array = ["bot\tkind\twave\tt0\tstart\tdrop_m\tentry\tpop\tvesk_d0\tland_t\tland\tvesk_d\tland_view\tbehind\tclip\tseen_after\tfirst_hit_after_land\tblind"]
	var nb := 0; var npop := 0; var nclip := 0; var nblind := 0; var nbehind := 0; var nnear := 0; var drops: Array = []; var fair := 0
	for id in bots:
		var r: Dictionary = bots[id]
		nb += 1
		if r.pop: npop += 1
		if r.clip: nclip += 1
		if r.blind: nblind += 1
		if r.get("behind", false): nbehind += 1
		if r.landed and r.ld >= 0.0 and r.ld < 8.0: nnear += 1
		if r.hit_t >= 0.0 and r.tl >= 0.0 and r.hit_t - r.tl < 1.2: fair += 1
		drops.append(r.drop)
		lines.append("%d\t%s\t%d\t%.1f\t%s\t%.1f\t%s\t%s\t%.1f\t%.1f\t%s\t%.1f\t%s\t%s\t%s\t%s\t%s\t%s" % [id % 100000, r.kind, r.wave, r.t0, str(r.p0.snapped(Vector3(0.1, 0.1, 0.1))),
			r.drop, r.entry, r.pop, r.d0, r.tl, str(r.pl.snapped(Vector3(0.1, 0.1, 0.1))), r.get("ld", -1.0), r.get("lview", false), r.get("behind", false),
			("CLIP " + str(r.clip_at.snapped(Vector3(0.1, 0.1, 0.1)))) if r.clip else "", ("%.1f" % (r.seen_t - r.t0)) if r.seen_t >= 0.0 else "never",
			("%.1f" % (r.hit_t - r.tl)) if r.hit_t >= 0.0 and r.tl >= 0.0 else "", "BLIND" if r.blind else ""])
	lines.append("")
	lines.append("wave\tt\tbots\tfirst_contact_s\thow")
	for i in waves.size():
		lines.append("%d\t%.1f\t%d\t%s\t%s" % [i, waves[i].t, waves[i].ids.size(), ("%.2f" % waves[i].contact) if waves[i].contact >= 0.0 else "-", waves[i].how])
	drops.sort()
	var A := preload("res://scripts/level/arrive384/arrive384.gd")
	var nsrc := bots.values().filter(func(r): return String(r.entry).begins_with("NO-SOURCE")).size()
	var nclose := bots.values().filter(func(r): return r.landed and r.ld >= 0.0 and r.ld < 6.0).size()
	var summ := "SUMMARY bots %d pop %d clip %d blind %d behind %d landed_within_8m %d hit_within_1.2s_of_landing %d median_drop %.1f waves %d no_source %d landed_within_6m %d marks_moved %d first_attack_holds %d" % [nb, npop, nclip, nblind, nbehind, nnear, fair, drops[drops.size() / 2] if drops.size() else 0.0, waves.size(), nsrc, nclose, A.moved, A.holds]
	lines.append(summ)
	var fo := FileAccess.open(out_file, FileAccess.WRITE)
	if fo: fo.store_string("\n".join(lines)); fo.close()
	print("[arrive384] ", summ)
	print("[arrive384] -> ", ProjectSettings.globalize_path(out_file))
