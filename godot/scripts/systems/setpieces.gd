extends Node
## Story set pieces: short scripted moments on the story path that build the tension toward the Crane Bot.
## Each one runs inside a story zone of kind "setpiece" (story.gd calls begin(z); layout and zones come from
## scripts/level/areas/w_setpieces.gd through the level's "setpieces" meta). Only the existing moves and
## weapons are needed, every rule is shown on a small HUD card, and a failure restarts the piece on the spot.
##   drum  RUNAWAY DRUM   Freight Gangway: Grudd's crew drops a giant cable drum behind Vesk (a short camera
##                        look back). Outrun it to Pier A; it bounces over the clutter and bursts on the
##                        barricade. Caught: knocked flat (1 hull) and back to the gangway start. The drum keeps
##                        pace just under a full run when it is close, so a player who keeps running always gets
##                        away; stopping, turning back or snagging on clutter is what gets you caught.
##   lift  TOW LINE       the cargo lift ride home: halfway out a Grudd tow barge grapples the lift and hauls it
##                        sideways while Tin Hornets harass. Break the two grapple claws on the lift and the
##                        winch lock on the barge (wrench or blaster) before the tow clock runs out; then the
##                        chain snaps, the barge drifts off smoking and the ride goes on. Clock out: the barge
##                        drags the lift back to Pier C and it starts again.
##   gate  HOLD THE GATE  the Crane Yard gate island: Dodger cuts the jammed west gate lock while Vesk keeps the
##                        work crews east of a painted line. The cut only advances while no bot is over the
##                        line; the yard shakes as something big paces behind the wall. When the lock goes, its
##                        surge knocks out whatever is left. Downed: start again.
## Flags: `--no-setpieces` (w_setpieces.gd adds nothing and this node idles), `--no-setpiece-drum|lift|gate`,
## `--no-setpiece-cams` (no camera looks), `--setpiece-log`, `--setpiece-test[=drum,drum_fail,lift,lift_fail,
## gate,gate_stall]` drives each piece headless and prints PASS/FAIL, then quits (use with --no-title).
## `--setpiece-shot=<drum|lift|gate>:<out.png>` stages a piece mid-action, saves a screenshot and quits.

const P506 := preload("res://scripts/level/piece506/piece506.gd")
const R323 := preload("res://scripts/level/respawn323/respawn323.gd")
const HD := preload("res://scripts/ui/hud_draw.gd")
const A497 := preload("res://scripts/level/a11y497/a11y497.gd")   # a11y497: LARGE text grows this too
const M := preload("res://scripts/mats.gd")
const GOLD := Color(1.0, 0.82, 0.3)
const GREEN := Color(0.55, 1.0, 0.55)
const RED := Color(1.0, 0.42, 0.3)
const CYAN := Color(0.45, 0.95, 1.0)

const DRUM_R := 1.9          # drum radius (m); it is as wide as the gangway
const DRUM_W := 6.6
const DRUM_VMAX := 12.0
const RIDE_T := 15.0          # the cargo lift's trip (half its 30 s cycle)
const R496 := preload("res://scripts/level/ride496/ride496.gd")   # `--no-ride496`
const R495 := preload("res://scripts/level/ride495/ride495.gd")   # `--no-ride495`
const U_HOOK := 0.42          # how far out the barge grapples the lift
const DRAG_MAX := 6.0         # how far the barge hauls the lift off its line before the clock runs out
const BARGE_D := 11.0         # barge stand-off from the lift
const GATE_R := 1.2

var off := false
var log_on := OS.get_cmdline_user_args().has("--setpiece-log")
var cams_on := not OS.get_cmdline_user_args().has("--no-setpiece-cams")
var lay: Dictionary = {}
var run: Dictionary = {}       # the running piece: { id, zone, phase, t, ... }
var tries := {}                # piece -> failed attempts so far (the camera look plays on the first try only)
var resets := 0
var towed_count := 0          # tow-line clock run-outs (tests)
var result: Dictionary = {}
var self_tp := false

var ui: CanvasLayer
var card: Control
var head: Font
var body: Font
var mats := {}
var meshes := {}

# camera look
var beat: Dictionary = {}
var beat_cam: Camera3D

# lift
var lift_m: Dictionary = {}
var parked := false

# test
var test_on := false
var test_ids: Array = []

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	off = Game.level == null or not Game.level.has_meta("setpieces")
	if off: set_physics_process(false); set_process(false); return
	lay = Game.level.get_meta("setpieces")
	for a in args:
		if a.begins_with("--setpiece-test"):
			test_on = true
			test_ids = Array(a.substr(16).split(",", false)) if a.length() > 16 else ["drum", "drum_fail", "lift", "lift_fail", "gate", "gate_stall"]
	if lay.has("lift"):
		for m in Game.level.movers: if m.id == lay.lift.id: lift_m = m
	head = HD.head_font(); body = HD.body_font()
	ui = CanvasLayer.new(); ui.layer = 5; add_child(ui)
	card = Control.new(); card.set_anchors_preset(Control.PRESET_FULL_RECT); card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.draw.connect(_draw_card); ui.add_child(card)
	Game.objective_set.connect(_on_objective)
	Game.player_respawned.connect(_on_respawn)
	process_physics_priority = -40
	if test_on: _test.call_deferred()
	for a in args: if a.begins_with("--setpiece-shot="): _shot.call_deferred(a.substr(16))

func _log(s: String) -> void:
	if log_on or test_on: print("[setpiece] ", s)

func _mat(key: String) -> Material:
	if mats.has(key): return mats[key]
	var m: Material
	match key:
		"cable": m = M.std(Color(0.62, 0.27, 0.16), 0.2, 0.75)
		"wood": m = M.wood(Color(0.8, 0.6, 0.42))
		"paint": m = M.paint(Color(0.93, 0.7, 0.18))
		"dark": m = M.std(Color(0.2, 0.22, 0.26), 0.8, 0.4)
		"hazard": m = M.hazard()
		"red_glow": m = M.glow(Color(1, 0.25, 0.15), 4.0)
		"line": m = M.glow(Color(1.0, 0.55, 0.15), 2.2)
		"chain": m = M.std(Color(0.3, 0.31, 0.33), 0.9, 0.35)
		"hull": m = M.std(Color(0.2, 0.19, 0.2), 0.6, 0.55)
	mats[key] = m
	return m

func _mesh_box(size: Vector3) -> BoxMesh:
	var k := "box%s" % size
	if not meshes.has(k): var b := BoxMesh.new(); b.size = size; meshes[k] = b
	return meshes[k]

func _mesh_cyl(r: float, h: float, seg := 24) -> CylinderMesh:
	var k := "cyl%.2f_%.2f_%d" % [r, h, seg]
	if not meshes.has(k): var c := CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r; c.height = h; c.radial_segments = seg; meshes[k] = c
	return meshes[k]

func _mi(mesh: Mesh, mat: Material, pos: Vector3, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = mat; mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi); return mi

func _say(id: String, interrupt := false) -> void:
	if ResourceLoader.exists(Snd.vpath(id)): Game.say(id, interrupt)

func _diff() -> int:
	return clampi(Game.difficulty, 0, 2)

# ---------------------------------------------------------------- story hooks
func begin(z: Dictionary) -> void:
	if not run.is_empty(): _cleanup()
	var id: String = z.get("piece", "")
	run = { id = id, zone = z, phase = "intro", t = 0.0, try = int(tries.get(id, 0)) }
	_log("%s begins (try %d)" % [id, run.try + 1])
	match id:
		"drum": _drum_begin()
		"lift": _lift_begin()
		"gate": _gate_begin()
		_: _finish(true)

