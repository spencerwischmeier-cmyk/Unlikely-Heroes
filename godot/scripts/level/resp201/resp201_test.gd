extends Node
## resp201 test (`--resp201-test`, with `--enemy-test=zone --story-from=<zone> --et-bot --no-title --no-cutscenes`):
## once the zone's fight is on, Vesk is knocked out for real (hull to 1, a forced hit), and after he is back a fall is
## forced near the fight (he drops below the kill height). Each respawn is checked and printed as "[resp201]" lines:
##   spot      where he came back, distance to the nearest live bot and the zone centre, on the floor a second later
##   facing    angle between where he faces and the way to the fight (the objective) when he can move again
##   clean     fade gone, input unlocked, time scale 1, no hit-stop left
##   chatter   voice lines started in the 4 s after the respawn (stacking)
##   fair      hits on Vesk in the 4 s after he can move again
##   fight     the zone still live (or cleared), bots left, any bot within 6 m of the respawn spot
## Ends with "[resp201] done" (the zone test then runs on to its own end).

const KO_AFTER := 6.0
const FALL_AFTER := 9.0
const WATCH := 4.0

var stage := "wait"      # wait, ko, ko_watch, fall_wait, fall, fall_watch, done
var t := 0.0
var zone_id := ""
var lines: Array = []
var hits := 0
var resp_t := -1.0
var resp_kind := ""
var spot := Vector3.ZERO
var report := {}

func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--story-from="): zone_id = a.substr(13)
	Snd.line_started.connect(func(id, sp, _tx): if resp_t >= 0.0: lines.append("%s:%s" % [sp, id]))
	Game.player_hurt.connect(func(_h): if resp_t > 0.05 and _free(): hits += 1)   # (not the fall's own hit)
	Game.player_respawned.connect(_on_respawn)
	if OS.get_cmdline_user_args().has("--resp201-guard"): stage = "done"; _guard.call_deferred()

## `--resp201-guard`: a cutscene that starts while the knockout fades back in keeps its input lock.
func _guard() -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 3.0): return
	Game.combat.hull = 1; Game.combat.invuln = 0.0
	Game.combat.hurt_player(1, null, true)
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.15, false, false, true): return   # (fade out 0.6 + 0.4 wait: inside the 0.3 s window)
	Game.input_locked = true; Game.cutscene_started.emit("resp201_guard")
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.5, false, false, true): return
	print("[resp201] guard %s: input still locked for the cutscene = %s" % ["PASS" if Game.input_locked else "FAIL", Game.input_locked])
	Game.input_locked = false; Game.cutscene_finished.emit("resp201_guard")

func _free() -> bool:
	return not Game.input_locked

func _zone() -> Dictionary:
	var st = Game.story
	if st == null or st.index < 0 or st.index >= st.zones.size(): return {}
	return st.zones[st.index]

func _physics_process(dt: float) -> void:
	var st = Game.story
	if st == null or Game.player == null or Game.combat == null: return
	t += dt
	match stage:
		"wait":
			if not has_meta("listed") and st.zones.size() > 0:
				set_meta("listed", true); print("[resp201] zones ", st.zones.map(func(z): return "%s(%s)" % [z.id, z.get("kind", "")]))
			if st.active and st.current_id() == zone_id: stage = "ko"; t = 0.0
		"ko":
			if t >= KO_AFTER:
				print("[resp201] %s: knock out at %s, respawn point %s" % [zone_id, _v(Game.player.global_position), _v(Game.player.respawn_pos)])
				resp_kind = "knockout"
				Game.combat.hull = 1; Game.combat.invuln = 0.0
				Game.combat.hurt_player(1, null, true)
				stage = "ko_watch"; t = 0.0
		"ko_watch", "fall_watch":
			if resp_t >= 0.0 and not Game.input_locked and not report.has("free"):
				report.free = true; resp_t = 0.0; lines.clear(); hits = 0
				_facing()
			if resp_t >= 0.0: resp_t += dt
			if resp_t >= 1.0 and not report.has("floor"):
				report.floor = Game.player.is_on_floor()
				report.drop = spot.y - Game.player.global_position.y
			if resp_t >= WATCH: _finish()
			if t > 20.0 and resp_t < 0.0: print("[resp201] %s: FAIL no respawn after the %s" % [zone_id, resp_kind]); _next()
		"fall_wait":
			if t >= FALL_AFTER:
				var p := Game.player.global_position
				print("[resp201] %s: fall at %s, respawn point %s" % [zone_id, _v(p), _v(Game.player.respawn_pos)])
				resp_kind = "fall"
				Game.combat.hull = Game.combat.max_hull
				Game.player.global_position = Vector3(p.x, -26.0, p.z); Game.player.velocity = Vector3.ZERO
				stage = "fall_watch"; t = 0.0

