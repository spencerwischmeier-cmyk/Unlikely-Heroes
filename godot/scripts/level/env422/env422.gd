extends Node
## env422 (2026-12-15, environment and atmosphere round 5): the Roof Gardens, the Market Terrace and the Cargo Docks as the
## gameplay camera sees them on the story route and in free roam. See the area files for what each one adds.
## Builds on env361's kit (Kit.CBatch, Kit.Wall, pieces), env396's and env402's; new pieces in env422_kit.gd, new
## atmosphere in env422_air.gd. Every drift leans along the shared wind (wind225).
## Nothing on a route, jump path, swing arc or fight floor that changes cover; no colliders, no lights, no new shaders,
## no instance uniforms; nothing at the Depot 7 bays. PC only: phones build nothing.
## `--no-env422` = off; `--no-env422-<gardens|market|docks>`, `--no-env422-air`; `--env422-log` prints the census.
const Device := preload("res://scripts/device.gd")
const Kit := preload("res://scripts/level/env361/env361_kit.gd")
const AREAS := ["gardens", "market", "docks"]

var L
var log_on := OS.get_cmdline_user_args().has("--env422-log")

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-env422") and not Device.phone()

func _ready() -> void:
	if not on():
		queue_free(); return
	_build.call_deferred()

func _build() -> void:
	for i in 7:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var args := OS.get_cmdline_user_args()
	var total := 0
	for a in AREAS:
		if args.has("--no-env422-" + a): continue
		var path := "res://scripts/level/env422/areas/e422_%s.gd" % a
		if not ResourceLoader.exists(path): continue
		var sc: Script = load(path)
		var B = Kit.CBatch.new()
		var host := Node3D.new(); host.name = "Env422_" + a
		(L as Node).add_child(host)
		sc.build(L, B, host)
		var vis: float = float(sc.get_script_constant_map().get("VIS", 120.0))
		var n: int = B.flush(host, false, vis)
		total += n
		if log_on:
			var mm := 0; var other := 0
			for c in host.get_children():
				if c is MultiMeshInstance3D: mm += 1
				elif c is GeometryInstance3D: other += 1
			print("[env422] ", a, ": ", n, " pieces in ", mm, " batches (one draw each) + ", other, " emitters")
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	if not args.has("--no-env422-air"):
		var air := Node.new(); air.set_script(preload("res://scripts/level/env422/env422_air.gd")); air.name = "Env422Air"; add_child(air)
	if log_on: print("[env422] built ", total, " pieces")
