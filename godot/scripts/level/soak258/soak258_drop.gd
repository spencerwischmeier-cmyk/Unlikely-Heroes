extends Node
## soak258: per-scene caches kept in static vars outlive Quit to Title + Continue (the scene reloads, scripts stay
## loaded). These are keyed by objects or instance ids of the old scene, so every reload added a full new set and kept
## the old scene's shaders, materials and meshes alive (about 2.6 MB a reload, found with `--soak258-reload-only`):
##   wind225 _seen / patched   (Shader -> bool / family; the level's procedural shaders are new each load)
##   y_junk_retrofit _mats     (source StandardMaterial3D -> kitbash ShaderMaterial)
##   life147 _cache            (material instance id -> wind ShaderMaterial)
##   look183 _lan_cache       (life147 material / shader instance id -> paper lantern copy)
##   perf193 _tick             (node instance id -> frame)
##   yard_kit _meshes, depot _mats (string keys, but depot only registers a beacon's blinker when its material is new,
##                              so after a reload the cached beacons stopped blinking)
## When the level leaves the tree they are emptied; the next level fills them again as on a fresh launch.
## `--no-soak258` leaves them as they were.

const CACHES := [
	["res://scripts/level/wind225/wind225.gd", ["_seen", "patched"]],
	["res://scripts/level/areas/y_junk_retrofit.gd", ["_mats", "_smooth"]],
	["res://scripts/level/life147/life147.gd", ["_cache"]],
	["res://scripts/level/perf193/perf193.gd", ["_tick"]],
	["res://scripts/level/yard/yard_kit.gd", ["_meshes"]],
	["res://scripts/level/docks/depot.gd", ["_mats"]],
	["res://scripts/level/look183/look183.gd", ["_lan_cache"]],   # keyed by life147's material ids (new each load once life147's cache is dropped)
]

func _exit_tree() -> void:
	var log_on := OS.get_cmdline_user_args().has("--soak258-log")
	for c in CACHES:
		if not ResourceLoader.has_cached(c[0]): continue
		var sc: Script = ResourceLoader.get_cached_ref(c[0])
		if sc == null: continue
		for nm in c[1]:
			var v = sc.get(nm)
			if v is Dictionary:
				if log_on: print("[soak258] drop %s::%s (%d)" % [String(c[0]).get_file(), nm, (v as Dictionary).size()])
				(v as Dictionary).clear()
