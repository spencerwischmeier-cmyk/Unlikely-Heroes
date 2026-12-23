extends Node
## Runs a level's story from data. The level script defines `zones` (in play order); this script
## walks through them: entering a zone starts it, finishing it applies its effects (unlock rails,
## open gates, power movers), plays Dodger/Vesk lines and sets the next objective.
##
## Zone kinds (key "kind"):
##   ""         (default) a fight: waves of bots; cleared when every wave is down
##   "reach"    cleared as soon as the player gets inside the zone
##   "activate" hit every switch in `switches` (wrench or bolt); optional `guards` spawn at the start
##   "relay"    a shootable relay target must be destroyed
##   "boss"     the Crane Bot fight; beating it completes the level
##   "setpiece" a scripted set piece run by systems/setpieces.gd (key `piece`: drum | lift | gate; zones added or
##              converted by level/areas/w_setpieces.gd). Entering starts it; the piece calls setpiece_done(z)
##              when it is won and setpiece_reset(z) after a failure (re-entering the zone starts it again).
##              A set piece is never replayed on Continue when a later zone is already done, and it is passed
##              over if Vesk reaches the next zone without it (e.g. walks home instead of riding the lift).
##
## Zone dictionary keys (all optional except id/rect):
##   id, name, rect (Rect2 on XZ), y (floor height, default 0), objective (shown while heading there),
##   enter_lines / clear_lines (voice ids), waves (Array of {roller:int, plated:int, hornet:int, welder:int, crew:int, chief:int, patch:int, hoarder:int}),
##   unlock_rails (Array of rail indexes), open_gates (Array of gate ids, calls level.open_gate),
##   power (Array of mover ids, calls level.power), grants (Array of item ids, Game.unlock),
##   relay_pos (Vector3), boss_pos (Vector3),
##   switches (Array of {pos: Vector3, yaw: float, label: String}) for "activate",
##   guards (Array of {rect: Rect2, y: float, roller: int, hornet: int}) bots spawned when an
##     "activate" zone starts, progress_text (objective text while switching, "%d/%d" is filled in),
##   driver (String) name of a system node that runs the switches' extras (see driver()); per switch it may
##     read more keys (systems/sky_zones.gd: hold, squad, stand; zone: squads),
##   skippable (bool) this zone may be skipped if the player reaches a later `skip_to` zone first,
##   skip_to (bool) entering this zone early skips the skippable zones before it,
##   banner (String) clear banner, default "AREA CLEAR" ("" for none; reach zones default to none),
##   y_range (float) vertical tolerance for being inside (default 6),
##   first_wave_delay (float) seconds before a fight's first wave drops in (default 0.6),
##   first_wave_cue (String) voice id: when that line is queued as the fight starts (it may be one of the zone's
##     own enter_lines), the first wave waits for it to start playing (then first_wave_delay; at most 14 s),
##   objective_here (String) the objective (and banner line) once the zone has started, when the travel
##     objective ("Head out to...") no longer says what to do there,
##   breather_wave (int) a long fight's mid-point: that wave (index from 0) waits for the field to be clear (no
##     straggler overlap) and then breather_delay seconds (default 4.0) before it drops, so the fight has a beat.
##   at / at_mirror (in a wave or squad) drop marks: Vector2 offsets from the zone's centre where its bots drop in, in
##     spawn order (roller, plated, hornet, welder, crew, chief, patch, hoarder); a mark that is too close to Vesk or
##     has no floor falls back to an ordinary spot. at_mirror: the marks' x is mirrored when Vesk is nearer them
##     than their mirror image (so a wave set up at one end of a pier comes from the end he isn't at),
##   guards_wait_cue (bool) an "activate" zone's guards wait for its first_wave_cue as a fight's first wave does
##     (then first_wave_delay), so they don't drop in under the arrival lines,
##   progress_texts (Array of String) per number of switches thrown so far, the progress objective for that step
##     ("%d/%d" filled in as progress_text; "" or missing: progress_text),
##   progress_last (Dictionary) switch index -> the progress objective when that switch is the last one left,
##   banner_after_clear (bool) the arrival banner waits until the zone before's clear banner has been up 2.4 s
##     (for a zone that starts the moment the one before clears, e.g. the turbines on Pier A after the docks).
## The level may define on_switch(zone_id, index, done, total) and on_zone_cleared(zone_id).
##
## Cutscenes inside the level (systems/cutscenes.gd): CUT_AFTER plays one when a zone is cleared
## (instead of its clear_lines), and the "boss" zone opens with the "crane_intro" cutscene, which
## calls drop_boss() at its dramatic moment (story drops it itself if the cutscene was skipped).