## --story-auto: the flow test skips the piece (it is driven for real by --setpiece-test)
func debug_finish(z: Dictionary) -> void:
	if run.is_empty() or run.zone != z: return
	_log("%s skipped by --story-auto" % run.id)
	_finish(true)

func running() -> bool:
	return not run.is_empty()

func _finish(won: bool) -> void:
	if run.is_empty(): return
	var z: Dictionary = run.zone
	var id: String = run.id
	_cleanup()
	run = {}
	if won:
		tries.erase(id)
		if Game.story: Game.story.setpiece_done(z)
	else:
		tries[id] = int(tries.get(id, 0)) + 1; resets += 1
		if Game.story: Game.story.setpiece_reset(z)
	_log("%s %s" % [id, "won" if won else "reset"])

func _cleanup() -> void:
	_end_beat()
	match run.get("id", ""):
		"drum": if is_instance_valid(run.get("drum")): run.drum.queue_free()
		"lift": _lift_cleanup()
		"gate": _gate_cleanup()
	Snd.loop("weld_bead_run", false)

func _on_objective(id: String, _text: String) -> void:
	if lift_m.is_empty(): return
	if id == "sp_lift": _park_lift(true)
	elif parked and run.get("id", "") != "lift": _park_lift(false)

func _on_respawn(_p: Vector3) -> void:
	if self_tp or run.is_empty(): return
	_log("%s: Vesk went down / fell, resetting (at %s)" % [run.id, Game.player.global_position])
	if run.id == "lift": _lift_home(true)
	_finish(false)

## the weld loop is one of Snd's global loops, which play on through the pause menu: hush it there
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and run.get("id", "") == "gate": Snd.loop("weld_bead_run", false)

func _physics_process(dt: float) -> void:
	if get_tree().paused: return
	_tick_beat(dt)
	if parked and run.get("id", "") != "lift" and not lift_m.is_empty():
		var bd: AnimatableBody3D = lift_m.body
		bd.position = preload("res://scripts/level/ridefeel391/ridefeel391.gd").park_step(lift_m, R496.at(lift_m), lift_m.a, 14.0, dt)   # ridefeel391: eased in and out of the park
	if result.get("t", 0.0) > 0.0:
		result.t -= dt; card.queue_redraw()
	if run.is_empty() or Game.player == null: return
	if Game.input_locked and beat.is_empty():      # a menu or a cutscene owns the screen
		if run.id == "gate": Snd.loop("weld_bead_run", false)
		return
	run.t += dt
	match run.id:
		"drum": _drum_tick(dt)
		"lift": _lift_tick(dt)
		"gate": _gate_tick(dt)
	card.queue_redraw()

# ---------------------------------------------------------------- camera look (a short in-engine beat)
## Cuts to a camera at `from` looking at `look`, drifting to `to`/`look2` over `dur` s, then back to play.
## freeze: Vesk holds still meanwhile (not on the moving lift, where he must ride along).
func _beat(from: Vector3, look: Vector3, to: Vector3, look2: Vector3, dur: float, freeze := true) -> void:
	if not cams_on or Game.main == null or preload("res://scripts/level/f886/f886.gd").scene(): return   # f886: not over a cutscene
	if beat_cam == null:
		beat_cam = Camera3D.new(); beat_cam.name = "SetpieceCam"; beat_cam.fov = 62.0; beat_cam.far = 2500.0
		Game.main.add_child(beat_cam)
	beat = { from = from, look = look, to = to, look2 = look2, dur = dur, t = 0.0, freeze = freeze }
	beat_cam.global_position = from; beat_cam.look_at(look); preload("res://scripts/level/fix498/fix498.gd").cut(beat_cam); beat_cam.make_current()
	Game.input_locked = true
	if freeze and Game.player:
		Game.player.velocity = Vector3.ZERO
		Game.player.process_mode = Node.PROCESS_MODE_DISABLED

func _tick_beat(dt: float) -> void:
	if beat.is_empty(): return
	beat.t += dt
	var u := smoothstep(0.0, 1.0, minf(beat.t / beat.dur, 1.0))
	beat_cam.global_position = (beat.from as Vector3).lerp(beat.to, u)
	var lk: Vector3 = (beat.look as Vector3).lerp(beat.look2, u)
	if beat_cam.global_position.distance_to(lk) > 0.1: beat_cam.look_at(lk)
	if beat.t >= beat.dur: _end_beat()

func _end_beat() -> void:
	if beat.is_empty(): return
	if preload("res://scripts/level/f886/f886.gd").scene(): beat = {}; return   # f886: a cutscene has the camera and Vesk now, and hands both back at its end
	if beat.freeze and Game.player: Game.player.process_mode = Node.PROCESS_MODE_INHERIT
	beat = {}
	Game.input_locked = false
	preload("res://scripts/level/seams340/seams340.gd").beat_end()   # seams340: no swoop from a far follow camera
	if Game.cam: Game.cam.camera.make_current()

func _face(yaw: float) -> void:
	var p: Node3D = Game.player
	p.set("face_yaw", yaw); Game.cam.yaw = yaw
	if Game.cam.has_method("snap"): Game.cam.snap(p)

## put Vesk at `pos` facing `yaw` (and make it his respawn point)
func _tp(pos: Vector3, yaw: float) -> void:
	var p: CharacterBody3D = Game.player
	p.set("respawn_pos", pos); p.set("respawn_yaw", yaw)
	self_tp = true; p.respawn(); self_tp = false
	p.set("respawn_yaw", NAN)

func _mark_skirmish(id: String) -> void:
	var d = Game.data.get("skirmishes", {})
	if not (d is Dictionary): d = {}
	d[id] = true; Game.data["skirmishes"] = d

func _result(title: String, sub: String, col: Color) -> void:
	result = { title = title, sub = sub, col = col, t = 3.4 }

# ================================================================ RUNAWAY DRUM
func _drum_build() -> Node3D:
	var n := Node3D.new(); n.name = "RunawayDrum"
	Game.level.add_child(n)
	var spin := Node3D.new(); spin.name = "Spin"; n.add_child(spin)
	# axis along z: the core wound with cable, two wooden flanges with painted spokes, a hazard band to show the spin
	if P506.ON: P506.drum(self, spin, DRUM_R, DRUM_W); return n      # piece506: up close (PC)
	var core := _mi(_mesh_cyl(DRUM_R * 0.78, DRUM_W - 0.7, 28), _mat("cable"), Vector3.ZERO, spin); core.rotation.x = PI / 2
	for k in 5:
		var ring := _mi(_mesh_cyl(DRUM_R * 0.8, 0.12, 28), _mat("dark"), Vector3(0, 0, -DRUM_W * 0.36 + k * DRUM_W * 0.18), spin); ring.rotation.x = PI / 2
	var band := _mi(_mesh_box(Vector3(0.5, DRUM_R * 1.62, DRUM_W - 0.8)), _mat("hazard"), Vector3.ZERO, spin)
	band.position = Vector3(0, 0, 0); band.scale = Vector3(1, 1, 1)
	for s in [-1.0, 1.0]:
		var fl := _mi(_mesh_cyl(DRUM_R, 0.3, 32), _mat("wood"), Vector3(0, 0, s * (DRUM_W * 0.5 - 0.15)), spin); fl.rotation.x = PI / 2
		for k in 3:
			var sp := _mi(_mesh_box(Vector3(0.28, DRUM_R * 1.9, 0.08)), _mat("paint"), Vector3(0, 0, s * (DRUM_W * 0.5 + 0.02)), spin)
			sp.rotation.z = k * PI / 3.0
		var hub := _mi(_mesh_cyl(0.45, 0.4, 16), _mat("red_glow"), Vector3(0, 0, s * (DRUM_W * 0.5 + 0.1)), spin); hub.rotation.x = PI / 2
	return n

