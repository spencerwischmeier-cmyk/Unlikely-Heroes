extends Node
## teach27 (2026-12-04): teach the combat24 / weapons25 / foes21 mechanics so a player actually finds them.
## `--no-teach27` turns all of it off (blurbs, the HUD job chip, the cards and the MOVES rows go back to before).
##   - each weapon's job in a few cartoon words: the weapon wheel's hub blurb, Gizmart's shop line, a job chip
##     beside the owned-weapon strip for a moment after every swap, and the MOVES page's trick rows
##   - one card at most per mechanic, the first time it matters, through the teaching director (systems/teach.gd:
##     its queue, gaps and quiet-voice rule), never within QUIET s of another teaching moment and never two of these
##     within SPACING seconds (the trigger simply fires again the next time):
##       hive_plate   Seeker Hive drones capped on plating or a Patch shield    -> the Lobber (if owned) or the wrench
##       hive_close   two BONK volleys (drones with no run-up) within 10 s        -> wrench / Bloom up close
##       bloom_far    4 Scatter Bloom blasts landing from 8 m+ within 10 s     -> get close
##       swat         the first Scatter Bloom swat                               -> it swats shots
##       group        3+ bots bunched within 3.5 m, 6-24 m off, Lobber owned and loaded but not in hand -> lob one
##       quench       the second Arc Lancer overheat                             -> a wrench swing cools it
##       glint        a Work Crew rivet glint lit within 26 m                    -> dodge
##     (the combat24 "WRENCH, THEN BLAST" card is combat24's own; it already goes through the director)
##   - MOVES page rows: WRENCH, THEN BLAST, COOL THE COILS, SWING CANCEL, QUICK DRAW; the bot file's Plated Roller,
##     Patch Drone and Work Crew tips name the new rules (drones tink, the glint)
## Each card names the buttons for the device in hand (keys, pad or touch, hint_devices.gd's rule).
## `--teach27-test` (headless, with --no-title --no-cutscenes; add --t27-spacing=6 for a quick run): fires every
##   trigger, checks each shows once and the spacing holds, prints the blurbs and quits.
## No per-frame allocations: the bunch check runs twice a second over the "bots" group.

const Teach := preload("res://scripts/systems/teach.gd")
const HintDev := preload("res://scripts/level/hint_devices.gd")
const HD := preload("res://scripts/ui/hud_draw.gd")
const A35 := preload("res://scripts/audio35.gd")

static var _args := OS.get_cmdline_user_args()
static var off: bool = _args.has("--no-teach27")
static var inst: Node = null

static var SPACING := _num("--t27-spacing=", 45.0)   # s between two teach27 cards (on top of the director's own gap)
const QUIET := 6.0             # s after any other teaching moment before one of these is asked for
const TTL := 7.0               # a card that could not show within this long is dropped (it fires again next time)

# ---------------------------------------------------------------- words
## The job in a few words: the HUD chip after a swap.
const JOB := {
	"arc_lancer": "ANY RANGE · NEVER RUNS DRY",
	"scatter_bloom": "POINT BLANK · SWATS SHOTS",
	"thump_lobber": "CROWDS · COVER · PLATING",
	"seeker_hive": "SURE SHOT FROM AFAR",
}
## The weapon wheel's hub blurb (164 px wide, 13 px, three lines at most).
const BLURB := {
	"arc_lancer": "Zaps true at any range and never runs dry. Mind the heat!",
	"scatter_bloom": "The closer, the harder! Its blast swats shots away.",
	"thump_lobber": "Bouncy bombs for bunches, cover and armor plating.",
	"seeker_hive": "Sure shot from afar. Up close? Bonk. Plating? Tink.",
}
## Gizmart's line (470 px wide, 16 px, two lines). {fire} is worded for the device by gizmart.gd.
const SHOP := {
	"scatter_bloom": "Point-blank petal blaster: the closer, the harder. Each blast swats bot shots right out of the air!",
	"thump_lobber": "Bouncy bombs for bunched-up bots, cover and armor plating. {fire} again to pop one mid-air.",
	"seeker_hive": "Homing drones: a sure shot from afar. Weak up close, and they tink off plating. Hold {fire} to lock.",
}
## MOVES page trick rows: [name, desc] (menus.gd keeps the icon and the buttons)
const TRICK := {
	"arc_lancer": ["ARC LANCER · VENT LANCE", "Any range, never runs dry. Fire till it runs hot, then let go: the heat goes out as one big lance."],
	"scatter_bloom": ["SCATTER BLOOM · PETAL PUNCH", "Get in their face: the closer, the harder, and blasts swat shots. Point-blank shoves bots back."],
	"thump_lobber": ["THUMP LOBBER · AIRBURST", "For bunches, bots behind cover and plating. Press fire again to pop a bomb over their heads."],
	"seeker_hive": ["SEEKER HIVE · HIVE LOCK", "A sure shot from afar: hold fire to lock, let go. Drones need a run-up and just tink off plating."],
}
## bot file tips that the new rules change: [key, extra sentence]
const BOT_EXTRA := {
	"plated": " Seeker drones just tink off it.",
	"patch": " Seeker drones only chip its bubble.",
	"crew": " An orange glint over the wall means a rivet: move!",
}

