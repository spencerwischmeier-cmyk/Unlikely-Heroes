extends Node
## music495 logger (`--music495-log[=file]`; works with `--no-music495` too, for before/after): what is heard, as opposed
## to musicint389's levels and music239's handoffs. Rows as they happen ("[music495] ..."), a summary on exit and every
## 60 s (a run that is killed keeps the last one):
##   heard    seconds per track, and how much of it is repeat: an 8-bar phrase in the same mix (F / M / R) that already
##            played at least twice before
##   fights   the theme of each fight; SAME = the fight before used it too
##   empty    seconds a fight theme ran at its full mix with no live bot near for over 1 s
##   short    an area theme that was left again within 12 s for another area theme
##   quiet    longest time the mixed Music bus stayed under QUIET dBFS outside cutscenes, and where
## `--music495-stroll=<s>`: Vesk paces on the plaza for s seconds (with --no-title --no-bots --no-cutscenes), then quits: a
## player taking their time in one area.
const M := preload("res://scripts/level/music495/music495.gd")
const L := preload("res://scripts/level/music495/music495.gd").BPM
const QUIET := -45.0
var out := ""
var rows := PackedStringArray()
var t := 0.0
var acc := 0.0
var heard := {}      # track -> [s, repeat s]
var plays := {}      # track|phrase|mix -> times
var key := ""
var track := ""
var since := 0.0
var fights := []
var live := false
var theme := ""
var fight_t := 0.0
var gap := 0.0
var empty := 0.0
var in_fight := 0.0
var shorts := []
var quiet := 0.0
var quiet_max := [0.0, ""]
var dump := 60.0
var stroll := 0.0
var pace := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 900
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--music495-log="): out = a.substr(15)
		elif a.begins_with("--music495-stroll="): stroll = float(a.substr(18))

func _row(s: String) -> void:
	var z := String(Game.story.current_id()) if Game.story and Game.story.has_method("current_id") else ""
	var r := "%7.1f %-10s %s" % [t, z, s]
	rows.append(r); print("[music495] ", r)

func _process(dt: float) -> void:
	t += dt; acc += dt
	if acc < 0.1: return
	var st := acc; acc = 0.0
	var d = Snd.director
	if d == null or not is_instance_valid(d) or Game.player == null or not is_instance_valid(Game.player): return
	if stroll > 0.0:
		if int(t / 2.0) != pace:
			pace = int(t / 2.0)
			Game.player.global_position = Game.level.debug_spots.plaza[0] + Vector3(pace % 2, 0, 0); Game.player.velocity = Vector3.ZERO
		if t > stroll: stroll = 0.0; get_tree().quit()
	var cur: String = Snd.track
	var near := int(d._bots_near(Game.player.global_position))
	if cur != track:
		if track.begins_with("area_") and cur.begins_with("area_") and cur.trim_suffix("_calm") != track.trim_suffix("_calm") and since < 12.0:
			shorts.append("%s %.0f s at %.0f" % [track, since, t]); _row("short %s, %.1f s" % [track, since])
		_row("track %s -> %s" % [track, cur]); track = cur; since = 0.0; key = ""
	since += st
	if live and (cur.begins_with("combat_") or cur.begins_with("boss")): theme = cur
	if bool(d.combat) != live:
		live = bool(d.combat)
		if live: fight_t = t; theme = cur if cur.begins_with("combat_") or cur.begins_with("boss") else "held"     # (held: music496's skirmish)
		elif t - fight_t > 3.0:
			var same: bool = not fights.is_empty() and fights[-1][0] == theme and theme != "held"
			fights.append([theme, t - fight_t, same]); _row("fight %d: %s, %.0f s%s" % [fights.size(), theme, t - fight_t, "  SAME" if same else ""])
	var mode := "F"
	if M.layers.has(cur): mode = M.layers[cur].mode
	if Snd.tracks.has(cur) and (Snd.tracks[cur].p as AudioStreamPlayer).playing:
		var h: Array = heard.get_or_add(cur, [0.0, 0.0])
		h[0] += st
		var off := float(Snd.loop_points.get(cur, 0.0))
		var ph := floori(((Snd.tracks[cur].p as AudioStreamPlayer).get_playback_position() - off) / (8.0 * 240.0 / float(L.get(cur, 120.0))))
		var k := "%s|%d|%s" % [cur, ph, mode]
		if k != key:
			if key.get_slice("|", 2) != mode and key != "": _row("mix %s, phrase %d, near %d" % [mode, ph, near])
			key = k; plays[k] = int(plays.get(k, 0)) + 1
		if int(plays[k]) > 2: h[1] += st
	gap = gap + st if near == 0 else 0.0
	if cur.begins_with("combat_"):
		in_fight += st
		if gap > 1.0 and mode == "F": empty += st
	var b := AudioServer.get_bus_index("Music")
	var pk := maxf(AudioServer.get_bus_peak_volume_left_db(b, 0), AudioServer.get_bus_peak_volume_right_db(b, 0))
	quiet = quiet + st if pk < QUIET and not Game.input_locked and cur != "" else 0.0
	if quiet > quiet_max[0]: quiet_max = [quiet, "%s at %.0f" % [cur, t]]
	dump -= st
	if dump <= 0.0: dump = 60.0; _sum(false)

func _sum(last: bool) -> void:
	var s := PackedStringArray()
	var a := 0.0; var r := 0.0
	var ks := heard.keys(); ks.sort_custom(func(x, y): return heard[x][0] > heard[y][0])
	for k in ks:
		s.append("heard %-22s %5.0f s, repeat %5.0f s" % [k, heard[k][0], heard[k][1]]); a += heard[k][0]; r += heard[k][1]
	s.append("heard total %.0f s, repeat %.0f s (%.0f%%)" % [a, r, 100.0 * r / maxf(a, 1.0)])
	s.append("fights %d, same theme as the one before %d: %s" % [fights.size(), fights.filter(func(f): return f[2]).size(), " ".join(fights.map(func(f): return "%s(%.0f)" % [f[0], f[1]]))])
	s.append("fight music %.0f s, full with nobody near %.0f s" % [in_fight, empty])
	s.append("short area themes %d: %s" % [shorts.size(), ", ".join(shorts)])
	s.append("longest quiet %.1f s (%s)" % [quiet_max[0], quiet_max[1]])
	var m := get_parent().get_node_or_null("Music495")
	if m != null and int(m.frames) > 0: s.append("cost %.1f us a frame" % (float(m.us) / float(m.frames)))
	if last: print("[music495] " + "\n[music495] ".join(s))
	if out == "": return
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f: f.store_string("\n".join(rows) + "\n--- %.0f s\n" % t + "\n".join(s) + "\n")

func _exit_tree() -> void:
	_sum(true)
