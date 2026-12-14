extends Node
## fightbeat411 logger (`--fightbeat411-log[=out.tsv]`): a timeline of everything that tells the player a fight has
## started or ended, for the summariser (tools/fightbeat411_sum.py) to cut into the first and last seconds of each fight.
## One EV row per event: game time, wall ms, event, detail. Events:
##   signals  zone_in / zone_clear (with the zone kind), objective, objective_done, boss_start, boss_down, kill (with how many
##            story bots are left), hurt, shot (an enemy shot fired), event (combat_event), cut_start / cut_end, line (a voice
##            line starting: speaker and id), checkpoint
##   polled   music (Snd.track changes), sting (Snd.sting_player starting a stinger), sfx (2D fight-beat sounds: area_whoosh,
##            zone_alarm, victory_sting, fight_clear, job_*, checkpoint), banner (hud banner title), waves (fight HUD's wave
##            panel on/off), card (area results card), stamp (fight_reward's FIGHT CLEAR stamp), combat (audio director's
##            fight state on/off), crowd (docks105 fight_clear hold on/off: citizens kept back), near (live bots within 30 m:
##            0 <-> some), seen (first live bot on screen after none), story (story.active on/off)
## Writes on quit and every 20 s.
const SFX := ["area_whoosh", "zone_alarm", "victory_sting", "fight_clear", "checkpoint", "job_go", "job_finish", "job_gold",
	"job_fail", "job_stamp", "kill_tick"]
var out := "user://fightbeat411.tsv"
var rows: PackedStringArray = ["row\tt\twall_ms\tev\tdetail"]
var t := 0.0
var _flush := 0.0
var _done := false
var prev := {}
var prev_play := {}
var fr: Node = null
var kinds := {}
var quit_after := -1.0        # `--fightbeat411-quit=<s>` (with --et-stay): quit this long after a fight zone clears
var quit_t := -1.0

func _ready() -> void:
	process_physics_priority = 1000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fightbeat411-log="): out = a.substr(19)
		if a.begins_with("--fightbeat411-quit="): quit_after = float(a.substr(20))
	Game.zone_entered.connect(func(id): ev("zone_in", "%s:%s" % [id, _kind(id)]))
	Game.zone_cleared.connect(func(id):
		ev("zone_clear", "%s:%s" % [id, _kind(id)])
		if quit_after > 0.0 and quit_t < 0.0 and _kind(id) != "reach": quit_t = t + quit_after)
	Game.objective_set.connect(func(id, txt): ev("objective", "%s:%s" % [id, txt]))
	Game.objective_done.connect(func(id): ev("objective_done", id))
	Game.boss_started.connect(func(n): ev("boss_start", n))
	Game.boss_defeated.connect(func(n):
		ev("boss_down", n)
		if quit_after > 0.0 and quit_t < 0.0 and Game.story and not bool(Game.story.get("active")): quit_t = t + quit_after)
	Game.bot_killed.connect(func(b, _p, k): ev("kill", "%s:left=%d:sd=%d" % [k, _left(), int(is_instance_valid(b) and b.has_meta(&"self_destruct"))]))
	Game.player_hurt.connect(func(h): ev("hurt", str(h)))
	Game.combat_event.connect(func(k, _a): ev("event", k))
	Game.cutscene_started.connect(func(id): ev("cut_start", id))
	Game.cutscene_finished.connect(func(id): ev("cut_end", id))
	Game.checkpoint_reached.connect(func(_p): ev("checkpoint", ""))
	if Snd.has_signal("line_started"): Snd.line_started.connect(func(id, sp, _tx): ev("line", "%s:%s" % [sp, id]))
	get_tree().root.tree_exiting.connect(_write)

func _kind(id: String) -> String:
	if kinds.is_empty() and Game.story and "zones" in Game.story:
		for z in Game.story.zones: kinds[String(z.get("id", ""))] = String(z.get("kind", "")) if String(z.get("kind", "")) != "" else "fight"
	return kinds.get(id, "?")

func ev(e: String, d := "") -> void:
	if _done: return
	rows.append("EV\t%.3f\t%d\t%s\t%s" % [t, Time.get_ticks_msec(), e, d])

func _left() -> int:
	var st = Game.story
	if st == null or not st.get("active"): return -1
	var n := 0
	for b in st.get("alive"):
		if is_instance_valid(b) and not b.get("dead"): n += 1
	return n

