extends RefCounted
## g642 (`--no-g642` = as before; PC only, with leaf603): the leaf balls no longer change shape in one step. leaf603 went from its
## full ball straight to one with narrow four-cornered leaves and no shaded leaves under them, at about 20 m for a bush and 45 m
## for a tree crown, and that swap showed more than twice what a frame of running does (g642_lod.gd). Now it goes down in four
## small steps, and every lit leaf keeps its six-cornered outline until it is far off.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g642")

## Lighter versions of leaf603's ball for add_surface_from_arrays: size of an edge -> corners. `core` corners first, then `lit` leaves
## of 24 corners (six triangles round the middle, two on the inside), then `inner` leaves of 6.
static func steps(core: int, lit: int, inner: int) -> Dictionary:
	var out := {}
	var body := PackedInt32Array(range(core)); var shade := core + lit * 24
	#            edge     leaf corners round the rim             its inside  the shaded leaves
	for s: Array in [
			[0.015, [0, 2, 1, 0, 3, 2, 0, 4, 3, 0, 5, 4], true, true],
			[0.03, [0, 2, 1, 0, 3, 2, 0, 4, 3, 0, 5, 4], false, true],
			[0.05, [0, 2, 1, 0, 3, 2, 0, 4, 3, 0, 5, 4], false, false],
			[0.1, [0, 3, 1, 0, 5, 3], false, false]]:
		var ix := body.duplicate()
		for i in lit:
			var at := core + i * 24
			for k: int in s[1]: ix.append(at + k * 3 + 2)      # rim corner k is the last corner of its triangle
			if s[2]: ix.append_array(range(at + 18, at + 24))
		if s[3]: ix.append_array(range(shade, shade + inner * 6))
		out[s[0]] = ix
	return out
