extends Node
## respawn323 probe: dying and coming back, logged from the moment Vesk goes down to the moment the player has him again.
##   `--respawn323-probe` (with `--enemy-test=zone --story-from=<zone> --et-bot --no-title --no-cutscenes`): once the
##   zone's fight is on, Vesk dies DEATHS times in a row for real (hull set to 1, the next enemy hit takes him down; a forced
##   hit after HIT_WAIT s if none lands), then falls once (dropped below the kill height). Each death prints one
##   "[respawn323] death" line:
##     killer        what hit him last (bot script, the boss, a fall, forced)
##     ctrl          real seconds from going down to input back (knockout fade, cutscene locks)
##     spot          distance to the nearest live bot, bots within 6 m, wall within 2 m ahead, facing / camera vs the fight
##     fight         live bots and their summed hp before -> 3 s after, wave before -> after, spawns in those 3 s
##     music         track before -> after, and whether the same track restarted from its start
##     keep          sprockets, finds (washers + pages) before -> after
##     lines         voice lines in the 6 s after he can move (and whether the same line played after the last death)
##     left          0.5 s after control: time scale, hit-stop, fade alpha, HUD damage vignette, rumble, bus volumes vs before
##     hits          hits on Vesk in the 4 s after control
##     hud           objective text before -> after
##   and at the end "[respawn323] summary" with the repeats across deaths. `--respawn323-deaths=N` (default 5).

const HIT_WAIT := 18.0
const WATCH := 6.0

var deaths := 5
var zone_id := ""
var stage := "wait"     # wait, arm, down, watch, fall_wait, done
var t := 0.0
var n := 0
var cur := {}
var log_rows: Array = []
var last_from := Vector3.INF
var last_from_t := -9.0
var lines_now: Array = []
var lines_prev: Array = []
var repeats := 0
var hits := 0
var first_hit := -1.0
var down_ms := 0
var ctrl_ms := -1
var after_t := -1.0
var spawned := 0
var back := false       # player_respawned seen for this death
var et: Node = null     # the zone autoplayer: held still while Vesk waits to be hit, so the fight doesn't end first

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--story-from="): zone_id = a.substr(13)
		if a.begins_with("--respawn323-deaths="): deaths = int(a.get_slice("=", 1))
	Snd.line_started.connect(func(id, sp, _tx): if after_t >= 0.0 and after_t <= WATCH: lines_now.append("%s:%s" % [sp, id]))
	Game.player_hit_from.connect(func(p): last_from = p; last_from_t = _now())
	Game.player_hurt.connect(func(_h):
		if after_t >= 0.0 and after_t <= 4.0:
			hits += 1
			if first_hit < 0.0: first_hit = after_t)
	Game.player_respawned.connect(func(_p): back = true)
	Game.player_downed.connect(func(): _went_down("ko"))
	Game.player_fell.connect(func(): if stage == "fall": _went_down("fall"))
	get_tree().node_added.connect(_added)

var dark := 0          # bots spawned between going down and control
func _added(nd: Node) -> void:
	if not nd.is_in_group("bots"): return
	if after_t >= 0.0 and after_t <= 3.0: spawned += 1
	elif stage == "watch" and after_t < 0.0: dark += 1

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

func _zone() -> Dictionary:
	var st = Game.story
	if st == null or st.index < 0 or st.index >= st.zones.size(): return {}
	return st.zones[st.index]

func _bots() -> Array:
	return get_tree().get_nodes_in_group("bots").filter(func(b): return is_instance_valid(b) and not b.get("dead"))

func _fight() -> Dictionary:
	var st = Game.story
	var hp := 0.0
	var bs := _bots()
	for b in bs: hp += float(b.get("hp")) if b.get("hp") != null else 0.0
	var boss: Node = get_tree().get_first_node_in_group("boss")
	return {bots = bs.size(), hp = hp, wave = st.wave if st else -1, live = st.active if st else false,
		boss_hp = float(boss.get("hp")) if boss and boss.get("hp") != null else -1.0}

func _keep() -> String:
	return "nuts %d/%d finds %d" % [Game.combat.nuts if Game.combat else -1, int(Game.data.get("nuts", 0)), (Game.data.get("collected", {}) as Dictionary).size()]

