extends RefCounted
## o735 (2026-12-23): memory after a full story run on the PC. `--no-o735` = off.
##  PICTURES  small patterns drawn in code (plat173's platform tops, wall90's grime, dock545's rubber) went to the graphics
##            card uncompressed, 4 bytes a pixel. The PC loads the same pictures from textures/o735 (BC7, 1 byte a pixel).
##            Drawn by `--headless -s res://scripts/level/o735/o735_draw.gd`: run it again after changing one of the recipes.
##  PIECES    cam254 (props cut out of merged meshes, for the camera) and mach230 (the crane's slewing top) gave every cut-out
##            piece a copy of all the corners of the mesh it came from: 32 struts of the mast's spire of 12,600 corners each,
##            of which one uses 150 to 250. Now a piece holds the corners its triangles use.
const Device := preload("res://scripts/device.gd")
const DIR := "res://textures/o735/"
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o735")
static var PICS: bool = ON and Device.tier() == "pc" and not Device.phone() and not OS.has_feature("web")

## the picture `name`, or null: draw it. It has no file name, as when drawn (img496 picks its fine layer by that)
static func pic(name: String) -> Texture2D:
	if not PICS or not ResourceLoader.exists(DIR + name + ".png"): return null
	var t := load(DIR + name + ".png") as Texture2D
	if t != null: t.resource_path = ""
	return t

## plat173's set for a kind, {} = draw it
static func plat(kind: String) -> Dictionary:
	var a := pic("plat_%s_a" % kind); var n := pic("plat_%s_n" % kind)
	if a == null or n == null: return {}
	var o := { a = a, n = n }
	if kind == "grate" or kind == "perf":
		o["e"] = pic("plat_%s_e" % kind)
		if o.e == null: return {}
	return o

## the arrays of the triangles `ix` of a surface with arrays `arr`, with only the corners they use
static func part(arr: Array, ix: PackedInt32Array) -> Array:
	var out := arr.duplicate()
	out[Mesh.ARRAY_INDEX] = ix
	if not ON: return out
	var nv := (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var at := {}                          # old corner -> new one
	var from := PackedInt32Array()
	var nix := PackedInt32Array(); nix.resize(ix.size())
	for i in ix.size():
		var g: int = at.get(ix[i], -1)
		if g < 0: g = from.size(); at[ix[i]] = g; from.append(ix[i])
		nix[i] = g
	if from.size() >= nv: return out
	for c in Mesh.ARRAY_MAX:
		if c == Mesh.ARRAY_INDEX or arr[c] == null or arr[c].size() == 0: continue
		var src = arr[c]
		var per: int = src.size() / nv        # tangents, bones, weights and custom channels have several values a corner
		var dst = src.slice(0, from.size() * per)
		if per == 1:
			for i in from.size(): dst[i] = src[from[i]]
		else:
			for i in from.size():
				for k in per: dst[i * per + k] = src[from[i] * per + k]
		out[c] = dst
	out[Mesh.ARRAY_INDEX] = nix
	return out
