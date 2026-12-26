extends Node
## roam495 (`--no-roam495` = off): something to do in free roam, once the Crane Bot is down. Earlier passes made free roam calm
## and correct (end242, roam245); what was missing was a reason to go on. Found with roam495_probe.gd on a finished save:
##  - the objective said "Skyharbor is free. Explore" for good, and nothing said what was left or where;
##  - a Ping led to washers only: side jobs and the one-off finds were never pinned or trailed;
##  - LEVEL PROGRESS had no side jobs and no areas, so "9/17" said nothing about where to look;
##  - the city fell silent (the PA stops at the boss) while its ships kept fleeing off-world and the jams kept honking;
##  - finding everything did nothing at all.
## Now, existing systems only (no new pickups, power or signs):
##   LEFT      left(): every washer, page, side job and find still open, with its area and spot. A side job counts until
##             its gold run is in (that is what its washer needs). Not counted, since free roam can't settle them: pages behind
##             a lock, and the Gripe (it needs Scrap Rollers).
##   SIGNPOST  a card as free roam starts; the objective names what the area Vesk is in still holds ("Dock Plaza: 2 washers,
##             1 job left") or, when it is done, the nearest area that has something
##   PING      the trail leads to the nearest thing left of any kind, and finds and job pads get pins (dodger_ping's
##             "ping_reveal" group; roam245.find_target asks here)
##   PAGE      LEVEL PROGRESS starts with a row per unfinished area (menus._progress_fill)
##   CITY      the Skyharbor Authority is back on its speakers with new lines (art/voice_roam495.py); two take-offs in three
##             become ships coming home, which land and stay parked while in view; a third as many honks
##   DONE      an area's last thing sets off life77's cheer; the last thing of all brings the PA's special announcement,
##             a banner and the Fix-It Fund's fireworks, once per save
## `--roam495-log` prints what it does. Probe: `--roam495-probe[=out]`.

const A499 := preload("res://scripts/level/a11y499/a11y499.gd")   # a11y499: captions for the far speakers
const S496 := preload("res://scripts/level/sound496/sound496.gd")   # sound496: sounds for these moments (`--no-sound496`)
const Device := preload("res://scripts/device.gd")
const V176 := preload("res://scripts/level/voice176/voice176.gd")
const Jobs := preload("res://scripts/systems/side_jobs.gd")
const GL := preload("res://scripts/level/gadget_locks.gd")
const Menus := preload("res://scripts/systems/menus.gd")
const R496 := preload("res://scripts/level/roam496/roam496.gd")   # roam496 (`--no-roam496`): what can be run again
const W496 := preload("res://scripts/level/way496/way496.gd")   # way496 (`--no-way496`)
const GREEN := Color(0.55, 1.0, 0.55)
const GOLD := Color(1.0, 0.82, 0.3)
const DONE_KEY := "roam495:all"
const PA_KEY := "roam495_pa"          # Game.data: how many PA lines this save has heard
const ALL_LINE := 8
const WASHER_LINE := 7
## what the announcer says (art/voice_roam495.py's lines without the stage directions)
const LINES := {
	1: "Attention, Skyharbor. The emergency is over. You may now stop screaming. Sir. You may stop now.",
	2: "All evacuation flights are now arrivals. Welcome home. If your luggage is growling, it is not your luggage.",
	3: "Foreman Grudd's parking permit has been revoked. His crane has also been... unparked.",
	4: "The Skyharbor Authority thanks the mechanic in the round helmet. A plaque has been requested. A small one.",
	5: "Lost property now holds four hundred suitcases, nine hats, and one gentleman. Please collect your gentleman.",
	6: "Toasters are now considered safe. Kettles remain under observation.",
	7: "Lucky washers are still missing all over the city. Finders keepers. We have stopped counting.",
	8: "A special announcement. Every washer, every job, every corner of Skyharbor. Done. The Authority would like a nap.",
}
const ORDER := [1, 2, WASHER_LINE, 3, 5, 4, 6]
## FIND_AREAS order -> life77 / liberation's area names
const AREA_IDS := ["junkyard", "plaza", "docks", "terrace", "gardens", "mast", "yard"]
## where each one-off find is: [live node, member]; a Rect2 member takes its height from the third entry
const FIND_AT := {
	"junk:lucky_clank": ["JunkOpening", "clank_at"], "junk:tram_roof": ["JunkOpening", "roof", "roof_y"], "junk:crash_board": ["SkyPolish", "board_at"],
	"plaza:busker": ["PlazaPolish", "busker_at"], "plaza:lookout": ["PlazaPolish", "tin_at"], "docks:scale": ["PlazaPolish", "scale_at"],
	"docks:shelf": ["PlazaPolish", "shelf", "shelf_y"], "docks:cards": ["SkyPolish", "cards_at"],
	"terrace:steamer": ["TerracePolish", "steamer_at"], "terrace:pepper": ["TerracePolish", "sack_at"],
	"gardens:topiary": ["TerracePolish", "topiary_at"], "gardens:koi": ["TerracePolish", "feeder_at"],
	"pylon:phone": ["YardPolish", "phone_at"], "pylon:perch": ["YardPolish", "perch", "perch_y"], "mast:radio": ["SkyPolish", "radio_at"],
	"yard:clock": ["YardPolish", "clock_at"], "yard:unit42": ["YardPolish", "unit_at"], "yard:suggest": ["YardPolish", "box_at"],
}

