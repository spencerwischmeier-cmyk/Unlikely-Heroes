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
const O633 := preload("res://scripts/level/o633/o633.gd")
const L376 := preload("res://scripts/level/walla376/walla376_log.gd")
const Device := preload("res://scripts/device.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-walla376")
static var inst: Node = null
const DBG := false
const A674 := preload("res://scripts/level/a674/a674.gd")   # a674: far crowd beds thin with height and open drops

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
var beds := {}                # player's instance id (soak495) -> {p, home, base, last, off, kind}
var follows := {}             # player id -> person dict (while it plays that person's line)
var was := {}                 # one-shot player id -> stream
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
	get_tree().node_added.connect(_on_added)   # beds made when an area wakes (plaza chatter at ~40 s) are caught as made
	process_priority = 400     # after the owners (crowd_audio writes its walla level every frame), so our level is the one mixed

func _exit_tree() -> void:
	if inst == self: inst = null
	if get_tree().node_added.is_connected(_on_added): get_tree().node_added.disconnect(_on_added)
	if L376.wanted(): print("[walla376] cost %.1f us/frame over %d frames, %s" % [float(cost_us) / maxf(1.0, frames), frames, stats])

func _find(walked = null) -> void:
	if Game.level == null or not is_instance_valid(Game.level): return
	if S498.ON:      # spike498: where they are, before a search of the whole level (16 ms)
		if panic == null or not is_instance_valid(panic): panic = Game.level.get_node_or_null("Panic")
		if crowd == null or not is_instance_valid(crowd): crowd = Game.level.get_node_or_null("Panic/Crowd")
		if S498.CHECK: S498.check("walla376 crowd", crowd == Game.level.find_child("Crowd", true, false) and panic == Game.level.find_child("Panic", true, false))
	if crowd == null or not is_instance_valid(crowd): crowd = Game.level.find_child("Crowd", true, false)
	if panic == null or not is_instance_valid(panic): panic = Game.level.find_child("Panic", true, false)
	if S427.ON and _searched:      # spike427: the players found by the first search and those added since
		var all2: Array = []
		var keep: Array = []
		var ca: Node = Game.main.get_node_or_null("CrowdAudio") if Game.main else null
		var asp: Node = Game.main.get_node_or_null("AudioSpace") if Game.main else null
		for id in _kept:
			var p = instance_from_id(id)
			if p == null or not is_instance_valid(p): continue
			keep.append(id)
			if not (p as Node).is_inside_tree(): continue
			if Game.level.is_ancestor_of(p) or (p is AudioStreamPlayer3D and ((ca != null and ca.is_ancestor_of(p)) or (asp != null and asp.is_ancestor_of(p)))): all2.append(p)
		_kept = keep
		_add(all2)
		if S427.CHECK:     # every crowd bed the old search would hand to _add is registered now
			var old: Array = Game.level.find_children("*", "AudioStreamPlayer3D", true, false) + Game.level.find_children("*", "AudioStreamPlayer", true, false)
			for nm in ["CrowdAudio", "AudioSpace"]:
				var o := Game.main.get_node_or_null(nm)
				if o: old.append_array(o.find_children("*", "AudioStreamPlayer3D", true, false))
			var miss := 0
			for p in old:
				var n := L376.name_of(p.stream)
				if (n in PANIC_BEDS or n in CALM_BEDS or n in WALLA) and not beds.has(p): miss += 1
			S427.check("walla376 scan %d" % scans, miss == 0, "%d beds missed" % miss)
		return
	var all: Array = walked if walked != null else Game.level.find_children("*", "AudioStreamPlayer3D", true, false) + Game.level.find_children("*", "AudioStreamPlayer", true, false)
	if Game.main and walked == null:
		for nm in ["CrowdAudio", "AudioSpace"]:     # the walla; the fish market's stall beds (audio_space.gd)
			var o := Game.main.get_node_or_null(nm)
			if o: all.append_array(o.find_children("*", "AudioStreamPlayer3D", true, false))
	if S427.ON:
		_searched = true
		var have := {}
		for id in _kept: have[id] = true
		for p in all: if not have.has(p.get_instance_id()): _kept.append(p.get_instance_id())
	_add(all)

