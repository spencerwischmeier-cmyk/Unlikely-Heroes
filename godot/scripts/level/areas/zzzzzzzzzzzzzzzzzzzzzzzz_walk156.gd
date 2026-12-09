extends RefCounted
## walk156: late file. `--no-walk156` = off. Colliders for the rest of the props that look standable (scripts/level/walk156/walk156.gd). Dev: `--walk156-test`.
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--no-walk156"):
		var d: Node = load("res://scripts/level/walk156/walk156.gd").new(); d.name = "Walk156"
		L.add_child(d)
	if args.has("--walk156-test"):
		var t: Node = load("res://scripts/level/walk156/walk156_test.gd").new(); t.name = "Walk156Test"; L.add_child(t)
