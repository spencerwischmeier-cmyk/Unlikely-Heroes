extends RefCounted
## fx482 (H282): FX's pooled bursts (puff, dust incl. kick216's, wisp, smoke trail, explosion smoke and fire, sparks)
## drew their DEAD particles at full size at the burst point for the last 2-3 frames of every burst.
## Cause (black481's mechanism, other end of the life): a CPU particle that is not alive is written with a zero basis but
## keeps its last colour, and the BILLBOARD_PARTICLES material (no keep-scale) ignores the basis: every dead slot is drawn
## as a full-size sprite at the emitter's origin, which is the burst point. A one-shot particle dies when the burst's
## clock passes its birth time in the next cycle (the engine's restart-while-not-emitting path, which keeps the colour;
## a colour ramp can't clear it). With explosiveness 0.95 the births, so the deaths, are spread over 5 % of the life:
## the first to die snap back to the burst point while the rest are still out, and on the frame the last one dies all
## of them are drawn there (the engine stops drawing the frame after). Measured with fx482_probe.gd (gl_compatibility,
## --fixed-fps 60): every puff, dust, wisp and spark burst, 2-3 frames each (centre of the frame 103 -> 113-116).
## The black never-born slots of black481 show at the start of bursts whose pooled emitter grew (explosion: 12 at the
## first frame, frame centre 102 -> 92): late-born slots are drawn black/stale at the burst point until born.
## Fix (`--no-fx482` = off; all renderers, the engine path is the same), billboard-particle bursts only:
##   - born all at once (explosiveness 1.0, set BEFORE the restart: restart() steps the emitter once right away, so all
##     are born in that step and no slot is drawn unborn); so they also all die on one frame, the frame the burst's
##     clock wraps, and on that frame, after the emitters have stepped, Watch hides the emitter: no dead slot is drawn;
##   - born where the burst is (placed(), below: that first step's spawn point was stale outside physics steps).
## Every particle still lives its full lifetime; they are only born on one frame instead of over 5 % of the life.
## FX's pooling (_done at life + 0.2 s hides and pools it; the next use shows it again) is untouched.
##
## Part 2 (black481's cost): a looping emitter that preprocesses its whole lifetime does it inside restart(), in
## 1/30 s steps for every particle; the dense airs (Pollen_terrace 56 x 300 steps, Motes_* 44 x 330) cost 1.6-2.7 ms
## each on the cloud box (fx482_cost.gd), and the airs restart as Vesk reaches their zone (story-auto: Motes_junk +
## Drift_junk on one frame, Motes_plaza + Drift_plaza + a plume on another). warm_restart() caps one restart at BUDGET
## particle-steps by stepping that one preprocess coarser (fixed_fps for the call only, put back right after, so it
## runs at its own rate from the next frame). Slow ambient drift integrates the same at 1/7-1/23 s steps, and births
## keep their exact ages (fract_delta). Used by black481's restart and the airs' wake-up restarts (env361 / 396 / 402 /
## 422 / 451 / 477 _air.gd); several airs wake on one frame when Vesk reaches a zone (6 in the arena), so a wake-up
## (an emitter that is off, so nothing of it is drawn) past FRAME_MS of restarts in a frame is done at the start of the
## next physics tick instead. black481's restarts of running emitters are never put off (they'd draw unborn slots meanwhile).
static var ON: bool = not OS.get_cmdline_user_args().has("--no-fx482")
const BUDGET := 4000   # particle-steps in one restart (about 0.6 ms on the cloud box)
const FRAME_MS := 1.0  # restarts in one frame: a wake-up past this waits for the next frame
static var _frame := -1
static var _frame_ms := 0.0
static var _queue := {}   # instance id -> true: wake-ups waiting for the next frame
static var stats := { bursts = 0, hidden = 0, capped = 0, deferred = 0, acc_ms = 0.0, acc_n = 0 }
static var _watch: Watch

static func _bill(mat: Material) -> bool:
	return mat is BaseMaterial3D and (mat as BaseMaterial3D).billboard_mode == BaseMaterial3D.BILLBOARD_PARTICLES \
		and not (mat as BaseMaterial3D).billboard_keep_scale