## register crowd beds among these players (skips known ones)
func _add(all: Array) -> void:
	for p in all:
		if not is_instance_valid(p) or beds.has(p.get_instance_id()): continue
		var n := L376.name_of(p.stream)
		var kind := "panic" if n in PANIC_BEDS else ("calm" if n in CALM_BEDS else ("walla" if n in WALLA else ""))
		if kind == "": continue
		beds[p.get_instance_id()] = {p = p, home = (p as Node3D).global_position if p is Node3D else Vector3.INF, base = p.volume_db, last = p.volume_db, off = 0.0, want = 0.0, kind = kind, fresh = true, ready = false}
		stats.beds += 1
		if L376.wanted(): print("[walla376] %s bed %s found at %.1f s" % [kind, n, Time.get_ticks_msec() / 1000.0])

## ambient_emitters (snd50) hands its pooled players from bed to bed (its "murmur_plaza" beds play plaza_crowd):
## follow each one's current stream (a new bed = a new home and a fresh level; a non-crowd bed = let go)
var _ae: Node = null
var _ae_stream := {}
func _pooled() -> void:
	if (_ae == null or not is_instance_valid(_ae)) and Game.level and is_instance_valid(Game.level): _ae = Game.level.get_node_or_null("AmbientEmitters")
	if _ae == null or _ae.get("pool") == null: return
	for p in _ae.pool:
		if not is_instance_valid(p): continue
		var id: int = p.get_instance_id()
		if _ae_stream.get(id) == p.stream: continue
		_ae_stream[id] = p.stream
		beds.erase(id)
		_add([p])

var _late: Array = []
var _ticks := 0
func _on_added(n: Node) -> void:
	if n is AudioStreamPlayer3D or n is AudioStreamPlayer:
		_late.append(n)
		if S427.ON and scans < 8: _kept.append(n.get_instance_id())

const S498 := preload("res://scripts/level/spike498/spike498.gd")
const S427 := preload("res://scripts/level/spike427/spike427.gd")
var _kept: Array = []        # spike427: instance ids of every player the scans would see (the first search's and the added ones)
var _searched := false
## spike427: the first search (~45 ms over the level) walked a slice a frame instead, pre-order like find_children,
## giving the same list in the same order (the level's 3D players, its plain players, then CrowdAudio's and
## AudioSpace's 3D players); players added meanwhile are caught by _on_added as before
var _fw: Array = []          # stack of [instance id, root index]
var _fw_lists: Array = []    # [level 3D, level plain, CrowdAudio 3D, AudioSpace 3D] (instance ids)
var _fw_state := 0           # 0 not started, 1 walking, 2 done
func _fw_begin() -> void:
	if Game.level == null or not is_instance_valid(Game.level): return
	_fw_state = 1; _fw_lists = [[], [], [], []]; _fw = []
	var roots: Array = [Game.level, Game.main.get_node_or_null("CrowdAudio") if Game.main else null, Game.main.get_node_or_null("AudioSpace") if Game.main else null]
	for i in range(roots.size() - 1, -1, -1):
		if roots[i] == null: continue
		var ch: Array = roots[i].get_children()
		for j in range(ch.size() - 1, -1, -1): _fw.append([ch[j].get_instance_id(), i])

func _fw_more() -> bool:
	var until := Time.get_ticks_usec() + S427.SLICE_US
	var k := 0
	while not _fw.is_empty():
		var e: Array = _fw.pop_back()
		var nd = instance_from_id(int(e[0]))
		if nd == null or not is_instance_valid(nd): continue
		var n: Node = nd
		var r: int = e[1]
		if n is AudioStreamPlayer3D: _fw_lists[0 if r == 0 else r + 1].append(e[0])
		elif n is AudioStreamPlayer and r == 0: _fw_lists[1].append(e[0])
		var ch: Array = n.get_children()
		for j in range(ch.size() - 1, -1, -1): _fw.append([ch[j].get_instance_id(), r])
		k += 1
		if k % 32 == 0 and Time.get_ticks_usec() >= until: return false
	_fw_state = 2
	return true