static var ON: bool = not OS.get_cmdline_user_args().has("--no-roam495")
## o1165 (PC only, `--no-o1165`): the finds' live nodes sit right under the level, so each is asked for there before the search through
## all of its pieces: 18 such searches in the frame free roam starts in were its freeze
static var O1165: bool = not OS.get_cmdline_user_args().has("--no-o1165") and Device.tier() == "pc"
static var inst: Node = null
var log_on := Array(OS.get_cmdline_user_args()).any(func(a): return String(a).begins_with("--roam495-"))

var free := false              # free roam is on (the outro is over, or a finished save was continued)
var _begin := false
var _t := 0.0
var _tick := 0.0
var _n := -1                   # things left at the last look
var _area := -2                # the area the objective is about (-1: the whole city)
var _cand := -2
var _cand_t := 0.0
var _obj_t := -99.0
var _area_left := {}           # area index -> left at the last look
var _pins := {}                # item key -> pin node (group ping_reveal)
var _finish_t := -1.0
var _runs_t := -1.0            # roam499: when the objective moves on to the City Runs after the ending
var stats := { pa = 0, home = 0, landed = 0, objective = 0 }

func _ready() -> void:
	inst = self
	process_priority = 30      # after traffic.gd and craft452 (20), which place a new launch
	# end242 opens free roam: 8 s after the boss or as the outro ends, and at once on a Continue
	Game.objective_set.connect(func(id, _tx): if id == "free_roam" and not free: _begin = true)

func _exit_tree() -> void:
	if inst == self: inst = null

func _log(s: String) -> void:
	if log_on: print("[roam495] t=%.1f %s" % [_t, s])

# ---------------------------------------------------------------- what is left
static func _menus() -> Node:
	return Game.main.get_node_or_null("Menus") if Game.main else null

static func _area_of(p: Vector3) -> int:
	var m := _menus()
	return m._area_at(p) if m else -1

static func area_name(i: int) -> String:
	return String(Menus.FIND_AREAS[i].name).capitalize() if i >= 0 else "Skyharbor"

static func _find_pos(key: String) -> Variant:
	var d: Array = FIND_AT.get(key, [])
	if d.is_empty() or Game.level == null: return null
	var n: Node = Game.level.get_node_or_null(d[0]) if O1165 else null
	if n == null: n = Game.level.find_child(d[0], true, false)
	if n == null: return null
	var v = n.get(d[1])
	if v is Rect2:
		var c := (v as Rect2).get_center()
		return Vector3(c.x, float(n.get(d[2])), c.y) if (v as Rect2).size.x > 0.0 else null
	return v if v is Vector3 and v != Vector3.INF else null

