extends RefCounted
## cam254: batched small scenery the camera can see past (scripts/level/cam254/). Late file: after every area and look
## has built its pieces, before the static batcher merges them. `--no-cam254` leaves it out.
const Device := preload("res://scripts/device.gd")
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--no-cam254") or args.has("--no-cam92") or Device.phone(): return
	var n: Node = load("res://scripts/level/cam254/cam254.gd").new(); n.name = "Cam254"
	L.add_child(n)
	n.prepare_later(L)     # (after the deferred builders: the plaza arches, the market build-up, geo26's guard bodies)