func _fw_found() -> Array:
	var out: Array = []
	for l in _fw_lists:
		for id in l:
			var p = instance_from_id(int(id))
			if p != null and is_instance_valid(p) and (p as Node).is_inside_tree(): out.append(p)
	if S427.CHECK:
		var old: Array = Game.level.find_children("*", "AudioStreamPlayer3D", true, false) + Game.level.find_children("*", "AudioStreamPlayer", true, false)
		for nm in ["CrowdAudio", "AudioSpace"]:
			var o := Game.main.get_node_or_null(nm)
			if o: old.append_array(o.find_children("*", "AudioStreamPlayer3D", true, false))
		var miss := 0
		for p in old: if not out.has(p) and not _kept.has(p.get_instance_id()): miss += 1
		S427.check("walla376 first search", miss == 0 and (out.size() <= old.size()), "%d walked, %d now, %d missed" % [out.size(), old.size(), miss])
	return out

var cost_us := 0
var frames := 0
func _process(dt: float) -> void:
	dt = preload("res://scripts/level/beat505/beat505.gd").step(3, dt)     # beat505: every other frame above ~100 fps
	if dt < 0.0: return
	if not ON: return
	var t0 := Time.get_ticks_usec()
	_step(dt)
	cost_us += Time.get_ticks_usec() - t0; frames += 1

func _step(dt: float) -> void:
	# the beds are made while the level builds and its areas wake: look a few times (2-60 s in), then never again (a
	# whole-level search; the late walla is caught on its own)
	scan -= dt
	if scan <= 0.0 and scans < 8:
		scans += 1; scan = [2.0, 3.0, 5.0, 10.0, 10.0, 15.0, 15.0, 1e9][scans - 1]
		if not S427.ON or _searched: _find()
		elif _fw_state == 0: _fw_begin()       # spike427: the first search a slice a frame
	if _fw_state == 1 and (not S498.ON or L376.ids_ready()) and _fw_more(): _find(_fw_found())
	if not _late.is_empty() and crowd != null:   # looked at a frame later (their stream is set by then)
		var l := _late; _late = []; _add(l)
	_follow()
	_slow += 1
	_pool_cheers()
	if _slow % 3 == 0: _yard()   # (cost: the yard's few players, caught within 3 frames)
	_apply(dt)
	tick -= dt
	if tick > 0.0: return
	var step := 0.5 if lite else 0.25
	tick = step
	if crowd == null or not is_instance_valid(crowd) or crowd.get("people") == null: return
	# crowd_audio makes its two walla players when the crowd is first heard, often after the level scans are done
	if (_ca == null or not is_instance_valid(_ca)) and Game.main: _ca = Game.main.get_node_or_null("CrowdAudio")
	if _ca and is_instance_valid(_ca) and _ca.get("walla") is Dictionary and _ca.walla.size() > _walla_seen:
		_walla_seen = _ca.walla.size(); _add(_ca.walla.values())
	_pooled()
	var calm: bool = crowd.get("calm") == true
	var town := L376.town_people()     # calm townsfolk (life48 family): count for the chatter, never for the panic
	_ticks += 1
	var cam := get_viewport().get_camera_3d()
	var lis: Vector3 = cam.global_position if cam else Vector3.ZERO
	# o633: where the crowd's people are, read once for all beds
	var at_p := PackedVector3Array(); var panics := PackedByteArray()
	if O633.ON:
		for p in crowd.people:
			if not p.get("active", true) or p.state == "gone": continue
			at_p.append(p.pos); panics.append(1 if not calm and not p.get("lib", false) else 0)
	for id in beds.keys():
		var e: Dictionary = beds[id]
		var b = e.p
		if not is_instance_valid(b): beds.erase(id); continue
		# (cost) a bed out of earshot is looked at every 8th tick: 2 s at 4 Hz, still well before Vesk can get there
		if b is AudioStreamPlayer3D and e.ready and _ticks % 8 != 0 and (b as Node3D).global_position.distance_to(lis) > (b as AudioStreamPlayer3D).max_distance + 20.0: continue
		var home: Vector3 = e.home
		# the walla sits at the middle of the people near Vesk, and a panic bed drifts toward its people: both are judged
		# where they are now (a drifted bed judged at its spot lost the people it had followed)
		if e.kind != "calm": home = (b as Node3D).global_position
		var w := 0.0; var wp := 0.0; var c := Vector3.ZERO
		var n12 := 0; var p12 := 0
		if O633.ON:
			for i in at_p.size():
				var d := at_p[i].distance_to(home)
				if d > R: continue
				if d < 12.0: n12 += 1; p12 += panics[i]
				var k := 1.0 - d / R
				w += k
				if panics[i] != 0: wp += k; c += at_p[i] * k
			if O633.CHECK: O633.check("walla376 bed", _count_old(home, calm) == [n12, p12, w, wp, c])
		else:
			var o := _count_old(home, calm)
			n12 = o[0]; p12 = o[1]; w = o[2]; wp = o[3]; c = o[4]
		var wcr := w     # crowd people only (townsfolk stand calm through a panic: the place's state is the crowd's)
		var t12 := 0
		for q in town:
			var d2: float = (q as Vector3).distance_to(home)
			if d2 < R: w += 1.0 - d2 / R
			if d2 < 12.0: t12 += 1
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
			# how many are freed; here it is judged at the walla itself. Panic walla: the panicking people within 12 m
			# (3+ = unchanged, 2 = -6 dB, 1 = -12 dB, 0 = gone). Cheer walla: the freed / calm ones, townsfolk only where
			# the crowd there is not panicking (4+ = unchanged, 1-3 = -30..-22 dB), and nothing where the place panics
			var panicking := p12 > n12 - p12     # the place: most of the crowd there still panics
			if L376.name_of(b.stream) == "crowd_walla_panic":
				want = [-40.0, -12.0, -6.0][p12] if p12 < 3 else 0.0
				if n12 - p12 >= 3 * p12: want = -40.0     # three quarters or more freed / calm there: no panic walla
			else:
				var c12 := n12 - p12 + (0 if panicking else t12)
				want = -40.0 if panicking or c12 == 0 else ([-40.0, -30.0, -26.0, -22.0][c12] if c12 < 4 else 0.0)
		else:
			# times the calm share of the crowd there (townsfolk left out of the share: a panicking place stays one)
			var kc := clampf((w - wp) / FULL, 0.0, 1.0) * (1.0 - wp / maxf(wcr, 0.01))
			if p12 > n12 - p12: kc = 0.0     # the crowd right at the chatter (12 m) mostly panics: no chatter
			want = EMPTY_DIP if kc < 0.05 else maxf(EMPTY_DIP, 1.5 * linear_to_db(kc))
		e.want = want; e.ready = true
		if DBG and e.kind == "walla": print("[w376dbg] %.1f %s n12 %d p12 %d t12 %d want %.0f off %.1f vol %.1f calm %s" % [Time.get_ticks_msec() / 1000.0, L376.name_of(b.stream), n12, p12, t12, want, e.off, b.volume_db, calm])

