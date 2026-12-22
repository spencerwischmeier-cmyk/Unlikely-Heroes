extends RefCounted
## wash493 (H300, health493 #6, `--no-wash493` = off): the gardens hive washer w_gd2 read as "inside a 0.5 x 0.8 x 0.8 mesh"
## (finds247_probe). The mesh was the washer's own spinning ring. cam254's PIECE pass (camera see-through for small
## batched props) moves loose meshes standing in a prop-sized body's box under that body. The washers and pages
## (collectibles.gd: washer_<id> / page_<id>, no script) count as loose meshes, so when the collectibles were already
## placed by the time cam254 scanned (it runs spread over frames, so it depends on load timing), the ring of a find
## sitting on a prop (the hive top) was taken: it stopped spinning and bobbing, cam92 could hide it, and it was no
## longer under the washer's root (picked up, the root goes and the ring stays behind). The finds are now left to
## collectibles.gd: cam254 skips any mesh under a find's root.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-wash493")

static func is_find(n: Node, L: Node) -> bool:
	if not ON: return false
	var p := n
	while p != null and p != L:
		var nm := String(p.name)
		if nm.begins_with("washer_") or nm.begins_with("page_"): return true
		p = p.get_parent()
	return false
