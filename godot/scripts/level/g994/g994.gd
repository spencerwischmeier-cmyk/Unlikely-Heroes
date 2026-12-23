extends Node
## g994 (`--no-g994` = off, PC only): two layers that fought for the same place on the join of 12-23, found with zfight240's probe
## (`--zfight240-probe --zfight240-pc --zfight240-order --zfight240-inside`). Same stains, places and colours.
##  - stains painted on walls (g752, i919: Decals): the engine lays them over each other by how far their middles are from the camera.
##    Where a rust streak crosses a dark wall foot (140 places, 48 m2) the two changed places as Vesk walked by, and the spot jumped
##    between rusty and dark. Every stain has its own fixed place in the pile now, the order in which they were painted, and all of them
##    stay under scorch marks and g662's damp, which are laid on later;
##  - one floor stain on the docks lay in exactly the plane of the ledge it touches: 3 mm up;
##  - the spikes under the gardens and the mast (g743's new stone) turned back to the old rock from 30 m off, because o732's one far
##    draw still held them: in g743_rock.gd.
const Flake := preload("res://scripts/level/flake265/flake265.gd")
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g994") and Device.tier() == "pc"
static var LOG: bool = OS.get_cmdline_user_args().has("--g994-log")
const STEP := 40.0          # m: more than the 36 m such a stain is seen from, so distance can't change the order
const FLUSH := Vector3(116.1, 0.042, 38.5)      # the floor stain's middle
const UP := 0.003

func _ready() -> void:
	if not await Flake.wait(self, 3.0): return
	var L := get_parent()
	var n := 0
	for k in ["Look68", "Look64", "Look46"]:
		var p := L.get_node_or_null(k)
		if p == null: continue
		for g in p.get_children(): if String(g.name).begins_with("G752"): n += pile(g.get("rids"))
	var up := _lift(L.get_node_or_null("Look64"))
	if LOG: print("[g994] %d wall stains in a fixed order, %d floor stain lifted" % [n, up])

## `rids`: g752's stains as [instance, decal, instance, decal, ...], the first one painted lowest
static func pile(rids: Array) -> int:
	var n := rids.size() / 2
	for i in n: RenderingServer.instance_set_pivot_data(rids[i * 2], STEP * (n - i), true)
	return n

func _lift(p: Node) -> int:
	if p == null: return 0
	for m in p.get_children():
		if not (m is MultiMeshInstance3D) or not m.has_meta("xforms"): continue
		var xs: Array = m.get_meta("xforms")
		for i in xs.size():
			var x: Transform3D = xs[i]
			if x.origin.distance_to(FLUSH) > 0.6 or absf(x.origin.y - FLUSH.y) > 0.0005: continue
			x.origin.y += UP; (m as MultiMeshInstance3D).multimesh.set_instance_transform(i, x)
			return 1
	return 0
