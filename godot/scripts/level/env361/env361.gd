extends Node
## env361 (2026-12-13, level 1 environment and atmosphere): the harbour city's blank walls, bare rooftops and empty
## corners get lived-in detail, and the air gets something drifting through it.
##  - wall and roof dressing built from small batched pieces (env361_kit.gd: pipes, cables, windows with sills, shutters
##    and flower boxes, awnings, wall lamps, laundry lines, ivy, tin patches, vents), one area script each under
##    env361/areas/. Nothing has a collider or a light, nothing stands more than ~0.45 m off a face, nothing is on a route
##    or a camera path. Placed by hand on the real faces found with the shots tool's rays (env361_shots.gd).
##  - env361_air.gd: motes, petals, leaves, paper scraps, feathers and ash drifting past Vesk with the shared wind.
## PC only: phones skip all of it. `--no-env361` = off; `--no-env361-<area>` for junk, plaza, terrace, gardens, docks,
## mast, yard, arena; `--no-env361-air`; `--env361-log` prints what was built.
const Device := preload("res://scripts/device.gd")
const Kit := preload("res://scripts/level/env361/env361_kit.gd")
const AREAS := ["junk", "plaza", "terrace", "gardens", "docks", "mast", "yard", "arena"]

var L
var log_on := OS.get_cmdline_user_args().has("--env361-log")

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-env361") and not Device.phone()

func _ready() -> void:
	if not on():
		queue_free(); return
	_build.call_deferred()

func _build() -> void:
	# after the late passes have settled (the static batcher, the spread, pop222's trims)
	for i in 4:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var args := OS.get_cmdline_user_args()
	var total := 0
	for a in AREAS:
		if args.has("--no-env361-" + a): continue
		var path := "res://scripts/level/env361/areas/e361_%s.gd" % a
		if not ResourceLoader.exists(path): continue
		var B = Kit.CBatch.new()
		var host := Node3D.new(); host.name = "Env361_" + a
		(L as Node).add_child(host)
		load(path).build(L, B, host)
		var n: int = B.flush(host, false, 150.0)
		total += n
		if log_on: print("[env361] ", a, ": ", n, " pieces in ", host.get_child_count(), " batches (one draw each)")
		if log_on:
			for c in host.get_children(): print("[env361]    ", c.name)
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	if not args.has("--no-env361-air"):
		var air := preload("res://scripts/level/env361/env361_air.gd")
		if air.on():
			var n := Node.new(); n.set_script(air); n.name = "Env361Air"; n.set("L", L); add_child(n)
	if log_on: print("[env361] built ", total, " pieces")