## the drum's underside height at x: it hops over the clutter on the gangway instead of ploughing through it
func _drum_floor(x: float) -> float:
	var y := 0.0
	for b in lay.drum.get("bumps", []):
		var up := smoothstep(float(b[0]) - 2.2, float(b[0]) + 0.4, x)
		var down := 1.0 - smoothstep(float(b[1]) - 0.4, float(b[1]) + 2.6, x)
		y = maxf(y, float(b[2]) * minf(up, down))
	return y

func _drum_begin() -> void:
	_mark_skirmish("gangway")      # the drum replaces the gangway skirmish
	var d: Dictionary = lay.drum
	var g: Rect2 = d.rect
	var pp := Game.player.global_position
	run.drum = _drum_build()
	run.x = clampf(pp.x - 6.8, g.position.x - 9.0, g.position.x - 3.0)
	run.z = g.get_center().y
	run.v = 0.0; run.y = 22.0; run.vy = 0.0; run.landed = false; run.caught = false; run.dust_t = 0.0; run.thud_t = 0.0
	run.wait = 0.9 if run.try > 0 else 0.0
	run.drum.position = Vector3(run.x, run.y, run.z)
	Snd.at("cutscenes_drop_whoosh", Vector3(run.x, 8, run.z), -2)
	var first: bool = run.try == 0
	if first:
		_say("sp_drum_1", true)
		var land := Vector3(run.x, DRUM_R, run.z)
		_beat(pp + Vector3(6.5, 2.2, -2.6), land + Vector3(0, 1.5, 0), pp + Vector3(-3.2, 2.6, 0.6), pp + Vector3(6, 1.2, 0), 2.3)
	else:
		Snd.bark("dodger", "spawn", 0.5)

func _drum_tick(dt: float) -> void:
	var d: Dictionary = lay.drum
	var g: Rect2 = d.rect
	var drum: Node3D = run.drum
	var pl: CharacterBody3D = Game.player
	var pp := pl.global_position
	if run.wait > 0.0:
		run.wait -= dt
		return
	if drum == null or not is_instance_valid(drum): return
	# falling in
	if not run.landed:
		run.vy -= 40.0 * dt
		run.y += run.vy * dt
		if run.y <= DRUM_R:
			run.y = DRUM_R; run.landed = true
			FX.shake(1.0); FX.ring(Vector3(run.x, 0.1, run.z), Color(1, 0.7, 0.3), 2.2)
			FX.dust(Vector3(run.x, 0.2, run.z), 14, 2.2)
			Snd.at("quake_crash", drum.global_position, 0)
			run.phase = "roll"
		drum.position = Vector3(run.x, run.y, run.z)
		return
	if not beat.is_empty(): return
	if run.phase == "roll" and run.get("unfrozen", false) == false:
		run.unfrozen = true
		if run.try == 0: _face(PI / 2); _say("sp_drum_2")
	# rubber band: right behind Vesk it rolls a touch slower than his run, further back it closes in fast
	var gap: float = pp.x - (run.x + DRUM_R)
	if not run.caught and pp.x < float(lay.drum.end_x): run.min_gap = minf(run.get("min_gap", 99.0), gap)
	var vmin: float = [7.0, 7.7, 8.1][_diff()]
	var want := lerpf(vmin, DRUM_VMAX, clampf((gap - 2.0) / 6.0, 0.0, 1.0))
	if run.caught: want = 9.0
	run.v = move_toward(run.v, want, 9.0 * dt)
	run.x += run.v * dt
	var fy := _drum_floor(run.x)
	var was_y: float = run.y
	run.y = lerpf(run.y, fy + DRUM_R, 1.0 - exp(-14.0 * dt))
	if was_y - run.y > 0.02 and fy < 0.05 and run.thud_t <= 0.0 and was_y > DRUM_R + 0.6:
		run.thud_t = 0.6; FX.shake(0.6); FX.dust(Vector3(run.x, 0.2, run.z), 8, 1.6); Snd.at("impact_metal", drum.global_position, -2)
	run.thud_t -= dt
	drum.position = Vector3(run.x, run.y + absf(sin(run.x * 1.3)) * 0.06, run.z)
	(drum.get_node("Spin") as Node3D).rotation.z = -run.x / DRUM_R
	run.dust_t -= dt
	if run.dust_t <= 0.0:
		run.dust_t = 0.22
		FX.dust(Vector3(run.x - 0.4, 0.15, run.z + randf_range(-2.5, 2.5)), 3, 1.0, Vector3(-1, 1, 0), 40.0)
		Snd.at("debris" if randf() < 0.5 else "os_scrap_fall", drum.global_position, -6, 0.15, 0.0)
	# the rumble grows as it closes in
	if gap < 7.0: FX.shake(clampf((7.0 - gap) / 7.0, 0.0, 1.0) * 0.35)
	# caught: Vesk is inside the drum's footprint and below its top
	if not run.caught:
		var in_x: bool = pp.x > run.x - DRUM_R - 0.2 and pp.x < run.x + DRUM_R + 0.3
		var in_z: bool = absf(pp.z - run.z) < DRUM_W * 0.5 + 0.6
		var yb: float = run.y - DRUM_R
		var in_y: bool = pp.y < yb + DRUM_R * 2.0 - 0.25 and pp.y + 1.7 > yb
		if in_x and in_z and in_y: _drum_caught()
	if run.x + DRUM_R >= float(d.end_x): _drum_burst()

