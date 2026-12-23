extends Node
## roam496 (`--no-roam496` = off): something to come back to in every area once the level is done. roam495 lists what is left to
## find; but only the junkyard and the Roof Gardens have a side job that can be run again (Snoop Cams is over once the six are
## down), so the other five areas had nothing at all once their finds were in. Now each of those five has a CITY RUN:
##   PAD      a side-job pad that is only there in free roam (same look; no sign, a card says what it is the first time)
##   RUN      3-2-1-GO, then ring gates over floors, steps, jumps and one cable that are all there already. No par and nothing to
##            fail but falling, leaving or MAX_T: the time to beat is the player's own, with the gap to it at every gate
##   KEPT     Game.data.city_runs = { id: { best, splits } }. No pay, no washer: it is not in any count
##   SHOWN    a CITY RUNS row on LEVEL PROGRESS, a flag pin on a Ping. With everything found (roam495) the objective names
##            the time to beat in the area Vesk is in, and a Ping's trail leads to the nearest thing to run again
## Also, two lines that were not true any more in free roam (heard on the probe's tour, or found by reading): grudd_off(), tip_line().
## roam497 (`--no-roam497`): a fight calls a run off (and none starts in one), a fall says so, a pad Vesk appears on waits for him to
## step off first, the clock keeps its digits still, and the cards grow with LARGE text once a11y497 is in the build.
## roam498 (`--no-roam498`): on a phone the cards are drawn up to 1.4 times bigger (their small print was 7 points high), and every pad
## and ring shares its few meshes (each run built its own).
## roam499 (`--no-roam499`): with everything found, the objective and the Ping lead to a run he hasn't tried yet; once all five are run (said
## once, with a card) they lead on to the next one to beat, never back to the pad he just used, and the objective takes a new best time.
## Hooks: roam495.gd (objective, ping_target, rows, _busy_job), yard_life.gd, liberation.gd. Looks, sounds and card style come from side_jobs.gd.
## `--roam496-log` prints runs. Probe: `--roam496-probe[=out]` (roam496_probe.gd).
const O958 := preload("res://scripts/level/o958/o958.gd")       # o958: the card's still parts are kept (`--no-o958`)
const O611 := preload("res://scripts/level/o611/o611.gd")
const HD := preload("res://scripts/ui/hud_draw.gd")
const Jobs := preload("res://scripts/systems/side_jobs.gd")
const J251 := preload("res://scripts/level/jobs251/jobs251.gd")
const Device := preload("res://scripts/device.gd")
const A499 := preload("res://scripts/level/a11y499/a11y499.gd")   # a11y499: LARGE text at the off-screen pointer
const P500 := preload("res://scripts/level/pad500/pad500.gd")     # pad500: pad rumble
const A497_PATH := "res://scripts/level/a11y497/a11y497.gd"
const W496 := preload("res://scripts/level/way496/way496.gd")   # way496 (`--no-way496`)
const GOLD := Color(1.0, 0.82, 0.3)
const GREEN := Color(0.55, 1.0, 0.55)
const RED := Color(1.0, 0.45, 0.35)
const KEY := "city_runs"
const MAX_T := 90.0
const FAR := 60.0
const GATE_UP := 1.4         # a gate's centre over its floor
const CARD_T := 3.6

