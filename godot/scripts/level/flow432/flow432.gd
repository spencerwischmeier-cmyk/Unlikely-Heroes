extends Node
## flow432 (`--no-flow432` = off): the walks between fights never go flat. Found with flow432_log.gd over paced
## story-auto runs (--flow-pace --teach-pace, also at half pace): with ambience and citizens counted no walk had a
## gap; counting only clear news (a line, a Dodger beat, a card, a find, a move, a view) the flattest were the walk
## back from the Relay Pylon to the Signal Mast and the walk between the dock turbines (20 s with nothing in the worst
## run), then terrace-to-gardens (10 s). Report: manager/flow432/. Fixes, existing pieces only (no new lines, props,
## routes or fights):
##   LATCH   a landmark banter spot Vesk passes while someone is talking (the cableway right after the mast-climb
##           skirmish, the antenna farm under the climb lines) used to be lost once he was out of its radius. It
##           stays due out to max(LATCH_K x radius, LATCH_MIN) m for LATCH_S s and plays when the talk ends (the
##           same rule flow34 gave the story beats).
##   LULL    on a walk (no fight, cutscene, talk or card) with nothing new for LULL s, Dodger does one of his
##           existing body beats: points his nose toward the objective when it is far, or looks at a landmark
##           near the way. At most one every LULL_REST s, not while Vesk stands still (his idle looks own that).
const LATCH_K := 2.5
const LATCH_MIN := 20.0
const LATCH_S := 30.0
const LULL := 11.0
const LULL_REST := 25.0

static var ON: bool = not OS.get_cmdline_user_args().has("--no-flow432")
var banter: Node
var dodger: Node
var t := 0.0
var _due := {}           # banter spot -> t it was passed while busy
var _news_t := 0.0
var _lull_t := -99.0
var _last_pos := Vector3.INF
var _still := 0.0
var _tick := 0.0
var stats := { latched = 0, latch_played = 0, lull_point = 0, lull_look = 0 }

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	Snd.line_started.connect(func(_id, _sp, _tx): _news_t = t)
	Game.collectible_found.connect(func(_k, _i): _news_t = t)
	Game.cutscene_finished.connect(func(_i): _news_t = t)
	Game.zone_cleared.connect(func(_i): _news_t = t)

func _find() -> void:
	if Game.main == null: return
	for c in Game.main.get_children():
		var s: Script = c.get_script()
		if s == null: continue
		if banter == null and s.resource_path.ends_with("landmark_banter.gd"): banter = c
		if dodger == null and c.has_signal("reacted") and "life" in c:
			dodger = c
			dodger.reacted.connect(func(_k, _a): _news_t = t)

func _process(dt: float) -> void:
	t += dt
	_tick += dt
	if _tick < 0.25: return
	var step := _tick
	_tick = 0.0
	if Game.player == null or Game.story == null: return
	if banter == null or dodger == null: _find()
	var pp: Vector3 = Game.player.global_position
	if _last_pos != Vector3.INF:
		_still = _still + step if Vector2(pp.x - _last_pos.x, pp.z - _last_pos.z).length() < 0.3 * step else 0.0
	_last_pos = pp
	if Game.hud and float(Game.hud.get("banner_t")) > 0.0: _news_t = t
	if banter and bool(banter.get("on")): _banter(pp)
	if dodger: _lull(pp)

# ---------------------------------------------------------------- LATCH
func _banter(pp: Vector3) -> void:
	if not (banter.get("cur") as Array).is_empty(): return
	var lines: Dictionary = banter.get("lines")
	var spots: Dictionary = banter.SPOTS
	var busy: bool = banter._busy()
	for sp in spots:
		if not lines.has(sp) or banter._done(sp): _due.erase(sp); continue
		var s: Array = spots[sp]
		var c: Vector3 = s[0]
		var h := Vector2(pp.x - c.x, pp.z - c.z).length()
		var r: float = float(s[1])
		if h < r and absf(pp.y - c.y) < float(s[2]) and busy and not _due.has(sp):
			_due[sp] = t; stats.latched += 1
		if _due.has(sp):
			var far: bool = h > maxf(LATCH_K * r, LATCH_MIN)
			if far or t - float(_due[sp]) > LATCH_S: _due.erase(sp); continue
			if not busy and _calm():
				_due.erase(sp); stats.latch_played += 1
				banter._start(sp)
				return

func _calm() -> bool:
	var d: Node = Snd.director if Snd.director != null and is_instance_valid(Snd.director) else null
	if d and d.get("combat") == true: return false
	var cs: Node = Game.main.get_node_or_null("Cutscenes")
	return not (cs != null and str(cs.get("playing")) != "")

# ---------------------------------------------------------------- LULL
func _lull(pp: Vector3) -> void:
	if not _calm() or Game.input_locked or Snd.talking() or not Snd.voice_queue.is_empty():
		_news_t = maxf(_news_t, t - LULL * 0.5); return
	var st = Game.story
	# (an "activate" zone is live while Vesk walks between its switches: the mast's walk back from the pylon is one)
	if (st.active and st.zones[st.index].get("kind", "") != "activate") or _still > 1.5: _news_t = t; return
	for b in get_tree().get_nodes_in_group("bots"):
		if is_instance_valid(b) and not b.get("dead") and (b as Node3D).global_position.distance_to(pp) < 35.0: _news_t = t; return
	if t - _news_t < LULL or t - _lull_t < LULL_REST: return
	var life = dodger.get("life")
	if life == null or not life._ok(): return
	_lull_t = t; _news_t = t
	var ob: Vector3 = life._objective()
	if ob != Vector3.INF and ob.distance_to(pp) > 25.0:
		life.poi = ob; life.poi_on = true; life.hold_t = 2.4
		life.react("point"); stats.lull_point += 1
		return
	var best := Vector3.INF
	for s in (banter.SPOTS.values() if banter else []):
		var sp: Vector3 = (s[0] as Vector3) + Vector3(0, 3.0, 0)
		if sp.distance_to(pp) < 40.0 and (best == Vector3.INF or sp.distance_to(pp) < best.distance_to(pp)): best = sp
	if best == Vector3.INF: return
	life.poi = best; life.poi_on = true; life.hold_t = 2.4
	life.react("curious"); stats.lull_look += 1

func _exit_tree() -> void:
	if OS.get_cmdline_user_args().has("--flow432-log"): print("[flow432] ", stats)