## the people round a bed: [within 12 m, of those panicking, weight within R, panicking weight, their middle x weight]
func _count_old(home: Vector3, calm: bool) -> Array:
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
	return [n12, p12, w, wp, c]

## every frame: move each bed's offset toward its target (up 12 dB/s, down 6 dB/s) on top of its owner's level (an owner
## that wrote its own level since our last write sets the new base)
func _apply(dt: float) -> void:
	for e: Dictionary in beds.values():
		var b = e.p
		if not is_instance_valid(b): continue
		if not is_equal_approx(b.volume_db, e.last): e.base = b.volume_db
		if e.fresh and e.ready: e.off = e.want; e.fresh = false   # a bed found late starts at its level (no fade in from full)
		var o: float = e.off
		# (the walla follows people who come and go within seconds: it moves 30 dB/s both ways)
		var rate: float = 30.0 if e.kind == "walla" else (12.0 if e.want > o else 6.0)
		e.off = move_toward(o, e.want, rate * dt)
		e.last = e.base + e.off + A674.crowd_db(b)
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
		var id := q.get_instance_id()
		if not q.playing or q.stream == null:
			follows.erase(id); was.erase(id); continue
		if was.get(id) != q.stream:
			was[id] = q.stream
			# the speaker: the person closest to where the line was started (it is started at their head)
			var best = null; var bd := 2.5
			for pp in crowd.people:
				var d: float = ((pp.pos as Vector3) + Vector3(0, 1.5, 0)).distance_to(q.global_position)
				if d < bd: bd = d; best = pp
			if best != null: follows[id] = best; stats.follows += 1
			else: follows.erase(id)
		var who = follows.get(id)
		if who != null and who.state != "gone": q.global_position = (who.pos as Vector3) + Vector3(0, 1.5, 0)