## `area` is the index in menus.FIND_AREAS. pad and gates are floor points; `rail` = [rail start, fractions along it]: gates on a
## grind line. The routes were laid with ping273's walk graph on a finished save and run with real input by the probe.
const RUNS := [
	{ id = "plaza", name = "PLAZA LAP", area = 1, pad = Vector3(5.0, 0.0, 34.5),
		gates = [Vector3(17.5, 0, 26.5), Vector3(3.5, 0, 19.0), Vector3(-16.5, 0, 22.5), Vector3(-16.5, 0, 36.0), Vector3(0.0, 0, 47.0)] },
	{ id = "docks", name = "PIER DASH", area = 2, pad = Vector3(66.5, 0.0, 19.5),
		gates = [Vector3(76.0, 0, 37.0), Vector3(91.5, 0, 30.5), Vector3(104.5, 0, 41.0), Vector3(82.0, 0, 29.5), Vector3(70.0, 0, 24.0), Vector3(65.0, 0, 31.0)] },
	{ id = "terrace", name = "LANTERN CLIMB", area = 3, pad = Vector3(-62.5, 0.0, 41.0),
		gates = [Vector3(-75.5, 0, 28.5), Vector3(-89.5, 0, 41.0), Vector3(-103.5, 1.0, 34.5), Vector3(-102.5, 3.6, 26.5), Vector3(-107.5, 8.8, 17.5), Vector3(-118.5, 7.8, 13.5)] },
	{ id = "mast", name = "LONG LINE", area = 5, pad = Vector3(22.0, 20.0, -46.5),
		rail = [Vector3(20.0, 20.5, -50.6), [0.12, 0.3, 0.48, 0.66, 0.84]], gates = [Vector3(0.0, 0, -106.0), Vector3(-16.0, 0, -104.0)] },
	{ id = "yard", name = "YARD ROUNDS", area = 6, pad = Vector3(6.0, 0.0, -107.0),
		gates = [Vector3(-17.5, 0, -103.5), Vector3(-33.5, 0, -105.5), Vector3(-49.5, 0, -115.5), Vector3(-45.5, 0, -129.0), Vector3(-31.5, 0, -133.5), Vector3(-7.5, 0, -137.5), Vector3(10.5, 0, -130.5)] },
]

const ALL_KEY := "hint:city_runs_all"
static var ON: bool = not OS.get_cmdline_user_args().has("--no-roam496")
static var ON497: bool = not OS.get_cmdline_user_args().has("--no-roam497")
static var ON498: bool = not OS.get_cmdline_user_args().has("--no-roam498")
static var ON499: bool = not OS.get_cmdline_user_args().has("--no-roam499")
static var inst: Node = null
var _ran: Array = []           # roam499: names of what he ran since the launch, the latest last
var _bests := {}               # name -> best at the last look
var _after_t := 0.0
var _dpr := 1.0                # phone: canvas pixels per screen point
var _shapes := {}              # roam498: mesh by name, shared
var A497: Script = load(A497_PATH) if ON497 and ResourceLoader.exists(A497_PATH) else null     # LARGE text's sizes (null: this build hasn't got them)
var log_on := Array(OS.get_cmdline_user_args()).any(func(a): return String(a).begins_with("--roam496-"))

var J: Node = null             # side_jobs.gd: its materials, mesh helpers, sounds
var pads := {}                 # id -> { node, token, armed }
var run := {}                  # { id, phase "count" | "go", t, next, splits }
var gates: Array = []          # the running course: { pos, r, node }
var card := {}                 # after a run: { title, sub, col, t }
var over: Control
var _t := 0.0
var _beep := 9
var _split := ["", Color.WHITE, 0.0]
var _aim = null
var _aim_d := 0.0
var _lost := 0.0
var _look_t := 0.0

func _ready() -> void:
	inst = self
	Game.player_fell.connect(_fell)
	Game.player_downed.connect(func(): _off("KNOCKED OUT"))
	Game.player_respawned.connect(func(_p): _off("BACK AT THE CHECKPOINT"))
	Game.cutscene_started.connect(func(_id): _off(""))

## player.gd puts him back at the checkpoint first, in the same tick, and that ends the run: say what really happened
func _fell() -> void:
	if ON497 and card.get("sub", "") == "BACK AT THE CHECKPOINT" and float(card.t) > CARD_T - 0.1: card.sub = "FELL OFF THE COURSE"
	_off("FELL OFF THE COURSE")

func _exit_tree() -> void:
	if inst == self: inst = null

func _log(s: String) -> void:
	if log_on: print("[roam496] ", s)

# ---------------------------------------------------------------- hooks for roam495
static func on() -> bool:
	return ON and inst != null and not inst.pads.is_empty()

static func running() -> bool:
	return inst != null and not inst.run.is_empty()

static func def(id: String) -> Dictionary:
	for r in RUNS: if r.id == id: return r
	return {}

static func record(id: String) -> Dictionary:
	var d = Game.data.get(KEY, {})
	var r = d.get(id, {}) if d is Dictionary else {}
	return r if r is Dictionary else {}

static func _nice(n: String) -> String:
	return n.capitalize().replace(" The ", " the ")

