extends RefCounted
## crease746 (`--no-crease746`, PC only): seven imported models had dark shards and facets where their surface is smooth (the control
## hut's dome, the fuel tank, the straps of the crate stack...), because the decimator left a hard edge on 12 to 23% of their edges.
## smooth500 fixed the round models this way and joined normals under 60 degrees; these have flat sides too, so only
## normals within LIMIT are joined and real corners stay sharp. Same points, triangles, textures and distance levels, no per-frame cost.
## Baked by crease746_bake.gd (run it again if one of the models changes; a changed model is left as imported until then).
## Judged on Forward+ with crease746_bench.gd. Looked the same either way, so left alone: dock crane, floodlight, rope bridge, sky tower,
## the old container.
const S500 := preload("res://scripts/level/smooth500/smooth500.gd")
const DIR := "res://models/citizens/looks/crease746_%s.res"      # (web/build.sh leaves this folder out)
const LIMIT := 35.0
const MODELS := ["mast/control_hut", "docks/fuel_tanks", "docks/crates", "docks/hazard_barrier", "docks/truss", "docks/jib_crane", "junkyard/shack"]
static var ON: bool = not OS.get_cmdline_user_args().has("--no-crease746") and preload("res://scripts/device.gd").tier() == "pc"
static var _keep: Array = []      # the meshes stay loaded, or a second level load would bring the creased ones back

## before the level is built, so batches and copies all start from the mended mesh
static func warm() -> void:
	if not ON or not _keep.is_empty(): return
	var t0 := Time.get_ticks_usec(); var done := 0
	for k: String in MODELS:
		var b := DIR % k.get_file()
		var m := S500.mesh_of(k) if ResourceLoader.exists(b) else null
		if m == null: continue
		_keep.append(m)
		if S500.apply(m, load(b)): done += 1
	if _keep.is_empty(): _keep.append(null)
	if OS.get_cmdline_user_args().has("--crease746-log"): print("[crease746] %d of %d models mended in %.1f ms" % [done, MODELS.size(), (Time.get_ticks_usec() - t0) / 1000.0])
