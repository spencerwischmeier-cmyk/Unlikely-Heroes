extends Node
## black481 (H281): what really blacked out the Pier D / Depot 7 canyon (dark479's case), and the fix at the cause.
##
## Cause. A CPUParticles3D writes every slot of its multimesh each frame; a slot whose particle is not alive gets a ZERO
## basis and keeps the particle's colour, which for a slot never born yet is the default (0, 0, 0, 1) (engine 4.7.2:
## CPUParticles3D::_update_particle_data_buffer; restart() and set_amount() mark every slot not alive). Godot's BILLBOARD_PARTICLES
## material code builds the sprite from the camera's axes and the instance's ORIGIN only; it reads the instance's scale
## only when billboard_keep_scale is on. So with keep-scale off (every level emitter here), a not-alive slot is not collapsed by its zero scale: it
## is drawn as a FULL-SIZE sprite at the emitter's own origin, in opaque black (x the texture's alpha). For env396's
## Haze_docks (8 x 3 m quads, 8 slots, lifetime 13 s, preprocess 8 s) a restart leaves 2 slots unborn for several
## seconds, and the emitter sits 0.5 m under the lens (it follows Vesk at +0.5): two black 8 x 3 m sprites right in
## front of the camera = the whole frame black. Each slot that is born takes one away (dark 18 -> 37 -> 117).
## Shown with black481_probe.gd (`--black481-exp`, gl_compatibility, --no-dark479), each on a fresh restart:
## vertex colour off -> the sprite turns white (205); billboard off, a 0.5 m quad, or drawing only the alive slots
## (multimesh visible instances) -> bright; preprocess = lifetime (no unborn slot) -> bright. The material/shader
## path is renderer-independent (the same generated code on Forward+), so Forward+ has the same black sprites; there
## vfx255's 0.3-1.2 m near fade hides them only when the emitter's origin is right at the lens.
## A slot that DIES keeps its last colour (the ramps end at alpha 0), so it is not seen; it is the never-born slots
## (default black, alpha 1) after restart() / starting to emit, and the slots restart() cuts short (their mid-life
## colour) until they are born again. Every level emitter that restarts on approach does this: the follow-me airs
## (env361/396/402/422/451/477) and the wake-on-approach E4xx plumes, steam and mist; so does arriving by teleport,
## checkpoint load or Continue, which is the same restart.
##
## Fix at the cause (all renderers; `--no-black481` = off, `--black481-log` = census): level CPU emitters (looping, not
## one-shot) with a BILLBOARD_PARTICLES material preprocess at least one whole lifetime, so every slot has been born
## (again) before the first frame after a restart is drawn. Only the first lifetime after a (re)start changes: the
## emitter starts in its steady state instead of filling in (what its own preprocess was there for). An emitter
## already running when this looks at it is restarted once so it takes effect. Nothing about how a live sprite is drawn
## changes (keep-scale was tried: it collapses dead slots too, but it starts drawing the particle scale, which the
## billboard never drew and smoke383 / vfx255 compute with, so it is not used). Cost: the preprocess steps (1/30 s each)
## of one lifetime per restart, at most ~14 s x 60 particles. FX's pooled bursts (outside the level) are not touched.
## dark479's near fade on the docks haze stays as a backstop.
var L: Node
var log_on := OS.get_cmdline_user_args().has("--black481-log")
var _done := {}       # emitter instance id -> true
var stats := { emitters = 0, restarted = 0 }

func _ready() -> void:
	_scan.call_deferred()
	get_tree().node_added.connect(_on_added)

static func _billboard(p: CPUParticles3D) -> bool:
	var m: Material = p.material_override
	if m == null and p.mesh != null and p.mesh.get_surface_count() > 0: m = p.mesh.surface_get_material(0)
	return preload("res://scripts/level/keep494/keep494.gd").plain_billboard(m)   # (keep494: a material it turned keep-scale on is still ours)

func _scan() -> void:
	if L == null or not is_instance_valid(L): return
	for n in L.find_children("*", "CPUParticles3D", true, false): _one(n as CPUParticles3D)
	if log_on: print("[black481] %d level emitters preprocess a whole lifetime (%d running ones restarted)" % [stats.emitters, stats.restarted])

## emitters built later (areas finishing deferred, env airs, env477 ...): looked at once they're set up
func _on_added(n: Node) -> void:
	if n is CPUParticles3D and L != null and is_instance_valid(L) and L.is_ancestor_of(n):
		if F1038: _one_later.call_deferred(n)
		else: _one.call_deferred(n)

## f1038: untyped, so an emitter freed before the call (Continue on a finished level) is skipped, not an engine error
## (as save397 does in aniso366). `--no-f1038` = the typed call as before.
static var F1038: bool = not OS.get_cmdline_user_args().has("--no-f1038")
func _one_later(p) -> void:
	if is_instance_valid(p): _one(p)

func _one(p: CPUParticles3D) -> void:
	if not is_instance_valid(p) or _done.has(p.get_instance_id()): return
	_done[p.get_instance_id()] = true
	if p.one_shot or not _billboard(p) or p.preprocess >= p.lifetime: return
	var was := p.preprocess
	p.preprocess = p.lifetime
	stats.emitters += 1
	var running := p.emitting and p.is_inside_tree()
	if running:
		preload("res://scripts/level/fx482/fx482.gd").warm_restart(p); stats.restarted += 1   # fx482: preprocess capped (`--no-fx482`)
	if log_on: print("[black481]   %s  preprocess %.1f -> %.1f s (amount %d, quad %s)%s" % [p.get_path(), was, p.preprocess, p.amount, (p.mesh.get_aabb().size.snapped(Vector3.ONE * 0.01) if p.mesh else Vector3.ZERO), " restarted" if running else ""])