## what can be run again, by area: { area, name, pos, best (0: never run) }
static func replays() -> Array:
	var out: Array = []
	for r in RUNS: out.append({ area = r.area, name = _nice(r.name), pos = r.pad, best = float(record(r.id).get("best", 0.0)) })
	if Game.level == null or not Game.level.has_meta("side_jobs") or Jobs.rows().is_empty(): return out
	var lay: Dictionary = Game.level.get_meta("side_jobs")
	for j in Jobs.active():
		if j.kind != "time": continue
		out.append({ area = 0 if j.id != "courier" else 4, name = _nice(j.name), pos = lay.stamps.plates[0] if j.id == "stamps" else lay[j.id].pad,
			best = float(Jobs.record(j.id).get("best", 0.0)), courier = j.id == "courier" })
	return out

## the City Runs never finished yet
static func _untried() -> Array:
	return replays().slice(0, RUNS.size()).filter(func(r): return r.best <= 0.0)

## when he ran it: its place in _ran (-1: not since the launch)
static func _last(r: Dictionary) -> int:
	return inst._ran.find(r.name)

static func _nearest(items: Array, from: Vector3) -> Dictionary:
	var out := {}; var bd := INF
	for r in items:
		var d := (r.pos as Vector3).distance_to(from)
		if d < bd: bd = d; out = r
	return out

## the objective with everything found, in area i ("" = keep roam495's)
static func objective(i: int, area: String) -> String:
	if not on() and not (ON499 and ON and inst != null and i < 0): return ""       # (a Continue asks a moment before the pads are up)
	var todo := _untried() if ON499 else []
	if i < 0: return "" if not ON499 else ("All City Runs done. Beat your best times" if todo.is_empty() else "%d City Run%s left to try" % [todo.size(), "" if todo.size() == 1 else "s"])
	var here := replays().filter(func(r): return r.area == i)
	if not todo.is_empty() and not here.any(func(r): return r.best <= 0.0):
		var nx := _nearest(todo, Game.player.global_position)
		return "%d City Run%s left. Next: %s" % [todo.size(), "" if todo.size() == 1 else "s", nx.name]
	if here.is_empty(): return ""
	here.sort_custom(func(a, b): return a.best < b.best if not ON499 or a.best <= 0.0 or b.best <= 0.0 or _last(a) == _last(b) else _last(a) < _last(b))       # one never run comes first
	var r: Dictionary = here[0]
	if r.get("courier", false): return "%s: rematch the courier" % area
	return "%s: %s" % [area, "try the %s" % r.name if r.best <= 0.0 else "beat %s, %s" % [Jobs.fmt_time(r.best), r.name]]

## a Ping's trail with everything found: the nearest thing to run again (null: it is pinned already)
static func ping_target(from: Vector3) -> Variant:
	if not on(): return null
	if ON499:
		if running(): return null       # its own arrow shows the way
		var pool := _untried()
		if pool.is_empty(): pool = replays().filter(func(r): return _last(r) < 0)
		if pool.is_empty(): pool = replays().filter(func(r): return _last(r) < inst._ran.size() - 1)
		var nx := _nearest(pool, from)
		return nx.pos if not nx.is_empty() and ((nx.pos as Vector3).distance_to(from) > 30.0 or W496.hard(from, nx.pos)) else null
	var best = null; var bd := INF
	for r in replays():
		var d: float = (r.pos as Vector3).distance_to(from)
		if d < bd: bd = d; best = r.pos
	return best if bd > 30.0 else null

## LEVEL PROGRESS' row. One line only: a second line lands on the row's border, so it names the nearest run, not all five
static func rows() -> Array:
	if not on(): return []
	var from: Vector3 = Game.player.global_position if is_instance_valid(Game.player) else Vector3.ZERO
	var done := 0; var bd := INF; var near: Dictionary = RUNS[0]
	var skip := ON499 and not _untried().is_empty()       # the nearest one still to try
	for r in RUNS:
		if float(record(r.id).get("best", 0.0)) > 0.0:
			done += 1
			if skip: continue
		var d: float = (r.pad as Vector3).distance_to(from)
		if d < bd: bd = d; near = r
	var b := float(record(near.id).get("best", 0.0))
	return [{ title = "CITY RUNS", icon = "flag", color = GOLD, count = "%d/%d" % [done, RUNS.size()], have = done, total = RUNS.size(),
		desc = "Beat your own time. Nearest: %s, %s." % [_nice(near.name), "best " + Jobs.fmt_time(b) if b > 0.0 else "not run yet"],
		state = "done" if done == RUNS.size() else "todo", locked_n = 0, kind = "runs" }]

