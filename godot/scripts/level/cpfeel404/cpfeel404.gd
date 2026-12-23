extends Node
## cpfeel404: checkpoints and respawns feel smooth. Off with `--no-cpfeel404`. Logger: cpfeel404_log.gd (`--cpfeel404-log=<tsv>`), report in
## /mnt/project-files/manager/cpfeel404/report.md. On top of resp201 (face the fight, cover time), respawn323 (body takes the camera's
## yaw, wave hold), fix343 (respawn spot away from bots) and fix65 (per-checkpoint respawn yaw). Found with the logger:
##   - After a knockout, half of the docks and terrace respawns had a wall 0.7-1.1 m in front of the camera's line, or the camera
##     pulled in 3 m by a wall behind Vesk; two terrace ones faced away from the fight (127-162 deg). resp201 turns only toward the fight
##     zone's middle and never looks at walls, and a checkpoint without a fix65 yaw keeps whatever way the camera faced at the death.
##     Now, once resp201 / respawn323 have turned him, the way is checked: the live fight's bots (else the objective, else the turn
##     already made), then the nearest turn (15 deg steps, up to 135 deg either side) with 3 m clear ahead and 2.4 m behind for the camera.
##   - A fall (below -25 m) put Vesk back on the checkpoint in the same frame: a hard cut. It now comes in from black on the knockout's own
##     fade (0.45 s), and the same facing check runs. The fall still costs one hull, as before.
##   - Going back over an old checkpoint played the checkpoint cue and the SAVED chip again each time (the cue fires whenever the
##     respawn point moves). A checkpoint that has cued once this level is now quiet (still saved, still the respawn point, cp_refill
##     unchanged). A first cue under a voice line plays 8 dB down.
## Deaths cost the same: hull, sprockets, waves and cover time are untouched.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-cpfeel404")
const CLEAR_AHEAD := 3.0
const CLEAR_BACK := 2.4
const STEP := 15.0
const MAX_TURN := 135.0
static var _cued := {}         # checkpoint position (snapped) -> true, this level
static var _level: Object = null
static var last_quiet := false
var stats := { quiet = 0, ducked = 0, turned = 0, fall_fade = 0, face_us = 0 }

func _ready() -> void:
	Game.player_respawned.connect(_on_respawn)
	Game.player_fell.connect(_on_fell)
	Game.checkpoint_reached.connect(_on_cp, CONNECT_DEFERRED)

static func _key(p: Vector3) -> String:
	return "%d,%d,%d" % [roundi(p.x), roundi(p.y), roundi(p.z)]

## player.gd asks this for the checkpoint cue's level (-200 = not played)
static func cue_db(c: Dictionary) -> float:
	if not ON: return -4.0
	if _level != Game.level: _cued.clear(); _level = Game.level
	if _cued.has(_key(c.pos)): last_quiet = true; return -200.0   # (Snd.play drops anything at -100 dB or under, after its family trims)
	_cued[_key(c.pos)] = true
	last_quiet = false
	return -12.0 if Snd.talking() else -4.0

## the HUD chip: a repeat touch shows none (cue_db ran just before the signal and left `last_quiet`)
func _on_cp(_p: Vector3) -> void:
	if Snd.talking(): stats.ducked += 1
	if not last_quiet: return
	last_quiet = false
	stats.quiet += 1
	if Game.hud and "save_t" in Game.hud: Game.hud.save_t = 0.0

func _on_fell() -> void:
	var ko: Node = Game.main.get_node_or_null("Knockout") if Game.main else null
	if ko == null or ko.get("busy") == true or not (ko.get("fade") is ColorRect): return
	var f: ColorRect = ko.fade
	f.color.a = 1.0
	stats.fall_fade += 1
	var tw := ko.create_tween().set_ignore_time_scale(true)
	tw.tween_interval(0.12)
	tw.tween_property(f, "color:a", 0.0, 0.45).set_ease(Tween.EASE_OUT)

func _on_respawn(_p: Vector3) -> void:
	# after resp201's and respawn323's own deferred turns
	(func(): _face.call_deferred()).call_deferred()

static func _way(at: Vector3) -> Variant:
	var st = Game.story
	if st and st.get("active"):
		var c := Vector3.ZERO; var n := 0
		for b in st.get("alive"):
			if is_instance_valid(b) and not b.get("dead") and absf((b as Node3D).global_position.y - at.y) < 8.0: c += (b as Node3D).global_position; n += 1
		if n > 0: return c / n
		return null
	var wf: Node = Game.main.get_node_or_null("Wayfinding") if Game.main else null
	if wf and wf.has_method("target"): return wf.target()
	return null

static func _clear(space: PhysicsDirectSpaceState3D, pl, at: Vector3, yaw: float) -> float:
	var f := Vector3(sin(yaw), 0, cos(yaw))
	var c := at + Vector3(0, 1.2, 0)
	var q := PhysicsRayQueryParameters3D.create(c, c + f * CLEAR_AHEAD); q.collision_mask = 1; q.exclude = [pl.get_rid()]
	var h := space.intersect_ray(q)
	var ahead := CLEAR_AHEAD if h.is_empty() else c.distance_to(h.position)
	var q2 := PhysicsRayQueryParameters3D.create(c + Vector3(0, 0.35, 0), c + Vector3(0, 0.35, 0) - f * CLEAR_BACK); q2.collision_mask = 1; q2.exclude = [pl.get_rid()]
	var h2 := space.intersect_ray(q2)
	var behind := CLEAR_BACK if h2.is_empty() else (c + Vector3(0, 0.35, 0)).distance_to(h2.position)
	return minf(ahead / CLEAR_AHEAD, behind / CLEAR_BACK)

func _face() -> void:
	var pl = Game.player; var cam = Game.cam
	if pl == null or cam == null or not ("yaw" in cam): return
	var st = Game.story
	if st and st.get("active") and st.index >= 0 and st.index < st.zones.size() and st.zones[st.index].get("kind", "") == "setpiece": return
	var t0 := Time.get_ticks_usec()
	var at: Vector3 = pl.global_position
	var best := look(pl, at, float(cam.yaw))
	if absf(angle_difference(float(cam.yaw), best)) > deg_to_rad(5.0): stats.turned += 1
	cam.yaw = best; pl.face_yaw = best
	if "yaw_pop" in pl: pl.yaw_pop = 0.0
	if cam.has_method("snap"): cam.snap(pl)
	stats.face_us = Time.get_ticks_usec() - t0
	if OS.get_cmdline_user_args().has("--cpfeel404-cost"): print("[cpfeel404] face %d us %s" % [stats.face_us, stats])

## the way he is turned at `at` when he already looks along `yaw` (f999 asks this for the spots it compares)
static func look(pl, at: Vector3, yaw: float) -> float:
	var base := yaw
	var w = _way(at)
	if w != null:
		var d: Vector3 = (w as Vector3) - at; d.y = 0.0
		if d.length() > 2.5: base = atan2(d.x, d.z)
	var space: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
	var best := base; var best_s := -1.0
	var k := 0.0
	while k <= MAX_TURN:
		for sg in ([1.0] if k == 0.0 else [1.0, -1.0]):
			var y: float = base + deg_to_rad(k * sg)
			var s := _clear(space, pl, at, y)
			if s >= 0.999: best = y; best_s = s; k = 999.0; break
			if s > best_s + 0.05: best_s = s; best = y
		k += STEP
	return best
