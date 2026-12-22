extends Node
## jobs251 (H56, `--no-jobs251` = off): how level 1's four side jobs feel (Scrapline Sprint, Snoop Cams, Beat the Courier,
## Stamp Slam; the Pop-Up Gallery is off in level 1). The probe (jobs251_probe.gd, `--jobs251-probe`) plays each one as a player
## meets it. Rough edges it found, fixed here without touching the jobs themselves (same courses, timings, lines and pay):
##  - FIGHTS  a route skirmish fired on top of a running job: the Mast cableway station deck is the courier race's finish line,
##            so a first race there dropped a Plated Roller on Vesk mid-race (the drone kept flying). A running job (and the 5 s
##            finish beat after it) now holds the skirmishes back. The route is not marked, so its fight still comes the next time
##            Vesk walks there. And a job no longer starts while a fight is on around Vesk (skirmish running, or a live bot
##            within 20 m): side_jobs.gd _can_start asks hold() (one line).
##  - SILENT  stepping on a pad (or slamming a stamp) while a job can't start (a story fight, a skirmish) did nothing at all:
##            a small toast now says why, once per visit.
##  - RETRY   the fail card said what went wrong but not what to do next ("TRY AGAIN | THE COURIER WON. TRY AGAIN!"); after a
##            fail with Vesk still on the pad, nothing happens until he steps off and back on. The card's second line now says
##            how to go again (pad jobs: back on the pad / step off and back on; stamps: slam one), and a TOO SLOW card shows par.
const FIGHT_R := 20.0
const HOLD_AFTER := 5.0

static var inst: Node = null

var J: Node
var RS: Node
var last_id := ""
var last_res_t := 0.0
var after := 0.0
var told := {}

func _ready() -> void:
	inst = self
	process_physics_priority = -60   # before SideJobs (-50) reads _can_start on a pad
	Game.slam_landed.connect(_on_slam)

func _exit_tree() -> void:
	if inst == self: inst = null

## side_jobs.gd _can_start: hold a start while a fight is on around Vesk
static func hold() -> bool:
	return inst != null and inst.fight_on()

func fight_on() -> bool:
	if RS and not (RS.get("active") as Dictionary).is_empty(): return true
	var p: Node3D = Game.player
	if p == null: return false
	for b in get_tree().get_nodes_in_group("bots"):
		if is_instance_valid(b) and not b.get("dead") and (b as Node3D).global_position.distance_to(p.global_position) < FIGHT_R: return true
	return false

func _physics_process(dt: float) -> void:
	if J == null:
		J = Game.main.get_node_or_null("SideJobs") if Game.main else null
		RS = Game.main.get_node_or_null("RouteSkirmish") if Game.main else null
		if J == null: return
	if J.get("off") or J.get("root") == null: return
	var run: Dictionary = J.run
	if not run.is_empty():
		last_id = String(run.id); after = HOLD_AFTER
	else:
		after -= dt
	# FIGHTS: no new route skirmish while a job runs (and for its finish beat)
	if RS and (not run.is_empty() or after > 0.0) and (RS.get("active") as Dictionary).is_empty():
		RS.set("check_t", maxf(float(RS.get("check_t")), 0.3))
	_retry_card()
	_silent_pads()

# ---------------------------------------------------------------- RETRY: the fail card says how to go again
func _retry_card() -> void:
	var res: Dictionary = J.result
	if res.is_empty(): last_res_t = 0.0; return
	var rt := float(res.get("t", 0.0))
	var fresh := rt > last_res_t + 0.01
	last_res_t = rt
	if not fresh or last_id == "": return
	var title := String(res.get("title", ""))
	var sub := String(res.get("sub", ""))
	var on_pad := false
	if J.pads.has(last_id) and Game.player:
		var pp: Vector3 = Game.player.global_position; var pd: Vector3 = J.pads[last_id].pos
		on_pad = Vector2(pp.x - pd.x, pp.z - pd.z).length() < J.PAD_R + 1.2
	if preload("res://scripts/level/jobs497/jobs497.gd").moved(sub): on_pad = false
	# how to go again, longest first; the first that fits the card's second line (460 px panel, 17 px text) is used
	var agains: Array = ["SLAM A STAMP TO GO AGAIN", "SLAM A STAMP AGAIN", "SLAM AGAIN"] if last_id == "stamps" else \
		(["STEP OFF AND BACK ON THE PAD", "STEP OFF, THEN BACK ON", "OFF AND BACK ON"] if on_pad else ["BACK ON THE PAD TO GO AGAIN", "BACK ON THE PAD", "BACK TO THE PAD"])
	var lead := ""
	if title == "TRY AGAIN":
		if last_id == "cams": return
		var why := sub.replace(". TRY AGAIN!", "").replace(" TRY AGAIN!", "").replace("! WAIT FOR GO", "!")
		if why == "": return
		if sub.contains("WAIT FOR GO"): agains = ["WAIT FOR GO: STEP OFF AND BACK ON", "WAIT FOR GO: STEP OFF AND ON", "WAIT FOR GO"]
		lead = why
	elif title.ends_with(": TOO SLOW"):
		var j: Dictionary = J.job(last_id)
		if not j.has("par"): return
		lead = "%s (PAR %s)" % [sub, J.fmt_time(float(j.par))]
	else:
		return
	var f: Font = J.get("body")
	var pick := "%s - %s" % [lead, agains[agains.size() - 1]]
	for a in agains:
		var s2 := "%s  -  %s" % [lead, a]
		if f == null or f.get_string_size(s2, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x <= 430.0: pick = s2; break
	res.sub = pick
	J.card.queue_redraw()

# ---------------------------------------------------------------- SILENT: a pad that can't start says why
func _why_not() -> String:
	var st: Node = Game.story
	if st and st.get("active"): return "SIDE JOB: AFTER THIS FIGHT"
	if fight_on(): return "SIDE JOB: CLEAR THE FIGHT FIRST"
	if preload("res://scripts/level/jobs498/jobs498.gd").city(): return "SIDE JOB: FINISH THIS RUN FIRST"
	return ""

func _silent_pads() -> void:
	var p: Node3D = Game.player
	if p == null or not (J.run as Dictionary).is_empty() or J.get("quiet") or Game.input_locked: return
	var pp := p.global_position
	for id in J.pads:
		var pd: Dictionary = J.pads[id]
		var d := Vector2(pp.x - pd.pos.x, pp.z - pd.pos.z).length()
		if d > J.PAD_R + 1.2: told.erase(id); continue
		if told.has(id) or d > J.PAD_R or absf(pp.y - pd.pos.y) > 1.2 or not pd.armed: continue
		var w := _why_not()
		if w != "": told[id] = true; _toast(w)

func _on_slam(_hit: bool) -> void:
	if J == null or not (J.run as Dictionary).is_empty() or J.get("quiet") or Game.player == null: return
	var pp: Vector3 = Game.player.global_position
	for pl in J.plates:
		if pl.lit: continue
		if Vector2(pp.x - pl.pos.x, pp.z - pl.pos.z).length() > 1.8 or absf(pp.y - pl.pos.y) > 1.2: continue
		var w := _why_not()
		if w != "" and not told.has("stamps"): told["stamps"] = true; _toast(w)
		return
	told.erase("stamps")

func _toast(text: String) -> void:
	if Game.hud and Game.hud.has_method("toast_small"): Game.hud.toast_small(text, Color(1.0, 0.82, 0.3))
	if J.get("log_on") or J.get("test_on"): print("[jobs251] ", text)