func _drum_caught() -> void:
	run.caught = true; run.caught_t = run.t
	var pl: CharacterBody3D = Game.player
	FX.shake(1.4); FX.stop(0.08)
	FX.sparks(pl.global_position + Vector3(0, 1, 0), Color(1, 0.8, 0.4), 22, 8)
	Snd.play("land_heavy", 0); Snd.play("impact_metal", -1)
	if Game.combat:
		Game.combat.float_text(pl.global_position + Vector3(0, 2.0, 0), "FLATTENED!", RED, 52)
		Game.combat.hurt_player(1, pl.global_position - Vector3(2, 0, 0), true)
	_say("respawn_1")
	_log("drum caught Vesk at x %.1f" % pl.global_position.x)
	var r := run
	get_tree().create_timer(1.1, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(func():
		if not is_same(run, r): return
		_tp(lay.drum.start, PI / 2)
		_finish(false))

func _drum_burst() -> void:
	var drum: Node3D = run.drum
	var at := drum.global_position
	FX.explosion(at, 1.6)
	FX.death_burst(at, 2.0, [_mat("wood"), _mat("paint"), _mat("cable")], Color(1, 0.7, 0.3))
	FX.shake(1.2)
	Snd.at("explode_big", at, 0); Snd.at("debris", at, 0)
	drum.queue_free(); run.drum = null
	if run.caught: return
	if Game.combat: Game.combat.drop_nuts(at + Vector3(2.5, 0, 0), 6)
	_log("drum burst; closest it got: %.1f m" % run.get("min_gap", 99.0))
	_result("OUTRAN IT!", "The drum's scrap. On to the Cargo Docks.", GREEN)
	_say("sp_drum_3")
	_finish(true)

# ================================================================ TOW LINE
func _park_lift(on: bool) -> void:
	if lift_m.is_empty(): return
	if on:
		parked = true; lift_m.powered = false; lift_m.t = 0.0
		_log("cargo lift parked at Pier C for the Tow Line")
	else:
		parked = false
		_lift_home(false)

## the lift back to its own cycle (at Pier C, or at the plaza end when `at_b`)
func _lift_home(snap: bool, at_b := false) -> void:
	if lift_m.is_empty(): return
	var bd: AnimatableBody3D = lift_m.body
	if snap: bd.position = lift_m.a; R496.snapped(lift_m)   # ride496: the node reads its old place until the next physics step
	if at_b:
		lift_m.t = lift_m.period * 0.5; lift_m.powered = true; parked = false
	elif not parked:
		lift_m.t = 0.0; lift_m.powered = true

func _lift_path(u: float) -> Vector3:
	return (lift_m.a as Vector3).lerp(lift_m.b, 0.5 - 0.5 * cos(PI * clampf(u, 0.0, 1.0)))

## the side of the lift's flight line the barge comes in on (away from the mast, over open sky)
func _lift_side() -> Vector3:
	var d: Vector3 = lift_m.b - lift_m.a; d.y = 0
	var n := Vector3(-d.z, 0, d.x).normalized()
	return n if n.z > 0.0 else -n

func _lift_begin() -> void:
	if lift_m.is_empty(): _finish(true); return
	parked = true; lift_m.powered = false
	run.u = 0.0; run.off = 0.0; run.board = 2.2 if run.try > 0 else 1.0; run.hooked = false
	run.clamps = []; run.bots = []; run.chains = []; run.speed = 1.0
	run.tow = [34.0, 28.0, 24.0][_diff()]
	run.tow_max = run.tow
	run.phase = "board"
	Snd.at("lift_move", lift_m.body.global_position, -2)

func _lift_pos() -> Vector3:
	return _lift_path(run.u) + _lift_side() * run.off

func _lift_tick(dt: float) -> void:
	var bd: AnimatableBody3D = lift_m.body
	match run.phase:
		"board":
			run.board -= dt
			bd.position = R496.at(lift_m).move_toward(lift_m.a, 6.0 * dt)
			if run.board <= 0.0: run.phase = "ride"; Snd.at("lift_move", bd.global_position, -2)
		"ride":
			run.u = minf(1.0, run.u + dt / RIDE_T * R495.tow_speed(run, dt))   # ride495: eased back to speed after the snap
			if not run.hooked and run.u >= 0.2 and not run.has("barge"): _barge_spawn()
			if not run.hooked and run.u >= U_HOOK: _lift_hook()
			if run.u >= 1.0: _lift_arrive(); return
		"hook":
			run.tow -= dt
			var drag: float = 1.0 - maxf(run.tow, 0.0) / run.tow_max
			run.off = lerpf(run.off, DRAG_MAX * drag, 1.0 - exp(-3.0 * dt))
			R495.tow_brake(run, dt, RIDE_T)   # ride495: the bite brakes the lift, not one dead stop
			run.bot_t = run.get("bot_t", 0.0) + dt
			if run.bot_t > 10.0 and not run.get("third", false):
				run.third = true; _lift_hornets(1)
			if int(run.tow * 2.0) != int((run.tow + dt) * 2.0) and run.tow < 8.0 and run.tow > 0.0: Snd.play("zone_alarm", -10)
			if run.tow <= 0.0: _lift_towed()
		"snap":
			run.snap_t -= dt
			run.off = R495.tow_back(run, dt)   # ride495
			if run.snap_t <= 0.0 and run.off < 0.05: run.phase = "ride"; run.speed = 1.0
		"towed":
			run.tow_back -= dt
			var k: float = 1.0 - maxf(run.tow_back, 0.0) / 4.5
			bd.position = (run.tow_from as Vector3).lerp(lift_m.a, smoothstep(0.0, 1.0, k))
			if run.tow_back <= 0.0:
				_lift_home(true)
				parked = true; lift_m.powered = false
				_finish(false)
			_barge_tick(dt)
			return
	if run.is_empty(): return
	if run.phase in ["ride", "hook", "snap"]:
		bd.position = _lift_pos()
	_barge_tick(dt)

func _barge_spawn() -> void:
	var n := Node3D.new(); n.name = "TowBarge"; Game.level.add_child(n)
	var hull: Node3D = (load("res://models/docks/freighter.glb") as PackedScene).instantiate()
	hull.scale = Vector3.ONE * 6.0; n.add_child(hull)
	# Grudd livery: a soot-black hull with a hazard band and a red lamp at each end
	for mi in hull.find_children("*", "MeshInstance3D", true, false): (mi as MeshInstance3D).material_override = _mat("hull")
	for s in [-1.0, 1.0]:
		var band := _mi(_mesh_box(Vector3(10.5, 0.7, 0.2)), _mat("hazard"), Vector3(0, 0.6, s * 2.65), n)
		band.rotation.y = 0.0
		_mi(_mesh_cyl(0.35, 0.5, 10), _mat("red_glow"), Vector3(s * 5.4, 2.2, 0), n)
	var dir: Vector3 = (lift_m.b - lift_m.a); dir.y = 0; dir = dir.normalized()
	n.rotation.y = atan2(dir.x, dir.z) - PI / 2       # the hull's length (its x) along the flight line
	# the tow winch on the near rail: a drum, a hazard-striped boom and a red warning lamp
	var side := _lift_side()
	var w := Node3D.new(); w.name = "Winch"; n.add_child(w)
	w.global_position = n.global_position
	run.winch = w
	if P506.ON: P506.winch(self, w, signf(n.global_basis.z.dot(side)))
	else:
		var wd := _mi(_mesh_cyl(0.8, 2.4, 16), _mat("dark"), Vector3.ZERO, w); wd.rotation.x = PI / 2
		_mi(_mesh_box(Vector3(0.5, 0.5, 4.0)), _mat("hazard"), Vector3(0, 0.9, 0), w)
		_mi(_mesh_cyl(0.25, 0.4, 10), _mat("red_glow"), Vector3(0, 1.4, 0), w)
	var lamp := OmniLight3D.new(); lamp.light_color = Color(1, 0.3, 0.2); lamp.light_energy = 3.0; lamp.omni_range = 10.0; lamp.position.y = 1.8; w.add_child(lamp)
	run.barge = n
	run.barge_k = 0.0
	run.barge_from = _lift_path(U_HOOK) + side * 70.0 + Vector3(0, 18, 0) + dir * 30.0
	n.global_position = run.barge_from
	Snd.at("airship_engine", n.global_position, 2)
	Snd.play("crane_alarm_whoop", -6)
	_log("tow barge inbound")

func _barge_home() -> Vector3:
	var side := _lift_side()
	return _lift_path(U_HOOK) + side * (BARGE_D + run.off) + Vector3(0, 0.5 + sin(run.t * 0.9) * 0.35, 0)

func _barge_tick(dt: float) -> void:
	if not is_instance_valid(run.get("barge")): return
	var n: Node3D = run.barge
	var side := _lift_side()
	match run.get("barge_mode", "in"):
		"fall":
			# lurching off and down, trailing smoke
			run.barge_v = (run.get("barge_v", Vector3.ZERO) as Vector3) + Vector3(0, -3.0, 0) * dt
			n.global_position += (side * 5.0 + run.barge_v) * dt
			n.rotation.z = move_toward(n.rotation.z, 0.5, 0.4 * dt)
			run.smoke_t = run.get("smoke_t", 0.0) - dt
			if run.smoke_t <= 0.0: run.smoke_t = 0.15; FX.smoke_trail(n.global_position + Vector3(0, 2, 0), 2.0)
			run.fall_t = run.get("fall_t", 0.0) + dt
		"tow":
			n.global_position = n.global_position.lerp((lift_m.body as Node3D).global_position + side * BARGE_D + Vector3(0, 0.5, 0), 1.0 - exp(-2.0 * dt))
		_:
			run.barge_k = minf(1.0, run.barge_k + dt / 4.5)
			n.global_position = (run.barge_from as Vector3).lerp(_barge_home(), smoothstep(0.0, 1.0, run.barge_k))
	var w: Node3D = run.winch
	w.global_position = n.global_position - side * 2.9 + Vector3(0, 4.3, 0)
	w.rotation = Vector3.ZERO
	# chains from the winch to each claw still holding
	var ci := 0
	for c in run.clamps:
		if not is_instance_valid(c) or c.dead or c.on_barge: continue
		if ci >= run.chains.size():
			run.chains.append(P506.chain(self) if P506.ON else _mi(_mesh_cyl(0.08, 1.0, 8), _mat("chain"), Vector3.ZERO, Game.level))
		_stretch(run.chains[ci], w.global_position, c.global_position + Vector3(0, 0.4, 0))
		ci += 1
	while run.chains.size() > ci:
		var mi: Node3D = run.chains.pop_back()
		FX.sparks(mi.global_position, Color(1, 0.8, 0.4), 14, 6); mi.queue_free()
	if run.get("fall_t", 0.0) > 6.0:
		n.queue_free(); run.erase("barge")

func _stretch(mi: Node3D, a: Vector3, b: Vector3) -> void:
	if mi is MultiMeshInstance3D: P506.hang(mi, a, b); return
	var d := b - a
	var l := d.length()
	if l < 0.01: return
	var y := d / l
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	mi.global_transform = Transform3D(Basis(x, y * l, z), (a + b) * 0.5)

func _lift_hook() -> void:
	run.hooked = true; run.phase = "hook"
	var bd: AnimatableBody3D = lift_m.body
	FX.shake(0.9); Snd.at("hook_latch", bd.global_position, 2); Snd.at("os_winch", bd.global_position, 0)
	_say("sp_lift_1", true)
	var side := _lift_side()
	# two claws bite into the lift's edges facing the barge, a lock on the winch
	for o in [Vector3(2.1 * signf(side.x), 0.3, -1.6 * signf(side.z)), Vector3(-1.6 * signf(side.x), 0.3, 2.1 * signf(side.z))]:
		var c := Clamp.new(); c.owner_node = self; bd.add_child(c); c.position = o
		c.rotation.y = atan2(side.x, side.z)
		run.clamps.append(c)
	var lk := Clamp.new(); lk.owner_node = self; lk.on_barge = true; lk.big = true
	(run.winch as Node3D).add_child(lk); lk.position = Vector3(0, -0.2, 0)
	run.clamps.append(lk)
	_lift_hornets(2)
	if run.try == 0 and is_instance_valid(run.get("barge")):
		var b: Vector3 = (run.barge as Node3D).global_position
		var lp := bd.global_position
		_beat(lp - side * 6.0 + Vector3(0, 4.0, 0), b, lp - side * 5.0 + Vector3(0, 3.0, 0) + (lift_m.b - lift_m.a).normalized() * 3.0, lp.lerp(b, 0.5), 1.8, false)
	_log("lift hooked at u %.2f; tow clock %.0f s" % [run.u, run.tow])

func _lift_hornets(n: int) -> void:
	if OS.get_cmdline_user_args().has("--no-bots"): return
	var bd: AnimatableBody3D = lift_m.body
	var lp := bd.global_position
	var r := Rect2(lp.x - 16, lp.z - 16, 32, 32)
	for i in n:
		var side := _lift_side()
		var b: Node3D = Game.main.spawn_bot("hornet", lp + side * (5.0 + i * 2.0) + Vector3(i * 2.0 - 1.0, -10.0, 0), r)
		if b: run.bots.append(b)

func clamp_broken(c: Node3D) -> void:
	if run.get("id", "") != "lift" or run.phase != "hook": return
	var left := 0
	for k in run.clamps: if is_instance_valid(k) and not k.dead: left += 1
	_log("clamp broken, %d left" % left)
	if left > 0:
		Snd.play("checkpoint", -4)
		if Game.hud and Game.hud.has_method("toast_small"): Game.hud.toast_small("%d TO GO" % left, GOLD)
		return
	# all free: the chain snaps, the barge lurches away
	run.phase = "snap"; run.snap_t = 1.6; run.barge_mode = "fall"
	FX.shake(1.0); Snd.play("explode_small", -2)
	if is_instance_valid(run.get("barge")): Snd.at("explode_big", (run.barge as Node3D).global_position, -2)
	for b in run.bots: if is_instance_valid(b) and not b.dead: b.die(true)
	if Game.combat: Game.combat.drop_nuts((lift_m.body as Node3D).global_position + Vector3(0, 1.5, 0), 5)
	_result("CHAIN SNAPPED!", "The lift's free. Next stop: the plaza.", GREEN)
	_say("sp_lift_2")

func _lift_towed() -> void:
	run.phase = "towed"; run.tow_back = 4.5; run.barge_mode = "tow"; towed_count += 1
	run.tow_from = (lift_m.body as Node3D).position
	_say("sp_lift_fail", true)
	_result("TOWED BACK", preload("res://scripts/level/text495/text495.gd").v("Smash all three clamps before the clock runs out.", "Break all three clamps before the clock runs out."), RED)
	for b in run.bots: if is_instance_valid(b) and not b.dead: b.die(true)
	Snd.at("os_winch", (lift_m.body as Node3D).global_position, 2)
	_log("tow clock out: dragged back to Pier C")

func _lift_arrive() -> void:
	_lift_home(false, true)
	_finish(true)

func _lift_cleanup() -> void:
	for c in run.get("clamps", []): if is_instance_valid(c): c.queue_free()
	for c in run.get("chains", []): if is_instance_valid(c): c.queue_free()
	for b in run.get("bots", []): if is_instance_valid(b) and not b.dead: b.die(true)
	var bg = run.get("barge")
	if is_instance_valid(bg):
		if run.get("barge_mode", "") == "fall":
			# let the beaten barge finish its fall on its own
			var tw: Tween = (bg as Node3D).create_tween(); tw.tween_property(bg, "global_position", (bg as Node3D).global_position + Vector3(0, -40, 0) + _lift_side() * 20.0, 6.0)
			tw.tween_callback(bg.queue_free)
		else: bg.queue_free()

## a grapple claw (on the lift) or the winch lock (on the barge): one hit from the wrench or a bolt breaks it
class Clamp extends Node3D:
	var dead := false
	var owner_node: Node
	var on_barge := false
	var big := false
	var lamp: MeshInstance3D
	var lamp_s := 1.0
	var pulse := 0.0
	func _ready() -> void:
		add_to_group("targets")
		var s := 1.5 if big else 1.0
		var sp: Node = owner_node
		if P506.ON: lamp = P506.claw(sp, self, s); lamp_s = s
		else: sp._mi(sp._mesh_box(Vector3(0.9, 0.5, 0.7) * s), sp._mat("hazard"), Vector3(0, 0.25 * s, 0), self)
		for x in [] if P506.ON else [-0.3, 0.3]:
			var prong: MeshInstance3D = sp._mi(sp._mesh_box(Vector3(0.14, 0.7, 0.14) * s), sp._mat("dark"), Vector3(x * s, -0.1 * s, 0.25 * s), self)
			prong.rotation.x = 0.5
		if lamp == null: lamp = sp._mi(sp._mesh_cyl(0.16 * s, 0.22 * s, 10), sp._mat("red_glow"), Vector3(0, 0.62 * s, 0), self)
		var sb := StaticBody3D.new(); sb.collision_layer = 4; sb.collision_mask = 0
		var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = Vector3(1.1, 1.0, 1.0) * s
		cs.shape = sh; cs.position.y = 0.3 * s; sb.add_child(cs); add_child(sb); sb.set_meta("owner", self)
	func center() -> Vector3:
		return global_position + Vector3(0, 0.35, 0)
	func damage(_a: float, _p: Vector3, _d: Vector3) -> bool:
		if dead: return false
		dead = true
		remove_from_group("targets")
		FX.sparks(center(), Color(1, 0.85, 0.4), 22, 7); FX.puff(center())
		Snd.at("crate_break", center(), -1); Snd.at("rail_unlock", center(), -3)
		owner_node.clamp_broken(self)
		var tw := create_tween(); tw.tween_property(self, "scale", Vector3.ONE * 0.05, 0.25).set_trans(Tween.TRANS_BACK)
		tw.tween_callback(queue_free)
		return true
	func _process(dt: float) -> void:
		pulse += dt
		if lamp: lamp.scale = Vector3.ONE * lamp_s * (1.0 + 0.25 * sin(pulse * 8.0))

# ================================================================ HOLD THE GATE
func _gate_begin() -> void:
	var g: Dictionary = lay.gate
	var isl: Rect2 = g.rect
	run.p = 0.0; run.bots = []; run.wave = 0; run.spawn_t = 0.0; run.stall = false; run.stall_said = -99.0
	# zone key gate_intro: the first try's lead-in before the crews come (w_yard_polish.gd times it to Dodger's line)
	run.rumble = 0; run.intro = float(run.zone.get("gate_intro", 2.6)) if run.try == 0 else 1.6
	run.hold = [34.0, 40.0, 46.0][_diff()]
	run.spark_t = 0.0
	# the painted line across the island (glowing strip and chevrons on the defended side)
	var ln := Node3D.new(); ln.name = "HoldLine"; Game.level.add_child(ln)
	var lx: float = g.line_x
	var floor_y := _floor_y(Vector3(lx, 0, isl.get_center().y))
	ln.position.y = floor_y
	_mi(_mesh_box(Vector3(0.5, 0.14, isl.size.y - 1.0)), _mat("line"), Vector3(lx, 0.07, isl.get_center().y), ln)
	for k in int((isl.size.y - 2.0) / 2.4):
		var ch := _mi(_mesh_box(Vector3(0.9, 0.06, 0.22)), _mat("hazard"), Vector3(lx - 0.8, 0.05, isl.position.y + 1.6 + k * 2.4), ln)
		ch.rotation.y = 0.6
	run.line = ln
	var lock: Vector3 = g.lock
	run.lock = lock + Vector3(1.2, 1.7, 0)
	if run.try == 0 or not R323.on(): _say("sp_gate_1")   # respawn323: the opening line once, not on every retry
	if run.try == 0 and Game.player:
		var pp := Game.player.global_position
		_beat(pp + Vector3(-2, 3.0, 4.5), run.lock, pp + Vector3(-5, 2.4, 3.0), Vector3(lx, 0.5, isl.get_center().y), 2.0)

## the walkable floor height at p (the yard's ground pass lays plates over the island deck)
func _floor_y(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 5, 0), p - Vector3(0, 3, 0)); q.collision_mask = 1
	var hit := Game.level.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if not hit.is_empty() else p.y

