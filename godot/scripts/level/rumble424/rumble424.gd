## rumble424: pad rumble says the right thing at the right strength (`--no-rumble424` = off). Logger: `--rumble424-log=<file>`.
##
## Every rumble went straight to Input.start_joy_vibration from Pad.rumble (pad_watch's signal table, hurt298 grazes,
## find290 finds) or from pad_watch's camera-shake follower. Found (report: manager/rumble424):
##  - The shake follower read the camera's shake, which the Screen Shake setting scales: with shake LOW or OFF the
##    explosions, slams, landings and boss stomps gave half or no rumble. Rumble has its own on/off setting.
##  - A shake ran at the same strength whatever the distance (an enemy bursting 30 m away buzzed like one at your feet).
##  - start_joy_vibration replaces what is playing, so a small buzz cut a big one short (a blaster kill inside the boss
##    quake), and small events in a row (fire, kills in a crowd) chained into a long buzz.
##  - Hard landings, catching a rail and catching a swing hook had no rumble (no shake either).
##  - It played on under cutscenes (camera shakes in scenes) and nothing rumbled for a knockout.
## The director (this file): one motor state; a call weaker than what is still playing is dropped, small events keep a
## gap, a long buzz lets only big events through, shakes are scaled by distance (from the explosion/burst this frame)
## and not by the Screen Shake setting, nothing plays while paused, in a cutscene or unfocused (and a running buzz
## stops), the KO, hard landings (by fall speed), rail and hook catches get one. The Controller Rumble setting (Pad.vibration) still gates everything.
extends Node

static var ON: bool = not OS.get_cmdline_user_args().has("--no-rumble424")
static var _log_path := ""
static var _log: FileAccess = null
static var _end := 0.0          # motor busy until (real seconds)
static var _cur := 0.0          # its strength (max motor)
static var _on_since := -1.0    # continuous buzz started at
static var _last_small := -9.0
static var _at_pos := Vector3.INF
static var _at_frame := -1
static var me: Node = null
static var stats := {}          # src -> count (logger)

# signature -> [key, priority]   (the calls are fixed constants at their sites)
const SIG := {
	"0.55/0.80/0.28": ["hurt", 3], "0.40/0.75/0.20": ["slam_hit", 2], "0.40/0.50/0.20": ["slam", 2], "0.60/0.20/0.10": ["parry", 2],
	"0.35/0.00/0.12": ["close_call", 1], "0.70/1.00/0.30": ["final_blow", 3], "0.70/1.00/0.45": ["boss_quake", 3], "0.80/1.00/0.80": ["boss_down", 4],
	"0.25/0.30/0.12": ["graze", 1], "0.35/0.20/0.18": ["cache", 1], "0.25/0.00/0.10": ["find", 1],
}
const P496 := preload("res://scripts/level/pad496/pad496.gd")
const NEAR := 6.0       # shakes full strength within this of Vesk
const FAR := 32.0       # ... down to FAR_K at this distance
const FAR_K := 0.25
const SMALL := 0.4      # an event under this strength is "small"
const SMALL_GAP := 0.2  # small events at most this often
const DRONE := 1.0      # after this long buzzing, only events >= 0.6 come through

static func now() -> float:
	return Time.get_ticks_msec() / 1000.0

static func build(L: Node) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rumble424-log"):
			_log_path = a.get_slice("=", 1) if a.contains("=") else "user://rumble424.tsv"
			_log = FileAccess.open(_log_path, FileAccess.WRITE)
			if _log: _log.store_line("t\tkind\tsrc\tweak\tstrong\tdur\tpaused\tcut\tfocus\tdist")
	if not ON and _log == null: return
	if me != null and is_instance_valid(me): return
	me = new(); me.name = "Rumble424"; me.process_mode = Node.PROCESS_MODE_ALWAYS
	L.get_tree().root.add_child.call_deferred(me)     # (lives across reloads: Pad is static too)

func _ready() -> void:
	if ON: Game.player_downed.connect(func(): _out(0.6, 0.9, 0.4, "ko", 3))
	if OS.get_cmdline_user_args().has("--rumble424-test"): _test.call_deferred()

static func _cut() -> bool:
	var cs: Node = Game.main.get_node_or_null("Cutscenes") if Game.main and is_instance_valid(Game.main) else null
	return cs != null and str(cs.get("playing")) not in ["", "<null>"]

static func _paused() -> bool:
	return me != null and is_instance_valid(me) and me.get_tree().paused

static func _focus() -> bool:
	return DisplayServer.window_is_focused() or DisplayServer.get_name() == "headless"

static func _src(skip: int) -> String:
	var st := get_stack()
	if st.size() <= skip: return "?"
	return "%s:%d" % [String(st[skip].source).get_file().get_basename(), int(st[skip].line)]

static func _w(kind: String, src: String, weak: float, strong: float, dur: float, dist := -1.0) -> void:
	if _log == null: return
	_log.store_line("%.3f\t%s\t%s\t%.2f\t%.2f\t%.2f\t%d\t%d\t%d\t%.1f" % [now(), kind, src, weak, strong, dur, int(_paused()), int(_cut()), int(_focus()), dist])
	_log.flush()

## Pad.rumble: true = the director took it (the old path must not play it)
static func take(weak: float, strong: float, dur: float) -> bool:
	if _log: _w("in", _src(4), weak, strong, dur)
	if not ON: return false
	var k := "%.2f/%.2f/%.2f" % [weak, strong, dur]
	var e: Array = SIG.get(k, ["other", 2])
	_out(weak, strong, dur, e[0], e[1])
	return true