## the level's whole list, found or not: { key, kind ("washer" | "page" | "job" | "find"), name, pos, area }. Fixed for a run,
## so it is made once.
static var _all: Array = []
static var _all_for := 0
static func all() -> Array:
	if Game.level == null or _menus() == null: return []
	if _all_for == Game.level.get_instance_id(): return _all
	_all_for = Game.level.get_instance_id()
	_all = []
	var spots = Game.level.get("pickup_spots")
	if spots is Array:
		for s in spots:
			if s.get("reward", false): continue                       # a side job's gold washer: the job stands for it
			if s.has("lock") and GL.on() and not GL.is_open(s.lock): continue
			_all.append({ key = "%s:%s" % [s.kind, s.id], id = s.id, kind = s.kind, name = "", pos = s.pos, area = _area_of(s.pos) })
	if not Jobs.rows().is_empty() and Game.level.has_meta("side_jobs"):
		var lay: Dictionary = Game.level.get_meta("side_jobs")
		for j in Jobs.active():
			var p: Vector3 = lay.cams.npc if j.id == "cams" else (lay.stamps.plates[0] if j.id == "stamps" else lay[j.id].pad)
			_all.append({ key = "job:" + j.id, id = j.id, kind = "job", name = String(j.name).capitalize().replace(" The ", " the "), pos = p, area = _area_of(p) })
	for i in Menus.FIND_AREAS.size():
		var a: Dictionary = Menus.FIND_AREAS[i]
		for k in (a.keys as Array) + (a.get("more", []) as Array):
			var p = _find_pos(k)
			if p != null: _all.append({ key = k, id = k, kind = "find", name = "", pos = p, area = i })
	return _all

static func is_done(it: Dictionary) -> bool:
	match it.kind:
		"job": return bool(Jobs.record(it.id).get("gold", false))
		"find": return bool(Game.data.collected.get(it.key, false))
	return Game.is_collected(it.kind, it.id)

static func left() -> Array:
	return all().filter(func(it): return not is_done(it))

## "2 washers, 1 job, 2 finds"; long: "2 lucky washers, Snoop Cams, 2 finds" (the progress page)
static func words(items: Array, long := false) -> String:
	var n := { washer = 0, page = 0, job = 0, find = 0 }
	var names: Array = []
	for it in items:
		n[it.kind] += 1
		if it.kind == "job": names.append(it.name)
	var out: Array = []
	if n.washer: out.append("%d %swasher%s" % [n.washer, "lucky " if long else "", "" if n.washer == 1 else "s"])
	if n.page: out.append("%d page%s" % [n.page, "" if n.page == 1 else "s"])
	if n.job: out.append(", ".join(names) if long else "%d job%s" % [n.job, "" if n.job == 1 else "s"])
	if n.find: out.append("%d find%s" % [n.find, "" if n.find == 1 else "s"])
	return ", ".join(out)

static func in_area(items: Array, i: int) -> Array:
	return items.filter(func(it): return it.area == i)

static func nearest(items: Array, from: Vector3) -> Dictionary:
	var best := {}
	var bd := INF
	for it in items:
		var d := (it.pos as Vector3).distance_to(from)
		if d < bd: bd = d; best = it
	return best

## the objective in free roam while Vesk is in area i (-1: between areas, or as free roam starts)
static func objective(items: Array, i: int, from: Vector3) -> String:
	if items.is_empty(): return "Skyharbor is free, and you found it all"
	if i < 0: return "Skyharbor is free. %d thing%s left to find" % [items.size(), "" if items.size() == 1 else "s"]
	var here := in_area(items, i)
	if not here.is_empty(): return "%s: %s left" % [area_name(i), words(here)]
	var near := nearest(items, from)
	if near.area < 0: return "%s is done. %d left elsewhere" % [area_name(i), items.size()]
	return "%s is done. Next: %s, %d left" % [area_name(i), area_name(near.area), in_area(items, near.area).size()]

