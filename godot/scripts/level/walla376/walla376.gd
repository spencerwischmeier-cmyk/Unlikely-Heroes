extends Node
## walla376 (H176, 2026-12-14): crowd voices match the crowd you see. `--no-walla376` = off.
## See /mnt/project-files/manager/walla376/report.md.
##   panic beds  panic.gd's five fixed crowd loops (plaza, Pier A, berth, terrace, gardens) follow the live crowd: each
##               one's level comes from the panicking people within R m of its spot (full at FULL weighted people, so a
##               packed plaza stays as frantic as before; one or two people are ~13 dB down; nobody = silence), it drifts
##               toward where they are (at most DRIFT m from its spot), and it fades out once the Crane Bot is down
##   calm beds   calm chatter loops (plaza chatter, terrace market, fish market) follow the calm people near them (freed
##               citizens, the life48-family townsfolk, everyone once the Crane Bot is down) the same way; panicking
##               people don't chat
##   yard cheers yard_life's cheers come from the fans' middle, quieter for a few, not at all with no fans there
##   one-shots   a citizen's bark, gasp, whoa, cheer or thank-you stays on that person while it plays (people run: the
##               voice used to stay where it started), and no panic barks once the Crane Bot is down (crowd.gd hook)
## Writes volume_db on top of whatever the owner last set (an owner's own change becomes the new base). Existing
## sounds only. Cost: one pass over the crowd's people at 4 Hz (2 Hz on phones/web) and a few players moved a frame.
const L376 := preload("res://scripts/level/walla376/walla376_log.gd")
const Device := preload("res://scripts/device.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-walla376")
static var inst: Node = null

const R := 24.0
const FULL := 6.0
const FULL_P := 4.5           # panicking weight that makes a full panic bed (10+ people near Vesk land here: unchanged)
const DRIFT := 12.0
const EMPTY_DIP := -24.0      # calm chatter with no calm people near
const PANIC_BEDS := ["panic_crowd_loop", "panic_crowd_near_loop"]
const CALM_BEDS := ["plaza_crowd", "terrace_market", "docks_fish_market"]   # (mk_market_bed has no voices: left alone)
const WALLA := ["crowd_walla_panic", "crowd_walla_cheer"]   # crowd_audio's walla at the people near Vesk

var crowd: Node = null
var panic: Node = null
var beds := {}                # player -> {home, base, last, off, kind}
var follows := {}             # player -> person dict (while it plays that person's line)
var was := {}                 # one-shot player -> stream
var tick := 0.0
var scan := 2.0
var scans := 0
var lite := Device.lite()
var stats := {beds = 0, follows = 0}

static func usable() -> bool:
	return ON

## crowd.gd: no panic barks once the crowd is calm (the Crane Bot is down)
static func hush_barks(c: Node) -> bool:
	return ON and c.get("calm") == true

func _ready() -> void:
	inst = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 400     # after the owners (crowd_audio writes its walla level every frame), so our level is the one mixed

func _exit_tree() -> void:
	if inst == self: inst = null
	if L376.wanted(): print("[walla376] cost %.1f us/frame over %d frames, %s" % [float(cost_us) / maxf(1.0, frames), frames, stats])

func _find() -> void:
	if Game.level == null or not is_instance_valid(Game.level): return
	if crowd == null or not is_instance_valid(crowd): crowd = Game.level.find_child("Crowd", true, false)
	if panic == null or not is_instance_valid(panic): panic = Game.level.find_child("Panic", true, false)
	var all: Array = Game.level.find_children("*", "AudioStreamPlayer3D", true, false) + Game.level.find_children("*", "AudioStreamPlayer", true, false)
	if Game.main:
		for nm in ["CrowdAudio", "AudioSpace"]:     # the walla; the fish market's stall beds (audio_space.gd)
			var o := Game.main.get_node_or_null(nm)
			if o: all.append_array(o.find_children("*", "AudioStreamPlayer3D", true, false))
	for p in all:
		if beds.has(p): continue
		var n := L376.name_of(p.stream)
		var kind := "panic" if n in PANIC_BEDS else ("calm" if n in CALM_BEDS else ("walla" if n in WALLA else ""))
		if kind == "": continue
		beds[p] = {home = (p as Node3D).global_position if p is Node3D else Vector3.INF, base = p.volume_db, last = p.volume_db, off = 0.0, want = 0.0, kind = kind}
		stats.beds += 1

