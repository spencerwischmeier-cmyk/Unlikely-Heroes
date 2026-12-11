extends RefCounted
## load244: plat173_tex's disk cache (see load244.gd). The three images of a kind (albedo, normal, emission) are saved
## after they are drawn and turned back into the same textures on the next run.
const L := preload("res://scripts/level/load244/load244.gd")
const SRC := "res://scripts/level/plat173/plat173_tex.gd"

static func cached(kind: String, s: int) -> Dictionary:
	if not L.ON: return {}
	var a := L.image("plat173_%s_%d_a" % [kind, s], SRC)
	var n := L.image("plat173_%s_%d_n" % [kind, s], SRC)
	if a == null or n == null: return {}
	var o := { a = ImageTexture.create_from_image(a), n = ImageTexture.create_from_image(n) }
	if kind == "grate" or kind == "perf":
		var e := L.image("plat173_%s_%d_e" % [kind, s], SRC)
		if e == null: return {}
		o["e"] = ImageTexture.create_from_image(e)
	return o

static func keep(kind: String, s: int, al: Image, hi: Image, em: Image) -> void:
	if not L.ON: return
	L.store("plat173_%s_%d_a" % [kind, s], SRC, al)
	L.store("plat173_%s_%d_n" % [kind, s], SRC, hi)
	if em: L.store("plat173_%s_%d_e" % [kind, s], SRC, em)
