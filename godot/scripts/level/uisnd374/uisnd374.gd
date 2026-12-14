extends RefCounted
## uisnd374 (H174, 2026-12-14): UI and feedback sounds feel like one family. `--no-uisnd374` = off.
## See /mnt/project-files/manager/uisnd374/report.md.
##
## Every non-world one-shot (menus, pause, wheel, pickups, finds, streak ticks, stingers, warnings) goes through
## Snd.play; one hook there (at_play) and one on the 2D player's bus (bus_for):
##   level   per-key trims so each role sits at one level at its main use (TRIM; e.g. pause_in was 3 dB over the other
##           confirms, the heal pickup 8 dB over a sprocket, rail_unlock 5 dB over the other finds, the empty-clip click
##           buried at -34)
##   variants the pick-group files of one key are evened out (nut_pickup_1 / _2 were 4.4 dB apart)
##   doubles one action, one sound: the same key twice inside 40 ms keeps the later call; a focus tick under a
##           confirm / back / pause on the same press is cut (every pause and every back from settings played both)
##   bus     (PC, uisnd374_live.gd) UI-family keys go to a "UI" bus straight to Master that copies the SFX fader and mute
##           (the EFFECTS slider still sets it), dips 3 dB under a talking voice, and is not squashed by the fight's SFX
##           compressor or dips; warnings stay on SFX
##   silent  (PC) settings sliders tick, and a toast card or a new objective that brings no sound of its own gets a soft
##           existing cue (a35_hint_card / job_popup), rate-limited
## Gizmart's sounds (shop_buy, gizmart_chime, and shop_deny, which it shares) are logged, not trimmed: the weapons thread's.
## Existing sounds only. Cost: a dictionary look-up per 2D one-shot.

const Device := preload("res://scripts/device.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-uisnd374")
static var LOG: bool = Array(OS.get_cmdline_user_args()).any(func(a): return String(a).begins_with("--uisnd374-log"))
static var log_node: Node = null

## family of each key (a key is as Snd.play is called; first matching prefix wins in FAM_ORDER)
const FAM := {
	"ui_move": "nav", "job_beep": "nav", "wheel_close": "nav", "weapon_switch": "nav",
	"ui_select": "confirm", "ui_back": "confirm", "pause_in": "confirm", "wheel_open": "confirm", "shop_deny": "confirm",
	"job_popup": "confirm",
	"nut_pickup": "pickup", "nib_pickup": "pickup", "cell_pickup": "pickup", "ammo_pickup": "pickup", "coin_burst": "pickup",
	"washer_pickup": "find", "page_pickup": "find", "secret_found": "find", "checkpoint": "find", "rail_unlock": "find",
	"combo_up": "streak", "kill_tick": "streak", "job_ring": "streak", "style_bonus": "streak",
	"fight_clear": "sting", "victory_sting": "sting", "job_gold": "sting", "job_finish": "sting", "job_fail": "sting",
	"job_stamp": "sting", "job_go": "sting", "lvup_gather": "sting", "lvup_build": "sting", "lvup_v5": "sting",
	"weapon_levelup": "sting", "weapon_v5": "sting",
	"ammo_empty": "warn", "overheat": "warn", "hurt": "warn", "a35_fuse_warn": "warn", "zone_alarm": "warn",
	"dodger_ping_ready": "warn", "a35_hint_card": "warn",
	"shop_buy": "shop", "gizmart_chime": "shop",
}

## per-key trims (dB): each key's usual call lands at its role's level (loudest 100 ms before the buses; the report's
## table has the before/after per key). Roles: nav -23, confirm -18, pickup -22, find -16, sting -14; streak ticks,
## the soft alarms and hurt keep their own (deliberate) levels. At most -6 / +6.
const TRIM := {
	"pause_in": -3.0, "job_popup": -2.5, "job_beep": -4.0,
	"nut_pickup": 1.5, "cell_pickup": -6.0, "coin_burst": -1.0,
	"page_pickup": -2.0, "rail_unlock": -5.0, "secret_found": -2.5, "washer_pickup": 1.0, "checkpoint": 3.0,
	"style_bonus": -5.0, "fight_clear": -3.0, "job_finish": -3.0, "job_stamp": -3.0, "lvup_v5": -1.0, "weapon_levelup": 2.0,
	"ammo_empty": 6.0, "dodger_ping_ready": 3.0,
}
## per-file trims inside a pick group (dB): nut_pickup_1 / _2 were 4.4 dB apart
const FILE := {"nut_pickup_1": -2.2, "nut_pickup_2": 2.2}
## families that go to the UI bus (warnings stay on SFX with the fight: hurt298 / ears326 set them against it;
## Gizmart's shop sounds are the weapons thread's and are only logged)
const UI_FAMS := ["nav", "confirm", "pickup", "find", "streak", "sting"]
const GAP := 0.04          # one key twice inside 40 ms is one action
const CHOKE := 0.07        # a confirm / back / pause and a focus move on the same action: the confirm speaks

static var live: Node = null          # uisnd374_live.gd (PC): the UI bus, sliders, toasts, objectives
static var last_t := {}               # key -> time (s)
static var last_family_t := -9.0
static var last_confirm_t := -9.0
static var stats := {trimmed = 0, replaced = 0, dropped_choke = 0, cut_nav = 0, ui_bus = 0}

static func fam(n: String) -> String:
	return FAM.get(n, "")

## Snd.play: the key n is about to play at db; returns the db to use, or -100 to drop it (the logger hears every call)
static func at_play(n: String, db: float, pitch: float) -> float:
	var f: String = FAM.get(n, "")
	var out := db
	if f != "":
		var now := Time.get_ticks_msec() / 1000.0
		if ON:
			# the same key twice on one action: the later call (its own level) replaces the first
			if now - float(last_t.get(n, -9.0)) < GAP:
				for q in Snd.pool:
					if q.playing and String(q.get_meta("n", "")) == n and q.get_playback_position() < 0.15: q.stop(); stats.replaced += 1; _cut(n, "replaced")
			if f == "nav" and now - last_confirm_t < CHOKE: stats.dropped_choke += 1; return -100.0
			if f == "confirm":
				last_confirm_t = now
				for q in Snd.pool:
					if q.playing and FAM.get(String(q.get_meta("n", "")), "") == "nav" and q.get_playback_position() < CHOKE:
						q.stop(); stats.cut_nav += 1; _cut(String(q.get_meta("n")), "under " + n)
			if TRIM.has(n): out += float(TRIM[n]); stats.trimmed += 1
		last_t[n] = now; last_family_t = now
	if LOG:
		if log_node == null: load("res://scripts/level/uisnd374/uisnd374_log.gd").ensure()
		if f != "" and log_node != null and is_instance_valid(log_node) and log_node.is_inside_tree(): log_node.call("heard", n, f, db, out, pitch)
	return out

static func _cut(n: String, why: String) -> void:
	if LOG and log_node != null and is_instance_valid(log_node) and log_node.is_inside_tree(): log_node.call("cut", n, why)

## Snd._play2: the bus for key n (file c)
static func bus_for(n: String, _c: String) -> StringName:
	if ON and live != null and FAM.get(n, "") in UI_FAMS and is_instance_valid(live): stats.ui_bus += 1; return &"UI"
	return preload("res://scripts/level/space386/space386.gd").near_bus(&"SFX")   # space386: Vesk's own sounds get the room

## Snd._play2: file trim inside a pick group
static func file_db(c: String) -> float:
	return float(FILE.get(c, 0.0)) if ON else 0.0