## black481: restart a looping emitter whose preprocess is a whole lifetime, its preprocess capped at BUDGET
static func warm_restart(p: CPUParticles3D) -> void:
	var f := Engine.get_process_frames()
	if f != _frame: _frame = f; _frame_ms = 0.0
	if ON and not p.emitting and _frame_ms >= FRAME_MS:
		# a wake-up (it is off: nothing of it is drawn) past this frame's budget: the next frame (it shows a frame later)
		# (on the next physics tick: the airs move their emitter in _physics_process, and only inside a physics step does
		# the restart's own step emit from where the emitter is now rather than SceneTreeFTI's last-frame spot)
		if _queue.is_empty(): (Engine.get_main_loop() as SceneTree).physics_frame.connect(func(): _drain(), CONNECT_ONE_SHOT)
		_queue[p.get_instance_id()] = true
		stats.deferred += 1
		return
	var t0 := Time.get_ticks_usec()
	var steps := ceili(p.preprocess * 30.0)
	if not ON or p.fixed_fps != 0 or steps * p.amount <= BUDGET:
		p.restart()
	else:
		p.fixed_fps = clampi(int(float(BUDGET) / float(p.amount) / p.preprocess), 2, 29)
		p.restart()        # CPUParticles3D::_set_emitting -> _update_internal: the preprocess runs here, at 1/fps s steps
		p.fixed_fps = 0
		stats.capped += 1
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	_frame_ms += ms
	stats.acc_ms += ms   # read and zeroed by fx482_story.gd (dev)
	stats.acc_n += 1

## the start of the next physics tick (before the nodes): the deferred wake-ups, within that frame's budget
static func _drain() -> void:
	var ids: Array = _queue.keys()
	_queue.clear()
	for id in ids:
		var p := instance_from_id(id) as CPUParticles3D
		if p == null or not is_instance_valid(p) or p.emitting or not p.is_inside_tree(): continue
		warm_restart(p)   # past the budget again: queued for the frame after

## fx.gd _emit, after the burst is moved to its spot. restart() steps the emitter once right away, and in world
## coordinates that step emits from get_global_transform_interpolated(), which outside a physics step (bursts fired from
## _process, tweens, timers, the probe) returns SceneTreeFTI's interpolated transform cached at the last frame: the
## pooled emitter's LAST spot. Every particle born in that step was born there (with 0.95 that was 55 % of a puff and
## 95 % of hit sparks; with 1.0 it is all of them; measured: a puff's particles 32 m off, at the previous burst's spot).
## So a billboard burst emits in its own coordinates (the emitter is unrotated and doesn't move during its burst, so its
## particles move exactly as before, gravity and wind included), and its emitter is not interpolated, so it is drawn
## where it is from this frame on.
static func placed(p: CPUParticles3D) -> void:
	if not ON or p.explosiveness < 1.0: return
	p.local_coords = true
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	p.reset_physics_interpolation()

## fx.gd _emit: the explosiveness of a burst (before it starts)
static func explosiveness(mat: Material, normal: float) -> float:
	return 1.0 if ON and _bill(mat) else normal

## fx.gd _emit, after the burst started: hide it on the frame its particles die
static func watch(p: CPUParticles3D) -> void:
	if not ON or not p.one_shot or p.explosiveness < 1.0 or not p.emitting: return
	if _watch == null or not is_instance_valid(_watch):
		_watch = Watch.new(); _watch.name = "Fx482Watch"; _watch.stats = stats
		p.get_parent().add_child(_watch)   # FX: same pause mode as its bursts
	_watch.ids[p.get_instance_id()] = true
	_watch.set_process(true)
	stats.bursts += 1

## One node; runs after the emitters (process_priority) each frame they are live. Keyed by instance id.
class Watch extends Node:
	var ids := {}
	var stats: Dictionary
	func _init() -> void: process_priority = 1000
	func _process(_d: float) -> void:
		for id in ids.keys():
			var p := instance_from_id(id) as CPUParticles3D
			if p == null or not is_instance_valid(p) or not p.visible: ids.erase(id); continue
			if p.emitting: continue
			p.visible = false   # its clock wrapped this frame: every particle died on it
			ids.erase(id)
			stats.hidden += 1
		if ids.is_empty(): set_process(false)