# ---------------------------------------------------------------- hooks
## roam245.find_target: where a Ping's trail goes (null: something is within its 30 m pins already, or nothing is left)
static func ping_target(from: Vector3) -> Variant:
	if W496.busy(): return null       # way496: a run or a job is going
	var near := nearest(left(), from)
	if near.is_empty(): return R496.ping_target(from)
	var p := _spot(near, from)
	return p if p.distance_to(from) > 30.0 or W496.hard(from, p) else null

## dodger_ping._reveal: which pins stay when there are more than it can show. By distance; in free roam a supply crate never
## pushes out something on the list
static func pin_order(r: Dictionary, o: Vector3) -> float:
	var d := (r.pos as Vector3).distance_squared_to(o)
	return d + 1e6 if r.icon == "sprocket" and inst != null and inst.free else d

## Snoop Cams once Mabbet has given the job: the nearest camera still up, not her stall
static func _spot(it: Dictionary, from: Vector3) -> Vector3:
	var p: Vector3 = it.pos
	if it.key != "job:cams" or not Game.data.collected.get("hint:job_cams", false): return p
	var sj: Node = Game.main.get_node_or_null("SideJobs")
	var bd := INF
	for c in (sj.get("cams") if sj else []):
		if not is_instance_valid(c) or c.dead: continue
		var d := (c as Node3D).global_position.distance_to(from)
		if d < bd: bd = d; p = (c as Node3D).global_position
	return p

## menus._progress_fill: a row per area that still holds something, nearest first (none before the level is done)
static func rows() -> Array:
	var out: Array = []
	if not ON or inst == null or not inst.free or Game.player == null: return out
	var items := left()
	var from: Vector3 = Game.player.global_position
	for i in Menus.FIND_AREAS.size():
		var here := in_area(items, i)
		if here.is_empty(): continue
		var total := in_area(all(), i).size()
		out.append({ title = String(Menus.FIND_AREAS[i].name), icon = "flag", color = Color(0.45, 0.95, 1.0), desc = "Left: %s." % words(here, true),
			count = "%d/%d" % [total - here.size(), total], have = total - here.size(), total = total, state = "todo", locked_n = 0, kind = "area",
			_d = (nearest(here, from).pos as Vector3).distance_to(from) })
	out.sort_custom(func(a, b): return a._d < b._d)
	return out + R496.rows()

# ---------------------------------------------------------------- the free-roam loop
func _process(dt: float) -> void:
	_t += dt
	if _begin and not free and not Game.input_locked: _start()
	if not free: return
	_ships()
	_honks()
	if Game.input_locked: return
	_pa(dt)
	_tick -= dt
	if _tick > 0.0: return
	_tick = 0.5
	_look()

func _start() -> void:
	free = true; _begin = false
	var items := left()
	_n = items.size()
	for i in Menus.FIND_AREAS.size(): _area_left[i] = in_area(items, i).size()
	_say_objective(items, -1)
	_sync_pins(items)
	_pa_t = 12.0
	# all found before the Crane Bot fell, or a quit just after the last find: the ending is still owed
	if R496.ON499 and items.is_empty() and not Game.data.collected.get(DONE_KEY, false): _finish_t = _t + 4.0
	_log("free roam: %d of %d left" % [_n, all().size()])
	if _n > 0 and Game.hud: Game.hud.toast("THE CITY IS YOURS", _live("%d thing%s left. %sPause > Level Progress shows where." % [_n, "" if _n == 1 else "s", _ping_words()]), GREEN, 6.0, "flag")

func _ping_words() -> String:
	var dp: Node = Game.main.get_node_or_null("DodgerPing")
	return "%s: Ping finds the nearest. " % dp.key_word() if dp and dp.is_unlocked() else ""