func _gate_live() -> Array:
	var out := []
	for b in run.get("bots", []):
		if not is_instance_valid(b) or b.dead: continue
		if b.get("members") is Array:
			for m in b.members: if is_instance_valid(m) and not m.dead: out.append(m)
		else: out.append(b)
	return out

func _gate_tick(dt: float) -> void:
	var g: Dictionary = lay.gate
	var isl: Rect2 = g.rect
	var dd: Node = Game.main.get_node_or_null("Dodger")
	if dd and dd.has_method("ping_zip"): dd.ping_zip(run.lock, 0.3)
	if run.intro > 0.0:
		run.intro -= dt
		if run.intro <= 0.0: run.phase = "hold"; Snd.play("crew_whistle", -4)
		return
	# waves: the first at once, the next when the cut is a third / two thirds in (or the field is clear)
	var waves: Array = run.zone.get("waves", [])
	var live := _gate_live()
	run.spawn_t += dt
	if run.wave < waves.size():
		var due: bool = run.wave == 0 or live.is_empty() or (run.p >= run.wave * 0.33 and live.size() <= 2)
		if due and (run.wave == 0 or run.spawn_t > 4.0):
			_gate_wave(waves[run.wave]); run.wave += 1; run.spawn_t = 0.0
	# the cut runs while no bot is over the line
	var over := false
	for b in live:
		var p: Vector3 = b.global_position
		if p.x < float(g.line_x) and isl.grow(3.0).has_point(Vector2(p.x, p.z)): over = true; break
	if over != run.stall:
		run.stall = over
		if over and run.t - run.stall_said > 14.0: run.stall_said = run.t; _say("sp_gate_stall")
		elif over: Snd.bark("dodger", "hurt", 0.5)
	if not over:
		run.p = minf(1.0, run.p + dt / run.hold)
		run.spark_t -= dt
		if run.spark_t <= 0.0:
			run.spark_t = 0.12
			FX.sparks(g.lock + Vector3(0.4, 1.4 + randf_range(-0.6, 0.6), randf_range(-1.2, 1.2)), Color(1, 0.75, 0.35), 4, 3.5)
	Snd.loop("weld_bead_run", not over, -14)
	# the yard shakes: something big pacing behind the wall
	var steps := [0.22, 0.5, 0.78]
	if run.rumble < steps.size() and run.p >= steps[run.rumble]:
		run.rumble += 1
		FX.shake(0.7); Snd.play("quake_rumble", -3)
		if run.rumble == 2: _say("sp_gate_rumble")
		if run.rumble == 3: Snd.play("chars_crane_roar", -10)
	if run.p >= 1.0: _gate_cut()

