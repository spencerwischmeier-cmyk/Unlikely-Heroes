extends Node
## env451 (2026-12-15, environment and atmosphere round 6): the Dock Plaza, the walking routes between areas (the viaduct,
## the lantern bridge, the freight gangway, the yard approach spans and causeways), the Yard Gate approach, Container Row,
## the Mast Pylon decks and the dock Turbines. Life and atmosphere first: moving things that show the wind (windsocks,
## pennants, spinning anemometers, wind streaks), steam and haze. See the area files for what each one adds.
## Builds on env361's kit (Kit.CBatch), env402's steam and env422's air and windsock; new pieces in env451_kit.gd, new
## motion and atmosphere in env451_air.gd. Every drift and swing follows the shared wind (wind225).
## Nothing on a fight floor or a route, nothing in front of a sign; no colliders, no lights, no new shaders, no additive
## particles, no instance uniforms. PC only: phones build nothing.
## `--no-env451` = off; `--no-env451-<plaza|routes|gate|row|mast|turbines>`, `--no-env451-air`; `--env451-log` = census.
const Device := preload("res://scripts/device.gd")
const Kit := preload("res://scripts/level/env361/env361_kit.gd")
const AREAS := ["plaza", "routes", "gate", "row", "mast", "turbines"]

var L
var log_on := OS.get_cmdline_user_args().has("--env451-log")

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-env451") and not Device.phone()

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
		if args.has("--no-env451-" + a): continue
		var path := "res://scripts/level/env451/areas/e451_%s.gd" % a
		if not ResourceLoader.exists(path): continue
		var sc: Script = load(path)
		var B = Kit.CBatch.new()
		var host := Node3D.new(); host.name = "Env451_" + a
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
			print("[env451] ", a, ": ", n, " pieces in ", mm, " batches (one draw each) + ", other, " emitters")
			if OS.get_cmdline_user_args().has("--env451-dump"):
				for c in host.get_children():
					if c is MultiMeshInstance3D and (c as MultiMeshInstance3D).multimesh:
						var m := (c as MultiMeshInstance3D).multimesh
						for i in m.instance_count:
							var t: Transform3D = (c as Node3D).global_transform * m.get_instance_transform(i)
							print("[env451-dump] ", a, " ", c.name, " ", i, " at ", t.origin.snapped(Vector3.ONE * 0.01), " scale ", t.basis.get_scale().snapped(Vector3.ONE * 0.01), " aabb ", m.mesh.get_aabb() if m.mesh else AABB())
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	if not args.has("--no-env451-air"):
		var air := Node.new(); air.set_script(preload("res://scripts/level/env451/env451_air.gd")); air.name = "Env451Air"; air.set("L", L); add_child(air)
	if log_on: print("[env451] built ", total, " pieces")
