extends RefCounted
## g1034 (2026-12-23): thin rails, rods and ladder bars inside the batcher's joined pieces stay whole lines far off (PC, Forward+).
## `--no-g1034` = off (as is anything that turns g630 off). Numbers and stills: manager/g1034/report.md.
## aa280 keeps a thin box or cylinder a pixel wide by scaling its node, but systems/zzz_batcher.gd then joins most of those pieces into
## one mesh per material and cell, and aa280 drops them. Past 40 to 100 m such rails broke into dashes that ran along them as the view
## moved. g630 already holds rods inside joined props at a pixel; the batches are handed to it here with the arrays they were just
## built from, so nothing is read back from the graphics card and the search runs on its worker tasks.
const G630 := preload("res://scripts/level/g630/g630.gd")
const MAX_CORNERS := 8000       # the search takes time while the level loads: the bigger ones are mostly detailed props, half the time for a few rods

## The second part is for windows under 900 lines tall: aa280 took its pixel from the 1600x900 the menus are laid out in, whatever the
## window's real height, so at 720 lines its rails were held at 0.8 of a pixel and broke up. Taller screens keep what they had.

static var ON := not OS.get_cmdline_user_args().has("--no-g1034")
static var given := 0

static func offer(m: ArrayMesh, arrays: Array, lods: Dictionary, mat: Material) -> void:
	if not ON or not G630.wanted() or arrays[Mesh.ARRAY_CUSTOM0] != null: return
	if (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() > MAX_CORNERS: return
	var s := mat as StandardMaterial3D
	if s == null or s.emission_enabled or s.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or not G630._drawable(s): return
	given += 1
	G630.offer(m, [arrays], [lods])

## what aa280 multiplies its picture height by: 1, or less in a window with fewer lines than the menus' layout
static func small_window(vp: Viewport) -> float:
	if not ON or not vp is Window or not G630.wanted(): return 1.0
	return clampf(float((vp as Window).size.y) / maxf(vp.get_visible_rect().size.y, 1.0), 0.1, 1.0)