func _gate_wave(w: Dictionary) -> void:
	var g: Dictionary = lay.gate
	var isl: Rect2 = g.rect
	var n := 0
	for kind in ["roller", "plated", "hornet", "welder", "crew", "chief", "patch", "hoarder"]:
		for i in int(w.get(kind, 0)):
			var z := isl.position.y + 2.5 + fmod(n * 4.3 + randf() * 2.0, isl.size.y - 5.0)
			var x := isl.end.x - randf_range(3.0, 7.0)
			var b: Node3D = Game.main.spawn_bot(kind, Vector3(x, 0.0, z), isl)
			if b: run.bots.append(b)
			if b and run.try > 0: _retry_pay.call_deferred(b)
			n += 1
	_log("gate wave %d: %s" % [run.wave + 1, w])

## Balance (2026-11-29): a retry after going down re-sends every wave, and each paid out in full, so losing the
## gate on purpose farmed ~500 sprockets a try (measured: 1,400-4,000 from one gate on two or three tries).
## Retry waves pay a third (at least one sprocket pickup each).
const RETRY_PAY := 0.33
func _retry_pay(b: Node) -> void:
	if not is_instance_valid(b): return
	for x in [b] + (b.get("members") if b.get("members") is Array else []):
		if is_instance_valid(x) and "nuts" in x and not x.has_meta("retry_pay"):
			x.set_meta("retry_pay", true); x.nuts = maxi(1, int(round(int(x.nuts) * RETRY_PAY)))
			_log("gate retry: %s pays %d" % [x.name, x.nuts])