## FX.explosion / death_burst: where this frame's blast is
static func at(pos: Vector3) -> void:
	_at_pos = pos; _at_frame = Engine.get_process_frames()

## FX.shake (after impact267's cap, before the Screen Shake setting)
static func shake(n: float) -> void:
	var d := -1.0
	var p = Game.player
	if _at_frame == Engine.get_process_frames() and p and is_instance_valid(p) and _at_pos != Vector3.INF:
		d = (p as Node3D).global_position.distance_to(_at_pos)
	if _log: _w("shake", _src(3), n, n * Game.shake_scale, 0.0, d)
	if not ON: return
	if P496.ON: P496.shake(n, d); return     # pad496: at the end of the frame, once it is known where it happened
	var s := n * falloff(d)
	if s < 0.2: return
	shake_out(s)

static func falloff(d: float) -> float:
	return 1.0 if d < 0.0 else lerpf(1.0, FAR_K, clampf((d - NEAR) / (FAR - NEAR), 0.0, 1.0))

static func shake_out(s: float) -> void:
	_out(clampf(s * 0.5, 0.1, 0.8), clampf((s - 0.3) * 0.6, 0.0, 0.9), 0.08 + minf(s, 1.0) * 0.18, "shake", 2 if s >= 0.8 else 1)

static func _out(weak: float, strong: float, dur: float, key: String, prio: int) -> void:
	var t := now()
	var e := maxf(weak, strong)
	var why := ""
	if not Pad.vibration: why = "setting"
	elif _paused() or _cut() or not _focus(): why = "hold"
	elif t < _end and e <= _cur * 0.9 and _end - t > 0.05: why = "under"
	elif e < SMALL and t - _last_small < SMALL_GAP: why = "gap"
	elif _on_since >= 0.0 and t < _end + 0.12 and t - _on_since > DRONE and e < 0.6 and prio < 3: why = "drone"
	if why != "":
		if _log: _w("drop_" + why, key, weak, strong, dur)
		return
	if e < SMALL: _last_small = t
	if t >= _end + 0.12: _on_since = t
	_end = maxf(t + dur, _end if e < _cur else 0.0); _cur = e
	if _log: _w("out", key, weak, strong, dur)
	if Pad.using and Pad.last_device >= 0: Input.start_joy_vibration(Pad.last_device, clampf(weak, 0, 1), clampf(strong, 0, 1), dur)

## moments with no rumble of their own: a hard landing (by fall speed), catching a rail, catching a swing hook
var _vy := 0.0
var _air := false
var _ride := false
var _hook := false
func _physics_process(_dt: float) -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p) or not ("grounded" in p): return
	var g: bool = bool(p.grounded)
	var ride: bool = bool(p.get("riding"))
	var hook: bool = is_instance_valid(p.get("swing_hook")) if p.get("swing_hook") != null else false
	if ON and not _paused():
		if g and _air and _vy < -15.5:     # about a 4.3 m drop and up (a jump lands near -9.4, a double jump on the flat near -13.3)
			var k := clampf((-_vy - 15.5) / 10.0, 0.0, 1.0)
			_out(0.3 + 0.35 * k, 0.25 + 0.55 * k, 0.12 + 0.12 * k, "land", 2 if k > 0.4 else 1)
		if ride and not _ride: _out(0.3, 0.1, 0.1, "rail", 1)
		if hook and not _hook: _out(0.25, 0.15, 0.1, "hook", 1)
	_air = not g; _ride = ride; _hook = hook
	_vy = float(p.velocity.y) if not g else 0.0

func _process(_dt: float) -> void:
	if not ON or now() >= _end: return
	if _paused() or _cut() or not _focus():
		_end = 0.0; _cur = 0.0; _on_since = -1.0
		if _log: _w("stop", "hold", 0, 0, 0)
		for d in Input.get_connected_joypads(): Input.stop_joy_vibration(d)

static var Pad: Script = load("res://scripts/pad.gd")

## `--rumble424-test` (headless): the director's rules on made-up calls
func _test() -> void:
	var fails := []
	var was_v: bool = Pad.vibration
	Pad.vibration = true
	_end = 0.0; _cur = 0.0
	var got := func(): return _cur
	_out(0.7, 1.0, 0.45, "boss_quake", 3)
	_out(0.2, 0.0, 0.1, "shake", 1)
	if not is_equal_approx(got.call(), 1.0): fails.append("small call cut a big one")
	_end = 0.0; _cur = 0.0; _last_small = -9.0
	_out(0.2, 0.0, 0.05, "shake", 1); var e1 := _end
	_end = 0.0
	_out(0.2, 0.0, 0.05, "shake", 1)
	if _end != 0.0: fails.append("small events not spaced")
	Pad.vibration = false
	_end = 0.0; _cur = 0.0; _last_small = -9.0
	_out(0.8, 1.0, 0.8, "boss_down", 4)
	if _end != 0.0: fails.append("setting off still rumbles")
	Pad.vibration = true
	var ss: float = Game.shake_scale
	Game.shake_scale = 0.0; _end = 0.0; _cur = 0.0; _last_small = -9.0; _on_since = -1.0
	shake(1.0); P496.flush([])
	if _end == 0.0: fails.append("screen shake off took the rumble away")
	Game.shake_scale = ss
	Pad.vibration = was_v
	print("[rumble424-test] ", "ALL PASS" if fails.is_empty() else "FAIL " + ", ".join(fails), " (e1 %.2f)" % e1)
	get_tree().quit(0 if fails.is_empty() else 1)