# ---------------------------------------------------------------- lines that are no longer true
## yard_life.announce: the holding pen's lever still set off "Who opened the holding pen?!" after Grudd was beaten
static func grudd_off() -> bool:
	return ON and inst != null and not inst.pads.is_empty()

## liberation._tip_step: what each area's grateful citizen points at. Already found or won: a plain thank-you (and the sprockets)
const TIPS := { "junkyard": "job:stamps", "plaza": "sec_twin", "docks": "w2", "terrace": "w1", "gardens": "job:courier", "mast": "sec_flue" }
static func tip_line(who: String, area: String) -> String:
	var k: String = TIPS.get(area, "")
	var got: bool = bool(Jobs.record(k.substr(4)).get("gold", false)) if k.begins_with("job:") else k != "" and Game.is_collected("washer", k)
	return preload("res://scripts/level/l978/l978.gd").thanks(who) if ON and got else "lib_%s_tip_%s" % [who, area]

# ---------------------------------------------------------------- pads and gates
func _process(_dt: float) -> void:
	if over and (not run.is_empty() or card.get("t", 0.0) > 0.0 or over.visible):
		over.visible = not run.is_empty() or card.get("t", 0.0) > 0.0
		over.queue_redraw()

var _r5: Script = null         # o611: kept, not looked up each tick
func _physics_process(dt: float) -> void:
	_t += dt
	if pads.is_empty():
		if _r5 == null or not O611.ON: _r5 = load("res://scripts/level/roam495/roam495.gd")
		var r5: Node = _r5.inst
		if r5 != null and r5.free: _build()
		return
	if Game.player == null or not is_instance_valid(J): return
	card.t = maxf(float(card.get("t", 0.0)) - dt, 0.0)
	if ON499:
		_after_t -= dt
		if _after_t <= 0.0: _after_t = 0.5; _after()
	_split[2] = maxf(_split[2] - dt, 0.0)
	var pp: Vector3 = Game.player.global_position
	for id in pads:
		var pd: Dictionary = pads[id]
		if (pd.node as Node3D).global_position.distance_squared_to(pp) > 80.0 * 80.0: continue
		(pd.token as Node3D).rotation.y += dt * 1.6
		(pd.token as Node3D).position.y = 2.3 + sin(_t * 2.0) * 0.12
		var at: Vector3 = (pd.node as Node3D).global_position
		var d := Vector2(pp.x - at.x, pp.z - at.z).length()
		var level_ := absf(pp.y - at.y) < 1.2
		if d > Jobs.PAD_R + 1.2: pd.armed = true; pd.told = false
		if d < 7.0 and absf(pp.y - at.y) < 4.0: _intro()
		if d < Jobs.PAD_R and level_ and pd.armed and run.is_empty() and J.run.is_empty() and J._can_start() and Game.player.get("grounded"):
			pd.armed = false
			_start(id)
		elif ON497 and d < Jobs.PAD_R and level_ and pd.armed and not pd.told and run.is_empty() and _fight():
			pd.told = true
			Game.hud.toast_small("CITY RUN: CLEAR THE FIGHT FIRST", GOLD)
	if not run.is_empty(): _tick(dt, pp)

