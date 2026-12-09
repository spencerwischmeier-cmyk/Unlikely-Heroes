extends RefCounted
## look164: late file, crisp and clean surfaces. `--no-look164` = off. Fixes: scripts/level/look164/look164.gd.
## Dev audit: `--look164-zfight` (headless) lists coplanar overlapping same-facing faces (z-fighting candidates).
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--no-look164"):
		var d: Node = load("res://scripts/level/look164/look164.gd").new(); d.name = "Look164"; L.add_child(d)
	if args.has("--look164-zfight"):
		var z: Node = load("res://scripts/level/look164/look164_zfight.gd").new(); z.name = "Look164Z"; L.add_child(z)
	if args.has("--look164-uv"):
		var u: Node = load("res://scripts/level/look164/look164_uv.gd").new(); u.name = "Look164Uv"; L.add_child(u)
	if args.has("--look164-props"):
		var pr: Node = load("res://scripts/level/look164/look164_props.gd").new(); pr.name = "Look164Props"; L.add_child(pr)