## pad498: the Ping button is named again after a swap or rebind
func _live(s: String) -> String:
	var dp: Node = Game.main.get_node_or_null("DodgerPing")
	return preload("res://scripts/level/pad498/pad498.gd").words(s, [dp.key_word]) if dp and preload("res://scripts/level/pad500/pad500.gd").ON else s

func _busy_job() -> bool:
	var sj: Node = Game.main.get_node_or_null("SideJobs")
	return R496.running() or (sj != null and not (sj.get("run") as Dictionary).is_empty())

func _look() -> void:
	var items := left()
	if items.size() != _n:
		_sync_pins(items)
		if items.size() < _n: _found(items)
		_n = items.size()
		_say_objective(items, _area)
	if _finish_t >= 0.0 and _t >= _finish_t: _finish()
	if _runs_t >= 0.0 and _t >= _runs_t and not _busy_job(): _runs_t = -1.0; refresh_objective()
	# the area Vesk has been in for 2.5 s (a rail or a jump across a corner of another one doesn't count)
	var a := _area_of(Game.player.global_position)
	if a != _cand: _cand = a; _cand_t = _t
	if a >= 0 and a != _area and _t - _cand_t >= 2.5 and _t - _obj_t >= 8.0 and not _busy_job() and (_n > 0 or R496.on()): _say_objective(items, a)

func _say_objective(items: Array, i: int) -> void:
	_area = i; _obj_t = _t
	var tx := objective(items, i, Game.player.global_position)
	if items.is_empty() and Game.data.collected.get(DONE_KEY, false):
		var again := R496.objective(i, area_name(i))
		if again != "": tx = again; _runs_t = -1.0
	stats.objective += 1
	_log("objective: " + tx)
	Game.objective_set.emit("free_roam", tx)

## roam499: a run or a time job was just beaten. Only matters once nothing is left to find
func refresh_objective() -> void:
	var items := left()
	if items.is_empty() and Game.data.collected.get(DONE_KEY, false): _say_objective(items, _area)

func _found(items: Array) -> void:
	for i in _area_left:
		var n := in_area(items, i).size()
		if n == 0 and int(_area_left[i]) > 0 and not items.is_empty():
			_log("area done: " + area_name(i))
			Game.hud.toast("%s: ALL FOUND" % Menus.FIND_AREAS[i].name, "Nothing left to turn up here.", GREEN, 4.0, "star")
			S496.cue("area_done")
			if i == _area_of(Game.player.global_position): _cheer(AREA_IDS[i])
		_area_left[i] = n
	if items.is_empty() and not Game.data.collected.get(DONE_KEY, false): _finish_t = _t + 4.0     # after the last find's own card and chime

func _cheer(area: String) -> void:
	var l77: Node = preload("res://scripts/level/spike532/spike532.gd").named(Game.level, "Life77") if Game.level else null
	if l77 and l77.has_method("celebrate"): l77.celebrate(area, 0.6)

## all of it
func _finish() -> void:
	_finish_t = -1.0
	Game.data.collected[DONE_KEY] = true
	Game.save()
	_log("everything found")
	if R496.ON499: _runs_t = _t + 8.0       # after the banner
	Game.hud.show_banner("SKYHARBOR COMPLETE", "Every washer, job and find. Not a bolt out of place!", GOLD)
	Snd.play("victory_sting" if Snd.has_sound("victory_sting") else "checkpoint", -2, 0.0, 0.0)
	var a := _area_of(Game.player.global_position)
	if a >= 0: _cheer(AREA_IDS[a])
	var fund: Node = Game.main.get_node_or_null("FixitFund")
	if fund and fund.has_method("_show"): fund._show(16, 1.5)
	_pa_next = ALL_LINE; _pa_t = 4.0

