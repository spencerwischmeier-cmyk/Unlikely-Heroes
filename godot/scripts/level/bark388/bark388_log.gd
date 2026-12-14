extends Node
## bark388 dev logger (`--bark388-log=<file.tsv>`, `--bark388-secs=N` quits after N s): every non-cutscene line heard in
## level 1 with the moment it was said in, and a flag when the line does not fit that moment.
## Lines come from two places: Snd.line_started (cast lines, subtitled citizen lines) and a watch on every voice player in
## the scene (anything playing a file from res://audio/voice/: citizens too far for a subtitle, vendors, the yard PA).
## Row: t  id  speaker  src  dist  area  zone  fight  bots  near_bot  freed  calm  ev  flags  text
##   fight = voice176's fight test (a live bot within 45 m); bots = live bots within 30 m; near_bot = nearest live bot (m)
##   freed = Vesk's area is liberated (return234); calm = the city's panic is over (the Crane Bot is down)
##   ev = what Vesk just did, with seconds since: kill / hit (landed a hit) / hurt / miss (3+ shots, nothing landed) /
##        ko (hull ran out) / fall / find / idle (standing still)
## Flags (bark388.gd classify()):
##   PRAISE_MISS   praise with nothing to praise: Vesk was knocked out or is missing, and landed nothing lately
##   WARN_EMPTY    a "watch out / bots coming" line with no live bot within 35 m
##   AREA          says Vesk is in another area ("<area>'s clear", "this <area>"), or asks the way to the area he is in
##   PANIC_FREED   a panic line in an area that is freed, or after the city calmed down
##   CALM_FIGHT    small talk / ads / quips / vendor chat while a fight is on
##   EARLY         a zone's line before the story got there (enter line before the zone, clear line before it is cleared)
##   ORPHAN        a reply line whose first line was never heard (ORPHAN_ZONE: a story zone line, which stands alone)
##   END_EARLY     "Done. Anybody else?" while the story's fight still has waves to come (or bots are near)
##   ORDER         "Plated one! Bolts bounce off" after the player already cracked one
## Rows rewritten every 5 s (story-auto runs end by timeout). Summary: `#sum <flag> <n>` lines at the end.

const B := preload("res://scripts/level/bark388/bark388.gd")
const V176 := preload("res://scripts/level/voice176/voice176.gd")
var out := "/tmp/bark388.tsv"
var secs := 0.0
var t := 0.0
var rows: PackedStringArray = []
var sums := {}
var players: Array = []         # [player, last path, was playing]
var _scan: Array = []           # tree walk in slices
var _scan_t := 0.0
var _w := 0.0
var recent := {}                # line id -> t heard
var ev := {}                    # event -> t
var _shots := []                # times of shots
var _flash0 := -1
var _still := 0.0
var _last_p := Vector3.ZERO
var _last_line := ""
var _last_line_t := -9.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1001
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bark388-log="): out = a.substr(14)
		elif a.begins_with("--bark388-secs="): secs = float(a.substr(15))
	Snd.line_started.connect(func(id, sp, text): _line(id, sp, text, "cast", -1.0))
	Game.bot_killed.connect(func(_b, _p, _k): ev.kill = t)
	Game.bot_hit.connect(func(_b, _a): ev.hit = t)
	Game.player_hurt.connect(func(_h): ev.hurt = t)
	Game.player_downed.connect(func(): ev.ko = t)
	Game.player_fell.connect(func(): ev.fall = t)
	Game.collectible_found.connect(func(_k, _i): ev.find = t)
	rows.append("t\tid\tspeaker\tsrc\tdist\tarea\tzone\tfight\tbots\tnear_bot\tfreed\tcalm\tev\tflags\ttext")
	print("[bark388] logging lines to %s" % out)