var cost_us := 0
var frames := 0
func _process(dt: float) -> void:
	if not ON: return
	var t0 := Time.get_ticks_usec()
	_step(dt)
	cost_us += Time.get_ticks_usec() - t0; frames += 1

func _step(dt: float) -> void:
	# the beds are all made while the level builds: look a few times (2-40 s in), then never again (a whole-level search)
	scan -= dt
	if scan <= 0.0 and scans < 6:
		scans += 1; scan = [2.0, 3.0, 5.0, 10.0, 20.0, 1e9][scans - 1]
		_find()
	_follow()
	_apply(dt)
	tick -= dt
	if tick > 0.0: return
	var step := 0.5 if lite else 0.25
	tick = step
	if crowd == null or not is_instance_valid(crowd) or crowd.get("people") == null: return
	var calm: bool = crowd.get("calm") == true
	var town := L376.town_people()     # calm townsfolk (life48 family): count for the chatter, never for the panic
	for b in beds.keys():
		if not is_instance_valid(b): beds.erase(b); continue
		var e: Dictionary = beds[b]
		var home: Vector3 = e.home
		# the walla sits at the middle of the people near Vesk, and a panic bed drifts toward its people: both are judged
		# where they are now (a drifted bed judged at its spot lost the people it had followed)
		if e.kind != "calm": home = (b as Node3D).global_position
		var w := 0.0; var wp := 0.0; var c := Vector3.ZERO
		var n12 := 0; var p12 := 0
		for p in crowd.people:
			if not p.get("active", true) or p.state == "gone": continue
			var d: float = (p.pos as Vector3).distance_to(home)
			if d < 12.0:
				n12 += 1
				if not calm and not p.get("lib", false): p12 += 1
			if d > R: continue
			var k := 1.0 - d / R
			w += k
			if not calm and not p.get("lib", false): wp += k; c += (p.pos as Vector3) * k
		for q in town:
			var d2: float = (q as Vector3).distance_to(home)
			if d2 < R: w += 1.0 - d2 / R
		# a few people make a few voices: the panic bed goes with the square of the share of a full crowd (FULL_P weighted
		# panicking people), so a full crowd is unchanged (a packed panic stays as frantic as it was) and one or two
		# people are ~13 dB down; the chatter beds go with the calm people (to the power 1.5 of FULL, times the calm
		# share: panicking people don't chat)
		var want := 0.0
		if e.kind == "panic":
			var k2 := clampf(wp / FULL_P, 0.0, 1.0)
			want = -60.0 if calm or k2 < 0.03 else maxf(-60.0, 2.0 * linear_to_db(k2))
			if wp > 0.05:
				var to := c / wp; to.y = e.home.y
				var off: Vector3 = to - e.home
				if off.length() > DRIFT: off = off.normalized() * DRIFT
				(b as Node3D).global_position = (b as Node3D).global_position.lerp(e.home + off, 1.0 - exp(-1.5 * step))
		elif e.kind == "walla":
			# crowd_audio already scales it by the people within 20 m of Vesk and crossfades panic/cheer slowly (5 s) by
			# how many are freed: judged at the walla itself, a few people there are a few voices (4+ within 12 m =
			# unchanged, 3 = -6 dB, 1 = -16 dB, none = gone) and the wrong mood is dropped where the people there are
			# clearly (3/4+) the other mood
			want = [-40.0, -16.0, -10.0, -6.0][n12] if n12 < 4 else 0.0
			var pan := float(p12) / maxf(1.0, n12)
			if n12 > 0 and (pan < 0.25 if L376.name_of(b.stream) == "crowd_walla_panic" else pan > 0.75): want = minf(want, -18.0)
		else:
			var kc := clampf((w - wp) / FULL, 0.0, 1.0) * (1.0 - wp / maxf(w, 0.01))   # times the calm share
			want = EMPTY_DIP if kc < 0.05 else maxf(EMPTY_DIP, 1.5 * linear_to_db(kc))
		e.want = want

