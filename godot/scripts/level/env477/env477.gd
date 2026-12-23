extends Node
## env477 (2026-12-16, environment and atmosphere round 7): Depot 7's bays, the bank / vault street, Gizmart and the shop
## fronts, and how the level feels in calm free roam after the Crane Bot. Life and atmosphere first: dust hanging in the
## sunbeams, steam, cloth and flags in the shared wind (wind225), signs of people using the space; see the area files.
## Builds on env361's kit (Kit.CBatch), env402's / env422's air and env451's pennant. New motion and atmosphere in
## env477_air.gd. Everything is placed by probing the level at build time (rays and shape boxes), and every random pick
## comes from a seeded RandomNumberGenerator, so the same launch looks the same.
## DEPOT 7 pieces ride look272's cam146 block hide (look272.add_root): when cam146 hides a container, the tarps and
## lashings hung on it go with it, so nothing floats.
## Nothing on a fight floor or a route, nothing in front of a sign; no colliders, no lights, no new shaders, no additive
## particles, no instance uniforms; grade / tonemap / glow / Vesk's rim untouched. PC only: phones build nothing.
## `--no-env477` = off; `--no-env477-<depot|bank|shops|calm>`, `--no-env477-air`; `--env477-log` = census;
## `--env477-hide-test` (dev) hides each tarped container the way cam146 does and counts what goes with it.
const Device := preload("res://scripts/device.gd")
const Kit := preload("res://scripts/level/env361/env361_kit.gd")
const AREAS := ["depot", "bank", "shops", "calm"]

var L
var log_on := OS.get_cmdline_user_args().has("--env477-log")

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-env477") and not Device.phone()

func _ready() -> void:
	if not on():
		queue_free(); return
	_build.call_deferred()

func _build() -> void:
	for i in 9:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var args := OS.get_cmdline_user_args()
	var total := 0
	for a in AREAS:
		if args.has("--no-env477-" + a): continue
		var path := "res://scripts/level/env477/areas/e477_%s.gd" % a
		if not ResourceLoader.exists(path): continue
		var sc: Script = load(path)
		var B = Kit.CBatch.new()
		var host := Node3D.new(); host.name = "Env477_" + a
		(L as Node).add_child(host)
		sc.build(L, B, host)
		var vis: float = float(sc.get_script_constant_map().get("VIS", 120.0))
		var n: int = B.flush(host, false, vis)
		total += n
		if sc.get_script_constant_map().get("BLOCK_HIDE", false):
			preload("res://scripts/level/look272/look272.gd").add_root(host)
		if log_on:
			var mm := 0; var other := 0
			for c in host.get_children():
				if c is MultiMeshInstance3D: mm += 1
				elif c is GeometryInstance3D: other += 1
			print("[env477] ", a, ": ", n, " pieces in ", mm, " batches (one draw each) + ", other, " emitters")
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	if not args.has("--no-env477-air"):
		var air := Node.new(); air.set_script(preload("res://scripts/level/env477/env477_air.gd")); air.name = "Env477Air"; air.set("L", L); add_child(air)
	if log_on: print("[env477] built ", total, " pieces")
	if args.has("--env477-hide-test"): _hide_test()

## dev, `--env477-hide-test`: hide each tarped Depot 7 container the way cam146 does (look272) and count the env477
## pieces that go with it, then show them again
func _hide_test() -> void:
	var L272 := preload("res://scripts/level/look272/look272.gd")
	var D := preload("res://scripts/level/env477/areas/e477_depot.gd")
	var bare := 0
	for ab in D.tarped:
		var items: Array = L272.pieces_for(ab)
		var mine := 0
		for it in items:
			if (it[0] as Node).get_parent() != null and String((it[0] as Node).get_parent().name) == "Env477_depot": mine += 1
		L272.set_hidden(items, true)
		print("[env477] hide-test ", ab.get_center().snapped(Vector3.ONE * 0.1), ": ", items.size(), " pieces hide, ", mine, " of them env477's")
		L272.set_hidden(items, false)
		if mine == 0: bare += 1
	var ok := not D.tarped.is_empty() and bare == 0      # t859: a verdict and an end (it ran until it was stopped)
	print("[env477] hide-test %s: %d containers, %d whose tarp stays behind" % ["ALL PASS" if ok else "FAILED", D.tarped.size(), bare])
	get_tree().quit(0 if ok else 1)
