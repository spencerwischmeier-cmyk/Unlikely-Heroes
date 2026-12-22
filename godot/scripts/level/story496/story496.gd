extends Node
## story496: Vesk and Dodger talk on the walks where nobody says anything (`--no-story496` = off, `--story496-log`).
## Mapped with slow paced story runs (tools/story495_tl.py --walks): the walks between the dock turbines and round the mast
## had half a minute and more without a word, while the pair's own exchanges that fit there were hardly ever heard.
## lines61 needs 48 s of silence for them; landmark banter needs Vesk within a few metres of the spot, just then.
##
## TALK is a short list of exchanges, most of them old recordings, each tied to the part of the story and the area it is
## true in. One plays when a walk has been quiet for QUIET s, at most one per GAP s, once per save. Everything else goes
## first: no fight or live bot near, no cutscene, no line playing, queued or asked for, no card or subtitle up, no story beat
## in reach, and not a few steps before a zone with its own arrival lines. If a fight starts, or somebody else speaks,
## the rest of the exchange is dropped.
## Also here: on_cast(), so that a citizen's shout no longer lets a story line cut the cast off mid-sentence (stack219).
## An exchange that lines61 or landmark_banter also knows is marked heard there, and one they already played is not said again.

const S495 := preload("res://scripts/level/story495/story495.gd")
const V176 := preload("res://scripts/level/voice176/voice176.gd")
const AFK := preload("res://scripts/level/afk301/afk301.gd")
const QUIET := 12.0            # s since anyone in the cast spoke
const CALM := 5.0              # s since the last live bot near
const GAP := 25.0              # s from the end of one of these to the next
const BOTS := 34.0             # m
const BEAT_ROOM := 25.0        # m round a story beat still to come
const TICK := 0.25

## id, lines; after / before: story zones that must be done / not yet done; area: AudioDirector's area ("" = any);
## l61: its lines61 key and index; mark: its landmark_banter spot, with at / r (metres) when the thing must be in view;
## cut: needs the cutscenes (it talks about one)
const TALK := [
	{ id = "toaster", lines = ["sky_walk_toaster_1", "sky_walk_toaster_2"], after = "docks", before = "terrace", area = "docks" },
	{ id = "quiet", lines = ["sky_walk_quiet_1", "sky_walk_quiet_2", "sky_walk_quiet_3"], after = "mast", before = "yard", cut = true },
	{ id = "gull", lines = ["banter_grumpy_gull_1", "banter_grumpy_gull_2", "banter_grumpy_gull_3"], after = "docks", area = "docks",
		mark = "grumpy_gull", at = Vector3(88, 6, -49.5), r = 32.0 },
	{ id = "maggie", lines = ["banter_old_maggie_1", "banter_old_maggie_2"], after = "docks", area = "docks",
		mark = "old_maggie", at = Vector3(83, 0, 41), r = 42.0 },
	{ id = "khrb", lines = ["banter_khrb_1", "banter_khrb_2"], after = "mast_climb", area = "mast", mark = "khrb", at = Vector3(26, 8, -55), r = 26.0 },
	{ id = "antennas", lines = ["banter_antenna_farm_1", "banter_antenna_farm_2"], after = "mast_climb", area = "mast",
		mark = "antenna_farm", at = Vector3(8, 7.5, -55), r = 26.0 },
	{ id = "cranework", lines = ["l61_idle_docks_2_1", "l61_idle_docks_2_2"], after = "docks", area = "docks", l61 = ["idle_docks", 1] },
	{ id = "knees", lines = ["l61_idle_3_1", "l61_idle_3_2", "l61_idle_3_3"], after = "docks", before = "mast", l61 = ["idle", 2] },
	{ id = "pretty", lines = ["l61_idle_6_1", "l61_idle_6_2"], after = "terrace", before = "mast", l61 = ["idle", 5] },
	{ id = "birds", lines = ["l61_idle_gardens_1_1", "l61_idle_gardens_1_2"], after = "gardens", area = "gardens", l61 = ["idle_gardens", 0] },
	{ id = "forever", lines = ["l61_idle_mast_1_1", "l61_idle_mast_1_2"], after = "mast_pylon", area = "mast", l61 = ["idle_mast", 0] },
	{ id = "knock", lines = ["l61_idle_5_1", "l61_idle_5_2"], after = "mast", before = "yard", l61 = ["idle", 4] },
]