const CraneBot := preload("res://scripts/cranebot.gd")
const CraneSpec := preload("res://scripts/chars/crane_spec.gd")
const Relay := preload("res://scripts/relay.gd")
const Switch := preload("res://scripts/level/switch_target.gd")
const F411 := preload("res://scripts/level/fightbeat411/fightbeat411.gd")   # fightbeat411: fight start/end beats
const O1023 := preload("res://scripts/level/o1023/o1023.gd")   # o1023: a wave's bots one a tick (`--no-o1023`)
const G38Curve := preload("res://scripts/level/difficulty_curve.gd")   # gentle38: per-level difficulty curve (`--no-gentle38`)

var zones: Array = []
var index := -1          # zone currently being fought / headed to
var active := false      # a fight is running in zones[index]
var wave := 0
var alive: Array = []
var due: Array[Callable] = []     # o1023: the rest of a wave, one bot a tick
var wave_delay := 0.0
var wave_age := 0.0
var wave_size := 0
var no_overlap := OS.get_cmdline_user_args().has("--no-wave-overlap")
var no_pacing := OS.get_cmdline_user_args().has("--no-wave-pacing")
var _s152_off := OS.get_cmdline_user_args().has("--no-story152")   # story152: checkpoint / Continue story fixes (level/story152/story152_test.gd lists them)
var no_unstick := OS.get_cmdline_user_args().has("--no-unstick")     # spawn spots: every try floor-checked (systems/unstick.gd)
var cue_wait := -1.0     # > 0: the first wave waits for its first_wave_cue line (seconds left at most)
var breathed := false    # the zone's breather_wave pause has started (polish scripts poll it for their line)
var guards_due: Array = []   # an activate zone's guards, waiting for its first_wave_cue (guards_wait_cue)
var _clear_banner_at := -9.0 # when the last clear banner went up (seconds; banner_after_clear)
var boss: Node3D
var relay: Node3D
var switches: Array = []
var switched := 0
var finished := false
var debug_auto := false  # --story-auto: throws switches / clears fights by itself (flow test)
var debug_t := 0.0
var debug_said := -1   # --story-auto: the last zone index it printed
var boss_pos := Vector3.ZERO
var boss_dropped := false
var boss_zone: Dictionary = {}

## zone id -> cutscene played when it clears (turbines: "shift", scene_shift.gd; mast: "broadcast").
## `--no-cut-<id>` turns one off (the zone's clear_lines play instead).
const CUT_AFTER := {"turbines": "shift", "mast": "broadcast"}

func _cuts_on() -> bool:
	if OS.get_cmdline_user_args().has("--no-cutscenes"): return false
	# a test that turned the cutscenes off itself (fund-test, dodger-test, rails31's qa tests) counts the same
	var cs: Node = Game.main.get_node_or_null("Cutscenes") if Game.main else null
	if cs and cs.get("start_args") is Dictionary and (cs.start_args as Dictionary).has("no-cutscenes"): return false
	return Game.main.has_method("has_cutscenes") and Game.main.has_cutscenes()

## Play a cutscene and wait for it to finish.
func play_cutscene(id: String) -> void:
	if not _cuts_on(): return
	var cs: Node = Game.main.get_node_or_null("Cutscenes")
	while cs and cs.get("playing") != "":
		await Game.cutscene_finished
	Game.cutscene_started.emit(id)
	while true:
		var done: String = await Game.cutscene_finished
		if done == id: break

func start() -> void:
	zones = Game.level.zones
	G38Curve.apply_zones(zones)     # gentle38: the level's curve table trims waves / sets first-wave delays
	if OS.get_cmdline_user_args().has("--g38-dump"): G38Curve.dump(zones)
	debug_auto = OS.get_cmdline_user_args().has("--story-auto")
	if O1023.ON: O1023.warm(self)
	# --story-from=<zone id>: debug start, every zone before it counts as done (use with --at=<spot>)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--story-from="):
			if preload("res://scripts/level/fix500/fix500.gd").bad_zone(self, zones, a.substr(13)): return
			for z in zones:
				if z.id == a.substr(13): break
				(Game.data.completed as Dictionary)["%s:%s" % [Game.data.level, z.id]] = true
	Game.cutscene_started.emit("intro")
	if Game.main.has_method("has_cutscenes") and Game.main.has_cutscenes():
		await Game.cutscene_finished
	_resume()
	_advance()