func _on_respawn(p: Vector3) -> void:
	if stage not in ["ko_watch", "fall_watch"]: return
	spot = p; resp_t = 0.0; report = {}
	# the respawn() call happens before the fade lifts (knockout) or at once (fall): measure from when he can move
	if not Game.input_locked:
		report.free = true; lines.clear(); hits = 0
		call_deferred("_facing")

func _facing() -> void:
	var pl := Game.player
	var z := _zone()
	var fwd := Vector3(sin(pl.face_yaw), 0, cos(pl.face_yaw))
	var cam_fwd := Vector3.ZERO
	var cam := get_viewport().get_camera_3d()
	if cam: cam_fwd = -cam.global_transform.basis.z; cam_fwd.y = 0; cam_fwd = cam_fwd.normalized()
	var goal := Vector3.ZERO
	if not z.is_empty():
		var r: Rect2 = z.rect; goal = Vector3(r.get_center().x, pl.global_position.y, r.get_center().y)
	var to := goal - pl.global_position; to.y = 0
	report.goal_d = to.length()
	if to.length() > 0.5:
		report.face_deg = rad_to_deg(fwd.angle_to(to.normalized()))
		report.cam_deg = rad_to_deg(cam_fwd.angle_to(to.normalized())) if cam_fwd != Vector3.ZERO else -1.0
	var nb := 999.0; var near := 0
	for b in get_tree().get_nodes_in_group("bots"):
		if not is_instance_valid(b) or b.get("dead"): continue
		var d: float = (b as Node3D).global_position.distance_to(pl.global_position)
		nb = minf(nb, d)
		if d < 6.0: near += 1
	report.bot_d = nb; report.near = near
	report.fade = _fade_alpha()
	report.ts = Engine.time_scale
	report.hitstop = FX.hitstop

func _fade_alpha() -> float:
	var k := Game.main.get_node_or_null("Knockout") if Game.main else null
	if k == null:
		for c in (Game.main.get_children() if Game.main else []):
			if c.get_script() and String(c.get_script().resource_path).ends_with("knockout.gd"): k = c
	return float(k.fade.color.a) if k and "fade" in k else -1.0

func _finish() -> void:
	var st = Game.story
	var alive := 0
	if st and "alive" in st: alive = st.alive.filter(func(b): return is_instance_valid(b) and not b.get("dead")).size()
	var face: float = report.get("face_deg", -1.0)
	print("[resp201] %s %s: spot %s floor %s drop %.1f | goal %.1f m face %.0f deg cam %.0f deg | nearest bot %.1f m (%d within 6 m) | fade %.2f ts %.2f hitstop %.2f locked %s | lines %d %s | hits %d | zone live %s cleared %s alive %d" % [
		zone_id, resp_kind, _v(spot), report.get("floor", "?"), report.get("drop", 0.0), report.get("goal_d", -1.0), face, report.get("cam_deg", -1.0),
		report.get("bot_d", -1.0), report.get("near", 0), report.get("fade", -1.0), report.get("ts", -1.0), report.get("hitstop", -1.0), Game.input_locked,
		lines.size(), lines, hits, st.active if st else false, Game.is_complete(zone_id), alive])
	_next()

func _next() -> void:
	resp_t = -1.0; report = {}
	if stage == "ko_watch": stage = "fall_wait"; t = 0.0
	else: stage = "done"; print("[resp201] done")

func _v(p: Vector3) -> String:
	return str(p.snapped(Vector3(0.1, 0.1, 0.1)))
