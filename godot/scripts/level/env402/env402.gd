extends Node
## env402 (2026-12-14, environment and atmosphere round 4): what the player sees in the places rounds 1-3 left bare.
##  - junk: the Sorting Works crusher (the scrap press over the belt's end, seen from the Scrapline Halt on the first
##    walk to the plaza) becomes a working machine: hydraulic rams under the head, hoses, hazard chevrons on the posts,
##    a pressure gauge, a control box and an amber warning lamp that pulses. All wall-hung, no colliders.
##  - yard: steam breathing up past the Crane Yard's deck edges from the vents under the lip (a few soft plumes on the
##    free stretches of rim, none on a connection), so the yard's edges read as working decks from inside.
##  - sky: the floating districts out in the sky (seen from the mast climb, the dish deck and the Relay Pylon) get low
##    rooftops between their towers: houses with pitched roofs, chimneys, water tanks and a few trees, so the backdrop
##    reads as a lived-in city layer between the near islands and the far rings, inside the existing fog.
##  - env402_air.gd: dust and drifting sparks at the scrap press, and a low warm dust drift along the junkyard floors.
## Builds on env361's kit (Kit.CBatch, Kit.Wall, pieces) and env396's; new pieces in env402_kit.gd.
## Nothing on a route, jump path, swing arc or fight floor; no colliders, no lights, no new shaders, no instance uniforms.
## PC only: phones build nothing. `--no-env402` = off; `--no-env402-<junk|yard|sky>`, `--no-env402-air`;
## `--env402-log` prints the census (pieces and batches per area).
const Device := preload("res://scripts/device.gd")
const Kit := preload("res://scripts/level/env361/env361_kit.gd")
const AREAS := ["junk", "yard", "sky"]

var L
var log_on := OS.get_cmdline_user_args().has("--env402-log")

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-env402") and not Device.phone()

func _ready() -> void:
	if not on():
		queue_free(); return
	_build.call_deferred()

func _build() -> void:
	for i in 6:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var args := OS.get_cmdline_user_args()
	var total := 0
	for a in AREAS:
		if args.has("--no-env402-" + a): continue
		var path := "res://scripts/level/env402/areas/e402_%s.gd" % a
		if not ResourceLoader.exists(path): continue
		var sc: Script = load(path)
		var B = Kit.CBatch.new()
		var host := Node3D.new(); host.name = "Env402_" + a
		(L as Node).add_child(host)
		sc.build(L, B, host)
		var vis: float = float(sc.get_script_constant_map().get("VIS", 150.0))
		var n: int = B.flush(host, false, vis)
		total += n
		if log_on:
			var mm := 0; var other := 0
			for c in host.get_children():
				if c is MultiMeshInstance3D: mm += 1
				elif c is GeometryInstance3D: other += 1
			print("[env402] ", a, ": ", n, " pieces in ", mm, " batches (one draw each) + ", other, " emitters")
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	if not args.has("--no-env402-air"):
		var air := Node.new(); air.set_script(preload("res://scripts/level/env402/env402_air.gd")); air.name = "Env402Air"; add_child(air)
	if log_on: print("[env402] built ", total, " pieces")