## Continue: zones already finished in the save are passed over silently (their rails, gates and
## power come back on) so the story picks up where the player left off. The boss is never skipped.
func _resume() -> void:
	var done: Array = []
	while index + 1 < zones.size():
		var z: Dictionary = zones[index + 1]
		if z.get("kind", "") == "boss" or not (Game.is_complete(z.id) or _setpiece_passed(index + 1)): break
		index += 1
		_apply_effects(z, true); done.append(z.id)
	if not done.is_empty(): Game.progress_restored.emit(done)
	if index >= 0: print("[story] resumed after zone %d (%s)" % [index, zones[index].id])

## a set piece that an old save already went past (a later zone is done): not replayed on Continue
func _setpiece_passed(i: int) -> bool:
	if zones[i].get("kind", "") != "setpiece": return false
	for j in range(i + 1, zones.size()):
		if zones[j].get("kind", "") != "boss" and Game.is_complete(zones[j].id): return true
	return false

func _setpieces() -> Node:
	return Game.main.get_node_or_null("Setpieces") if Game.main else null

## systems/setpieces.gd: the running set piece was won / failed (it starts again when Vesk re-enters the zone)
func setpiece_done(z: Dictionary) -> void:
	if active and index < zones.size() and zones[index] == z: _clear(z)

func setpiece_reset(z: Dictionary) -> void:
	if active and index < zones.size() and zones[index] == z: active = false

func _now() -> float:
	return preload("res://scripts/level/f973/f973.gd").sec()

func current_id() -> String:
	return zones[index].id if index >= 0 and index < zones.size() else ""

func _advance() -> void:
	index += 1; active = false; wave = 0
	if index >= zones.size(): return
	var z: Dictionary = zones[index]
	Game.objective_set.emit(z.id, z.get("objective", "Explore"))

func _inside(z: Dictionary, p: Vector3) -> bool:
	var r: Rect2 = z.rect
	return r.has_point(Vector2(p.x, p.z)) and absf(p.y - z.get("y", 0.0)) < z.get("y_range", 6.0)

func _physics_process(dt: float) -> void:
	if finished or index < 0 or index >= zones.size() or Game.player == null: return
	var z: Dictionary = zones[index]
	var p: Vector3 = Game.player.global_position
	if debug_auto: _debug_step(dt, z)
	_check_skip(p)
	z = zones[index] if index < zones.size() else {}
	if z.is_empty(): return
	if not active:
		if _inside(z, p):
			if not (preload("res://scripts/level/stack219/stack219.gd").hold(z) or preload("res://scripts/level/jobs495/jobs495.gd").hold(z)): _begin(z)   # stack219: wait out the last zone's talk (capped)
		elif z.get("kind", "") == "setpiece" and index + 1 < zones.size() and _inside(zones[index + 1], p):
			if not _s152_off: _apply_effects(z, true)     # story152: its gate / rails / power still come on (the yard gate's west gate stayed shut)
			Game.complete(z.id); _advance()      # went round the set piece: on with the story
		return
	# fight in progress
	alive = alive.filter(func(b): return is_instance_valid(b) and not b.dead)
	if not due.is_empty(): (due.pop_front() as Callable).call()
	var kind: String = z.get("kind", "")
	if kind == "activate" and not guards_due.is_empty():
		if cue_wait > 0.0: cue_wait -= dt
		else:
			wave_delay -= dt
			if wave_delay <= 0.0:
				for g in guards_due: _spawn_in(g.rect, g.get("y", 0.0), g)
				guards_due.clear()
	if kind == "relay" or kind == "boss" or kind == "activate" or kind == "setpiece": return
	var waves: Array = z.get("waves", [])
	wave_age += dt
	# the next wave rolls in while the last straggler of a big wave is still up, so a fight flows
	# instead of stopping dead between waves (never for the final clear, which needs everyone down)
	var hold := wave == int(z.get("breather_wave", -1)) and wave > 0 and not no_pacing
	if not due.is_empty(): return      # the wave is still arriving
	var straggler := alive.size() == 1 and wave < waves.size() and wave_age > 4.0 and wave_size >= 3 and not no_overlap and not hold
	if cue_wait > 0.0 and wave == 0:
		cue_wait -= dt
		return
	if alive.is_empty() or straggler:
		if hold and not breathed:
			breathed = true; wave_delay = float(z.get("breather_delay", 4.0))
		if wave >= waves.size() and alive.is_empty() and F411.ON:   # fightbeat411: the final clear follows the last kill (no leftover wave gap)
			if F411.final_ready(dt): _clear(z)
			return
		wave_delay -= dt
		if wave_delay > 0.0: return
		if wave < waves.size():
			_spawn_wave(z, waves[wave]); wave += 1; wave_age = 0.0
			var w: Dictionary = waves[wave - 1]
			wave_size = int(w.get("roller", 0)) + int(w.get("plated", 0)) + int(w.get("hornet", 0)) + int(w.get("welder", 0)) + int(w.get("patch", 0)) + int(w.get("hoarder", 0)) + int(w.get("chief", 0)) + int(w.get("crew", 0)) * 3
			# pacing: a big wave earns a longer breather before the next one (a small one keeps the pressure on)
			wave_delay = 1.2 if no_pacing else clampf(0.7 + 0.3 * wave_size, 0.9, 2.4)
			wave_delay += G38Curve.pace()   # gentle38: a gentler zone gives a longer beat between waves
		elif alive.is_empty():
			_clear(z)