static func _num(k: String, d: float) -> float:
	for a in _args: if a.begins_with(k): return float(a.substr(k.length()))
	return d

static func on() -> bool:
	return not off

static func _w25():
	return load("res://scripts/weapons25.gd")

static func _c24():
	return load("res://scripts/combat24.gd")

## the weapon jobs follow weapons25 (with it off the old blurbs are still true)
static func jobs_on() -> bool:
	return not off and not _w25().off

static func blurb(id: String, old: String) -> String:
	return BLURB.get(id, old) if jobs_on() else old

static func shop_desc(id: String, old: String) -> String:
	return SHOP.get(id, old) if jobs_on() else old

## a MOVES trick row, with the job when it applies
static func trick_row(id: String, row: Array) -> Array:
	if not jobs_on() or not TRICK.has(id): return row
	var r := row.duplicate()
	r[0] = TRICK[id][0]; r[3] = TRICK[id][1]
	return r

## extra MOVES rows (same shape as menus.gd MOVES: [name, icon, button tokens, desc])
static func move_rows() -> Array:
	if off: return []
	var c = _c24()
	var out := []
	if c.rattle: out.append(["WRENCH, THEN BLAST", "hull", ["@melee", "then", "@fire"], "A wrench hit rattles a bot: while the stars spin, blaster hits land half again as hard."])
	if c.quench: out.append(["COOL THE COILS", "heat", ["@melee", "when hot"], "Arc Lancer running hot? A wrench swing that lands cools it, even out of an overheat."])
	if c.swing_cancel: out.append(["SWING CANCEL", "dash", ["@dash", "or", "@jump"], "Dash or jump out of a wrench swing: the next swing is ready at once."])
	if c.quick_draw: out.append(["QUICK DRAW", "ammo", ["@swap"], "Swaps are near instant: swap instead of waiting out a slow reload."])
	return out

static func bot_tip(key: String, tip: String) -> String:
	if off or not BOT_EXTRA.has(key): return tip
	if key == "crew":
		var f = load("res://scripts/chars/foes21.gd")
		if not f.glint: return tip
	elif not jobs_on() or not _w25().light_drones: return tip
	return tip + BOT_EXTRA[key]

## the job chip beside the owned-weapon strip (hud.gd _draw_wstrip, while strip_t > 0): right edge at x_right
static func draw_job_chip(ci: CanvasItem, font: Font, x_right: float, cy: float, id: String, col: Color, a: float) -> void:
	if not jobs_on() or not JOB.has(id) or a <= 0.01: return
	var s: String = JOB[id]
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var r := Rect2(x_right - w - 26.0, cy - 16.0, w + 26.0, 32.0)
	HD.panel(ci, r, col, 10, 0.0, a)
	HD.text(ci, font, Vector2(r.get_center().x, cy + 7.0), s, 18, col.lightened(0.35), 1, 5, a)

# ---------------------------------------------------------------- device words
static func _key(what: String) -> String:
	var dev := HintDev.device()
	match what:
		"melee": return HintDev.pick({ kb = "F", pad = "{melee}", touch = "HIT" }, dev)
		"dash": return HintDev.pick({ kb = "Shift", pad = "{dash}", touch = "DASH" }, dev)
		"lobber": return HintDev.pick({ kb = "press 3", pad = "press {weapon_3}", touch = "hold GUN" }, dev)
	return what