func _process(dt: float) -> void:
	t += dt
	# shots: weapon_feel counts the flashes it shows
	var c = Game.combat
	if c and is_instance_valid(c) and c.get("feel") and "flashes_shown" in c.feel:
		var n: int = c.feel.flashes_shown
		if _flash0 >= 0 and n > _flash0: for i in n - _flash0: _shots.append(t)
		_flash0 = n
	while not _shots.is_empty() and t - float(_shots[0]) > 3.0: _shots.pop_front()
	if _shots.size() >= 3 and t - float(ev.get("hit", -99.0)) > 2.0 and t - float(ev.get("kill", -99.0)) > 2.0: ev.miss = t
	var pl = Game.player
	if pl and is_instance_valid(pl):
		var pp: Vector3 = pl.global_position
		_still = _still + dt if pp.distance_to(_last_p) < 0.4 * dt + 0.002 else 0.0
		_last_p = pp
	_watch(dt)
	_w += dt
	if _w > 5.0: _w = 0.0; _write()
	if secs > 0.0 and t > secs: _write(); get_tree().quit()

func _exit_tree() -> void:
	_write()

## every voice player in the scene, found in slices (a whole-tree search is a long frame)
func _watch(dt: float) -> void:
	_scan_t -= dt
	if _scan.is_empty() and _scan_t <= 0.0:
		_scan_t = 3.0
		if get_tree().current_scene: _scan.append(get_tree().current_scene)
	var k := 0
	while not _scan.is_empty() and k < 400:
		var nd = _scan.pop_back()     # (untyped: a reload can free it mid-walk)
		k += 1
		if not is_instance_valid(nd): continue
		for ch in nd.get_children(): _scan.append(ch)
		if (nd is AudioStreamPlayer or nd is AudioStreamPlayer3D) and nd != Snd.voice_player and not nd.has_meta("b388w"):
			nd.set_meta("b388w", true); players.append([nd, "", false])
	for i in range(players.size() - 1, -1, -1):
		var e: Array = players[i]
		var p = e[0]
		if not is_instance_valid(p): players.remove_at(i); continue
		var on: bool = p.playing
		var path: String = p.stream.resource_path if (on and p.stream) else ""
		if on and path.contains("/audio/voice/") and (not e[2] or path != e[1]):
			var id := path.get_file().get_basename()
			var d := -1.0
			if p is AudioStreamPlayer3D and Game.player: d = (p as Node3D).global_position.distance_to(Game.player.global_position)
			_line(id, B.speaker(id), B.text(id), "world", d)
		e[1] = path; e[2] = on

func _line(id: String, sp: String, text: String, src: String, dist: float) -> void:
	if id == "" or (Game.hud and Game.hud.get("_cut_on") == true): return
	if id == _last_line and t - _last_line_t < 0.5: return     # the cast signal and the player watch saw the same start
	_last_line = id; _last_line_t = t
	var ctx := B.context()
	ctx.t = t; ctx.recent = recent; ctx.ev = ev; ctx.still = _still
	var flags: Array = B.classify(id, sp, text, ctx)
	recent[id] = t
	for f in flags: sums[f] = int(sums.get(f, 0)) + 1
	sums["lines"] = int(sums.get("lines", 0)) + 1
	var evs := []
	for k in ["kill", "hit", "hurt", "miss", "ko", "fall", "find"]:
		if ev.has(k) and t - float(ev[k]) < 10.0: evs.append("%s%.1f" % [k, t - float(ev[k])])
	if _still > 4.0: evs.append("idle%.0f" % _still)
	rows.append("%.1f\t%s\t%s\t%s\t%.0f\t%s\t%s\t%s\t%d\t%.0f\t%s\t%s\t%s\t%s\t%s" % [t, id, sp, src, dist, ctx.area, ctx.zone,
		"F" if ctx.fight else "-", ctx.bots, ctx.near_bot, "freed" if ctx.freed else "-", "calm" if ctx.calm else "-",
		",".join(evs), ",".join(flags), text.replace("\t", " ").replace("\n", " ")])

func _write() -> void:
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f == null: return
	var s := "\n".join(rows) + "\n"
	for k in sums: s += "#sum\t%s\t%d\n" % [k, sums[k]]
	s += "#stats\t%s\n" % str(B.stats)
	f.store_string(s)