# ---------------------------------------------------------------- ping pins
## finds and job pads: washers and pages (collectibles) and the spy cameras (side_jobs) already have theirs
func _sync_pins(items: Array) -> void:
	var want := {}
	for it in items: if it.kind in ["job", "find"]: want[it.key] = it
	for k in _pins.keys():
		if want.has(k): continue
		if is_instance_valid(_pins[k]): (_pins[k] as Node).queue_free()
		_pins.erase(k)
	for k in want:
		if _pins.has(k): continue
		var m := Node3D.new(); m.name = "Roam495Pin"
		m.add_to_group("ping_reveal"); m.set_meta("ping_icon", "flag" if want[k].kind == "job" else "star")
		Game.level.add_child(m); m.global_position = (want[k].pos as Vector3) + Vector3(0, 1.0, 0)
		_pins[k] = m

# ---------------------------------------------------------------- the PA
var _pa_t := 1e9
var _pa_next := 0              # a line that must come next (0: the usual order)
var _pa_check := -1.0
var _pa_line := 0

func _panic() -> Node:
	return Game.level.get_node_or_null("Panic") if Game.level else null

func _line_due() -> int:
	if _pa_next > 0: return _pa_next
	var i := int(Game.data.get(PA_KEY, 0))
	var l: int = ORDER[i % ORDER.size()]
	if l == WASHER_LINE and not left().any(func(it): return it.kind == "washer"): l = ORDER[(i + 1) % ORDER.size()]
	return l

## voice497 (`--no-voice497` = the old 9 s): how long the PA holds Dodger's chatter back, the 1.6 s chime and the whole line.
## Lines 1 and 8 run 9.7 and 10.0 s, so he could start on their last words, and pa428 then ducked the punchline under him.
static var ON_V497: bool = not OS.get_cmdline_user_args().has("--no-voice497")
static func _pa_secs(path: String) -> float:
	return 1.6 + (load(path) as AudioStream).get_length() if ON_V497 else 9.0

func _pa(dt: float) -> void:
	# a line that pa428 stopped at once (the cast was talking) is not spent
	if _pa_check > 0.0:
		_pa_check -= dt
		if _pa_check <= 0.0: _pa_started()
		return
	_pa_t -= dt
	if _pa_t > 0.0: return
	_pa_t = 6.0
	var pn := _panic()
	if pn == null or pn.get("pa_player") == null: _pa_t = 1e9; return
	var at := Vector3.INF
	var bd := 95.0
	for s in pn.get("pa_spots"):
		var d := (s as Vector3).distance_to(Game.player.global_position)
		if d < bd: bd = d; at = s
	if _pa_next > 0:
		# the special announcement is for the whole city: heard wherever Vesk is, without the budget's wait between PAs
		var pp: Vector3 = Game.player.global_position
		if bd > 40.0: at = pp + ((pn.pa_spots[0] as Vector3) - pp).normalized() * Vector3(25, 0, 25) + Vector3(0, 10, 0)
		V176._world_t.erase("pa")
	if at == Vector3.INF or _busy_job() or not preload("res://scripts/level/voice498/voice498.gd").pa_ok(): return   # voice498: not over a citizen, not in a fight
	_pa_line = _line_due()
	var path := "res://audio/voice/free_pa_%d.ogg" % _pa_line
	if not ResourceLoader.exists(path) or not V176.world_ok("pa", _pa_secs(path)): return
	var ch: AudioStreamPlayer3D = pn.get("chime_player")
	var p: AudioStreamPlayer3D = pn.get("pa_player")
	ch.global_position = at; p.global_position = at
	ch.play()
	p.stream = load(path)
	_pa_check = 1.9
	get_tree().create_timer(1.6, false).timeout.connect(p.play)      # panic.gd's beat after the chime, in game time

