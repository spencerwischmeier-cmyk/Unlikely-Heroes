extends RefCounted
## g1029: shadows and lamp light that were missing next to ones that are there. PC only, `--no-g1029` = off.
## 1. The routes', mast's and yard's kits left every prop without a sun shadow that was not named as big, a rule from when each prop's
##    surfaces were drawn into the shadow one by one: kiosks, transformers, cable drums, the canteen, garden lamps, planters and the
##    whole goliath crane stood in the evening sun with no shadow. draw506 joins a prop's surfaces for the shadow now, so they cast.
## 2. g658's lamp pools: a lamp whose floor is too narrow or cluttered for the six probe rays got none, so every other post on the
##    viaduct lit the deck. Those posts look a step further in. A pool whose lantern has since been moved is left out.
const Device := preload("res://scripts/device.gd")
static var ON := Device.tier() == "pc" and not OS.get_cmdline_user_args().has("--no-g1029")
## small or see-through things that stay without: a shadow of a few centimetres, or of a cloud
const NONE := ["pennant", "cloud", "rail_", "railing", "mk_", "parapet"]
## rows of g658's LAMPS whose lantern hangs elsewhere by now
const GONE := [Vector3(-105.72, 4.53, 32.88)]

## does this kit prop, left without a shadow by its own look pass, cast one after all?
static func casts(path: String) -> bool:
	if not ON: return false
	for k in NONE:
		if path.contains(k): return false
	return true

static func gone(p: Vector3) -> bool: return ON and GONE.has(p)

## the deck beside a route's lamp post (their glow's colour is their own): the pool stays under the lamp, at that height
static func beside(pools: Node3D, l: Array) -> Dictionary:
	if not ON or l[3] != 0.70 or l[4] != 0.33: return {}
	var p := Vector3(l[0], l[1], l[2]); var best := {}; var n := 0
	for k in 8:
		var h: Dictionary = pools.call("_ray", p + Vector3(cos(k * TAU / 8), -0.45, sin(k * TAU / 8)) * Vector3(1.3, 1, 1.3), p + Vector3(cos(k * TAU / 8) * 1.3, -4.6, sin(k * TAU / 8) * 1.3))
		if h.is_empty() or h.normal.y < 0.9 or not h.collider is StaticBody3D or h.collider is AnimatableBody3D: continue
		if best.is_empty() or h.position.y < best.position.y - 0.1: best = h; n = 1
		elif absf(h.position.y - best.position.y) < 0.1: n += 1
	if n < 2: return {}      # (two of eight: a post in a corner)
	best.position = Vector3(p.x, best.position.y, p.z)
	return best
