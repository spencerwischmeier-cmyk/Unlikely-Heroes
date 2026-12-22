extends RefCounted
## sound496 (H342, 2026-12-21; `--no-sound496` = off, PC only): sounds for what landed on 12-21 with none or a borrowed one.
## Each hook in those passes asks cue(): true = handled here (played, or held back by its cap), false = play what was there before.
##   react495  cloth, flags and washing flapped with the paper kite's loud snap, swinging goods with a leaf rustle, the wind cups
##             with an armour tink: canvas flaps, dry husks and the pinwheel now. Brushed plants get three more rustles.
##   fx495     bent plates thrown by a big blast come down: a short clatter after it.
##   boss495   a double slam says so (two blips under the ring inside the ring), its second drop has the hoist yanking the magnet up,
##             the rivet fan after a stomp loads first, the waking crane's two coughs are an engine turning over, the first crates
##             each shockwave lifts thump.
##   foes495   a roller's feint brakes with a skid and the lunge after it revs; the crew's pincer and flank runs rev off.
##   jobs495   a split sounds ahead or behind, a snoop cam that spots Vesk turns with a boop instead of the job clock's beep.
##   roam495   ships coming home land (they were silent), an area with nothing left to find gets a small flourish.
## Checked as fitting and left: rope creak on crane loads, wind chimes, awning boing, lantern clink, the last 3 s job ticks, the
## Overtime glance clang, the stomp's groan / crash / rumble, the city-complete sting and fireworks.
const Device := preload("res://scripts/device.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-sound496")
static var LOG := OS.get_cmdline_user_args().has("--sound496-log")

## every file of the pass (dropped by --no-sound496, snd.gd _ready)
const FILES := ["s50_foliage_rustle_3", "s50_foliage_rustle_4", "s50_foliage_rustle_5", "s496_cloth_1", "s496_cloth_2", "s496_cloth_3",
	"s496_goods_1", "s496_goods_2", "s496_goods_3", "s496_pair_tell", "s496_hoist", "s496_rivet_load", "s496_cough_1", "s496_cough_2",
	"s496_skid_1", "s496_skid_2", "s496_crew_rev_1", "s496_crew_rev_2", "s496_split_good", "s496_split_bad", "s496_cam_spot",
	"s496_plates_1", "s496_plates_2", "s496_plates_3", "s496_area_done"]

## cue -> { s clip, db, pv pitch spread, gap s between two, n at most this many in w seconds, late s after the call }
const CUES := {
	"plates": {s = "s496_plates", db = -5.0, pv = 0.1, gap = 1.5, n = 2, w = 12.0, late = 0.65},
	"pair_tell": {s = "s496_pair_tell", db = 0.0, pv = 0.0, gap = 1.0, n = 1, w = 3.0, late = 1.0},
	"hoist": {s = "s496_hoist", db = 1.0, pv = 0.04, gap = 1.0, n = 1, w = 2.0},
	"rivet_load": {s = "s496_rivet_load", db = 1.0, pv = 0.04, gap = 0.5, n = 1, w = 2.0},
	"cough1": {s = "s496_cough_1", db = 1.0, pv = 0.03, gap = 0.3, n = 1, w = 2.0},
	"cough2": {s = "s496_cough_2", db = 3.0, pv = 0.03, gap = 0.3, n = 1, w = 2.0},
	"crate_hop": {s = "s50_crate_thud", db = -8.0, pv = 0.12, gap = 0.12, n = 3, w = 2.5},
	"skid": {s = "s496_skid", db = -4.0, pv = 0.1, gap = 0.4, n = 2, w = 4.0},
	"lunge": {s = "a35_roller_rev", db = -4.0, pv = 0.08, gap = 0.4, n = 2, w = 4.0},
	"crew_rev": {s = "s496_crew_rev", db = -4.0, pv = 0.08, gap = 1.0, n = 2, w = 8.0},
	"split_good": {s = "s496_split_good", db = -6.0, pv = 0.0, gap = 0.3, n = 1, w = 0.5, ui = true},
	"split_bad": {s = "s496_split_bad", db = -7.0, pv = 0.0, gap = 0.3, n = 1, w = 0.5, ui = true},
	"cam_spot": {s = "s496_cam_spot", db = -3.0, pv = 0.04, gap = 1.5, n = 2, w = 12.0},
	"area_done": {s = "s496_area_done", db = -5.0, pv = 0.0, gap = 2.0, n = 1, w = 10.0, ui = true},
	"ship_home": {s = "ship_land", db = -14.0, pv = 0.0, gap = 14.0, n = 1, w = 14.0},
}
## react495's borrowed clips -> [ours, dB to add (the kite snap is a much louder file), pitch factor]
const REACT := {"s83_kite_flap": ["s496_cloth", 2.0, 0.88], "armor_tink": ["s83_pinwheel", 3.0, 0.67]}

static var _hist := {}          # cue -> times (ms, game running or not) of the last ones
static var heard := {}          # cue -> [played, held back] (log)

static func usable() -> bool: return ON and not Device.lite()

## may it play now? (counts it if so)
static func _pass(k: String, c: Dictionary) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	var h: Array = (_hist.get(k, []) as Array).filter(func(t): return now - float(t) < float(c.w))
	var ok: bool = h.size() < int(c.n) and (h.is_empty() or now - float(h[-1]) >= float(c.gap))
	if ok: h.append(now)
	_hist[k] = h
	if LOG:
		var q: Array = heard.get_or_add(k, [0, 0]); q[0 if ok else 1] += 1
		print("[sound496] %.2f %s%s" % [now, k, "" if ok else " (held back)"])
	return ok

static func cue(k: String, at := Vector3.ZERO, add := 0.0) -> bool:
	if not usable(): return false
	var c: Dictionary = CUES[k]
	if not Snd.has_sound(c.s): return false
	if not _pass(k, c): return true
	var go := func():
		if c.get("ui", false): Snd.play(c.s, c.db + add, c.pv, 0.0)
		else: Snd.at(c.s, at, c.db + add, c.pv, 0.0)
	if c.has("late"): Snd.get_tree().create_timer(c.late, false).timeout.connect(go)
	else: go.call()
	return true

## react495 _sound: [clip, dB, pitch] to play instead. The goods share the plants' rustle there and are told apart by its pitch
static func react(key: String, db: float, pitch: float) -> Array:
	if not usable(): return [key, db, pitch]
	if key == "s50_foliage_rustle" and pitch > 1.2: return ["s496_goods", db, pitch / 1.25]
	var r: Array = REACT.get(key, [])
	return [key, db, pitch] if r.is_empty() else [r[0], db + float(r[1]), pitch * float(r[2])]

## fx495 explosion: a blast big enough to throw heavy plates, near enough to hear them land
static func plates(at: Vector3, scale: float) -> void:
	if scale < 0.9 or Game.player == null or not is_instance_valid(Game.player): return
	if Game.player.global_position.distance_to(at) < 32.0: cue("plates", at, minf((scale - 1.0) * 4.0, 3.0))

## roam495 _ships: a ship coming home is about to touch down
static func ship_home(traffic: Node, s: Dictionary) -> void:
	if not usable() or s.get("s496", false) or (1.0 - float(s.u)) * float(s.dur) > 0.5: return
	s.s496 = true
	if Game.player == null or (s.p2 as Vector3).distance_to(Game.player.global_position) > 260.0: return
	if _pass("ship_home", CUES.ship_home): traffic._sound(traffic.far_sfx, CUES.ship_home.s, s.p2, CUES.ship_home.db)