func _gate_cut() -> void:
	var g: Dictionary = lay.gate
	var at: Vector3 = g.lock + Vector3(0, 1, 0)
	FX.ring(at, Color(0.5, 0.9, 1.0), 3.0); FX.ring(at, Color(1, 0.9, 0.5), 5.0); FX.shake(1.0)
	Snd.at("relay_destroy", at, 0); Snd.play("victory_sting", -6, 0.0, 0.0)
	for b in _gate_live(): b.die(false)
	for b in run.bots: if is_instance_valid(b) and not b.dead and b.has_method("die"): b.die(false)
	_say("sp_gate_done")
	_result("LOCK CUT!", "The west gate is open. Container Row next.", GREEN)
	_finish(true)

func _gate_cleanup() -> void:
	if is_instance_valid(run.get("line")): run.line.queue_free()
	for b in run.get("bots", []): if is_instance_valid(b) and not b.dead and b.has_method("die"): b.die(true)

# ---------------------------------------------------------------- HUD card
func _draw_card() -> void:
	if get_tree().paused: return
	var vp := card.get_viewport_rect().size
	var cx := vp.x * 0.5
	var info := _card_info()
	if not info.is_empty():
		var w := 540.0; var h := 92.0
		var r := Rect2(cx - w * 0.5, 22, w, h)
		A497.card_xf(card, Vector2(cx, 22))
		var col: Color = info.col
		HD.panel(card, r, col, 16, 0.0, 0.95)
		var bc := Vector2(r.position.x + 44, r.get_center().y)
		HD.badge(card, bc, 26, col)
		HD.icon(card, info.icon, bc, 15, col)
		HD.text(card, head, Vector2(r.position.x + 82, r.position.y + 34), info.title, 24, Color(1, 0.9, 0.6), 0, 6)
		if info.has("big"): HD.text(card, head, Vector2(r.end.x - 22, r.position.y + 40), info.big, 32, Color.WHITE, 2, 7)
		HD.text(card, body, Vector2(r.position.x + 82, r.position.y + 58), info.line, 16, Color(0.86, 0.93, 1.0), 0, 4)
		if info.has("bar"):
			var br := Rect2(r.position.x + 82, r.position.y + 68, w - 110, 10)
			card.draw_rect(br, Color(0, 0, 0, 0.55))
			card.draw_rect(Rect2(br.position, Vector2(br.size.x * clampf(info.bar, 0.0, 1.0), br.size.y)), info.get("bar_col", col))
		card.draw_set_transform(Vector2.ZERO)
	if result.get("t", 0.0) > 0.0:
		var a := clampf(float(result.t) / 0.5, 0.0, 1.0)
		var age := 3.4 - float(result.t)
		var s := lerpf(1.5, 1.0, clampf(age / 0.2, 0.0, 1.0))
		card.draw_set_transform(Vector2(cx, vp.y * A497.result_y(0.27)), -0.04, Vector2(s, s) * A497.card())
		var w2 := 480.0; var h2 := 90.0
		HD.panel(card, Rect2(-w2 * 0.5, -h2 * 0.5, w2, h2), result.col, 14, 0.1, a * 0.95)
		HD.text(card, head, Vector2(0, -4), result.title, 32, (result.col as Color).lerp(Color.WHITE, 0.3), 1, 7, a)
		HD.text(card, body, Vector2(0, 28), result.sub, 17, Color(0.92, 0.94, 1.0), 1, 4, a)
		card.draw_set_transform(Vector2.ZERO)

func _card_info() -> Dictionary:
	if run.is_empty() or not beat.is_empty(): return {}
	match run.id:
		"drum":
			if not run.get("landed", false) or run.get("caught", false): return {}
			var gap: float = Game.player.global_position.x - (float(run.x) + DRUM_R)
			var near := clampf(1.0 - (gap - 0.5) / 12.0, 0.0, 1.0)
			return { title = "RUNAWAY DRUM", icon = "dash", col = RED.lerp(GOLD, 1.0 - near),
				line = "RUN! Get to Pier A before it flattens you.", bar = near, bar_col = RED.lerp(GOLD, 1.0 - near), big = "%.0f M" % maxf(gap, 0.0) }
		"lift":
			match run.phase:
				"hook":
					var left := 0
					for c in run.clamps: if is_instance_valid(c) and not c.dead: left += 1
					var tw: float = maxf(float(run.tow), 0.0)
					return { title = "TOW LINE", icon = "bolt", col = RED if tw < 8.0 else GOLD,
						line = preload("res://scripts/level/text495/text495.gd").v("Smash the clamps: %d left", "Smash the claws and the winch lock: %d LEFT") % left, bar = tw / run.tow_max,
						bar_col = RED if tw < 8.0 else GOLD, big = "%d S" % ceili(tw) }
				"towed": return { title = "TOW LINE", icon = "bolt", col = RED, line = "Dragged back to Pier C..." }
			return {}
		"gate":
			if run.get("intro", 0.0) > 0.0: return {}
			var stall: bool = run.stall
			return { title = "HOLD THE GATE", icon = "hull", col = RED if stall else CYAN,
				line = "BOT OVER THE LINE! Dodger can't cut." if stall else preload("res://scripts/level/text495/text495.gd").v("Keep the bots behind the glowing line.", "Keep the bots east of the glowing line."),
				bar = run.p, bar_col = RED if stall else CYAN, big = "%d%%" % int(run.p * 100.0) }
	return {}

# ---------------------------------------------------------------- --setpiece-test
func _goto_zone(id: String) -> Dictionary:
	var st: Node = Game.story
	for i in st.zones.size():
		if st.zones[i].id == id:
			if not run.is_empty(): _cleanup(); run = {}
			for b in st.alive: if is_instance_valid(b) and not b.dead: b.die(true)
			st.alive.clear()
			st.active = false; st.index = i - 1; st._advance()
			return st.zones[i]
	return {}

## waits (in game time) until cond() is true; false after `limit` seconds
func _wait_until(cond: Callable, limit: float) -> bool:
	var f := 0
	var hz := float(Engine.physics_ticks_per_second)
	while not cond.call():
		f += 1
		if f / hz > limit: return false
		await get_tree().physics_frame
	return true

func _test_god() -> void:
	if Game.combat and Game.combat.hull < Game.combat.max_hull: Game.combat.heal(Game.combat.max_hull)

func _test() -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.5): return
	if preload("res://scripts/level/fix500/fix500.gd").no_story(self): return
	while Game.story == null or Game.story.index < 0:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var results := []
	for id in test_ids:
		var ok := await _test_one(id)
		results.append("%s %s" % [id, "PASS" if ok else "FAIL"])
		print("[setpiece-test] %s %s (resets %d)" % [id, "PASS" if ok else "FAIL", resets])
	print("[setpiece-test] summary: ", ", ".join(results))
	get_tree().quit(1 if results.any(func(x): return String(x).ends_with("FAIL")) else 0)   # flake499: a FAIL sets the exit code