func _pa_started() -> void:
	var p: AudioStreamPlayer3D = _panic().get("pa_player")
	if not p.playing: return
	stats.pa += 1
	_log("PA line %d" % _pa_line)
	if p.global_position.distance_to(Game.player.global_position) < A499.pa_far(): Snd.line_started.emit("free_pa_%d" % _pa_line, "skyharbor authority", LINES[_pa_line])
	if _pa_next > 0: _pa_next = 0
	else: Game.data[PA_KEY] = int(Game.data.get(PA_KEY, 0)) + 1
	# the first round comes about every two minutes, repeats about every five
	_pa_t = randf_range(100.0, 140.0) if int(Game.data.get(PA_KEY, 0)) < ORDER.size() else randf_range(260.0, 340.0)

# ---------------------------------------------------------------- the sky
var _traffic: Node = null
var _u := PackedFloat32Array()        # each ship's last u
var _launches := 0
var _honk := 0.0

func _find_traffic() -> bool:
	if _traffic == null or not is_instance_valid(_traffic):
		_traffic = _panic().get_node_or_null("Traffic") if _panic() else null
		if _traffic == null: return false
		_u.resize(_traffic.ships.size())
		for i in _u.size(): _u[i] = _traffic.ships[i].u
	return _traffic.is_visible_in_tree()

## Two launches in three are turned round: the same path flown from its far end down to the pad. craft452 has just picked a
## pad out of view; the ship grows in from a speck over the start of its way (as craft452's shuttle does) and, once down,
## stays parked for as long as it is in view.
func _ships() -> void:
	if not _find_traffic(): return
	for i in _traffic.ships.size():
		var s: Dictionary = _traffic.ships[i]
		var n: Node3D = s.node
		if s.u < _u[i] - 0.5 or (s.u < 0.02 and _u[i] >= 1.0):
			var turn := coming_home()
			_launches += 1
			(s.glow as Node3D).visible = true
			if turn:
				s.home = true; s.s496 = false
				stats.home += 1
				var pad: Vector3 = s.p0
				s.p0 = s.p2; s.p2 = pad
				var p := home_pos(s)
				s.last = p; n.position = p
				var fw := (pad - p) * Vector3(1, 0, 1)
				if fw.length() > 1.0: n.basis = Basis.looking_at(fw.normalized(), Vector3.UP)
				n.reset_physics_interpolation()
		_u[i] = s.u
		if not s.get("home", false): continue
		S496.ship_home(_traffic, s)
		if s.u < 1.0:
			if s.u < 0.12: _grow(n, clampf(s.u / 0.08, 0.02, 1.0))
		elif n.is_inside_tree():
			var seen := _in_view(n.position)
			if (s.glow as Node3D).visible: stats.landed += 1; (s.glow as Node3D).visible = false
			n.visible = seen
			if seen: s.wait = maxf(s.wait, 1.0)
			else: s.home = false; _grow(n, 1.0)

## traffic._bez for a ship coming home: the climb played backwards (fast from afar, slowing down onto the pad)
static func home_pos(s: Dictionary) -> Vector3:
	var v: float = 1.0 - minf(s.u, 1.0)
	var e := 1.0 - v * v * (1.6 - 0.6 * v)
	return (s.p0 as Vector3).lerp(s.p1, e).lerp((s.p1 as Vector3).lerp(s.p2, e), e)

## traffic._ships: the launch it is making now is about to be turned round (no take-off roar from the pad)
static func coming_home() -> bool:
	return inst != null and inst.free and (inst._launches + 1) % 3 != 0

func _grow(n: Node3D, k: float) -> void:
	for c in n.get_children():
		if not c is Node3D: continue
		if not c.has_meta("r495"): c.set_meta("r495", (c as Node3D).transform)
		(c as Node3D).transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * k), Vector3.ZERO) * (c.get_meta("r495") as Transform3D)

func _in_view(p: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam != null and not cam.is_position_behind(p) and get_viewport().get_visible_rect().grow(80).has_point(cam.unproject_position(p))

## the jams: a honk every 8-18 s instead of every 2.5-6 s
func _honks() -> void:
	if _traffic == null or not is_instance_valid(_traffic): return
	if _traffic.honk_t > _honk + 1.0: _traffic.honk_t *= 3.0
	_honk = _traffic.honk_t