static var ON: bool = _enabled()
static var _log_on := OS.get_cmdline_user_args().has("--story496-log")

## off with the traversal, the enemy tests and plain story-auto (they time the level), like landmark_banter
static func _enabled() -> bool:
	var args := OS.get_cmdline_user_args()
	if args.has("--no-story496"): return false
	for a in args:
		if a.begins_with("--traverse") or a.begins_with("--enemy-test") or (a == "--story-auto" and not args.has("--teach-pace")): return false
	return true

var _t := 0.0                  # game seconds
var _tick := 0.0
var _talk_t := 0.0             # the cast last spoke
var _bot_t := -99.0
var _next_ok := 0.0
var _rest: Array = []          # lines of the exchange still in the voice queue
var _own := ""                 # its line that is due or playing

func _ready() -> void:
	Snd.line_started.connect(_on_line)

func _say(s: String) -> void:
	if _log_on: print("[story496] %.1f %s" % [_t, s])

func _process(dt: float) -> void:
	_t += dt
	_tick -= dt
	if _tick > 0.0: return
	_tick = TICK
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl) or Game.story == null: return
	if Snd.talking() or not Snd.voice_queue.is_empty(): _talk_t = _t
	if _bots_near(pl.global_position): _bot_t = _t
	if not _rest.is_empty():
		if _fighting() or _t - _bot_t < TICK or Game.input_locked: _drop("a fight or a cutscene")
		return
	if _t - _talk_t < QUIET or _t - _bot_t < CALM or _t < _next_ok or not _free(pl.global_position): return
	for e in TALK:
		if _fits(e, pl.global_position):
			_start(e)
			return

## stack219: `id` is on the cast's own voice player. stack219 lets a story line cut a bark that has just begun; a citizen's or
## the PA's line, which plays elsewhere, was taken for the bark, and the cast line really playing was cut off mid-sentence
static func on_cast(id: String) -> bool:
	if OS.get_cmdline_user_args().has("--no-story496"): return true
	var vp := Snd.voice_player
	return vp != null and vp.playing and vp.stream != null and vp.stream.resource_path.get_file().get_basename() == id

# ---------------------------------------------------------------- may anyone talk now
static func _done(id: String) -> bool:
	return Game.is_complete(id)

static func _bots_near(p: Vector3) -> bool:
	for b in (Engine.get_main_loop() as SceneTree).get_nodes_in_group("bots"):
		if is_instance_valid(b) and not b.get("dead") and (b as Node3D).global_position.distance_to(p) < BOTS: return true
	return false

## the story's fight or set piece runs (a zone of switches to walk between is no fight)
static func _fighting() -> bool:
	var st: Node = Game.story
	if not st.active or st.index < 0 or st.index >= (st.zones as Array).size(): return false
	return not String(st.zones[st.index].get("kind", "")) in ["activate", "reach"]

