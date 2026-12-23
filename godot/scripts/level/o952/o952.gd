extends RefCounted
## o952 (2026-12-23, `--no-o952` = off): three single steps that fell on the same tick half a second after the level is there, 60 to 110 ms
## together (cloud): inter101 looking for the gulls and react167 for the koi, each through every node of the level, and dock180's forklifts
## planning their loops round the wrecks (some hundred physics questions). They go on over the next frames now, in o870's shared purse.
## The same gulls, the same koi, the same loops; the forklifts drive their old loop until the new one is ready.
## Then calm172's thinning of the litter (20 to 30 ms), in slices too, and place310 and reach418 (15 to 25 and 8 to 15 ms), which looked the
## same few areas up by name through the whole level once per pickup: once per area now, one a tick shortly before they are used.
const O870 := preload("res://scripts/level/o870/o870.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o952")
const SLICE_US := 1500
var _t0 := Time.get_ticks_usec()

## for a job in slices: goes on in a later frame once a slice is used up; false = `owner` went meanwhile, stop
func on(owner: Node) -> bool:
	if not ON or Time.get_ticks_usec() - _t0 < SLICE_US: return true
	if not await O870.frame(owner): return false
	_t0 = Time.get_ticks_usec()
	return true

## `L.find_child(name, true, false)`, remembered in `known`
static func child(L: Node, name: String, known: Dictionary) -> Node:
	if not ON: return L.find_child(name, true, false)
	if not is_instance_valid(known.get(name)): known[name] = L.find_child(name, true, false)
	return known[name]

## the Node3Ds under `L` that have a variable `prop`, in tree order, as `L.find_children("*", "Node3D", true, false).filter(func(x): return
## prop in x)` gives them. Only a script can add one. null: `owner` or the level went meanwhile.
static func having(owner: Node, L: Node, prop: String) -> Variant:
	var out: Array = []; var todo: Array = L.get_children(); todo.reverse()
	var t0 := Time.get_ticks_usec()
	while not todo.is_empty():
		if Time.get_ticks_usec() - t0 > SLICE_US:
			if not await O870.frame(owner) or not is_instance_valid(L): return null
			t0 = Time.get_ticks_usec()
		var n: Variant = todo.pop_back()
		if not is_instance_valid(n): continue
		if n is Node3D and n.get_script() != null and prop in n: out.append(n)
		if n.get_child_count() > 0:
			var k: Array = n.get_children(); k.reverse(); todo.append_array(k)
	return out
