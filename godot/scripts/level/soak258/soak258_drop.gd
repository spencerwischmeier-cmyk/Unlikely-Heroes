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

static var LEAK617_ON: bool = not OS.get_cmdline_user_args().has("--no-leak617")      # (above CACHES, which reads it)
static var O839_ON: bool = not OS.get_cmdline_user_args().has("--no-o839") and preload("res://scripts/device.gd").tier() == "pc"
static var O1163_ON: bool = not OS.get_cmdline_user_args().has("--no-o1163") and preload("res://scripts/device.gd").tier() == "pc"
static var CACHES: Array = [
	["res://scripts/level/wind225/wind225.gd", ["_seen", "patched"]],
	["res://scripts/level/areas/y_junk_retrofit.gd", ["_mats", "_smooth"]],
	["res://scripts/level/life147/life147.gd", ["_cache"]],
	["res://scripts/level/perf193/perf193.gd", ["_tick"]],
	["res://scripts/level/yard/yard_kit.gd", ["_meshes"]],
	["res://scripts/level/docks/depot.gd", ["_mats"]],
	["res://scripts/level/keep494/keep494.gd", ["_meshes"]],   # soak495: keyed by the source mesh's id: the old level's resized copies can't be asked for again
	["res://scripts/level/look183/look183.gd", ["_lan_cache"]],   # keyed by life147's material ids (new each load once life147's cache is dropped)
] + (LEAK617 if LEAK617_ON else []) + (O839 if O839_ON else []) + (O1163 if O1163_ON else [])
## leak617: caches of the night of 12-22 keyed by the level's own meshes and materials (new each load): 7.5 MB more after every
## Continue. `--no-leak617` keeps them. Made in code, they have no path, so the "resources" count never showed them.
const LEAK617 := [
	["res://scripts/level/areas/y_junk_retrofit.gd", ["_made"]],
	["res://scripts/level/stall584/stall584.gd", ["_made"]],
	["res://scripts/level/bloom506/bloom506.gd", ["_made"]],
]

## o839 (2026-12-23, PC only, `--no-o839` keeps them): quit to title + Continue 18 times on everything made tonight. The
## container paints are kept by the id of the model's own material, new each load: 18 tinted copies and 18 crisp ones more
## after every Continue. citlook495 went through the places of every earlier level's people, 44 more each time.
const O839 := [
	["res://scripts/level/docks_dressing.gd", ["_tinted"]],
	["res://scripts/level/sharp182/sharp182.gd", ["_cache"]],
	["res://scripts/level/citlook495/citlook495.gd", ["_spots"]],
]

## o1163 (2026-12-26, PC only, `--no-o1163` keeps them): 30 rounds of New Game, Continue and Quit to Title. draw507 lets its lists go
## at the end of its walk over the level, about 25 s in: a quit before that kept the old level's meshes, 1,500 to 2,000 more with each
## early quit. The others gained one level's set with every load.
const O1163 := [
	["res://scripts/level/draw507/draw507.gd", ["_by", "_known"]],
	["res://scripts/level/draw506/draw506.gd", ["_adds"]],      # ids of the old level's batches: the next plan went through them all
	["res://scripts/level/vfx498/vfx498.gd", ["_made"]],        # keyed by fx59's materials, new each load
	["res://scripts/level/lod511/lod511.gd", ["made"]],
	["res://scripts/level/fix354/fix354.gd", ["_floats"]],
	["res://scripts/level/sil286/sil286.gd", ["_mats"]],
	["res://scripts/level/look272/look272.gd", ["_extra"]],
	["res://scripts/level/o702/o702.gd", ["_lamps"]],
	["res://scripts/level/o696/o696.gd", ["_dt"]],
]

## soak495: caches keyed by instance id alone (ids are never reused): when a level starts, the ids of what has been freed
## since go; live ones stay known (shared materials that are already done are not done twice). `--no-soak495` keeps them.
const PRUNE := [
	["res://scripts/level/aniso366/aniso366.gd", "seen"],
	["res://scripts/level/sort335/sort335.gd", "_free"],
	["res://scripts/level/walla376/walla376_log.gd", "_mp3s"],
	["res://scripts/level/perf495/perf495.gd", "_spin"],   # soak496
]

func _ready() -> void:
	if not preload("res://scripts/level/soak495/soak495.gd").ON: return
	for c in PRUNE + ([["res://scripts/level/img499/img499.gd", "patched"]] if O1163_ON else []):
		var sc: Script = ResourceLoader.get_cached_ref(c[0]) if ResourceLoader.has_cached(c[0]) else null
		var v = sc.get(c[1]) if sc else null
		if not (v is Dictionary): continue
		var n0: int = v.size()
		for k in v.keys(): if k is int and not is_instance_id_valid(k): v.erase(k)
		if OS.get_cmdline_user_args().has("--soak258-log") and v.size() < n0: print("[soak495] prune %s: %d -> %d" % [String(c[0]).get_file(), n0, v.size()])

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
			elif v is Array:      # o839
				if log_on: print("[soak258] drop %s::%s (%d)" % [String(c[0]).get_file(), nm, (v as Array).size()])
				(v as Array).clear()