func _change(k: String, v, e: String, detail = null) -> void:
	if prev.has(k) and typeof(prev[k]) == typeof(v) and prev[k] == v: return
	var first := not prev.has(k)
	prev[k] = v
	if first and str(v) in ["false", "", "0"]: return
	ev(e, str(v) if detail == null else str(detail))

func _find_fr() -> void:
	if fr != null and is_instance_valid(fr): return
	var st: Array = [get_tree().root]
	while not st.is_empty():
		var n: Node = st.pop_back()
		var s = n.get_script()
		if s and String(s.resource_path).ends_with("fight_reward.gd"): fr = n; return
		for c in n.get_children(): st.append(c)

func _physics_process(dt: float) -> void:
	if _done: return
	t += dt
	if quit_t > 0.0 and t > quit_t: _write(); get_tree().quit(); return
	_change("music", String(Snd.get("track")), "music")
	var sp = Snd.get("sting_player")
	if sp is AudioStreamPlayer and sp.playing and sp.stream:
		var key := "%s#%d" % [sp.stream.resource_path.get_file(), sp.get_instance_id()]
		var pos: float = sp.get_playback_position()
		if prev.get("sting_key", "") != key or pos + 0.05 < float(prev.get("sting_pos", 0.0)): ev("sting", sp.stream.resource_path.get_file().get_basename())
		prev["sting_key"] = key; prev["sting_pos"] = pos
	for p in Snd.pool:
		var id: int = p.get_instance_id()
		if not p.playing: prev_play.erase(id); continue
		var n := String(p.get_meta("n", ""))
		var pp: float = p.get_playback_position()
		var was: Array = prev_play.get(id, ["", -1.0])
		if (was[0] != n or pp + 0.02 < float(was[1]) or float(was[1]) < 0.0) and (n in SFX or n.begins_with("job_")): ev("sfx", n)
		prev_play[id] = [n, pp]
	var h = Game.hud
	if h and is_instance_valid(h):
		var bt := String(h.get("banner_title")) if float(h.get("banner_t")) > 0.0 else ""
		_change("banner", bt, "banner", bt + ":" + String(h.get("banner_sub")) if bt != "" else "off")
		_change("card", float(h.get("res_t")) > 0.0, "card")
	var st = Game.story
	var fight_hud := false
	if st and st.get("active"):
		var zs = st.get("zones"); var idx := int(st.get("index"))
		if zs is Array and idx >= 0 and idx < zs.size() and String(zs[idx].get("kind", "")) == "": fight_hud = true
	_change("waves", fight_hud, "waves")
	_change("story", bool(st.get("active")) if st else false, "story")
	_find_fr()
	if fr:
		_change("stamp", float(fr.get("stamp_t")) > 0.0, "stamp")
		if quit_after > 0.0 and quit_t < 0.0 and float(fr.get("stamp_t")) > 0.0: quit_t = t + quit_after
	var dir = Snd.get("director")
	if dir and is_instance_valid(dir): _change("combat", bool(dir.get("combat")), "combat")
	_change("crowd", preload("res://scripts/level/docks105/fight_clear.gd").fighting(), "crowd")
	var near := 0
	var seen := false
	var cam := get_viewport().get_camera_3d()
	if Game.player:
		for b in get_tree().get_nodes_in_group("bots"):
			if not (b is Node3D) or b.get("dead"): continue
			var d: Vector3 = (b as Node3D).global_position - Game.player.global_position
			if absf(d.y) < 14.0 and Vector2(d.x, d.z).length() < 30.0: near += 1
			if cam and not seen and not cam.is_position_behind((b as Node3D).global_position):
				var s := cam.unproject_position((b as Node3D).global_position) / get_viewport().get_visible_rect().size
				seen = s.x > 0.0 and s.x < 1.0 and s.y > 0.0 and s.y < 1.0 and cam.global_position.distance_to((b as Node3D).global_position) < 40.0
	_change("near", near > 0, "near", near)
	_change("seen", seen, "seen")
	if Game.combat:
		var sf := int(Game.combat.get("shots_fired"))
		if prev.has("shots") and sf > int(prev.shots): ev("shot", str(sf))
		prev["shots"] = sf
	_flush += dt
	if _flush > 20.0: _flush = 0.0; _write(false)

func _write(final := true) -> void:
	if final: _done = true
	var fh := FileAccess.open(out, FileAccess.WRITE)
	if fh: fh.store_string("\n".join(rows) + "\n"); fh.close()
	if final: print("[fightbeat411] wrote %d events to %s" % [rows.size() - 1, out])