## every frame: move each bed's offset toward its target (up 12 dB/s, down 6 dB/s) on top of its owner's level (an owner
## that wrote its own level since our last write sets the new base)
func _apply(dt: float) -> void:
	for b in beds:
		if not is_instance_valid(b): continue
		var e: Dictionary = beds[b]
		if not is_equal_approx(b.volume_db, e.last): e.base = b.volume_db
		var o: float = e.off
		e.off = move_toward(o, e.want, (12.0 if e.want > o else 6.0) * dt)
		e.last = e.base + e.off
		b.volume_db = e.last

## one-shot citizen voices stay on their person
func _follow() -> void:
	if crowd == null or not is_instance_valid(crowd): return
	var ps: Array = []
	var bp = crowd.get("bark_player")
	if bp: ps.append(bp)
	if (_ca == null or not is_instance_valid(_ca)) and Game.main: _ca = Game.main.get_node_or_null("CrowdAudio")
	if (_lib == null or not is_instance_valid(_lib)) and Game.main: _lib = Game.main.get_node_or_null("Liberation")
	if _ca and is_instance_valid(_ca) and _ca.get("players") != null: ps.append_array(_ca.players)
	if _lib and is_instance_valid(_lib) and _lib.get("voice") != null: ps.append(_lib.voice)
	for p in ps:
		var q := p as AudioStreamPlayer3D
		if not is_instance_valid(q): continue
		if not q.playing or q.stream == null:
			follows.erase(q); was.erase(q); continue
		if was.get(q) != q.stream:
			was[q] = q.stream
			# the speaker: the person closest to where the line was started (it is started at their head)
			var best = null; var bd := 2.5
			for pp in crowd.people:
				var d: float = ((pp.pos as Vector3) + Vector3(0, 1.5, 0)).distance_to(q.global_position)
				if d < bd: bd = d; best = pp
			if best != null: follows[q] = best; stats.follows += 1
			else: follows.erase(q)
		var who = follows.get(q)
		if who != null and who.state != "gone": q.global_position = (who.pos as Vector3) + Vector3(0, 1.5, 0)
	_yard()
var _ca: Node = null
var _lib: Node = null
var _yl: Node = null
var _yl_look := 0.0

## the yard's cheers (boss start/end, pen release) were played at fixed spots: they now come from the fans who are
## there to cheer (their middle), quieter when only a few, and not at all when no fan is within 25 m of the spot
func _yard() -> void:
	if _yl == null or not is_instance_valid(_yl):
		_yl_look -= get_process_delta_time()
		if _yl_look > 0.0 or Game.level == null or not is_instance_valid(Game.level): return
		_yl_look = 5.0
		_yl = Game.level.find_child("YardLife", true, false)
		if _yl == null: return
	var sp = _yl.get("sfx_players")
	if sp == null: return
	for q in sp:
		if not is_instance_valid(q) or not q.playing or q.stream == null:
			was.erase(q); continue
		if was.get(q) == q.stream: continue
		was[q] = q.stream
		if L376.name_of(q.stream) != "yard_cheer": continue
		var c := Vector3.ZERO; var n := 0
		for f in _yl.fans:
			var fn = f.get("node")
			if fn == null or not is_instance_valid(fn) or not fn.is_visible_in_tree(): continue
			var fp: Vector3 = fn.global_position
			if fp.distance_to(q.global_position) > 25.0: continue
			c += fp; n += 1
		if n == 0: q.stop(); stats.yard_hush = int(stats.get("yard_hush", 0)) + 1; continue
		q.global_position = c / n + Vector3(0, 1.5, 0)
		if n < 4: q.volume_db -= 6.0
		stats.yard_moved = int(stats.get("yard_moved", 0)) + 1