func _hold(action: String, on: bool) -> void:
	if on: Input.action_press(action)
	else: Input.action_release(action)

func _test_one(id: String) -> bool:
	var base := id.get_slice("_", 0)
	var zid: String = { drum = "sp_drum", lift = "sp_lift", gate = "yard_gate" }.get(base, "")
	var z := _goto_zone(zid)
	if z.is_empty(): print("[setpiece-test] no zone for ", id); return false
	Game.data.completed.erase("%s:%s" % [Game.data.level, zid])
	resets = 0
	var t0 := Time.get_ticks_msec()
	var done := func() -> bool: _test_god(); return Game.is_complete(zid)
	match base:
		"drum":
			_tp(lay.drum.start, PI / 2)
			if not await _wait_until(func(): return run.get("id", "") == "drum" and run.get("unfrozen", false), 8.0): return false
			if id == "drum_fail":
				if not await _wait_until(func(): _test_god(); return resets >= 1, 12.0): print("[setpiece-test] drum never caught a still Vesk"); return false
				await _wait_until(func(): return run.get("unfrozen", false), 8.0)
			_face(PI / 2)
			_hold("move_forward", true)
			var ok := await _wait_until(func():
				Game.cam.yaw = PI / 2
				return done.call(), 25.0)
			_hold("move_forward", false)
			print("[setpiece-test] drum: cleared=%s caught=%d time %.1f s" % [ok, resets, (Time.get_ticks_msec() - t0) / 1000.0])
			return ok and (resets >= 1 if id == "drum_fail" else resets == 0)
		"lift":
			_tp(lift_m.a + Vector3(8.5, 0.45, 0), PI * 0.75)      # onto Pier C first (the lift may be at the plaza end)
			_lift_home(true); towed_count = 0
			await get_tree().physics_frame
			_tp(lift_m.a + Vector3(0, 0.45, 0), PI * 0.75)
			if not await _wait_until(func(): _test_god(); return run.get("phase", "") == "hook", 25.0): print("[setpiece-test] lift never hooked"); return false
			if id == "lift_fail":
				if not await _wait_until(func(): _test_god(); return towed_count >= 1 and resets >= 1, 50.0): print("[setpiece-test] tow clock never ran out"); return false
				_log("test: tow-back reset seen, retrying")
				if not await _wait_until(func(): _test_god(); return run.get("phase", "") == "hook", 30.0): return false
			await get_tree().create_timer(2.0).timeout
			for c in run.get("clamps", []).duplicate():
				if is_instance_valid(c) and not c.dead: c.damage(1.0, c.center(), Vector3.ZERO)
				await get_tree().create_timer(1.2).timeout
			var ok := await _wait_until(done, 25.0)
			var at := (lift_m.body as Node3D).global_position
			print("[setpiece-test] lift: cleared=%s resets=%d lift at %s (plaza end %s) time %.1f s" % [ok, resets, at, lift_m.b, (Time.get_ticks_msec() - t0) / 1000.0])
			return ok and at.distance_to(lift_m.b) < 1.0 and (resets >= 1 if id == "lift_fail" else resets == 0)
		"gate":
			var isl: Rect2 = lay.gate.rect
			_tp(Vector3(isl.get_center().x + 2.0, 0.1, isl.get_center().y), -PI / 2)
			if not await _wait_until(func(): return run.get("phase", "") == "hold", 12.0): print("[setpiece-test] gate never started"); return false
			if id == "gate_stall":
				# hold one bot over the line: the cut must not move
				await _wait_until(func(): return not _gate_live().is_empty(), 8.0)
				var b: Node3D = _gate_live()[0]
				var p0: float = run.p
				for k in 120:
					if is_instance_valid(b) and not b.dead: b.global_position = Vector3(float(lay.gate.line_x) - 3.0, 0.5, isl.get_center().y)
					_test_god()
					await get_tree().physics_frame
				print("[setpiece-test] gate stall: progress %.3f -> %.3f (stalled=%s)" % [p0, run.p, run.stall])
				if run.p - p0 > 0.01: return false
			var ok := await _wait_until(func():
				_test_god()
				for b in _gate_live(): if b.global_position.y > -5.0 and run.t > 0.0 and randf() < 0.02: b.die(false)
				return done.call(), 90.0)
			print("[setpiece-test] gate: cleared=%s waves %d time %.1f s, west gate open=%s" % [ok, run.get("wave", -1), (Time.get_ticks_msec() - t0) / 1000.0, not Game.level.gates.has("yard_west")])
			return ok and not Game.level.gates.has("yard_west")
	return false

# ---------------------------------------------------------------- --setpiece-shot
func _shot(spec: String) -> void:
	var id := spec.get_slice(":", 0)
	var out := spec.substr(id.length() + 1)
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.5): return
	if preload("res://scripts/level/fix500/fix500.gd").no_story(self): return
	while Game.story == null or Game.story.index < 0:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var zid: String = { drum = "sp_drum", lift = "sp_lift", gate = "yard_gate" }.get(id, "")
	_goto_zone(zid)
	var cam := Camera3D.new(); cam.fov = 58.0; cam.far = 2500.0
	match id:
		"drum":
			_tp(lay.drum.start, PI / 2)
			await _wait_until(func(): return run.get("unfrozen", false), 10.0)
			_hold("move_forward", true)
			await _wait_until(func(): Game.cam.yaw = PI / 2; _test_god(); return run.get("x", 0.0) > 27.5, 6.0)
			var pp := Game.player.global_position
			Game.main.add_child(cam); cam.global_position = pp + Vector3(5.5, 1.7, -3.4); cam.look_at(pp + Vector3(-3.0, 1.6, 0.4))
		"lift":
			_lift_home(true); await get_tree().physics_frame
			_tp(lift_m.a + Vector3(0, 0.45, 0), PI * 0.75)
			await _wait_until(func(): _test_god(); return run.get("phase", "") == "hook" and beat.is_empty(), 30.0)
			await _wait_until(func(): _test_god(); return false, 1.6)
			var lp := (lift_m.body as Node3D).global_position
			var side := _lift_side()
			var b: Vector3 = (run.barge as Node3D).global_position
			var along: Vector3 = (lift_m.b - lift_m.a).normalized()
			Game.main.add_child(cam); cam.global_position = lp - side * 6.5 - along * 4.0 + Vector3(0, 4.5, 0); cam.look_at(lp.lerp(b, 0.55) + Vector3(0, 1.0, 0))
		"gate":
			var isl: Rect2 = lay.gate.rect
			_tp(Vector3(float(lay.gate.line_x) + 4.0, 0.1, isl.get_center().y), PI / 2)
			await _wait_until(func(): _test_god(); return run.get("phase", "") == "hold" and _gate_live().size() >= 3 and run.t > 7.0, 40.0)
			await _wait_until(func(): _test_god(); return false, 1.5)
			var lx: float = lay.gate.line_x
			Game.main.add_child(cam); cam.global_position = Vector3(lx - 4.0, 7.5, isl.get_center().y + 1.0); cam.look_at(Vector3(lx + 9.0, 0.5, isl.get_center().y))
	cam.make_current()
	for k in 3:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	print("[setpiece-shot] saved ", out)
	get_tree().quit()
