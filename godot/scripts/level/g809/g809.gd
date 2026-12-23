extends RefCounted
## g809 (PC only, `--no-g809` = off): the Signal Mast up close. Same places, no new props, no collider touched.
##   dish   the relay dish's model lay with a coil of cable on the ground; tilted on its pedestal the coil hung in the air behind it.
##          The coil and its tail are gone and a short cable runs from the hub to the mount (baked by g809_bake.gd, far versions included).
##   rock   the dish deck's floating-island rock filled the top of the lattice tower: whoever stood on the maintenance ring stood inside it.
##          The deck has its own steel skirt and brackets (mast_build.gd), so the rock goes.
##   feet   the antenna spire's and the pylon top crane's legs stood bare on their plates; truss586's feet, as the tower's own legs have.
##   bars   the screen bank's bar graph hung 75 cm over its monitor: cam254 moves the bank's pieces under its body, and mast_fx kept
##          setting the heights measured from the bank.
const DISH := "res://models/mast/relay_dish_g809.res"
const T586 := preload("res://scripts/level/truss586/truss586.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g809") and preload("res://scripts/device.gd").tier() == "pc"

static func dish(dm: Node3D) -> void:
	if not ON or not ResourceLoader.exists(DISH): return
	var l := dm.find_children("*", "MeshInstance3D", true, false)
	if l.size() == 1: (l[0] as MeshInstance3D).mesh = load(DISH)

## right after the deck was built: its rock is the last keel among L's children. It is hidden, not freed: vis190 thins the small rock
## cones by drawing a number for each in turn, and one cone less made it hide two others (t921: the cableway stand, the tipping deck)
static func no_rock(L: Node3D) -> void:
	if not ON: return
	for i in range(L.get_child_count() - 1, -1, -1):
		var k := L.get_child(i)
		if k.is_in_group("g743_keel"):
			k.remove_from_group("g743_keel"); (k as Node3D).visible = false
			for c in k.get_children(): c.free()
			return

## under the four legs of a lattice w wide (at its bottom) round c
static func feet(parent: Node3D, c: Vector3, w: float, leg_t: float, mat: Material) -> void:
	if not ON: return
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.5, 0.5]: T586.foot(parent, c + Vector3(x * w, 0, z * w), leg_t, mat)

## the bar's own middle height, in whatever parent it hangs now: before its first beat it still sits there, later the move shows
static func moved(b: MeshInstance3D) -> void:
	if not ON: return
	var p := b.get_parent().get_instance_id(); var was := int(b.get_meta("under", 0))
	if was == 0: b.set_meta("y0", b.position.y)
	elif was != p: b.set_meta("y0", float(b.get_meta("y0")) + b.position.y - float(b.get_meta("at")))
	b.set_meta("under", p)
