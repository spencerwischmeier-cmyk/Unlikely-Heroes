extends RefCounted
## mat82: close-up surface detail. The shared surface shaders (ground, worn_surface, painted_steel, kitbash,
## garden_surface) carry a detail layer that fades in within ~11 m of the camera: a finer second sample of the
## same textures (sharper floors and walls up close, more normal relief), roughness/gloss breakup, and a faint
## per-cell shade drift so repeated tiles and pieces don't checkerboard. It reuses the textures they already
## load (no new textures, no instance uniforms).
## Each shader has `uniform float m82 = 1.0;`. Phones, and `--no-mat82`, rewrite that line to a constant 0.0
## before the level draws, so the detail code is dead there (phone keeps the current look and cost).
##   --mat82-shots=<prefix>[,only=a,b]  still tour for before/after shots (level/mat82/mat82_shots.gd)
##   --no-mat82   leave the surfaces as they were (for before/after shots)
const SHADERS := ["ground", "worn_surface", "painted_steel", "kitbash", "garden_surface"]
const ON := "uniform float m82 = 1.0;"
const OFF := "const float m82 = 0.0;"

static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mat82-shots="):
			var sh: Node = preload("res://scripts/level/mat82/mat82_shots.gd").new(); sh.name = "Mat82Shots"
			L.add_child(sh)
	var Device := preload("res://scripts/device.gd")
	if not (OS.get_cmdline_user_args().has("--no-mat82") or Device.phone()): return
	for n in SHADERS:
		var sh := load("res://shaders/%s.gdshader" % n) as Shader
		if sh != null and sh.code.contains(ON): sh.code = sh.code.replace(ON, OFF)
