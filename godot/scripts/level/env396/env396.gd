extends Node
## env396 (2026-12-14, environment and atmosphere round 3): what the gameplay camera sees at eye level on the story route.
##  - The plaza clock tower's bare lower faces (the walls you pass on the way out to the Cargo Docks) get shuttered windows,
##    window boxes, a drain pipe, a vent and a wall lamp; a few crates and a bin stand tucked in the alley behind it.
##  - Depot 7's long west facade (seen over the container stacks) gets clerestory windows, a conduit under the eaves,
##    drain pipes and louvred vents with a breath of steam, all above the containers' line and clear of the bay signs.
##  - env396_air.gd: a light low haze drifting over the docks and sunlit pollen motes over the Market Terrace.
## Builds on env361's kit (env361_kit.gd: Kit.CBatch, Kit.Wall and its pieces) plus the few new pieces in env396_kit.gd.
## Nothing on a route, jump path, swing arc or fight floor; wall pieces have no collider and stand at most ~0.45 m off the
## face; the only colliders are the crates and the bin (big enough to stand on, collider = the visible box).
## PC only: phones build nothing. `--no-env396` = off; `--no-env396-<plaza|docks>`, `--no-env396-air`;
## `--env396-log` prints the census (pieces and batches per area).
const Device := preload("res://scripts/device.gd")
const Kit := preload("res://scripts/level/env361/env361_kit.gd")
const AREAS := ["plaza", "docks"]

var L
var log_on := OS.get_cmdline_user_args().has("--env396-log")

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-env396") and not Device.phone()

func _ready() -> void:
	if not on():
		queue_free(); return
	_build.call_deferred()

func _build() -> void:
	for i in 5:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var args := OS.get_cmdline_user_args()
	var total := 0
	for a in AREAS:
		if args.has("--no-env396-" + a): continue
		var path := "res://scripts/level/env396/areas/e396_%s.gd" % a
		if not ResourceLoader.exists(path): continue
		var B = Kit.CBatch.new()
		var host := Node3D.new(); host.name = "Env396_" + a
		(L as Node).add_child(host)
		load(path).build(L, B, host)
		var n: int = B.flush(host, false, 150.0)
		total += n
		if log_on:
			var mm := 0; var other := 0
			for c in host.get_children():
				if c is MultiMeshInstance3D: mm += 1
				elif c is GeometryInstance3D: other += 1
			print("[env396] ", a, ": ", n, " pieces in ", mm, " batches (one draw each) + ", other, " emitters")
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	if not args.has("--no-env396-air"):
		var air := Node.new(); air.set_script(preload("res://scripts/level/env396/env396_air.gd")); air.name = "Env396Air"; add_child(air)
	if log_on: print("[env396] built ", total, " pieces")