# ---------------------------------------------------------------- hooks (static: safe before the node exists)
static func hit(what: String) -> void:
	if inst != null and not off: inst._event(what)

# ---------------------------------------------------------------- the node
var t := 0.0
var last_card := -1000.0
var pending_until := -1.0
var _bonks: Array = []
var _far: Array = []
var _overheats := 0
var _was_hot := false
var _poll := 0.0
var shown: Array = []          # keys shown this session (tests)

func _ready() -> void:
	inst = self
	if off: set_process(false); return
	if _args.has("--teach27-test"): get_tree().create_timer(2.5).timeout.connect(_test)

func _exit_tree() -> void:
	if inst == self: inst = null

func _process(dt: float) -> void:
	if get_tree().paused: return
	t += dt
	var c = Game.combat
	if c == null: return
	# Arc Lancer overheats (the second one gets the card: the first is the HUD's own OVERHEAT!)
	var hot: bool = c.overheated
	if hot and not _was_hot:
		_overheats += 1
		if _overheats >= 2: _event("quench")
	_was_hot = hot
	_poll -= dt
	if _poll > 0.0: return
	_poll = 0.5
	if Game.player == null or Game.input_locked: return
	var need_group: bool = not Teach.seen("t27_group") and c.usable("thump_lobber") and c.current != "thump_lobber" and c.ammo("thump_lobber") > 0
	var need_glint: bool = not Teach.seen("t27_glint")
	if not need_group and not need_glint: return
	var pp: Vector3 = Game.player.global_position
	var near: Array = []
	for b in get_tree().get_nodes_in_group("bots"):
		if not (b is Node3D) or b.get("dead") or b.is_in_group("boss"): continue
		var p: Vector3 = (b as Node3D).global_position
		var d := p.distance_to(pp)
		if need_glint and d < 26.0:
			var g = b.get("glint")
			if (is_instance_valid(g) and g is Node3D and (g as Node3D).visible) or preload("res://scripts/level/teach415/teach415.gd").crew_ahead(b, d): _event("glint"); need_glint = false   # teach415: up as the crew comes into view, before its first rivet
		if need_group and d > 6.0 and d < 24.0: near.append(p)
	if need_group and near.size() >= 3:
		for p in near:
			var n := 0
			for q in near: if (q as Vector3).distance_to(p) < 3.5: n += 1
			if n >= 3: _event("group"); break

func _event(what: String) -> void:
	match what:
		# counted per volley / blast, not per drone or pellet
		"bonk":
			if not _bonks.is_empty() and t - float(_bonks[-1]) < 1.0: return
			_bonks.append(t); _bonks = _bonks.filter(func(x): return t - float(x) < 10.0)
			if _bonks.size() >= 2: _card("hive_close")
		"bloom_far":
			if not _far.is_empty() and t - float(_far[-1]) < 0.3: return
			_far.append(t); _far = _far.filter(func(x): return t - float(x) < 10.0)
			if _far.size() >= 4: _card("bloom_far")
		_: _card(what)

