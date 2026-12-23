extends RefCounted
## g875 (`--no-g875` = off, PC only): paint and marks on the floor keep their brightness in the shade.
## The engine lights see-through surfaces by another route than solid ones. With bounced light (SDFGI) on, that route gave the marks far
## less light than the floor they lie on: the crane yard's yellow paint all but vanished in the shade and the docks' relaid paving went
## dark. A mark that is left out of the bounced light takes the sky's light instead, which matches the floor.
## Only these pieces' marks; the older ones (look64's blots, streaks and cracks) are as they were.
const OURS := ["/g745/", "/g783/", "/g810/"]
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g875") and preload("res://scripts/device.gd").tier() == "pc"

## `g` draws marks with material `m`; solid and unlit materials are left alone
static func mark(g: GeometryInstance3D, m: Material) -> void:
	var b := m as BaseMaterial3D
	if not ON or b == null or b.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA or b.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED: return
	if b.albedo_texture == null: return
	var path := b.albedo_texture.resource_path
	if OURS.any(func(d: String) -> bool: return path.contains(d)): g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