func _music() -> Dictionary:
	var tr: String = Snd.track
	var pos := -1.0
	if Snd.tracks.has(tr):
		var p = Snd.tracks[tr].get("p")
		if p is AudioStreamPlayer and (p as AudioStreamPlayer).playing: pos = (p as AudioStreamPlayer).get_playback_position()
	return {track = tr, pos = pos}

func _buses() -> Dictionary:
	var d := {}
	for i in AudioServer.bus_count: d[AudioServer.get_bus_name(i)] = AudioServer.get_bus_volume_db(i)
	return d

func _killer() -> String:
	if _now() - last_from_t > 1.5 or last_from == Vector3.INF: return "forced"
	var best := "?"; var bd := 1e9
	for b in get_tree().get_nodes_in_group("bots") + get_tree().get_nodes_in_group("boss"):
		if not is_instance_valid(b) or not (b is Node3D): continue
		var d: float = (b as Node3D).global_position.distance_to(last_from)
		if d < bd:
			bd = d
			best = String(b.get_script().resource_path.get_file().get_basename()) if b.get_script() else ""
			if best == "": best = "%s(%s)" % [b.get_class(), b.name]
			if b.is_in_group("boss"): best = "boss"
			elif b.get("kind") is String and b.get("kind") != "": best = "%s/%s" % [best, b.get("kind")]
	return best

func _physics_process(dt: float) -> void:
	var st = Game.story
	if st == null or Game.player == null or Game.combat == null: return
	t += dt
	match stage:
		"wait":
			if (zone_id != "" and st.active and st.current_id() == zone_id) or (zone_id == "" and t > 8.0 and not _bots().is_empty()):
				if zone_id == "": zone_id = "et_" + _et_mode()
				stage = "arm"; t = 0.0; print("[respawn323] %s fight on" % zone_id)
			elif t > 240.0: print("[respawn323] %s: FAIL the fight never started" % zone_id); stage = "done"; _quit()
		"arm":
			if t < 4.0 or Game.input_locked: return
			_hold_bot(true)
			var on: bool = st.active if not zone_id.begins_with("et_") else not _bots().is_empty()
			if not on and not zone_id.begins_with("et_") and not Game.is_complete(zone_id): return
			if not on: print("[respawn323] %s: fight over after %d deaths" % [zone_id, n]); _start_fall(); return
			if Game.combat.hull > 1: Game.combat.hull = 1; Game.combat.hull_changed.emit(1, true)
			if t > HIT_WAIT:   # nobody landed a hit: down him with the nearest bot as the source
				var near: Array = _bots(); near.sort_custom(func(a, b): return a.global_position.distance_to(Game.player.global_position) < b.global_position.distance_to(Game.player.global_position))
				Game.combat.invuln = 0.0
				Game.combat.hurt_player(1, near[0].global_position if not near.is_empty() else null, true)
				if not near.is_empty(): last_from_t = -9.0   # (counted as forced)
		"fall_wait":
			_hold_bot(false)
			if t >= 3.0 and not Game.input_locked:
				var p := Game.player.global_position
				cur = _before("fall"); cur.killer = "fall"
				stage = "fall"; back = false; t = 0.0
				Game.combat.hull = Game.combat.max_hull
				Game.player.global_position = Vector3(p.x, -26.0, p.z); Game.player.velocity = Vector3.ZERO
		"fall":
			if back: _went_down("fall")
			elif t > 10.0: print("[respawn323] %s: fall not caught (no put-back in 10 s)" % zone_id); _end()
		"watch":
			if ctrl_ms < 0 and back and not Game.input_locked and not _fading():
				ctrl_ms = Time.get_ticks_msec(); after_t = 0.0; lines_now.clear(); hits = 0; spawned = 0; first_hit = -1.0
				_spot()
			if after_t >= 0.0:
				after_t += get_process_delta_time() if false else dt / maxf(Engine.time_scale, 0.01)
				if after_t >= 0.5 and not cur.has("left"):
					_left()
					var nb := 999.0
					for b in _bots(): nb = minf(nb, (b as Node3D).global_position.distance_to(Game.player.global_position))
					cur.bot05 = nb
				if after_t >= 3.0 and not cur.has("fight_after"): cur.fight_after = _fight(); cur.music_after = _music(); cur.keep_after = _keep(); cur.hud_after = _obj()
				if after_t >= WATCH: _row()
			elif Time.get_ticks_msec() - down_ms > 25000: print("[respawn323] %s: FAIL no control 25 s after death %d" % [zone_id, n + 1]); _row()