## queue the card for `what` (once ever; at most one of ours waiting; SPACING after the last one shown)
func _card(what: String) -> void:
	var key := "t27_" + what
	var urgent := preload("res://scripts/level/teach415/teach415.gd").urgent(what)   # teach415: the glint card is a warning, not a tip
	if Teach.seen(key) or t < pending_until or (t - last_card < SPACING and not urgent): return
	# and not hard on the heels of another teaching moment (the director's own gap in a fight is only 2 s)
	if Teach.inst != null and float(Teach.inst.t) < float(Teach.inst.on_until) + (2.0 if urgent else QUIET): return
	var c = Game.combat
	if c == null or Game.hud == null or not Game.hud.has_method("toast"): return
	var title := ""
	var sub := ""
	var id := ""
	match what:
		"hive_plate":
			id = "seeker_hive"; title = "DRONES GO TINK!"
			sub = ("Plating shrugs off drones. Lob a Thump bomb (%s) or wrench it (%s)." % [_key("lobber"), _key("melee")]) if c.usable("thump_lobber") \
				else "Plating shrugs off drones. Crack it with the wrench (%s) or a stomp." % _key("melee")
		"hive_close":
			id = "seeker_hive"; title = "TOO CLOSE FOR DRONES!"
			sub = "Drones need a run-up. Up close, wrench it (%s)%s." % [_key("melee"), " or Bloom it" if c.usable("scatter_bloom") else ""]
		"bloom_far":
			id = "scatter_bloom"; title = "GET IN THEIR FACE!"
			sub = "The Scatter Bloom hits hardest up close. Out here it just tickles."
		"swat":
			id = "scatter_bloom"; title = "SWAT!"
			sub = "Scatter Bloom blasts knock bot shots right out of the air."
		"group":
			id = "thump_lobber"; title = "BUNCHED UP!"
			sub = "Lob a Thump bomb into the pack (%s)." % _key("lobber")
		"quench":
			if not _c24().quench: return
			id = "arc_lancer"; title = "COOL THE COILS"
			sub = "Overheated? A wrench swing (%s) cools the Arc Lancer." % _key("melee")
		"glint":
			title = "SEE THAT GLINT?"
			sub = "A rivet's coming! Dash (%s) or hop aside." % _key("dash")
		_: return
	var col: Color = c.weapon_color(id) if id != "" else Color(1.0, 0.62, 0.25)
	var icon := HD.weapon_icon(id) if id != "" else "star"
	pending_until = t + TTL
	sub = preload("res://scripts/level/pad498/pad498.gd").words(sub, [_key.bind("lobber"), _key.bind("melee"), _key.bind("dash")])   # pad498: the buttons in hand when it shows
	var show := func():
		last_card = t; pending_until = -1.0; shown.append(key)
		Game.hud.toast(title, sub, col, 4.0, icon)
		A35.hint_card()     # audio35: a soft card flip and chime
		return 4.5
	Teach.request(key, show, { prio = 2, ttl = TTL, dur = 4.5, fight_ok = true, talk_ok = true })

# ---------------------------------------------------------------- --teach27-test
func _test() -> void:
	var ok := true
	print("[teach27-test] blurbs (jobs %s):" % jobs_on())
	for id in JOB: print("[teach27-test]   %s | wheel: %s | chip: %s" % [id, blurb(id, "-"), JOB[id]])
	for id in SHOP: print("[teach27-test]   %s | shop: %s" % [id, shop_desc(id, "-")])
	print("[teach27-test] moves rows: %d, crew tip: %s" % [move_rows().size(), bot_tip("crew", "...")])
	for k in ["hive_plate", "hive_close", "bloom_far", "swat", "group", "quench", "glint"]:
		Game.data.collected.erase("hint:t27_" + k)
	Game.unlock("thump_lobber"); Game.unlock("scatter_bloom")
	var order := ["hive_plate", "swat", "group", "quench", "glint"]
	var t0 := t
	# every trigger fires at once and keeps firing: they must still come out one at a time, SPACING apart
	while t - t0 < (SPACING + QUIET + 5.0) * order.size() + 20.0 and shown.size() < order.size():
		for k in order: _card(k)
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.5): return
	var times := []
	for e in Teach.inst.shown_log if Teach.inst else []:
		if str(e[1]).begins_with("t27_"): times.append(e)
	print("[teach27-test] shown: %s" % str(times))
	for i in range(1, times.size()):
		if float(times[i][0]) - float(times[i - 1][0]) < SPACING - 0.5: ok = false; print("[teach27-test] FAIL spacing ", times[i - 1], " ", times[i])
	if times.size() != order.size(): ok = false; print("[teach27-test] FAIL %d of %d shown" % [times.size(), order.size()])
	# once ever: none of them again
	var n := shown.size()
	last_card = -1000.0
	for k in order: _card(k)
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 3.0): return
	if shown.size() != n: ok = false; print("[teach27-test] FAIL a card showed twice")
	# bonks and far hits need repeats
	# (other teaching moments queued meanwhile, e.g. the Bloom's trick card, go first)
	while not Teach.inst.queue.is_empty() or float(Teach.inst.t) < float(Teach.inst.on_until) + QUIET + 0.5:
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.5): return
	last_card = -1000.0
	_event("bonk")
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.5): return
	if shown.has("t27_hive_close"): ok = false; print("[teach27-test] FAIL one bonk was enough")
	_event("bonk")
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 3.0): return
	if not shown.has("t27_hive_close"): ok = false; print("[teach27-test] FAIL two bonks did not teach")
	print("[teach27-test] %s" % ("ALL PASS" if ok else "FAILED"))
	get_tree().quit(0 if ok else 1)