var built_bytes := 0           # what the pads took (roam498's probe)
func _build() -> void:
	var was := OS.get_static_memory_usage()
	J = Game.main.get_node_or_null("SideJobs")
	if J == null or J.get("off") or J.get("quiet") or J.get("root") == null: set_physics_process(false); return     # `--no-challenges`, drive tests
	for r in RUNS:
		var n := Node3D.new(); n.name = "CityRun_" + String(r.id); J.root.add_child(n)
		n.global_position = Vector3(r.pad.x, J._floor_at(r.pad, 1.5), r.pad.z)
		J._mesh(_shape("base", func(): return J._cylm(1.35, 1.45, 0.1, 24)), J.mats.dark, Vector3(0, 0.05, 0), n)
		J._mesh(_shape("top", func(): return J._cylm(1.2, 1.2, 0.04, 32)), J.mats.pad, Vector3(0, 0.12, 0), n)
		var tok := Node3D.new(); tok.position = Vector3(0, 2.3, 0); n.add_child(tok)
		J._mesh(_shape("token", _torus.bind(0.34, 0.46, 24)), J.mats.ring, Vector3.ZERO, tok).rotation.x = PI / 2
		J._mesh(_shape("hand", func(): return J._boxm(Vector3(0.06, 0.3, 0.06))), J.mats.white, Vector3(0, 0.13, 0), tok)
		J._mesh(_shape("hand2", func(): return J._boxm(Vector3(0.2, 0.06, 0.06))), J.mats.white, Vector3(0.08, 0, 0), tok)
		n.add_to_group("ping_reveal"); n.set_meta("ping_icon", "flag")
		pads[r.id] = { node = n, token = tok, armed = not ON497, told = false }
	if OS.has_feature("web"):
		var v = JavaScriptBridge.eval("window.devicePixelRatio || 1", true)
		if v != null: _dpr = maxf(float(v), 1.0)
	for a in OS.get_cmdline_user_args(): if a.begins_with("--dpr="): _dpr = maxf(float(a.substr(6)), 1.0)
	over = Control.new(); over.name = "Roam496"; over.set_anchors_preset(Control.PRESET_FULL_RECT); over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.draw.connect(_draw_over); over.visible = false; J.ui.add_child(over)
	built_bytes = OS.get_static_memory_usage() - was
	_log("%d pads" % pads.size())

func _torus(inner: float, outer: float, rings: int) -> TorusMesh:
	var tm := TorusMesh.new(); tm.inner_radius = inner; tm.outer_radius = outer; tm.rings = rings; tm.ring_segments = 8
	return tm

func _shape(id: String, make: Callable) -> Mesh:
	if not ON498: return make.call()
	if not _shapes.has(id): _shapes[id] = make.call()
	return _shapes[id]

func _intro() -> void:
	if Game.data.collected.get("hint:city_run", false) or Game.input_locked or not run.is_empty() or J._can_start() == false: return
	Game.data.collected["hint:city_run"] = true
	Game.hud.toast("CITY RUN", "Stand on the pad, then take every ring. Beat your own best time.", GOLD, 5.0, "flag")

## the course of a run: [{ pos, r }] in order
static func course(r: Dictionary) -> Array:
	var out: Array = []
	if r.has("rail"):
		for e in Game.level.rails:
			var c: Curve3D = e.curve
			if c == null or c.point_count < 2 or c.get_point_position(0).distance_to(r.rail[0]) > 1.0: continue
			for f in r.rail[1]: out.append({ pos = c.sample_baked(c.get_baked_length() * float(f)) + Vector3(0, 1.0, 0), r = 2.1 })
	for g in r.gates: out.append({ pos = (g as Vector3) + Vector3(0, GATE_UP, 0), r = 2.4 })
	return out

func _start(id: String) -> void:
	card = {}
	gates = course(def(id))
	var prev: Vector3 = def(id).pad
	for i in gates.size():
		var g: Dictionary = gates[i]
		var nxt: Vector3 = gates[mini(i + 1, gates.size() - 1)].pos
		var dir := nxt - prev; dir.y = 0.0
		if dir.length() < 0.1: dir = Vector3.FORWARD
		var n := Node3D.new(); J.root.add_child(n); n.global_position = g.pos
		n.look_at(g.pos + dir.normalized(), Vector3.UP)
		var mi: MeshInstance3D = J._mesh(_shape("ring%.1f" % float(g.r), _torus.bind(float(g.r) * 0.86, float(g.r), 32)), J.mats.ring if i == 0 else J.mats.ring_dim, Vector3.ZERO, n)
		mi.rotation.x = PI / 2; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.node = n
		prev = g.pos
	run = { id = id, phase = "count", t = Jobs.COUNT_T, next = 0, splits = [] }
	_beep = 9; _split[2] = 0.0; _aim = null; _lost = 0.0
	_log("%s countdown" % id)

## a fight around Vesk: a story zone's, a route skirmish, or a live bot within 20 m (jobs251)
func _fight() -> bool:
	return (Game.story != null and Game.story.get("active")) or J251.hold()