static func _free(p: Vector3) -> bool:
	if Game.input_locked or preload("res://scripts/level/voice498/voice498.gd").hush() or _fighting() or V176.fight_on() or S495._due_left > 0.0 or S495.zone_close(): return false
	if Snd.voice_player != null and Snd.voice_player.playing: return false     # (a PA's hold too)
	if Game.hud and "sub_t" in Game.hud and float(Game.hud.sub_t) > 0.0: return false
	var main: Node = Game.main
	var cs: Node = main.get_node_or_null("Cutscenes")
	if cs and str(cs.get("playing")) != "": return false
	var teach := preload("res://scripts/systems/teach.gd").inst
	if teach != null and is_instance_valid(teach) and float(teach.on_until) > float(teach.t): return false
	var l61 := preload("res://scripts/systems/lines61.gd").inst
	if l61 != null and is_instance_valid(l61) and (not l61.cur.is_empty() or not l61.pend.is_empty()): return false
	if AFK.afk() > AFK.AFK_TALK: return false
	var sb: Node = main.get_node_or_null("StoryBeats")
	if sb:
		if sb.busy: return false
		for b in sb.beats:     # a beat in reach goes first
			var at: Vector3 = b.get("at", Vector3.INF)
			if at != Vector3.INF and not sb.seen(b.id) and sb._gate_open(b) and at.distance_to(p) < BEAT_ROOM: return false
	return true

# ---------------------------------------------------------------- which exchange
static func _collected() -> Dictionary:
	return Game.data.collected

static func _heard(e: Dictionary) -> bool:
	var c := _collected()
	return c.has("s496:" + e.id) or (e.has("mark") and bool(c.get("banter:" + e.mark, false))) \
		or (e.has("l61") and bool(c.get("l61h:%s:%d" % e.l61, false)))

static func _area() -> String:
	var ad: Node = Game.main.get_node_or_null("AudioDirector")
	return str(ad.get("area")) if ad else ""

func _fits(e: Dictionary, p: Vector3) -> bool:
	if _heard(e) or not _done(e.after) or (e.has("before") and _done(e.before)): return false
	if e.get("area", "") != "" and _area() != e.area: return false
	if e.get("cut", false) and OS.get_cmdline_user_args().has("--no-cutscenes"): return false
	if e.has("at") and not _in_view(e.at, e.r, p): return false
	for id in e.lines: if not Snd.has_voice(id): return false
	return true

## near enough, and ahead on the screen
static func _in_view(at: Vector3, r: float, p: Vector3) -> bool:
	if at.distance_to(p) > r: return false
	var cam: Camera3D = Game.level.get_viewport().get_camera_3d()
	return cam != null and (-cam.global_basis.z).dot((at + Vector3(0, 4, 0) - cam.global_position).normalized()) > 0.75

# ---------------------------------------------------------------- the exchange
func _start(e: Dictionary) -> void:
	var ids: Array = e.lines
	_own = ids[0]
	if Snd.voice(ids[0]) <= 0.0:      # (voice176's budget: not now)
		_own = ""; _next_ok = _t + 5.0
		return
	_rest = ids.slice(1)
	# the replies go right behind the first line, before anything that is asked for meanwhile
	var at := Snd.voice_queue.find(ids[0]) + 1
	for i in _rest.size(): Snd.voice_queue.insert(at + i, _rest[i])
	var secs := 0.0
	for id in ids: secs += (load(Snd.vpath(id)) as AudioStream).get_length()
	_next_ok = _t + secs + GAP
	var c := _collected()
	c["s496:" + e.id] = true
	if e.has("mark"): c["banter:" + e.mark] = true
	if e.has("l61"):
		c["l61h:%s:%d" % e.l61] = true
		var l61 := preload("res://scripts/systems/lines61.gd").inst
		if l61 != null and is_instance_valid(l61):
			var u: Array = l61.used.get(e.l61[0], [])
			u.append(e.l61[1]); l61.used[e.l61[0]] = u
	Game.save()
	_say("%s in %s after %.0f s of quiet" % [e.id, Game.story.current_id(), _t - _talk_t])

func _on_line(id: String, sp: String, _text: String) -> void:
	if _rest.is_empty() or id == _own: return
	if id == _rest[0]: _own = id; _rest.pop_front()
	elif sp == "vesk" or sp == "dodger" or V176.prio_of(id, false) == 0: _drop(id)     # (not a passer-by's shout)

func _drop(why: String) -> void:
	for id in _rest: Snd.voice_queue.erase(id)
	_say("rest dropped (%s)" % why)
	_rest.clear()
