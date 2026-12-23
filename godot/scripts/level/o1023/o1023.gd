extends RefCounted
## o1023 (2026-12-23): the longest physics ticks met in fights, cut into short ones. PC only; `--no-o1023` = as before.
##  shadows draw506 looks at the shader text of every placed prop's material before it joins their shadows, 15 to 20 ms in one
##          tick about 22 s into every level. The texts are now looked at beforehand, SLICE_US at a time.
##  wave    a wave's bots were all built in the tick the wave began. The first still is, the others follow one a tick, in the
##          same order, on the same marks and round the same ring (story.gd keeps them in `due`).
##  shapes  the repair cell's and the ammo cap's shapes were worked out when the first one dropped, in the middle of a kill.
##          They are made shortly after the level starts, one a tick.
## calm172's litter pass, the other long tick, is o952's. `--o1023-log` prints what each shape took.
const Device := preload("res://scripts/device.gd")
const P505 := preload("res://scripts/level/pick505/pick505.gd")
const D498 := preload("res://scripts/level/draw498/draw498.gd")
const O838 := preload("res://scripts/level/o838/o838.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o1023") and Device.tier() == "pc"
static var LOG: bool = OS.get_cmdline_user_args().has("--o1023-log")

const SLICE_US := 600
const WARM_AFTER := 60       # ticks after the story starts

## The shapes of the drops, one a tick; `n` is a node of the running level.
static func warm(n: Node) -> void:
	if not P505.ON: return
	for i in WARM_AFTER: if not await O838.frame(n, true): return
	var make: Array[Callable] = [P505.cell, _frame, P505.nut, P505.ammo, P505.ammo_caps]
	for f in make:
		var t := Time.get_ticks_usec()
		f.call()
		if LOG: print("[o1023] shape ", f.get_method(), " ", Time.get_ticks_usec() - t, " us")
		if not await O838.frame(n, true): return

static func _frame() -> void:
	var mi := MeshInstance3D.new()
	P505.cell_frame(mi)
	mi.free()

static var _codes := {}                    # shader text -> D498.plain_code() of it, only while draw506 plans
static var _texts := PackedStringArray()   # texts still to look at
static var _listed := false

static func code(text: String) -> int:
	if not _codes.has(text): _codes[text] = D498.plain_code(text)
	return _codes[text]

## True once the shaders on the placed batches `adds` (instance ids) are all looked at; a few more every call.
static func codes_ready(adds: Array[int]) -> bool:
	if not _listed:
		_listed = true
		var seen := {}
		for id in adds:
			var g := instance_from_id(id) as MultiMeshInstance3D
			if g == null or g.multimesh == null or g.multimesh.mesh == null or seen.has(g.multimesh.mesh): continue
			var m := g.multimesh.mesh
			seen[m] = true
			for i in m.get_surface_count():
				var mat := m.surface_get_material(i) as ShaderMaterial
				if mat == null or mat.shader == null or seen.has(mat.shader): continue
				seen[mat.shader] = true
				_texts.append(mat.shader.code)
		return false
	var t0 := Time.get_ticks_usec()
	while not _texts.is_empty() and Time.get_ticks_usec() - t0 < SLICE_US:
		code(_texts[-1])
		_texts.remove_at(_texts.size() - 1)
	return _texts.is_empty()

static func codes_done() -> void:
	_codes.clear(); _texts.clear(); _listed = false