func _tick(dt: float, pp: Vector3) -> void:
	if ON497:
		if _fight(): _off("A FIGHT BROKE OUT"); return
		if J251.inst and J251.inst.RS: J251.inst.RS.check_t = maxf(float(J251.inst.RS.check_t), 0.3)     # no new route skirmish under a run, as for the side jobs
	if run.phase == "count":
		var at: Vector3 = (pads[run.id].node as Node3D).global_position
		if Vector2(pp.x - at.x, pp.z - at.z).length() > Jobs.PAD_R + 0.8: _off("" if run.t > 1.5 else "FALSE START! WAIT FOR GO"); return
		run.t -= dt
		var b := int(ceil(run.t))
		if b < _beep and b > 0: _beep = b; P500.feel("beep"); Snd.play(Snd.alt("job_beep", "ui_move"), -2, 0.0, 0.0, 0.9)
		if run.t <= 0.0:
			run.phase = "go"; run.t = 0.0
			Snd.play(Snd.alt("job_go", "checkpoint"), -4, 0.0, 0.0)
			P500.feel("go")
			_log("%s GO" % run.id)
		return
	run.t += dt
	var g: Dictionary = gates[run.next]
	if (pp + Vector3(0, 0.9, 0)).distance_to(g.pos) < float(g.r):
		(g.node as Node3D).visible = false
		FX.ring(g.pos, GOLD, 0.6)
		Snd.play(Snd.alt("job_ring", "combo_up"), -4, 0.0, 0.0, 1.0 + run.next * 0.06)
		(run.splits as Array).append(snappedf(run.t, 0.01))
		var old = record(run.id).get("splits", [])
		if old is Array and old.size() == gates.size():
			var d := float(run.t) - float(old[run.next])
			_split = ["%s%.2f" % ["+" if d >= 0.0 else "-", absf(d)], RED if d > 0.0 else GREEN, 1.4]
		run.next += 1
		if run.next >= gates.size(): _finish(); return
		P500.feel("ring")
		(gates[run.next].node.get_child(0) as MeshInstance3D).material_override = J.mats.ring
		_lost = 0.0; _aim = null
		return
	if run.t > MAX_T: _off("OUT OF TIME"); return
	if pp.distance_to(g.pos) > FAR: _off("OFF THE COURSE"); return
	_point(dt)

func _clear() -> void:
	for g in gates: if is_instance_valid(g.get("node")): (g.node as Node3D).queue_free()
	gates = []
	run = {}

func _off(why: String) -> void:
	if run.is_empty(): return
	_log("%s off: %s" % [run.id, why])
	_clear()
	if why == "": return
	P500.feel("fail")
	if ON497 and why == "A FIGHT BROKE OUT":     # not the player's doing: no red card, no fail sound
		card = { title = "RUN CALLED OFF", sub = "A FIGHT BROKE OUT  -  COME BACK AFTER IT", col = GOLD, t = CARD_T }
		return
	card = { title = "TRY AGAIN", sub = why, col = RED, t = CARD_T }
	Snd.play(Snd.alt("job_fail", "shop_deny"), -3, 0.0, 0.0)

func _ran_it(n: String) -> void:
	_ran.erase(n); _ran.append(n)

## once a result card is gone: the fifth run is said once, and with everything found the objective names the new time or the next run
func _after() -> void:
	if not run.is_empty() or card.t > 0.0 or not J.run.is_empty() or Game.input_locked: return
	var now := {}; var news := false
	for r in replays():
		now[r.name] = r.best
		if _bests.has(r.name) and _bests[r.name] != r.best:
			news = true
			if not r.name in _ran: _ran_it(r.name)      # a side job: only its record says so
	_bests = now
	if not news: return
	if _untried().is_empty() and not Game.data.collected.get(ALL_KEY, false):
		Game.data.collected[ALL_KEY] = true
		Game.hud.toast("ALL CITY RUNS DONE", "Every pad keeps your best time. Come back and beat it.", GREEN, 5.0, "flag")
		Game.save()
	var r5: Node = load("res://scripts/level/roam495/roam495.gd").inst
	if r5 != null and r5.free: r5.refresh_objective()