## Reaching a later `skip_to` zone early skips the skippable zones in between (alternate routes).
func _check_skip(p: Vector3) -> void:
	for j in range(index + 1, zones.size()):
		var zj: Dictionary = zones[j]
		if not zj.get("skip_to", false) or not _inside(zj, p): continue
		for k in range(index, j):
			if not zones[k].get("skippable", false): return
		for k in range(index, j):
			_apply_effects(zones[k]); Game.complete(zones[k].id)
		for b in alive: if is_instance_valid(b) and not b.dead: b.die(true)
		alive.clear(); due.clear()
		index = j - 1
		_advance()
		return

func _begin(z: Dictionary) -> void:
	_debug_say(z)
	active = true; wave_delay = float(z.get("first_wave_delay", 0.6)); wave_age = 0.0; wave_size = 0
	cue_wait = -1.0; breathed = false; guards_due.clear(); due.clear(); F411.reset()
	Game.zone_entered.emit(z.id)
	var cut_lines: bool = z.get("kind", "") == "boss" and _cuts_on()
	if not cut_lines:
		for l in z.get("enter_lines", []): Game.say(l)
	# checked after the zone's own lines are queued, so a cue can be one of them (it waits behind earlier talk)
	var cue: String = z.get("first_wave_cue", "")
	if cue != "" and not cut_lines: _arrival_first(z, cue)
	if cue != "" and Snd.voice_queue.has(cue):   # only when the line is on its way (not on Continue)
		cue_wait = 14.0
		var on_line := func(id, _sp, _t): if id == cue: cue_wait = -1.0
		Snd.line_started.connect(on_line)
		get_tree().create_timer(15.0, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(func(): if Snd.line_started.is_connected(on_line): Snd.line_started.disconnect(on_line))
	var here: String = z.get("objective_here", "")
	if here != "": Game.objective_set.emit(z.id, here)
	if z.has("name") and not cut_lines:
		var sub: String = here if here != "" else z.get("objective", "")
		var wait := _clear_banner_at + 2.4 - _now() if z.get("banner_after_clear", false) else 0.0
		if wait > 0.05:
			get_tree().create_timer(wait, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(func(): if active and current_id() == z.id: Game.hud.show_banner(z.name, sub))
		else: Game.hud.show_banner(z.name, sub)
	match z.get("kind", ""):
		"reach":
			_clear(z)
		"activate":
			switches.clear(); switched = 0
			var list: Array = z.get("switches", [])
			for i in list.size():
				var s: Dictionary = list[i]
				var sw: Node3D = Switch.new(); sw.label_text = s.get("label", "")
				Game.main.add_child(sw); sw.global_position = s.pos; sw.rotation.y = s.get("yaw", 0.0)
				sw.set_meta("index", i)
				sw.activated.connect(func(n): _switched(z, n))
				switches.append(sw)
			if cue_wait > 0.0 and z.get("guards_wait_cue", false): guards_due = (z.get("guards", []) as Array).duplicate()
			else:
				for g in z.get("guards", []):
					_spawn_in(g.rect, g.get("y", 0.0), g)
			var d := driver(z)
			if d and d.has_method("begin"): d.begin(z)
			_progress(z)
			if list.is_empty(): _clear(z)
		"setpiece":
			var sp := _setpieces()
			if sp and sp.has_method("begin"): sp.begin(z)
			else: _clear(z)
		"relay":
			relay = Relay.new(); Game.main.add_child(relay); relay.global_position = z.relay_pos
			relay.destroyed.connect(func(): _clear(z))
			Game.boss_started.emit("SIGNAL RELAY")
		"boss":
			boss = CraneBot.new(); boss.combat = Game.combat; boss.player = Game.player
			# (boss33: a zone may name its Crane Bot spec, e.g. boss_spec = "mk2" for the level 12 rematch; level 1 sets none)
			if z.has("boss_spec"): boss.spec = CraneSpec.apply_flags(CraneSpec.by_id(String(z.boss_spec)))
			boss.spawn_roller = func(p: Vector3): alive.append(Game.main.spawn_bot("roller", p, z.rect))
			Game.main.add_child(boss)
			boss_pos = z.boss_pos; boss_zone = z; boss_dropped = false
			boss.half.connect(func(): Game.say("boss_half", true))
			boss.dead_at.connect(func(p: Vector3): _boss_down(z, p))
			_boss_intro(z)

## (flow34) arrival lines first: a fight that waits for one of its own arrival lines (first_wave_cue) used to wait
## behind whatever talk was already queued (the Relay Pylon: the mast climb's lines, the gust warning and banter, ~20 s,
## so the fight started on its 14 s cap with "Relay pylon! ..." still to come, and the lines ran 11-20 s late). When
## more than ARRIVAL_AHEAD s of talk is ahead of them, the zone's own arrival lines move to the front of the queue
## (in order; nothing is dropped, the older lines follow). `--no-f34-arrival` (or `--no-flow34`) turns it off.
const ARRIVAL_AHEAD := 8.0
var _arrival_on := not (OS.get_cmdline_user_args().has("--no-f34-arrival") or OS.get_cmdline_user_args().has("--no-flow34"))
func _arrival_first(z: Dictionary, cue: String) -> void:
	var mine: Array = (z.get("enter_lines", []) as Array).filter(func(l): return Snd.voice_queue.has(l))
	if not _arrival_on or not mine.has(cue): return
	var ahead := 0.0
	for id in Snd.voice_queue:
		if mine.has(id): break
		var path := Snd.vpath(id)
		if ResourceLoader.exists(path): ahead += (load(path) as AudioStream).get_length()
	if ahead <= ARRIVAL_AHEAD: return
	var rest: Array = Snd.voice_queue.filter(func(l): return not mine.has(l))
	Snd.voice_queue.assign(mine + rest)
	if debug_auto or OS.get_cmdline_user_args().has("--flow-log"): print("[flow34] %s: arrival lines moved ahead of %.1f s of talk" % [z.id, ahead])

## The Crane Bot intro cutscene (it drops the boss in itself), then the fight.
func _boss_intro(z: Dictionary) -> void:
	preload("res://scripts/level/areas/zz_fix65.gd").drop_stale(z)
	if _cuts_on():
		Snd.music("cutscene", 1.0)
		await play_cutscene("crane_intro")
	drop_boss()
	if z.has("name"): Game.hud.show_banner(z.name, z.get("objective", ""))
	Game.boss_started.emit("CRANE BOT")
	Snd.music("boss", 1.0)

## Spawn the Crane Bot onto its mark (it falls out of the sky). Safe to call twice.
func drop_boss() -> void:
	if boss_dropped or not is_instance_valid(boss): return
	boss_dropped = true
	boss.spawn(boss_pos, boss_zone.rect)

func _progress(z: Dictionary) -> void:
	var total: int = z.get("switches", []).size()
	if total <= 1: return
	var txt: String = z.get("progress_text", z.get("objective", "") + " (%d/%d)")
	var steps: Array = z.get("progress_texts", [])
	if switched < steps.size() and str(steps[switched]) != "": txt = steps[switched]
	var last: Dictionary = z.get("progress_last", {})
	if total - switched == 1 and not last.is_empty():
		for sw in switches:
			if is_instance_valid(sw) and not sw.dead and last.has(int(sw.get_meta("index"))): txt = last[int(sw.get_meta("index"))]
	Game.objective_set.emit(z.id, txt % [switched, total])

## The zone's `driver` system (a node under Main, e.g. "SkyZones", systems/sky_zones.gd) runs its switches'
## extras: begin(z) when the zone starts, thrown(z, sw) -> true when it takes the switch over (a spin-up) and
## calls switch_done(z, sw) itself once the switch has finished.
func driver(z: Dictionary) -> Node:
	var id: String = z.get("driver", "")
	if id == "" or Game.main == null: return null
	var d: Node = Game.main.get_node_or_null(id)
	return d if d and d.has_method("thrown") and not d.get("off") else null

func _switched(z: Dictionary, sw: Node3D) -> void:
	if not active or zones[index] != z: return
	var d := driver(z)
	if d and d.thrown(z, sw): return
	switch_done(z, sw)

func switch_done(z: Dictionary, sw: Node3D) -> void:
	if not active or zones[index] != z: return
	switched += 1
	var total: int = z.get("switches", []).size()
	if Game.level.has_method("on_switch"): Game.level.on_switch(z.id, int(sw.get_meta("index")), switched, total)
	_progress(z)
	if switched >= total: _clear(z)

func _spawn_in(r: Rect2, y: float, w: Dictionary) -> void:
	var n := 0
	var base := randf() * TAU
	var at := _drop_marks(r, w)
	for kind in ["roller", "plated", "hornet", "welder", "crew", "chief", "patch", "hoarder"]:
		for i in int(w.get(kind, 0)):
			var one := _spawn_one.bind(kind, r, y, at[n] if n < at.size() else Vector2.INF, base + TAU * float(n) / 5.0)
			if n == 0 or not O1023.ON: one.call()
			else: due.append(one)
			n += 1

## One bot of a wave, on its drop mark `o` (INF: it has none) or else round the ring at angle `a`.
func _spawn_one(kind: String, r: Rect2, y: float, o: Vector2, a: float) -> void:
	var spot := _mark_spot(r, y, o) if o != Vector2.INF else Vector3.INF
	if spot == Vector3.INF: spot = _spawn_spot(r, y, a)
	spot = preload("res://scripts/level/arrive384/arrive384.gd").spot(spot, r)   # arrive384: a wave bot never lands right beside Vesk
	alive.append(Game.main.spawn_bot(kind, spot, r))

## A wave's `at` drop marks (offsets from the zone's centre, in spawn order; x mirrored with `at_mirror` when Vesk
## stands nearer the marks than their mirror image, so they stay at the far end from him). [] without `at`.
func _drop_marks(r: Rect2, w: Dictionary) -> Array:
	var at: Array = w.get("at", [])
	if at.is_empty() or Game.player == null: return at
	if not w.get("at_mirror", false): return at
	var c := r.get_center()
	var pp := Vector2(Game.player.global_position.x, Game.player.global_position.z)
	var d0 := 0.0; var d1 := 0.0
	for o: Vector2 in at:
		d0 += (c + o).distance_to(pp); d1 += (c + Vector2(-o.x, o.y)).distance_to(pp)
	if d0 >= d1: return at
	return at.map(func(o: Vector2): return Vector2(-o.x, o.y))

## A drop mark as a spot: the mark or a step round it with open floor, not within 6 m of Vesk (INF: none, the
## bot takes an ordinary spot instead).
func _mark_spot(r: Rect2, y: float, o: Vector2) -> Vector3:
	var c := r.get_center() + o
	var pp := Vector2(Game.player.global_position.x, Game.player.global_position.z) if Game.player else Vector2.INF
	for k in 6:
		var q := c + (Vector2.ZERO if k == 0 else Vector2.from_angle(randf() * TAU) * randf_range(0.6, 1.6))
		q = q.clamp(r.position + Vector2(1.5, 1.5), r.end - Vector2(1.5, 1.5))
		if q.distance_to(pp) < 6.0: continue
		if _floor_at(Vector3(q.x, y, q.y)): return Vector3(q.x, y, q.y)
	return Vector3.INF

## A drop-in spot in the zone: never right on top of Vesk, and where possible somewhere he is facing,
## so bots arrive in view instead of behind him.
func _spawn_spot(r: Rect2, y: float, a: float) -> Vector3:
	var rad := minf(r.size.x, r.size.y) * 0.3
	var c := r.get_center() + Vector2(cos(a), sin(a)) * rad
	var p: Node3D = Game.player
	if p == null or Game.cam == null: return Vector3(c.x, y, c.y)
	var pp := Vector2(p.global_position.x, p.global_position.z)
	var fwd: Vector3 = Game.cam.forward()
	var best := c
	var best_s := -INF
	# (unstick: the first try is floor-checked too, and a few more are tried if none of the first eight is
	# open floor; it used to drop bots on a container roof or into a gap now and then. `--no-unstick`: as before)
	var tries := 8 if no_unstick else 16
	for k in tries:
		if k >= 8 and best_s > -INF: break
		var aa := a + randf_range(-0.9, 0.9) * (1.0 if k < 8 else 2.5) if k > 0 else a
		var rr := rad * (randf_range(0.6, 1.2) if k > 0 else 1.0)
		var q := r.get_center() + Vector2(cos(aa), sin(aa)) * rr
		q = q.clamp(r.position + Vector2(1.5, 1.5), r.end - Vector2(1.5, 1.5))
		var d := q - pp
		var dist := d.length()
		var s := -absf(dist - 11.0) * 0.3 + (d.normalized().dot(Vector2(fwd.x, fwd.z)) * 2.0 if dist > 0.1 else -9.0)
		if dist < 6.0: s -= 10.0
		if (k > 0 or not no_unstick) and not _floor_at(Vector3(q.x, y, q.y)): continue
		if s > best_s: best_s = s; best = q
	return Vector3(best.x, y, best.y)

## True when there is open floor at about height `p.y` under `p` (not a roof, a pit or a wall).
func _floor_at(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 7.0, 0), p - Vector3(0, 1.5, 0)); q.collision_mask = 1
	var hit := Game.main.get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and absf(hit.position.y - p.y) < 0.8 and hit.normal.y > 0.8

func _spawn_wave(z: Dictionary, w: Dictionary) -> void:
	_spawn_in(z.rect, z.get("y", 0.0), w)
	if wave == 0 and randf() < 0.6: Snd.bark("dodger", "spawn")
	# a long fight calls its last wave, so the player knows the end is in sight
	var n: int = z.get("waves", []).size()
	if not no_pacing and n >= 3 and wave == n - 1 and Game.hud and Game.hud.has_method("toast_small"):
		Game.hud.toast_small("FINAL WAVE", Color(1, 0.7, 0.35))
	if not no_pacing and n >= 3 and wave == n - 1 and Snd.director and Snd.director.has_method("final_wave"): Snd.director.final_wave()

## Unlocks, gates, power and grants of a zone (also applied when a zone is skipped).
func _apply_effects(z: Dictionary, quiet := false) -> void:
	for i in z.get("unlock_rails", []):
		Game.level.set_rail_locked(i, false)
		if not quiet: Snd.play("rail_unlock", -2)
	for g in z.get("open_gates", []): if Game.level.has_method("open_gate") and not (quiet and preload("res://scripts/level/gate421/gate421.gd").open_quiet(Game.level, g)): Game.level.open_gate(g)   # gate421: no chime/ring on Continue
	for m in z.get("power", []): if Game.level.has_method("power") and not (quiet and preload("res://scripts/level/gate421/gate421.gd").power_quiet(Game.level, m)): Game.level.power(m)
	for it in z.get("grants", []): Game.unlock(it)
	if Game.level.has_method("on_zone_cleared"): Game.level.on_zone_cleared(z.id)

func _clear(z: Dictionary) -> void:
	if not active: return
	active = false
	switches.clear(); guards_due.clear()
	Game.complete(z.id); Game.zone_cleared.emit(z.id)
	if OS.get_cmdline_user_args().has("--reward-log"): print("[reward] zone %s cleared, wallet %d" % [z.id, Game.nuts()])
	_apply_effects(z)
	if CUT_AFTER.has(z.id) and _cuts_on() and not OS.get_cmdline_user_args().has("--no-cut-" + CUT_AFTER[z.id]):
		play_cutscene(CUT_AFTER[z.id])
	else:
		var ld := F411.clear_line_delay()     # fightbeat411: the clear line follows the clear sting
		if ld > 0.0 and not (z.get("clear_lines", []) as Array).is_empty() and z.get("kind", "") == "":
			var lines: Array = z.get("clear_lines", [])
			preload("res://scripts/level/story495/story495.gd").clear_due(ld)   # story495: the next zone and the story beats wait for this talk
			get_tree().create_timer(ld, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(func(): for l in lines: Game.say(l))
		else:
			for l in z.get("clear_lines", []): Game.say(l)
	if z.get("kind", "") == "relay": Game.boss_defeated.emit("SIGNAL RELAY")
	var banner: String = z.get("banner", "" if z.get("kind", "") == "reach" else "AREA CLEAR")
	if banner != "": Game.hud.show_banner(banner, z.get("name", ""), Color(0.5, 1, 0.6)); _clear_banner_at = _now()
	Game.save()
	_advance()

func _boss_down(z: Dictionary, p: Vector3) -> void:
	Game.boss_defeated.emit("CRANE BOT")
	Game.combat.drop_nuts(p, 30); Game.combat.drop_cell(p)
	for b in alive: if is_instance_valid(b) and not b.dead: b.die(true)
	due.clear()
	Snd.music("skyharbor", 2.0); Snd.play("victory_sting", 0, 0.0, 0.0)
	Game.hud.show_banner("CRANE BOT SCRAPPED", "", Color(1, 0.85, 0.3))
	active = false; finished = true
	Game.complete(z.id); Game.zone_cleared.emit(z.id)
	if not _s152_off: Game.save()     # story152: the Crane Bot being down was never written to the save
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 4.0): return
	Game.level_complete.emit(Game.data.level)
	Game.cutscene_started.emit("outro")

## --story-auto: print each zone once. Also called from _begin(), since a zone that shares its area with the one
## before (junkyard / dodger_launch, docks / turbines) starts the moment Vesk is already standing in it.
func _debug_say(z: Dictionary) -> void:
	if not debug_auto or debug_said == index: return
	debug_said = index
	var kind: String = z.get("kind", "")
	print("[story-auto] zone %d %s (%s): %s" % [index, z.id, kind if kind != "" else "fight", z.get("objective", "")])

## t800, `--story-auto-end=<s>`: the flow test quits by itself s game seconds after it reaches the boss arena (exit 0),
## so a test run no longer waits for its time limit there, and one that never arrives can be told from one that did.
func _debug_end() -> void:
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--story-auto-end="): continue
		var tree := get_tree()
		tree.create_timer(float(a.get_slice("=", 1))).timeout.connect(func() -> void: print("[story-auto] done"); tree.quit(0))

## Flow test (--story-auto): teleports the player into each zone, then throws its switches or
## destroys its bots, printing each step. Stops at the boss.
func _debug_step(dt: float, z: Dictionary) -> void:
	if Game.input_locked: return   # a cutscene is playing: wait for it, as a player would
	var sb: Node = Game.main.get_node_or_null("StoryBeats") if Game.main else null
	if sb and sb.get("busy"): return   # a story beat is talking (systems/story_beats.gd): let it finish
	debug_t -= dt
	if debug_t > 0.0: return
	debug_t = 0.5
	var kind: String = z.get("kind", "")
	if not active:
		var c: Vector2 = z.rect.get_center()
		_debug_say(z)
		if kind == "boss": debug_auto = false; print("[story-auto] teleporting into the boss arena, auto off")
		if kind == "boss": _debug_end()
		Game.player.global_position = Vector3(c.x, z.get("y", 0.0) + 0.3, c.y); Game.player.velocity = Vector3.ZERO
		return
	match kind:
		"setpiece":
			var sp := _setpieces()
			if sp and sp.has_method("debug_finish"): sp.debug_finish(z)
			else: _clear(z)
		"activate":
			for sw in switches: if is_instance_valid(sw) and not sw.dead: sw.damage(1.0, sw.center(), Vector3.ZERO); return
		"":
			# --auto-drops: the bots drop their sprockets as if Vesk had beaten them (economy measurements)
			var drops := OS.get_cmdline_user_args().has("--auto-drops")
			for b in alive: if is_instance_valid(b) and not b.dead: b.die(not drops)