var _ca: Node = null
var _walla_seen := 0
var _lib: Node = null
var _yl: Node = null
var _yl_look := 0.0

## event78's "nearby citizens hop and wave" plays the crowd cheer walla as a one-shot (Snd.at) for the up to four
## people it sets hopping: it comes from the nearest of them, a few voices for a few people (1 = -12 dB, 2 = -9,
## 3 = -6, 4 = -4), and not at all when nobody there hops
var _pool_was := {}
var _pool_on := {}
var _slow := 0
func _pool_cheers() -> void:
	if crowd == null or not is_instance_valid(crowd): return
	for q in Snd.pool3:
		if not is_instance_valid(q): continue
		var id: int = q.get_instance_id()
		if not q.playing or q.stream == null:
			_pool_was.erase(id); _pool_on.erase(id); continue
		if _pool_was.get(id) == q.stream:
			var who = _pool_on.get(id)    # it stays on that person while it plays
			if who != null and who.state != "gone": q.global_position = (who.pos as Vector3) + Vector3(0, 1.5, 0)
			continue
		_pool_was[id] = q.stream
		if preload("res://scripts/level/soak495/soak495.gd").ON: _pool_on.erase(id)     # soak495: a pooled player taken over mid-play by another sound left the old one's person
		if L376.name_of(q.stream) != "crowd_walla_cheer": continue
		var at: Vector3 = q.global_position
		var best = null; var bd := 1e9; var n := 0
		for p in crowd.people:
			var d: float = (p.pos as Vector3).distance_to(at)
			if p.get("state") == "react" and d < 18.0 and p.get("node") and is_instance_valid(p.node) and p.node.visible:
				n += 1
				if d < bd: bd = d; best = p
		if best == null: q.stop(); stats.pool_hush = int(stats.get("pool_hush", 0)) + 1; continue   # nobody there to cheer
		q.global_position = (best.pos as Vector3) + Vector3(0, 1.5, 0)    # on the nearest one hopping
		_pool_on[id] = best
		q.volume_db += [-12.0, -9.0, -6.0, -4.0][mini(n, 4) - 1]
		stats.pool_cheers = int(stats.get("pool_cheers", 0)) + 1

## the yard's cheers (boss start/end, pen release) were played at fixed spots: they now come from the fans who are
## there to cheer (their middle), quieter when only a few, and not at all when no fan is within 25 m of the spot
func _yard() -> void:
	if _yl == null or not is_instance_valid(_yl):
		_yl_look -= get_process_delta_time()
		if _yl_look > 0.0 or Game.level == null or not is_instance_valid(Game.level): return
		_yl_look = 1.0
		_yl = preload("res://scripts/level/spike532/spike532.gd").named(Game.level, "YardLife")     # spike532
		if _yl == null: return
	var sp = _yl.get("sfx_players")
	if sp == null: return
	for q in sp:
		if not is_instance_valid(q): continue
		var id: int = q.get_instance_id()
		if not q.playing or q.stream == null:
			was.erase(id); continue
		if was.get(id) == q.stream: continue
		was[id] = q.stream
		if L376.name_of(q.stream) != "yard_cheer": continue
		var c := Vector3.ZERO; var n := 0
		var who: Array = _yl.fans.map(func(f): return f.get("node"))
		if _yl.get("pen_open") == true and _yl.get("pen_bots") != null: who.append_array(_yl.pen_bots)   # hopping out now
		for fn in who:
			if fn == null or not is_instance_valid(fn) or not fn.is_visible_in_tree(): continue
			var fp: Vector3 = fn.global_position
			if fp.distance_to(q.global_position) > 25.0: continue
			c += fp; n += 1
		var from: Vector3 = q.global_position
		if n == 0: q.stop(); stats.yard_hush = int(stats.get("yard_hush", 0)) + 1
		else:
			q.global_position = c / n + Vector3(0, 1.5, 0)
			if n < 4: q.volume_db -= 6.0
			stats.yard_moved = int(stats.get("yard_moved", 0)) + 1
		if L376.wanted(): print("[walla376] yard_cheer from %s: %d fans within 25 m -> %s" % [from.snapped(Vector3.ONE * 0.1), n, "stopped" if n == 0 else "at %s" % q.global_position.snapped(Vector3.ONE * 0.1)])