func _finish() -> void:
	var id: String = run.id
	_ran_it(_nice(def(id).name))
	var secs := snappedf(run.t, 0.01)
	var was := float(record(id).get("best", 0.0))
	var better := was <= 0.0 or secs < was
	if better:
		var d = Game.data.get(KEY, {})
		if not d is Dictionary: d = {}
		d[id] = { best = secs, splits = run.splits }
		Game.data[KEY] = d
	var sub: String = Jobs.fmt_time(secs) + ("   TIME TO BEAT" if was <= 0.0 else ("   %.2f S FASTER" % (was - secs) if better else "   BEST %s" % Jobs.fmt_time(was)))
	card = { title = "%s: %s" % [def(id).name, "DONE!" if was <= 0.0 or not better else "NEW BEST!"], sub = sub, col = GOLD if better and was > 0.0 else GREEN, t = CARD_T }
	J._stinger(better and was > 0.0, true)     # (pad500 rumbles there)
	_log("%s finished in %.2f (was %.2f)" % [id, secs, was])
	_clear()
	if better: Game.save()

# ---------------------------------------------------------------- card and pointer
## a chevron at the next gate, only when it has been out of sight for 0.6 s (as jobs495)
func _point(dt: float) -> void:
	_look_t -= dt
	if _look_t > 0.0: return
	_look_t = 0.1
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var p: Vector3 = gates[run.next].pos
	var seen := false
	if cam.is_position_in_frustum(p):
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, p); q.collision_mask = 1; q.exclude = [Game.player.get_rid()]
		seen = cam.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	_lost = 0.0 if seen else _lost + 0.1
	_aim = p if _lost >= 0.6 else null
	_aim_d = Game.player.global_position.distance_to(p)

func status() -> String:
	if run.is_empty(): return ""
	var b := float(record(run.id).get("best", 0.0))
	return "RING %d/%d     %s" % [int(run.next), gates.size(), "BEST %s" % Jobs.fmt_time(b) if b > 0.0 else ("SET A TIME" if ON497 else "FIRST RUN: SET A TIME")]