func _et_mode() -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--enemy-test="): return a.substr(13)
	return "?"

func _hold_bot(hold: bool) -> void:
	if et == null:
		for c in get_tree().root.find_children("*", "Node", true, false):
			if c.get_script() and String(c.get_script().resource_path).ends_with("zz_enemy_test.gd"): et = c; break
		if et == null: return
	var want := Node.PROCESS_MODE_DISABLED if hold else Node.PROCESS_MODE_INHERIT
	if et.process_mode == want: return
	et.process_mode = want
	if hold:
		for a in InputMap.get_actions():
			if not String(a).begins_with("ui_") and Input.is_action_pressed(a): Input.action_release(a)

func _fading() -> bool:
	var k: Node = null
	for c in (Game.main.get_children() if Game.main else []):
		if c.get_script() and String(c.get_script().resource_path).ends_with("knockout.gd"): k = c
	return k != null and "fade" in k and float(k.fade.color.a) > 0.5

func _obj() -> String:
	return String(Game.hud.obj_text).left(60) if Game.hud and "obj_text" in Game.hud else "?"

func _before(kind: String) -> Dictionary:
	return {kind = kind, fight = _fight(), music = _music(), keep = _keep(), buses = _buses(), hud = _obj(),
		at = Game.player.global_position, zone = zone_id}

func _went_down(kind: String) -> void:
	if stage == "arm" and kind == "ko":
		cur = _before("ko"); cur.killer = _killer()
	elif stage == "fall" and kind == "fall": pass
	else: return
	down_ms = Time.get_ticks_msec(); ctrl_ms = -1; after_t = -1.0; dark = 0
	if kind == "ko": back = false
	stage = "watch"

func _spot() -> void:
	var pl: CharacterBody3D = Game.player
	cur.ctrl = (ctrl_ms - down_ms) / 1000.0
	cur.spot = pl.global_position
	var nb := 999.0; var near := 0
	for b in _bots():
		var d: float = (b as Node3D).global_position.distance_to(pl.global_position)
		nb = minf(nb, d); if d < 6.0: near += 1
	cur.bot_d = nb; cur.near = near
	var fwd := Vector3(sin(pl.face_yaw), 0, cos(pl.face_yaw))
	var q := PhysicsRayQueryParameters3D.create(pl.global_position + Vector3(0, 1.0, 0), pl.global_position + Vector3(0, 1.0, 0) + fwd * 2.0)
	q.collision_mask = 1; q.exclude = [pl.get_rid()]
	var hit := pl.get_world_3d().direct_space_state.intersect_ray(q)
	cur.wall = hit.position.distance_to(pl.global_position + Vector3(0, 1.0, 0)) if hit else -1.0
	var z := _zone()
	cur.face = -1.0; cur.cam = -1.0; cur.goal_d = -1.0
	var goal := Vector3.INF
	var boss: Node = get_tree().get_first_node_in_group("boss")
	if z.get("kind", "") == "boss" and boss is Node3D: goal = (boss as Node3D).global_position
	elif z.has("rect"): var c: Vector2 = (z.rect as Rect2).get_center(); goal = Vector3(c.x, pl.global_position.y, c.y)
	if goal != Vector3.INF:
		var to := goal - pl.global_position; to.y = 0
		cur.goal_d = to.length()
		if to.length() > 0.5:
			cur.face = rad_to_deg(fwd.angle_to(to.normalized()))
			var cam := get_viewport().get_camera_3d()
			if cam:
				var cf := -cam.global_transform.basis.z; cf.y = 0
				if cf.length() > 0.01: cur.cam = rad_to_deg(cf.normalized().angle_to(to.normalized()))
	var cam2 := get_viewport().get_camera_3d()
	if cam2:   # the camera behind him: camera forward vs his facing
		var cf2 := -cam2.global_transform.basis.z; cf2.y = 0
		cur.behind = rad_to_deg(cf2.normalized().angle_to(fwd)) if cf2.length() > 0.01 else -1.0
	cur.inside = (z.rect as Rect2).has_point(Vector2(pl.global_position.x, pl.global_position.z)) if z.has("rect") else false

