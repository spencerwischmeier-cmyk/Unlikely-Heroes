extends RefCounted
## g753 (`--no-g753`, PC only): the Crane Bot's chassis, cab and magnet get the close-up finish g645 gave the other bots. His shell was
## one smooth, evenly shiny skin beside his own chipped jib and legs. The chassis also gets chips and grime in its
## paint, like the jib's. The pictures are baked by art/enemies/g645.py; base colors, metal, body, outline and hitboxes are unchanged and no draw calls are added.
const G645 := preload("res://scripts/level/g645/g645.gd")
const KINDS := ["crane_base", "crane_cab", "crane_magnet"]
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g753") and preload("res://scripts/device.gd").tier() == "pc"
static var _keep := {}      # model name -> its material: they stay loaded, or a second level load would bring the old finish back

## At level load, and again as the Crane Bot is built (he copies these materials, cranebot.gd _skin_model): a model that a loader
## thread was still filling the first time (load246's preload) has no surfaces yet and is finished then.
static func warm() -> void:
	if not ON or not G645.ON or _keep.size() == KINDS.size(): return
	for k: String in KINDS:
		var p := "res://models/chars/%s.glb" % k
		if _keep.has(k) or not ResourceLoader.exists(p) or not ResourceLoader.exists(G645.PIC % [k, "normal"]) or not ResourceLoader.exists(G645.PIC % [k, "orm"]): continue
		var n := (load(p) as PackedScene).instantiate()
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			var m: BaseMaterial3D = mi.mesh.surface_get_material(0) as BaseMaterial3D if mi.mesh and mi.mesh.get_surface_count() > 0 else null
			if m == null: continue
			_keep[k] = m; G645.finish(k, m)
			if ResourceLoader.exists(G645.PIC % [k, "color"]): m.albedo_texture = load(G645.PIC % [k, "color"])
		n.free()
	if OS.get_cmdline_user_args().has("--g753-log"): print("[g753] finished: ", _keep.keys())