## the time, right-aligned at `pos`, each digit in a slot as wide as the widest: the font's digits differ, so it shook sideways as it ran
func _clock(f: Font, pos: Vector2, s: String, size: int) -> void:
	if not ON497 or run.phase != "go": HD.text(over, f, pos, s, size, Color.WHITE, 2, 7); return
	var slot := 0.0
	for d in "0123456789": slot = maxf(slot, f.get_string_size(d, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
	var ws: Array = []; var x := pos.x
	for ch in s: ws.append(slot if ch.is_valid_int() else f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x); x -= ws[-1]
	if Engine.has_meta("t264"): Engine.get_meta("t264").txt(over, f, Vector2(x, pos.y), s, size)
	for pass_ in 2:      # every outline first, so none lands on its neighbour
		var at := x
		for i in s.length():
			var q := Vector2(at + (ws[i] - f.get_string_size(s[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x) * 0.5, pos.y); at += ws[i]
			if pass_ == 0: over.draw_string_outline(f, q, s[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size, HD.capped_outline(size, 7), HD.INK)
			else: over.draw_string(f, q, s[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color.WHITE)

## how much bigger the cards are drawn: LARGE text's share on a PC (a11y497), up to 1.4 on a small touch screen. The screen is judged in
## points: a phone's canvas is 2-3 pixels to the point, so its pixel size alone looks like a desktop's
func grow() -> float:
	if ON498 and Device.touch():
		var win := Vector2(get_window().size) / _dpr
		return clampf(0.62 / maxf(minf(win.x / 1600.0, win.y / 900.0), 0.01), 1.0, 1.4)
	return A497.card() if A497 else 1.0

## the parts of the running card that stay the same (o958)
func _card_face(ci: Control, cx: float, gr: float, title: String) -> void:
	var r := Rect2(cx - 260.0, 22, 520.0, 84.0)
	if gr != 1.0: ci.draw_set_transform(Vector2(cx, 22) * (1.0 - gr), 0.0, Vector2(gr, gr))
	HD.panel(ci, r, GOLD, 16, 0.0, 0.95)
	var bc := Vector2(r.position.x + 44, r.get_center().y)
	HD.badge(ci, bc, 26, GOLD); HD.icon(ci, "flag", bc, 15, GOLD)
	HD.text(ci, J.head, Vector2(r.position.x + 82, r.position.y + 36), title, 24, Color(1, 0.88, 0.5), 0, 6)

func _draw_over() -> void:
	if get_tree().paused or run.is_empty(): O958.gone(over)
	if get_tree().paused: return
	var vp := over.get_viewport_rect().size
	var cx := vp.x * 0.5
	var head: Font = J.head; var body: Font = J.body
	var gr := grow()
	if not run.is_empty():
		var r := Rect2(cx - 260.0, 22, 520.0, 84.0)
		if O958.ON:
			O958.face(over, [run.id, cx, gr], _card_face.bind(cx, gr, String(def(run.id).name)))
			if gr != 1.0: over.draw_set_transform(Vector2(cx, 22) * (1.0 - gr), 0.0, Vector2(gr, gr))
		else: _card_face(over, cx, gr, String(def(run.id).name))
		_clock(head, Vector2(r.end.x - 22, r.position.y + 50), Jobs.fmt_time(run.t) if run.phase == "go" else "READY", 36)
		HD.text(over, body, Vector2(r.position.x + 82, r.position.y + 64), status(), 16, Color(0.86, 0.93, 1.0), 0, 4)
		over.draw_set_transform(Vector2.ZERO)
		var big := ""
		var k := 0.0
		if run.phase == "count": big = str(int(ceil(run.t))); k = 1.0 - fmod(run.t, 1.0)
		elif run.t < 0.8: big = "GO!"; k = run.t
		if big != "":
			over.draw_set_transform(Vector2(cx, vp.y * 0.36), 0.0, Vector2.ONE * lerpf(1.6, 1.0, minf(k * 3.0, 1.0)))
			HD.text(over, head, Vector2(0, 30), big, 96, GREEN if big == "GO!" else GOLD, 1, 10, clampf(1.4 - k, 0.0, 1.0) if big != "GO!" else clampf((0.8 - k) * 2.0, 0.0, 1.0))
			over.draw_set_transform(Vector2.ZERO)
		if _split[2] > 0.0: HD.text(over, head, Vector2(cx, 58.0 + 84.0 * gr), _split[0], 32, _split[1], 1, 7, clampf(_split[2] / 0.4, 0.0, 1.0))
		if _aim != null: _chevron(vp, body)
	if card.get("t", 0.0) > 0.0:
		var a := clampf(float(card.t) / 0.5, 0.0, 1.0)
		var s := lerpf(1.5, 1.0, clampf((CARD_T - float(card.t)) / 0.2, 0.0, 1.0))
		over.draw_set_transform(Vector2(cx, vp.y * (A497.result_y(0.26) if A497 else 0.26)), -0.04, Vector2(s, s) * gr)
		HD.panel(over, Rect2(-250, -45, 500, 90), card.col, 14, 0.1, a * 0.95)
		HD.text(over, head, Vector2(0, -4), card.title, 32, (card.col as Color).lerp(Color.WHITE, 0.3), 1, 7, a)
		HD.text(over, body, Vector2(0, 28), card.sub, 17, Color(0.92, 0.94, 1.0), 1, 4, a)
		over.draw_set_transform(Vector2.ZERO)

func _chevron(vp: Vector2, body: Font) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var lp: Vector3 = cam.global_transform.affine_inverse() * (_aim as Vector3)
	var dir := Vector2(lp.x, -lp.y)
	if lp.z > 0.0: dir.y = absf(dir.y) * 0.3 + absf(lp.z) * 0.3       # behind the lens: to the side and down
	dir = dir.normalized() if dir.length() > 0.01 else Vector2(0, 1)
	var c := vp * 0.5 + dir * Vector2(vp.x * 0.3, vp.y * 0.27)
	var side := dir.orthogonal()
	var tri := PackedVector2Array([c + dir * 20, c - dir * 12 + side * 17, c - dir * 5, c - dir * 12 - side * 17])
	over.draw_colored_polygon(tri, GOLD)
	tri.append(tri[0])
	over.draw_polyline(tri, HD.INK, 4.0, true)
	HD.text(over, body, c - dir * 34 + Vector2(0, 6), "%d M" % int(round(_aim_d)), A499.fs(16), Color.WHITE, 1, 5)