func _left() -> void:
	var b0: Dictionary = cur.buses; var b1 := _buses()
	var dif: Array = []
	for k in b1: if b0.has(k) and absf(float(b1[k]) - float(b0[k])) > 1.0: dif.append("%s %+.1f" % [k, float(b1[k]) - float(b0[k])])
	var vig := -1.0
	if Game.hud and "vignette" in Game.hud: vig = (Game.hud.vignette as CanvasItem).modulate.a * (Game.hud.vignette as CanvasItem).self_modulate.a
	var rum := Input.get_joy_vibration_strength(0)
	cur.left = "ts %.2f hitstop %.2f vignette %.2f rumble %.2f buses [%s]" % [Engine.time_scale, FX.hitstop, vig, rum.x + rum.y, ", ".join(dif)]

func _row() -> void:
	n += 1 if cur.kind == "ko" else 0
	var rep: Array = lines_now.filter(func(l): return l in lines_prev)
	repeats += rep.size()
	var f0: Dictionary = cur.get("fight", {}); var f1: Dictionary = cur.get("fight_after", {})
	var m0: Dictionary = cur.get("music", {}); var m1: Dictionary = cur.get("music_after", {})
	var restart: bool = m0.get("track", "") == m1.get("track", "-") and float(m1.get("pos", -1.0)) >= 0.0 and float(m1.get("pos", 0.0)) < 3.5 and float(m0.get("pos", 0.0)) > 6.0
	var row := "[respawn323] death %s #%d %s killer %s | ctrl %.2f s | spot %s inside %s bot %.1f m near %d wall %.1f goal %.1f face %.0f cam %.0f behind %.0f | fight bots %d->%d hp %.1f->%.1f boss %.0f->%.0f wave %d->%d live %s->%s spawned %d dark %d bot05 %.1f | music %s@%.0f -> %s@%.0f restart %s | keep %s -> %s | lines %d %s rep %s | left %s | hits %d first %.1f s | hud '%s' -> '%s'" % [
		zone_id, n if cur.kind == "ko" else 0, cur.kind, cur.get("killer", "?"), cur.get("ctrl", -1.0),
		str(Vector3(cur.get("spot", Vector3.ZERO)).snapped(Vector3(0.1, 0.1, 0.1))), cur.get("inside", false), cur.get("bot_d", -1.0), cur.get("near", 0), cur.get("wall", -1.0),
		cur.get("goal_d", -1.0), cur.get("face", -1.0), cur.get("cam", -1.0), cur.get("behind", -1.0),
		f0.get("bots", -1), f1.get("bots", -1), f0.get("hp", -1.0), f1.get("hp", -1.0), f0.get("boss_hp", -1.0), f1.get("boss_hp", -1.0), f0.get("wave", -1), f1.get("wave", -1), f0.get("live", false), f1.get("live", false), spawned, dark, cur.get("bot05", -1.0),
		m0.get("track", ""), m0.get("pos", -1.0), m1.get("track", ""), m1.get("pos", -1.0), restart,
		cur.get("keep", ""), cur.get("keep_after", ""), lines_now.size(), lines_now, rep, cur.get("left", "-"), hits, first_hit, cur.get("hud", ""), cur.get("hud_after", "")]
	print(row)
	log_rows.append(row)
	lines_prev = lines_now.duplicate()
	after_t = -1.0; ctrl_ms = -1
	if cur.kind == "fall": _end(); return
	if n >= deaths: _start_fall()
	else: stage = "arm"; t = 0.0

func _start_fall() -> void:
	stage = "fall_wait"; t = 0.0

func _end() -> void:
	stage = "done"
	print("[respawn323] summary %s: %d deaths + fall, repeated voice lines %d" % [zone_id, n, repeats])
	_quit()

func _quit() -> void:
	if OS.get_cmdline_user_args().has("--respawn323-quit"): get_tree().quit()
